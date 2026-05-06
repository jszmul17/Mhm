import Foundation
import UIKit

enum APIError: Error, LocalizedError {
    case badStatus(Int, String)
    case decoding(Error)

    var errorDescription: String? {
        switch self {
        case .badStatus(let code, let body): return "Server \(code): \(body)"
        case .decoding(let err): return "Decode failed: \(err.localizedDescription)"
        }
    }
}

final class APIClient {
    static let shared = APIClient()

    // Override at runtime via UserDefaults("server_url") or change the default
    // before shipping. ngrok / fly.io / your own host all work.
    var baseURL: URL {
        if let s = UserDefaults.standard.string(forKey: "server_url"),
           let u = URL(string: s) { return u }
        return URL(string: "https://walkie.example.com")!
    }

    private var token: String? {
        get { UserDefaults.standard.string(forKey: "auth_token") }
        set { UserDefaults.standard.set(newValue, forKey: "auth_token") }
    }

    private var userId: String? {
        get { UserDefaults.standard.string(forKey: "user_id") }
        set { UserDefaults.standard.set(newValue, forKey: "user_id") }
    }

    func ensureUser() async throws -> User {
        if let id = userId, let token = token {
            // Re-fetch to make sure server still knows us.
            if let me: User = try? await get("/me") {
                return me
            }
            _ = id // unused, but kept to mark intent
        }
        let device = await UIDevice.current.name
        let user: User = try await post("/users", body: ["displayName": device])
        self.token = user.token
        self.userId = user.id
        return user
    }

    func listChannels() async throws -> [Channel] {
        try await get("/channels")
    }

    func createChannel(name: String) async throws -> Channel {
        try await post("/channels", body: ["name": name])
    }

    func joinChannel(code: String) async throws -> Channel {
        try await post("/channels/join", body: ["code": code])
    }

    func livekitToken(channelId: String) async throws -> String {
        struct R: Codable { let token: String }
        let r: R = try await post("/channels/\(channelId)/livekit-token", body: [:])
        return r.token
    }

    /// Tells the server: "Wake everyone else on this channel — I'm about to talk."
    /// Server fans out a PTT push (apns-push-type: pushtotalk) to other members.
    func notifyTransmitStart(channelId: String) async throws {
        let _: EmptyResponse = try await post("/channels/\(channelId)/transmit-start", body: [:])
    }

    func registerPTToken(_ pushToken: Data, channelUUID: UUID) async throws {
        let hex = pushToken.map { String(format: "%02x", $0) }.joined()
        let _: EmptyResponse = try await post("/devices/ptt-token", body: [
            "token": hex,
            "channelUUID": channelUUID.uuidString,
        ])
    }

    func registerAPNsToken(_ token: Data) async throws {
        let hex = token.map { String(format: "%02x", $0) }.joined()
        let _: EmptyResponse = try await post("/devices/apns-token", body: ["token": hex])
    }

    // MARK: - Plumbing

    private func get<T: Decodable>(_ path: String) async throws -> T {
        try await request(path: path, method: "GET", body: nil)
    }

    private func post<T: Decodable>(_ path: String, body: [String: Any]) async throws -> T {
        let data = try JSONSerialization.data(withJSONObject: body)
        return try await request(path: path, method: "POST", body: data)
    }

    private func request<T: Decodable>(path: String, method: String, body: Data?) async throws -> T {
        var req = URLRequest(url: baseURL.appendingPathComponent(path))
        req.httpMethod = method
        req.httpBody = body
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let token { req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        let (data, resp) = try await URLSession.shared.data(for: req)
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(code) else {
            throw APIError.badStatus(code, String(data: data, encoding: .utf8) ?? "")
        }
        if T.self == EmptyResponse.self { return EmptyResponse() as! T }
        do { return try JSONDecoder().decode(T.self, from: data) }
        catch { throw APIError.decoding(error) }
    }
}

struct EmptyResponse: Decodable {}
