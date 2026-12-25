import SwiftUI
import UniformTypeIdentifiers

@main struct SwiftRustVPNApp: App {
    var body: some Scene { WindowGroup { HomeView() } }
}

private struct GlassPanel: ViewModifier {
    var radius: CGFloat = 28
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.glassEffect(.regular, in: .rect(cornerRadius: radius))
        } else {
            content.background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: radius))
                .overlay(RoundedRectangle(cornerRadius: radius).strokeBorder(.white.opacity(0.16)))
        }
    }
}
private struct GlassAction: ViewModifier {
    var prominent: Bool = false
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            if prominent { content.buttonStyle(.glassProminent) }
            else { content.buttonStyle(.glass) }
        } else {
            if prominent { content.buttonStyle(.borderedProminent) }
            else { content.buttonStyle(.bordered) }
        }
    }
}
private extension View {
    func glassPanel(_ radius: CGFloat = 28) -> some View { modifier(GlassPanel(radius: radius)) }
    func glassAction(prominent: Bool = false) -> some View { modifier(GlassAction(prominent: prominent)) }
}

struct HomeView: View {
    @StateObject private var catalog = Catalog()
    @StateObject private var vpn = VPNController()
    @State private var query = ""
    @State private var country = "All"
    @State private var importing = false
    @State private var showCredentials = false
    @State private var selected: VPNServer?

    private let ink = Color(red: 0.055, green: 0.10, blue: 0.22)
    private let blue = Color(red: 0.14, green: 0.46, blue: 0.98)
    private let orange = Color(red: 1.0, green: 0.48, blue: 0.12)
    private var countries: [String] { ["All"] + Set(catalog.servers.map(\.country)).sorted() }
    private var filtered: [VPNServer] {
        catalog.servers.filter {
            (country == "All" || $0.country == country) &&
            (query.isEmpty || $0.country.localizedCaseInsensitiveContains(query) || $0.host.localizedCaseInsensitiveContains(query))
        }
    }
    private var connected: Bool { vpn.status == "Connected" }

    var body: some View {
        NavigationStack {
            ZStack {
                LinearGradient(colors: [ink, Color(red: 0.07, green: 0.20, blue: 0.42), ink],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                    .ignoresSafeArea()
                Circle().fill(blue.opacity(0.32)).frame(width: 310, height: 310)
                    .blur(radius: 110).offset(x: 145, y: -260).allowsHitTesting(false)
                Circle().fill(orange.opacity(0.16)).frame(width: 260, height: 260)
                    .blur(radius: 100).offset(x: -160, y: 260).allowsHitTesting(false)

                ScrollView {
                    VStack(spacing: 18) {
                        hero
                        controlPanel
                        directory
                        Text("Public VPN servers are operated by third parties. Avoid sensitive activity on untrusted networks.")
                            .font(.caption2).foregroundStyle(.white.opacity(0.6))
                            .multilineTextAlignment(.center).padding(.horizontal, 20)
                    }.padding(.horizontal, 18).padding(.bottom, 35)
                }
                .scrollIndicators(.hidden)
            }
            .preferredColorScheme(.dark)
            .navigationTitle("SwiftRust VPN")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { importing = true } label: { Image(systemName: "square.and.arrow.down") }
                        .accessibilityLabel("Import OpenVPN profile")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { Task { await catalog.refresh() } } label: { Image(systemName: "arrow.clockwise") }
                        .disabled(catalog.loading)
                        .accessibilityLabel("Refresh server list")
                }
            }
            .fileImporter(isPresented: $importing, allowedContentTypes: [UTType(filenameExtension: "ovpn") ?? .data]) { result in
                do {
                    let url = try result.get()
                    let granted = url.startAccessingSecurityScopedResource()
                    defer { if granted { url.stopAccessingSecurityScopedResource() } }
                    try catalog.importProfile(Data(contentsOf: url), filename: url.lastPathComponent)
                } catch { catalog.error = error.localizedDescription }
            }
            .task { await catalog.refresh() }
        }
    }

    private var hero: some View {
        VStack(spacing: 12) {
            Image("AppIconPreview")
                .resizable().scaledToFit().frame(width: 88, height: 88)
                .clipShape(RoundedRectangle(cornerRadius: 22))
                .shadow(color: blue.opacity(0.45), radius: 20, y: 8)
                .accessibilityHidden(true)
            Text("Your world, connected.")
                .font(.system(size: 25, weight: .bold, design: .rounded))
            HStack(spacing: 8) {
                Circle().fill(connected ? .green : orange).frame(width: 8, height: 8)
                Text(vpn.status).font(.subheadline.weight(.medium))
            }.foregroundStyle(.white.opacity(0.85))
            if let error = vpn.error {
                Text(error).font(.caption).foregroundStyle(.orange)
                    .multilineTextAlignment(.center).padding(.horizontal)
            }
            Button {
                if connected || vpn.status == "Connecting…" { vpn.disconnect() }
                else if let server = selected ?? filtered.first { vpn.connect(server) }
            } label: {
                Label(connected ? "Disconnect" : "Connect", systemImage: connected ? "stop.fill" : "power")
                    .font(.headline).frame(maxWidth: .infinity).frame(height: 42)
            }
            .glassAction(prominent: true)
            .tint(connected ? .red : blue)
            .disabled(!connected && selected == nil && filtered.isEmpty)
            Text(selected.map { "Selected: \($0.country) · \($0.host)" } ?? "Choose a server below")
                .font(.caption).lineLimit(1).foregroundStyle(.white.opacity(0.65))
        }
        .frame(maxWidth: .infinity)
        .padding(22)
        .glassPanel(32)
        .padding(.top, 10)
    }

    private var controlPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Location", systemImage: "globe.asia.australia.fill").font(.headline)
                Spacer()
                Picker("Country", selection: $country) {
                    ForEach(countries, id: \.self) { Text($0).tag($0) }
                }.tint(.white)
            }
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(.white.opacity(0.55))
                TextField("Search countries or servers", text: $query)
                    .autocorrectionDisabled().textInputAutocapitalization(.never)
            }.padding(12).background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 14))
            Button {
                withAnimation(.easeInOut(duration: 0.2)) { showCredentials.toggle() }
            } label: {
                HStack {
                    Label("VPN credentials (optional)", systemImage: "key.horizontal")
                    Spacer()
                    Image(systemName: showCredentials ? "chevron.up" : "chevron.down")
                }.font(.subheadline)
            }.foregroundStyle(.white.opacity(0.9))
            if showCredentials {
                TextField("Username", text: $vpn.username)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                    .padding(12).background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
                SecureField("Password", text: $vpn.password)
                    .padding(12).background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
            }
        }.padding(18).glassPanel(26)
    }

    private var directory: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Available servers").font(.title3.bold())
                Spacer()
                Text("\(filtered.count)").font(.caption.weight(.bold))
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(.white.opacity(0.12), in: Capsule())
            }.padding(.horizontal, 3)
            if catalog.loading { ProgressView("Finding servers…").tint(.white).frame(maxWidth: .infinity).padding(30) }
            if let error = catalog.error { Text(error).font(.caption).foregroundStyle(.orange).padding(12) }
            LazyVStack(spacing: 10) {
                ForEach(filtered.prefix(100)) { server in
                    Button { selected = server } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "network.badge.shield.half.filled")
                                .font(.title3).foregroundStyle(orange)
                                .frame(width: 42, height: 42)
                                .background(.white.opacity(0.09), in: RoundedRectangle(cornerRadius: 13))
                            VStack(alignment: .leading, spacing: 4) {
                                Text(server.country).font(.subheadline.bold()).foregroundStyle(.white)
                                Text(server.host).font(.caption).foregroundStyle(.white.opacity(0.65)).lineLimit(1)
                                Text("\(server.source) · \(server.ping) ms · \(server.speed / 1_000_000) Mbps")
                                    .font(.caption2).foregroundStyle(.white.opacity(0.5)).lineLimit(1)
                            }
                            Spacer(minLength: 4)
                            Image(systemName: selected?.id == server.id ? "checkmark.circle.fill" : "circle")
                                .font(.title3).foregroundStyle(selected?.id == server.id ? .green : .white.opacity(0.4))
                        }.padding(13)
                        .background(.white.opacity(selected?.id == server.id ? 0.16 : 0.07),
                                    in: RoundedRectangle(cornerRadius: 20))
                    }.buttonStyle(.plain)
                }
            }
        }
    }
}
