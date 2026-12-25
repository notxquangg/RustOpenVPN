import SwiftUI
import UniformTypeIdentifiers

@main struct RustOpenVPNApp: App {
    var body: some Scene { WindowGroup { HomeView() } }
}

private struct GlassCircle: View {
    let symbol: String
    var body: some View {
        let icon = Image(systemName: symbol).font(Theme.text(17, .semibold)).foregroundStyle(Theme.ink)
            .frame(width: Theme.circle, height: Theme.circle)
        if #available(iOS 26.0, *) { icon.glassEffect(.regular.interactive(), in: .circle) }
        else { icon.background(.ultraThinMaterial, in: Circle()) }
    }
}

private struct SeededRandom: RandomNumberGenerator {
    var state: UInt64 = 7
    mutating func next() -> UInt64 { state = state &* 6364136223846793005 &+ 1442695040888963407; return state ^ (state >> 29) }
}

private struct OvalField: View {
    let level: Int?
    var body: some View {
        Canvas { context, size in
            let x = size.width / 2, y = Theme.ovalCentre
            func oval(_ r: CGFloat) -> Path {
                var p = Path()
                p.move(to: CGPoint(x: x - r, y: -60))
                p.addLine(to: CGPoint(x: x - r, y: y))
                p.addArc(center: CGPoint(x: x, y: y), radius: r, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: true)
                p.addLine(to: CGPoint(x: x + r, y: -60))
                return p
            }
            func radius(_ lane: Int) -> CGFloat { Theme.infieldRadius + (CGFloat(lane) - 0.5) * Theme.laneWidth }
            func point(_ r: CGFloat, _ degrees: Double) -> CGPoint {
                CGPoint(x: x + r * CGFloat(cos(degrees * .pi / 180)), y: y + r * CGFloat(sin(degrees * .pi / 180)))
            }
            let outer = oval(Theme.infieldRadius + 8 * Theme.laneWidth)
            context.fill(outer, with: .linearGradient(Gradient(colors: [Theme.laneDeep, Theme.lane]), startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))

            var random = SeededRandom(), light = Path(), dark = Path()
            for i in 0..<2800 {
                let d = CGFloat.random(in: 0.7...1.8, using: &random)
                let dot = CGRect(x: .random(in: 0...size.width, using: &random), y: .random(in: 0...size.height, using: &random), width: d, height: d)
                if i % 2 == 0 { light.addEllipse(in: dot) } else { dark.addEllipse(in: dot) }
            }
            var speckle = context
            speckle.clip(to: outer)
            speckle.fill(light, with: .color(.white.opacity(0.28)))
            speckle.fill(dark, with: .color(Theme.ink.opacity(0.16)))

            if let level {
                var arc = Path()
                arc.addArc(center: CGPoint(x: x, y: y), radius: radius(level), startAngle: .degrees(180), endAngle: .degrees(58), clockwise: true)
                context.stroke(arc, with: .color(Theme.lemon), lineWidth: Theme.laneWidth - 2)
            }
            for i in 0...8 {
                context.stroke(oval(Theme.infieldRadius + CGFloat(i) * Theme.laneWidth), with: .color(Theme.line), lineWidth: Theme.laneLine)
            }
            context.fill(oval(Theme.infieldRadius), with: .linearGradient(Gradient(colors: [Theme.infieldDeep, Theme.infield]), startPoint: .zero, endPoint: CGPoint(x: 0, y: y + Theme.infieldRadius)))
            for lane in 1...8 {
                var c = context
                let p = point(radius(lane), 112)
                c.translateBy(x: p.x, y: p.y)
                c.rotate(by: .degrees(22))
                c.draw(Text("\(lane)").font(Theme.expanded(13, .heavy)).foregroundColor(lane == level ? Theme.ink : .white), at: .zero)
            }
            if let level {
                let p = point(radius(level), 58)
                var marker = context
                marker.addFilter(.shadow(color: Theme.shadow, radius: 4, y: 2))
                marker.fill(Path(ellipseIn: CGRect(x: p.x - 13, y: p.y - 13, width: 26, height: 26)), with: .color(.white))
                context.fill(Path(ellipseIn: CGRect(x: p.x - 6, y: p.y - 6, width: 12, height: 12)), with: .color(Theme.ink))
            }
        }
        .frame(height: Theme.fieldHeight)
        .accessibilityHidden(true)
    }
}

private struct MiniOval: View {
    let level: Int?
    var body: some View {
        ZStack {
            Capsule().fill(Theme.lane)
            ForEach(1..<8, id: \.self) { Capsule().inset(by: CGFloat($0) * 2.35).stroke(.white.opacity(0.5), lineWidth: 0.6) }
            if let level { Capsule().inset(by: CGFloat(8 - level) * 2.35 + 1.3).stroke(Theme.lemon, lineWidth: 2.6) }
            Capsule().inset(by: 18.8).fill(Theme.infield)
        }
        .frame(width: 84, height: 56)
        .accessibilityHidden(true)
    }
}

struct HomeView: View {
    @StateObject private var catalog = Catalog()
    @StateObject private var vpn = VPNController()
    @State private var query = ""
    @State private var country = "All"
    @State private var importing = false
    @State private var showCredentials = false
    @State private var selected: VPNServer?

    private var countries: [String] { ["All"] + Set(catalog.servers.map(\.country)).sorted() }
    private var filtered: [VPNServer] {
        catalog.servers.filter {
            (country == "All" || $0.country == country) &&
            (query.isEmpty || $0.country.localizedCaseInsensitiveContains(query) || $0.host.localizedCaseInsensitiveContains(query))
        }
    }
    private var connected: Bool { vpn.status == "Connected" }

    private var current: VPNServer? { selected ?? filtered.first }
    private var connecting: Bool { vpn.status == "Connecting…" }
    private func level(_ server: VPNServer?) -> Int? {
        guard let server, server.speed > 0, let top = catalog.servers.map(\.speed).max(), top > 0 else { return nil }
        return min(8, max(1, Int((Double(server.speed) / Double(top) * 8).rounded(.up))))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                hero
                VStack(alignment: .leading, spacing: Theme.sectionGap) {
                    summary
                    controls
                    directory
                    Text("Public VPN servers are operated by third parties. Avoid sensitive activity on untrusted networks.")
                        .font(Theme.text(14)).foregroundStyle(Theme.soft)
                }
                .padding(.horizontal, Theme.margin).padding(.top, 10).padding(.bottom, 35)
            }
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .ignoresSafeArea(edges: .top)
        .background(Theme.page.ignoresSafeArea())
        .foregroundStyle(Theme.ink)
        .tint(Theme.ink)
        .preferredColorScheme(.light)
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

    private var hero: some View {
        ZStack(alignment: .top) {
            OvalField(level: level(current))
            VStack(spacing: 6) {
                Text("OpenVpn").font(Theme.text(17, .semibold))
                Text(current.flatMap { $0.speed > 0 ? "\($0.speed / 1_000_000)" : nil } ?? "–")
                    .font(Theme.expanded(104, .heavy)).kerning(-5).monospacedDigit()
                    .lineLimit(1).minimumScaleFactor(0.5).frame(width: 240, height: 104)
                Text("Mbps reported\nOuter lanes are faster").font(Theme.text(16, .medium)).multilineTextAlignment(.center)
            }
            .padding(.top, 64)
            HStack {
                Button { importing = true } label: { GlassCircle(symbol: "square.and.arrow.down") }
                    .accessibilityLabel("Import OpenVPN profile")
                Spacer()
                Button { Task { await catalog.refresh() } } label: { GlassCircle(symbol: "arrow.clockwise") }
                    .disabled(catalog.loading)
                    .accessibilityLabel("Refresh server list")
            }
            .buttonStyle(.plain).padding(.horizontal, 16).padding(.top, 62)
        }
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text(vpn.status != "Disconnected" ? vpn.status : level(current).map { "Take lane \($0)" } ?? "Ready when you are")
                    .font(Theme.expanded(25))
                Text(current.map { "\($0.country) · \($0.host)" } ?? "Choose a server below")
                    .font(Theme.text(16)).foregroundStyle(Theme.soft).lineLimit(2)
                if let error = vpn.error { Text(error).font(Theme.text(15, .semibold)) }
            }
            HStack {
                fact(current.map { "\($0.ping) ms" } ?? "–", "Ping")
                fact(current?.source ?? "–", "Source")
                fact(vpn.status, "Status")
            }
            Button {
                if connected || connecting { vpn.disconnect() }
                else if let server = current { vpn.connect(server) }
            } label: {
                Label(connected ? "Disconnect" : connecting ? "Cancel" : "Connect", systemImage: connected || connecting ? "stop.fill" : "power")
                    .font(Theme.text(18, .semibold))
                    .frame(maxWidth: .infinity).frame(height: Theme.buttonHeight)
                    .background(Theme.lemon, in: Capsule())
                    .overlay(Capsule().strokeBorder(Theme.rim, lineWidth: 1))
            }
            .disabled(!connected && !connecting && current == nil)
        }
    }

    private func fact(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(Theme.expanded(16, .semibold)).lineLimit(1).minimumScaleFactor(0.6)
            Text(label).font(Theme.text(14)).foregroundStyle(Theme.soft)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var rule: some View { Theme.hairline.frame(height: 1) }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 0) {
            rule
            HStack {
                Text("Location").font(Theme.text(18, .semibold))
                Spacer()
                Picker("Country", selection: $country) { ForEach(countries, id: \.self) { Text($0).tag($0) } }
            }.padding(.vertical, Theme.rowPadding)
            rule
            HStack {
                Image(systemName: "magnifyingglass")
                TextField("Search countries or servers", text: $query)
                    .autocorrectionDisabled().textInputAutocapitalization(.never)
            }.padding(.vertical, 16)
            rule
            Button { showCredentials.toggle() } label: {
                HStack {
                    Text("VPN credentials (optional)").font(Theme.text(18, .semibold))
                    Spacer()
                    Image(systemName: showCredentials ? "chevron.up" : "chevron.down")
                }.padding(.vertical, 16).contentShape(Rectangle())
            }
            if showCredentials {
                TextField("Username", text: $vpn.username)
                    .textInputAutocapitalization(.never).autocorrectionDisabled().padding(.vertical, 12)
                rule
                SecureField("Password", text: $vpn.password).padding(.vertical, 12)
            }
            rule
        }
    }

    private var directory: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Servers").font(Theme.text(20, .bold))
                Spacer()
                Text("\(filtered.count)").font(Theme.text(16))
            }
            if catalog.loading { ProgressView("Finding servers…").frame(maxWidth: .infinity).padding(30) }
            if let error = catalog.error { Text(error).font(Theme.text(15, .semibold)) }
            LazyVStack(spacing: 0) {
                ForEach(filtered.prefix(100)) { server in
                    Button { selected = server } label: { row(server) }
                        .accessibilityAddTraits(selected?.id == server.id ? .isSelected : [])
                }
            }
        }
    }

    private func row(_ server: VPNServer) -> some View {
        VStack(spacing: 0) {
            rule
            HStack(spacing: Theme.rowGap) {
                MiniOval(level: level(server))
                VStack(alignment: .leading, spacing: 4) {
                    Text(server.country).font(Theme.text(18, .semibold))
                    Text(server.host).font(Theme.text(15)).foregroundStyle(Theme.soft)
                }.lineLimit(1)
                Spacer(minLength: 4)
                if selected?.id == server.id {
                    Circle().fill(.white).frame(width: 22, height: 22)
                        .overlay(Circle().fill(Theme.ink).padding(6))
                        .shadow(color: Theme.shadow, radius: 4, y: 2)
                }
                VStack(alignment: .trailing, spacing: 4) {
                    Text("\(server.speed / 1_000_000)").font(Theme.expanded(21)).monospacedDigit()
                    Text("\(server.ping) ms").font(Theme.text(15)).foregroundStyle(Theme.soft)
                }
            }
            .padding(.vertical, Theme.rowPadding)
        }
        .contentShape(Rectangle())
    }
}
