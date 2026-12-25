import Foundation
import Combine
import NetworkExtension

@MainActor final class VPNController: ObservableObject {
    @Published var status = "Disconnected"
    @Published var error: String?
    @Published var username = ""
    @Published var password = ""
    private var manager: NETunnelProviderManager?
    private var observer: NSObjectProtocol?

    init() {
        observer = NotificationCenter.default.addObserver(forName: .NEVPNStatusDidChange, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.updateStatus() }
        }
        Task { await load() }
    }
    private func load() async {
        do {
            let managers = try await NETunnelProviderManager.loadAllFromPreferences()
            manager = managers.first(where: { ($0.protocolConfiguration as? NETunnelProviderProtocol)?.providerBundleIdentifier == "com.example.SwiftRustVPN.Tunnel" })
            updateStatus()
        } catch { error = error.localizedDescription }
    }
    private func updateStatus() {
        switch manager?.connection.status {
        case .connected: status = "Connected"
        case .connecting: status = "Connecting…"
        case .disconnecting: status = "Disconnecting…"
        case .reasserting: status = "Reconnecting…"
        default: status = "Disconnected"
        }
    }
    func connect(_ server: VPNServer) {
        Task {
            do {
                guard let data = server.config.data(using: .utf8), data.count < 256_000 else { throw VPNError.invalidData }
                let mgr = manager ?? NETunnelProviderManager()
                let proto = NETunnelProviderProtocol()
                proto.providerBundleIdentifier = "com.example.SwiftRustVPN.Tunnel"
                proto.serverAddress = server.host
                proto.providerConfiguration = ["ovpn": data, "username": username, "password": password]
                mgr.protocolConfiguration = proto
                mgr.localizedDescription = "SwiftRust VPN · \(server.country)"
                mgr.isEnabled = true
                try await mgr.saveToPreferences()
                try await mgr.loadFromPreferences()
                manager = mgr
                try mgr.connection.startVPNTunnel()
                error = nil
                updateStatus()
            } catch { self.error = error.localizedDescription; updateStatus() }
        }
    }
    func disconnect() { manager?.connection.stopVPNTunnel(); updateStatus() }
}
