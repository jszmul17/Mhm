import Foundation
import AVFAudio
import LiveKit

/// Thin wrapper around LiveKit. We keep a single `Room` per app instance.
/// When a user starts transmitting we publish the mic; otherwise we are
/// subscribe-only so other participants' audio mixes with the user's music.
@MainActor
final class LiveKitService: ObservableObject {
    static let shared = LiveKitService()

    private var room: Room?
    private var connectedChannelId: String?

    func connectIfNeeded(channel: Channel) async {
        if connectedChannelId == channel.id, room?.connectionState == .connected {
            return
        }
        await disconnect()
        do {
            let token = try await APIClient.shared.livekitToken(channelId: channel.id)
            let room = Room()
            try await room.connect(
                url: ServerConfig.livekitURL,
                token: token,
                connectOptions: ConnectOptions(autoSubscribe: true)
            )
            self.room = room
            self.connectedChannelId = channel.id
        } catch {
            AppSession.shared.lastError = "LiveKit connect failed: \(error.localizedDescription)"
        }
    }

    func startPublishingMic() async {
        guard let room else { return }
        do {
            try await room.localParticipant.setMicrophone(enabled: true)
        } catch {
            AppSession.shared.lastError = "mic publish failed: \(error.localizedDescription)"
        }
    }

    func stopPublishingMic() async {
        guard let room else { return }
        try? await room.localParticipant.setMicrophone(enabled: false)
    }

    /// PushToTalk owns the AVAudioSession lifecycle. We just configure category
    /// for `.playAndRecord` with `.duckOthers` so music ducks but never stops.
    func activateAudio(session: AVAudioSession) async {
        do {
            try session.setCategory(
                .playAndRecord,
                mode: .voiceChat,
                options: [.duckOthers, .allowBluetooth, .allowBluetoothA2DP]
            )
        } catch {
            AppSession.shared.lastError = "audio session: \(error.localizedDescription)"
        }
    }

    func deactivateAudio() async {
        // PT framework re-activates the audio session for us; no-op here.
    }

    func disconnect() async {
        if let room { await room.disconnect() }
        room = nil
        connectedChannelId = nil
    }
}

enum ServerConfig {
    /// Set this to your LiveKit cloud / self-hosted URL.
    /// e.g. "wss://walkie.livekit.cloud"
    static var livekitURL: URL {
        let stored = UserDefaults.standard.string(forKey: "livekit_url")
        return URL(string: stored ?? "wss://example.livekit.cloud")!
    }
}
