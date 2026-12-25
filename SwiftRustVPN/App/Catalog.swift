import Foundation
import Combine
@_silgen_name("parse_vpngate_csv") private func parseCSV(_ text: UnsafePointer<CChar>) -> UnsafeMutablePointer<CChar>?
@_silgen_name("vpn_free_string") private func freeCSV(_ text: UnsafeMutablePointer<CChar>)
@MainActor final class Catalog: ObservableObject {
    @Published var servers: [VPNServer] = []
    @Published var loading = false
    @Published var error: String?
    // Independent public mirrors of the VPN Gate directory, not independent VPN operators.
    private let sources = [
        "https://www.vpngate.net/api/iphone/",
        "https://cdn.jsdelivr.net/gh/GeorgeXie2333/vpngate-list-mirror@latest/data/vpngate.csv",
        "https://fastly.jsdelivr.net/gh/GeorgeXie2333/vpngate-list-mirror@latest/data/vpngate.csv"
    ]
    func refresh() async {
        loading = true; defer { loading = false }
        error = nil
        var all: [VPNServer] = []
        for source in sources {
            guard let url = URL(string: source) else { continue }
            do {
                var request = URLRequest(url: url)
                request.timeoutInterval = 12
                let (data, response) = try await URLSession.shared.data(for: request)
                guard (response as? HTTPURLResponse)?.statusCode == 200, data.count < 12_000_000,
                      let text = String(data: data, encoding: .utf8) else { continue }
                let json = text.withCString { ptr -> String in
                    guard let raw = parseCSV(ptr) else { return "[]" }
                    defer { freeCSV(raw) }
                    return String(cString: raw)
                }
                let items = try JSONDecoder().decode([VPNServer].self, from: Data(json.utf8))
                all.append(contentsOf: items)
                if !items.isEmpty { break } // mirrors are fallback, not additive duplicates
            } catch { self.error = error.localizedDescription }
        }
        let unique = Dictionary(grouping: all, by: \.id).compactMap { $0.value.first }
        servers = unique.sorted { $0.speed > $1.speed }
        if servers.isEmpty { error = "No usable VPN Gate profiles were returned. Try again later." }
    }
    func importProfile(_ data: Data, filename: String) throws {
        guard data.count < 256_000, let text = String(data: data, encoding: .utf8),
              text.contains("remote "), text.contains("client") else { throw VPNError.invalidData }
        let name = filename.replacingOccurrences(of: ".ovpn", with: "")
        servers.insert(VPNServer(id: UUID().uuidString, country: "Imported", code: "XX", host: name,
                                 speed: 0, ping: 0, config: text, source: "Local file"), at: 0)
    }
}
