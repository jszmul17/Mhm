import Foundation
import PushToTalk
import AVFAudio
import UIKit

/// Owns the single `PTChannelManager` instance for the app and proxies
/// transmit / receive events to LiveKit. Apple requires exactly one
/// PTChannelManager per process and that it be created very early.
@MainActor
final class PTTService: NSObject, ObservableObject {
    static let shared = PTTService()

    private var channelManager: PTChannelManager?
    private var joinedChannel: Channel?
    @Published var status: String = "idle"

    func start() async {
        guard channelManager == nil else { return }
        do {
            channelManager = try await PTChannelManager.channelManager(
                delegate: self,
                restorationDelegate: self
            )
            status = "ready"
        } catch {
            status = "PT init failed: \(error.localizedDescription)"
        }
    }

    func joinChannel(_ channel: Channel) async {
        guard let manager = channelManager else { return }
        // Leave previous channel first — Apple allows only one active at a time.
        if let prior = joinedChannel {
            try? await manager.leaveChannel(channelUUID: prior.uuid)
        }
        joinedChannel = channel

        let descriptor = PTChannelDescriptor(
            name: channel.name,
            image: UIImage(systemName: "dot.radiowaves.left.and.right")
        )
        do {
            try await manager.requestJoinChannel(channelUUID: channel.uuid, descriptor: descriptor)
            status = "joined \(channel.name)"
        } catch {
            status = "join failed: \(error.localizedDescription)"
        }
    }

    func leaveActiveChannel() async {
        guard let manager = channelManager, let ch = joinedChannel else { return }
        try? await manager.leaveChannel(channelUUID: ch.uuid)
        joinedChannel = nil
    }

    func beginTransmitting() async {
        guard let manager = channelManager, let ch = joinedChannel else { return }
        do {
            // Tell our backend to wake everyone else first — they'll be ready
            // to receive audio by the time LiveKit publishes our track.
            try await APIClient.shared.notifyTransmitStart(channelId: ch.id)
            try await manager.requestBeginTransmitting(channelUUID: ch.uuid)
            AppSession.shared.isTransmitting = true
        } catch {
            AppSession.shared.lastError = "transmit start failed: \(error.localizedDescription)"
        }
    }

    func stopTransmitting() async {
        guard let manager = channelManager, let ch = joinedChannel else { return }
        manager.stopTransmitting(channelUUID: ch.uuid)
        AppSession.shared.isTransmitting = false
    }
}

// MARK: - PTChannelManagerDelegate

extension PTTService: PTChannelManagerDelegate {
    /// Called by the system when this device should start sending audio.
    /// Hand off to LiveKit to actually open the mic and publish.
    func channelManager(
        _ channelManager: PTChannelManager,
        didActivate audioSession: AVAudioSession
    ) {
        Task { await LiveKitService.shared.activateAudio(session: audioSession) }
    }

    func channelManager(
        _ channelManager: PTChannelManager,
        didDeactivate audioSession: AVAudioSession
    ) {
        Task { await LiveKitService.shared.deactivateAudio() }
    }

    func channelManager(
        _ channelManager: PTChannelManager,
        channelUUID: UUID,
        didBeginTransmittingFrom source: PTChannelTransmitRequestSource
    ) {
        Task { await LiveKitService.shared.startPublishingMic() }
    }

    func channelManager(
        _ channelManager: PTChannelManager,
        channelUUID: UUID,
        didEndTransmittingFrom source: PTChannelLeaveReason
    ) {
        Task { await LiveKitService.shared.stopPublishingMic() }
    }

    /// Apple gives us an APNs-style device token for the PT framework.
    /// Send it to our server keyed on the channel UUID — the server uses it
    /// to send `apns-push-type: pushtotalk` payloads when someone speaks.
    func channelManager(
        _ channelManager: PTChannelManager,
        receivedEphemeralPushToken pushToken: Data
    ) {
        guard let ch = joinedChannel else { return }
        Task {
            try? await APIClient.shared.registerPTToken(pushToken, channelUUID: ch.uuid)
        }
    }

    /// PTT push arrived — server is telling us "this user is starting to talk".
    /// Return descriptor of the active speaker; system shows it in the
    /// Dynamic Island and prepares the audio session for incoming audio.
    func incomingPushResult(
        channelManager: PTChannelManager,
        channelUUID: UUID,
        pushPayload: [String: Any]
    ) -> PTPushResult {
        let speaker = (pushPayload["speaker"] as? String) ?? "Someone"
        let active = PTParticipant(name: speaker, image: nil)
        Task { @MainActor in
            AppSession.shared.currentSpeaker = speaker
            // Connect to LiveKit room (subscribe-only) so we actually hear them.
            if let ch = AppSession.shared.activeChannel ?? AppSession.shared.channels.first(where: { $0.uuid == channelUUID }) {
                await LiveKitService.shared.connectIfNeeded(channel: ch)
            }
        }
        return .activeRemoteParticipant(active)
    }

    func channelManager(
        _ channelManager: PTChannelManager,
        didJoinChannel channelUUID: UUID,
        reason: PTChannelJoinReason
    ) {
        // no-op
    }

    func channelManager(
        _ channelManager: PTChannelManager,
        didLeaveChannel channelUUID: UUID,
        reason: PTChannelLeaveReason
    ) {
        Task { await LiveKitService.shared.disconnect() }
    }
}

// MARK: - Restoration

extension PTTService: PTChannelRestorationDelegate {
    func channelDescriptor(restoredChannelUUID channelUUID: UUID) -> PTChannelDescriptor {
        // Best-effort label; the system caches the real one.
        PTChannelDescriptor(
            name: AppSession.shared.activeChannel?.name ?? "Channel",
            image: UIImage(systemName: "dot.radiowaves.left.and.right")
        )
    }
}
