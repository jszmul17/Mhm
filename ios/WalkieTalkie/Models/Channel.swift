import Foundation

struct Channel: Identifiable, Codable, Hashable {
    let id: String
    let name: String
    let code: String
    let ownerId: String
    let livekitRoom: String

    var uuid: UUID {
        // Stable UUID derived from server id so PTChannelManager
        // sees the same channel between launches.
        UUID.fromString(id)
    }
}

struct User: Identifiable, Codable, Hashable {
    let id: String
    let displayName: String
    let token: String
}

extension UUID {
    static func fromString(_ s: String) -> UUID {
        if let u = UUID(uuidString: s) { return u }
        var hash = [UInt8](repeating: 0, count: 16)
        for (i, byte) in s.utf8.enumerated() {
            hash[i % 16] ^= byte
        }
        return UUID(uuid: (
            hash[0], hash[1], hash[2], hash[3],
            hash[4], hash[5], hash[6], hash[7],
            hash[8], hash[9], hash[10], hash[11],
            hash[12], hash[13], hash[14], hash[15]
        ))
    }
}
