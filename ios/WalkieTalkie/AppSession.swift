import Foundation
import Combine

@MainActor
final class AppSession: ObservableObject {
    static let shared = AppSession()

    @Published var user: User?
    @Published var channels: [Channel] = []
    @Published var activeChannel: Channel?
    @Published var isTransmitting: Bool = false
    @Published var currentSpeaker: String?
    @Published var lastError: String?

    private init() {}

    func bootstrap() async {
        do {
            let user = try await APIClient.shared.ensureUser()
            self.user = user
            try await refreshChannels()
            await PTTService.shared.start()
        } catch {
            lastError = error.localizedDescription
        }
    }

    func refreshChannels() async throws {
        channels = try await APIClient.shared.listChannels()
    }

    func createChannel(name: String) async throws -> Channel {
        let channel = try await APIClient.shared.createChannel(name: name)
        try await refreshChannels()
        return channel
    }

    func joinChannel(code: String) async throws -> Channel {
        let channel = try await APIClient.shared.joinChannel(code: code)
        try await refreshChannels()
        return channel
    }

    func setActive(_ channel: Channel) async {
        activeChannel = channel
        await PTTService.shared.joinChannel(channel)
    }

    func leaveActive() async {
        await PTTService.shared.leaveActiveChannel()
        activeChannel = nil
    }

    func toggleTransmit() async {
        if isTransmitting {
            await PTTService.shared.stopTransmitting()
        } else {
            await PTTService.shared.beginTransmitting()
        }
    }
}
