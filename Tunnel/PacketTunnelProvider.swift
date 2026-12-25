import Foundation
import NetworkExtension
import OpenVPNAdapter

extension NEPacketTunnelFlow: OpenVPNAdapterPacketFlow {}

final class PacketTunnelProvider: NEPacketTunnelProvider {
    private let adapter = OpenVPNAdapter()
    private var pendingStart: ((Error?) -> Void)?
    private var started = false

    override func startTunnel(options: [String: NSObject]?, completionHandler: @escaping (Error?) -> Void) {
        guard let proto = protocolConfiguration as? NETunnelProviderProtocol,
              let info = proto.providerConfiguration,
              let profile = info["ovpn"] as? Data, !profile.isEmpty else {
            completionHandler(NSError(domain: "RustOpenVPN", code: 2, userInfo: [NSLocalizedDescriptionKey: "Missing .ovpn configuration"]))
            return
        }
        pendingStart = completionHandler
        adapter.delegate = self
        let configuration = OpenVPNConfiguration()
        configuration.fileContent = profile
        configuration.disableClientCert = true
        do {
            try adapter.apply(configuration: configuration)
            if let username = info["username"] as? String, !username.isEmpty {
                let credentials = OpenVPNCredentials()
                credentials.username = username
                credentials.password = info["password"] as? String ?? ""
                try adapter.provide(credentials: credentials)
            }
            adapter.connect(using: packetFlow)
        } catch { finish(error) }
    }
    private func finish(_ error: Error?) {
        if error == nil { started = true }
        let callback = pendingStart
        pendingStart = nil
        callback?(error)
    }
    override func stopTunnel(with reason: NEProviderStopReason, completionHandler: @escaping () -> Void) {
        adapter.disconnect()
        started = false
        completionHandler()
    }
}
extension PacketTunnelProvider: OpenVPNAdapterDelegate {
    func openVPNAdapter(_ adapter: OpenVPNAdapter, configureTunnelWithNetworkSettings settings: NEPacketTunnelNetworkSettings?, completionHandler: @escaping (Error?) -> Void) {
        setTunnelNetworkSettings(settings, completionHandler: completionHandler)
    }
    func openVPNAdapter(_ adapter: OpenVPNAdapter, handleEvent event: OpenVPNAdapterEvent, message: String?) {
        switch event {
        case .connected: finish(nil)
        case .disconnected:
            if !started { finish(NSError(domain: "RustOpenVPN", code: 3, userInfo: [NSLocalizedDescriptionKey: message ?? "Disconnected before connection"])) }
        default: break
        }
    }
    func openVPNAdapter(_ adapter: OpenVPNAdapter, handleError error: Error) {
        if !started { finish(error) } else { cancelTunnelWithError(error) }
    }
}
