import SwiftUI
import UIKit

// MARK: - Keepi design tokens
//
// One brand colour (Keepi green), semantic status colours, and a separate set
// of soft illustration tints that are only used for artwork, tiles and
// envelope identity. Every colour has light, dark and increased-contrast values.
// Screens use these tokens only — never raw hex values.

enum KColor {
    static let primary = dyn(0x0E7751, 0x5FD39A, 0x0A5C3E, 0x86E6B5)
    static let onPrimary = dyn(0xFFFFFF, 0x0A1A12, 0xFFFFFF, 0x05100B)
    static let primarySoft = dyn(0xDDF3E6, 0x18382A, 0xC8EBD6, 0x21503A)

    static let background = dyn(0xF6F7F4, 0x0F1311, 0xF2F4F0, 0x0B0E0C)
    static let surface = dyn(0xFFFFFF, 0x1A1F1C, 0xFFFFFF, 0x1F2521)
    static let surfaceSecondary = dyn(0xEFF2ED, 0x222824, 0xE8ECE5, 0x2A312C)
    static let fill = dyn(0xEAEEE7, 0x2A312C, 0xDDE3D9, 0x353D37)
    static let fillStrong = dyn(0xD9DFD4, 0x3A423C, 0xC9D1C3, 0x48514A)
    static let separator = dyn(0xE2E6DF, 0x2E3531, 0xC4CCBF, 0x4E5751)

    static let label = dyn(0x14201A, 0xFFFFFF, 0x0E1712, 0xFFFFFF)
    static let labelSecondary = dyn(0x5D6A63, 0xC9D2CC, 0x46524B, 0xDDE4DF)
    static let labelTertiary = dyn(0x838E88, 0xA6B0AA, 0x67726C, 0xC2CBC5)

    static let success = dyn(0x2FA75B, 0x59D17E, 0x1F8745, 0x72E493)
    static let warning = dyn(0xE67E17, 0xFFA04A, 0xB85F08, 0xFFB46E)
    static let error = dyn(0xD93D43, 0xFF6468, 0xB8242C, 0xFF8588)
    static let info = dyn(0x337EDC, 0x65A8F6, 0x2365B7, 0x83BCFF)

    /// Colour for an amount, by entry type.
    static func amount(_ type: TransactionType) -> Color {
        switch type {
        case .income: return success
        case .transfer: return labelSecondary
        case .expense: return label
        }
    }
}

/// Soft pastels for artwork only. Never used to mean status.
enum KTint {
    static let mint = dyn(0xCFF5DF, 0x1D4A34, 0xA9E8C0, 0x2A6447)
    static let lavender = dyn(0xECEBFF, 0x2E2A5C, 0xD6D3FF, 0x423D7C)
    static let peach = dyn(0xFFD5B3, 0x55301D, 0xFFC597, 0x704029)
    static let butter = dyn(0xFFE67A, 0x203C60, 0xF5D34D, 0x294C78)
    static let softButter = dyn(0xFFF0B3, 0x203C60, 0xF5D34D, 0x294C78)

    /// The frog's pond.
    static let water = dyn(0xD3EFF0, 0x16373D, 0xB4E0E2, 0x21505A)
    static let ripple = dyn(0xFFFFFF, 0x2C5A62, 0xFFFFFF, 0x3E7680)

    // Mascot palette (the frog). Stays green in dark mode, slightly deeper.
    static let frog = dyn(0x8FCE61, 0x7DBE52, 0x7CC24A, 0x8FD866)
    static let frogShade = dyn(0x3A9A4E, 0x33884A, 0x2F8A42, 0x45A85A)
    static let frogDeep = dyn(0x0F3D2B, 0x0B2A1E, 0x0A2F20, 0x0B2A1E)

    static let palette: [Color] = [mint, butter, peach, lavender]
    static let largePalette: [Color] = [mint, softButter, peach, lavender]

    /// Stable tint for an item id (sum of unicode scalars → palette index).
    static func forID(_ id: String, large: Bool = false) -> Color {
        let sum = id.unicodeScalars.reduce(0) { $0 + Int($1.value) }
        let list = large ? largePalette : palette
        return list[sum % list.count]
    }
}

enum KFont {
    static let largeTitle = Font.system(.largeTitle, design: .rounded).weight(.heavy)
    static let screenTitle = Font.system(.title2, design: .rounded).weight(.heavy)
    static let title = Font.system(.title, design: .rounded).weight(.heavy)
    static let title3 = Font.system(.title3, design: .rounded).weight(.bold)
    static let headline = Font.system(.headline, design: .rounded).weight(.bold)
    static let body = Font.system(.body, design: .rounded)
    static let bodyBold = Font.system(.body, design: .rounded).weight(.semibold)
    static let callout = Font.system(.callout, design: .rounded)
    static let subheadline = Font.system(.subheadline, design: .rounded)
    static let subheadlineBold = Font.system(.subheadline, design: .rounded).weight(.semibold)
    static let footnote = Font.system(.footnote, design: .rounded)
    static let caption = Font.system(.caption, design: .rounded).weight(.bold)
    static let amountHero = Font.system(.largeTitle, design: .rounded).weight(.heavy).monospacedDigit()
    static let amountRow = Font.system(.body, design: .rounded).weight(.bold).monospacedDigit()
}

enum KSpace {
    static let xxs: CGFloat = 4
    static let xs: CGFloat = 8
    static let s: CGFloat = 12
    static let m: CGFloat = 16
    static let l: CGFloat = 20
    static let section: CGFloat = 26
    static let screen: CGFloat = 20
    static let minTap: CGFloat = 44
    static let primaryControl: CGFloat = 52
    static let readableWidth: CGFloat = 640
}

enum KRadius {
    static let tile: CGFloat = 12
    static let card: CGFloat = 20
    static let largeTile: CGFloat = 24
    static let sheet: CGFloat = 28
}

enum KBorder {
    static let hairline: CGFloat = 0.5
    static let regular: CGFloat = 1
    static let selected: CGFloat = 2
}

// MARK: - Motion

enum KMotion {
    static var reduceMotion: Bool { UIAccessibility.isReduceMotionEnabled }

    static var quick: Animation? { reduceMotion ? nil : .easeOut(duration: 0.16) }
    static var standard: Animation? { reduceMotion ? nil : .easeInOut(duration: 0.24) }
    static var spring: Animation? { reduceMotion ? nil : .spring(response: 0.42, dampingFraction: 0.86) }

    /// Run a state change with an animation that respects Reduce Motion.
    static func perform(_ animation: Animation? = KMotion.standard, _ body: () -> Void) {
        if let animation { withAnimation(animation, body) } else { body() }
    }
}

enum KHaptics {
    static func tap() { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
    static func success() { UINotificationFeedbackGenerator().notificationOccurred(.success) }
    static func warning() { UINotificationFeedbackGenerator().notificationOccurred(.warning) }
}

// MARK: - Elevation

struct KElevation: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    func body(content: Content) -> some View {
        // Grouped, so only the card casts a shadow and texts stay crisp.
        content.compositingGroup().shadow(
            color: .black.opacity(scheme == .dark ? 0.4 : 0.06),
            radius: scheme == .dark ? 2 : 10,
            y: scheme == .dark ? 1 : 4
        )
    }
}

extension View {
    func kElevation() -> some View { modifier(KElevation()) }

    /// Entrance used by list items: 8pt rise + fade. No-op under Reduce Motion.
    func kEntrance(delay: Double = 0) -> some View { modifier(KEntrance(delay: delay)) }

    /// Caps reading width on wide screens and centres the content.
    func kReadableWidth() -> some View {
        frame(maxWidth: KSpace.readableWidth).frame(maxWidth: .infinity)
    }
}

private struct KEntrance: ViewModifier {
    let delay: Double
    @State private var shown = false
    func body(content: Content) -> some View {
        content
            .opacity(shown || KMotion.reduceMotion ? 1 : 0.65)
            .offset(y: shown || KMotion.reduceMotion ? 0 : 8)
            .onAppear {
                guard !shown else { return }
                if KMotion.reduceMotion { shown = true; return }
                withAnimation(.easeInOut(duration: 0.24).delay(delay)) { shown = true }
            }
    }
}

// MARK: - Dynamic colour helper

private func dyn(_ light: UInt32, _ dark: UInt32, _ hcLight: UInt32, _ hcDark: UInt32) -> Color {
    Color(UIColor { trait in
        let high = trait.accessibilityContrast == .high
        switch (trait.userInterfaceStyle == .dark, high) {
        case (false, false): return UIColor(hex: light)
        case (true, false): return UIColor(hex: dark)
        case (false, true): return UIColor(hex: hcLight)
        case (true, true): return UIColor(hex: hcDark)
        }
    })
}

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: alpha
        )
    }
}
