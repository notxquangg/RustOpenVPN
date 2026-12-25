import Foundation
struct VPNServer: Codable, Identifiable, Hashable {
    let id: String
    let country: String
    let code: String
    let host: String
    let speed: UInt64
    let ping: UInt64
    let config: String
    let source: String
}
enum VPNError: LocalizedError {
    case invalidData, noEngine
    var errorDescription: String? {
        switch self {
        case .invalidData: return "The source returned an invalid server list."
        case .noEngine: return "OpenVPN tunnel engine is not linked yet. This build cannot connect."
        }
    }
}
