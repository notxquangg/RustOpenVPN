import Foundation
import NetworkExtension
import OpenVPNAdapter

// NetworkExtension provides the packet-flow implementation.
extension NEPacketTunnelFlow: @retroactive OpenVPNAdapterPacketFlow {}

final class PacketTunnelProvider: NEPacketTunnelProvider {
    private let adapter = OpenVPNAdapter()
    private var pendingStart: ((Error?) -> Void)?
    private var started = false

    override func startTunnel(options: [String: NSObject]?, completionHandler: @escaping (Error?) -> Void) {
        guard let provider = protocolConfiguration as? NETunnelProviderProtocol,
              let info = provider.providerConfiguration,
              let profile = info["ovpn"] as? Data, !profile.isEmpty else {
            completionHandler(NSError(domain: "RustOpenVPN", code: 2,
                userInfo: [NSLocalizedDescriptionKey: "Missing OpenVPN profile"]))
            return
        }
        pendingStart = completionHandler
        adapter.delegate = self
        let configuration = OpenVPNConfiguration()
        configuration.fileContent = profile
        configuration.disableClientCert = true
        do {
            try adapter.apply(configuration)
            if let username = info["username"] as? String, !username.isEmpty {
                let credentials = OpenVPNCredentials()
                credentials.username = username
                credentials.password = info["password"] as? String ?? ""
                try adapter.provide(credentials)
            }
            adapter.connect(using: packetFlow)
        } catch {
            finish(error)
        }
    }

    private func finish(_ error: Error?) {
        guard let callback = pendingStart else { return }
        pendingStart = nil
        if error == nil { started = true }
        callback(error)
    }

    override func stopTunnel(with reason: NEProviderStopReason, completionHandler: @escaping () -> Void) {
        adapter.disconnect()
        started = false
        completionHandler()
    }
}

extension PacketTunnelProvider: OpenVPNAdapterDelegate {
    func openVPNAdapter(_ adapter: OpenVPNAdapter,
                        configureTunnelWith settings: NEPacketTunnelNetworkSettings?,
                        completionHandler: @escaping (Error?) -> Void) {
        setTunnelNetworkSettings(settings, completionHandler: completionHandler)
    }

    func openVPNAdapter(_ adapter: OpenVPNAdapter,
                        handle event: OpenVPNAdapterEvent,
                        message: String?) {
        switch event {
        case .connected:
            finish(nil)
        case .disconnected:
            if !started {
                finish(NSError(domain: "RustOpenVPN", code: 3,
                    userInfo: [NSLocalizedDescriptionKey: message ?? "Disconnected before connection"]))
            }
        default:
            break
        }
    }

    func openVPNAdapter(_ adapter: OpenVPNAdapter, handleError error: Error) {
        if started { cancelTunnelWithError(error) }
        else { finish(error) }
    }
}
