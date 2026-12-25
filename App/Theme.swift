import SwiftUI

// Periwinkle Oval tokens (see DESIGN.md). Light mode only.
extension Color {
    init(hex: UInt32, _ alpha: Double = 1) {
        self.init(.sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255, opacity: alpha)
    }
}
enum Theme {
    static let page = Color(hex: 0xF5F6FD), lane = Color(hex: 0x8499F2), laneDeep = Color(hex: 0x7187E6)
    static let infield = Color(hex: 0xDDF0C6), infieldDeep = Color(hex: 0xCBE6AC), lemon = Color(hex: 0xFBF26A)
    static let ink = Color(hex: 0x191D4D), soft = Color(hex: 0x575D8E), line = Color.white
    static let hairline = ink.opacity(0.12), rim = ink.opacity(0.14), shadow = ink.opacity(0.35)

    static func expanded(_ size: CGFloat, _ weight: Font.Weight = .bold) -> Font { .system(size: size, weight: weight).width(.expanded) }
    static func text(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font { .system(size: size, weight: weight) }

    static let margin: CGFloat = 24, rowGap: CGFloat = 14, rowPadding: CGFloat = 11, sectionGap: CGFloat = 26
    static let buttonHeight: CGFloat = 54, circle: CGFloat = 44
    static let fieldHeight: CGFloat = 520, ovalCentre: CGFloat = 196, infieldRadius: CGFloat = 134
    static let laneWidth: CGFloat = 22, laneLine: CGFloat = 1.6
}
