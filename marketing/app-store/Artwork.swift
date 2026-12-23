// App Store artwork: vector shapes and text around a photo of the real app.
// Built by compose.sh, which adds the app's own FrogMascot drawing.
import AppKit
import SwiftUI

struct Content: Decodable {
    struct Chips: Decodable { let streak: String; let worth: String; let insight: String; let nospend: String }
    let locale: String
    let headlines: [String: [String]]
    let chips: Chips
}

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255)
    }
    static let ink = Color(hex: 0x14201A)
    static let brand = Color(hex: 0x0E7751)
    static let brandLight = Color(hex: 0x2E9A6E)
    static let mint = Color(hex: 0xCFF5DF)
    static let mintDeep = Color(hex: 0xA9E8C0)
    static let lavender = Color(hex: 0xECEBFF)
    static let lavenderDeep = Color(hex: 0xD6D3FF)
    static let peach = Color(hex: 0xFFD5B3)
    static let peachDeep = Color(hex: 0xFFC597)
    static let butter = Color(hex: 0xFFE67A)
    static let butterDeep = Color(hex: 0xF5D34D)
    static let night = Color(hex: 0x0F1311)
    static let nightCard = Color(hex: 0x1D4A34)
    static let success = Color(hex: 0x2FA75B)
    static let flame = Color(hex: 0xE67E17)
}

/// Only what the frog needs from the app's design tokens (light values).
enum KTint {
    static let frog = Color(hex: 0x8FCE61)
    static let frogShade = Color(hex: 0x3A9A4E)
    static let frogDeep = Color(hex: 0x0F3D2B)
}
enum KColor { static let labelTertiary = Color(hex: 0x838E88) }
enum KMotion { static let reduceMotion = true }
/// The frog calls UIColor(hex:); on macOS that is an NSColor.
typealias UIColor = NSColor
extension NSColor {
    convenience init(hex: UInt32) {
        self.init(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: 1)
    }
}

extension Font {
    static func kp(_ size: CGFloat, _ weight: Font.Weight = .heavy) -> Font { .system(size: size, weight: weight, design: .rounded) }
}

struct Phone: View {
    let screen: NSImage
    let width: CGFloat
    var body: some View {
        let bezel = width * 0.026
        let radius = width * 0.155
        Image(nsImage: screen).resizable().interpolation(.high).aspectRatio(contentMode: .fit)
            .frame(width: width - bezel * 2)
            .clipShape(RoundedRectangle(cornerRadius: radius - bezel, style: .continuous))
            .overlay(alignment: .top) { Capsule().fill(.black).frame(width: width * 0.29, height: width * 0.085).padding(.top, width * 0.032) }
            .padding(bezel)
            .background(Color.ink, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .shadow(color: .ink.opacity(0.22), radius: 26, y: 14)
    }
}

struct BackCard: View {
    let color: Color
    let size: CGSize
    let angle: Double
    var body: some View {
        RoundedRectangle(cornerRadius: 44, style: .continuous).fill(color)
            .frame(width: size.width, height: size.height).rotationEffect(.degrees(angle))
    }
}

struct Sticker<Inner: View>: View {
    @ViewBuilder let inner: Inner
    var body: some View {
        inner.padding(.horizontal, 16).padding(.vertical, 11)
            .background(.white, in: Capsule())
            .shadow(color: .ink.opacity(0.16), radius: 8, y: 4)
    }
}

struct Flame: View {
    var body: some View {
        Image(systemName: "flame.fill").font(.system(size: 20, weight: .bold)).foregroundStyle(Color.flame)
    }
}

struct Face: View { // a feeling face like the app's
    let tint: Color
    let happy: Bool
    var body: some View {
        ZStack {
            Circle().fill(tint)
            HStack(spacing: 13) { Circle().fill(Color.ink).frame(width: 7); Circle().fill(Color.ink).frame(width: 7) }.offset(y: -6)
            Path { p in
                p.move(to: CGPoint(x: 0, y: happy ? 0 : 7))
                p.addQuadCurve(to: CGPoint(x: 20, y: happy ? 0 : 7), control: CGPoint(x: 10, y: happy ? 10 : -3))
            }
            .stroke(Color.ink, style: StrokeStyle(lineWidth: 3, lineCap: .round)).frame(width: 20, height: 10).offset(y: 9)
        }
        .frame(width: 58, height: 58)
        .shadow(color: .ink.opacity(0.14), radius: 6, y: 3)
    }
}

struct Theme {
    let background: Color, left: Color, right: Color
    var title = Color.ink
    static let shots: [(name: String, theme: Theme)] = [
        ("today", Theme(background: .brand, left: .brandLight, right: .mint, title: .white)),
        ("reflect", Theme(background: .peach, left: .peachDeep, right: .lavender)),
        ("insights", Theme(background: .mint, left: .mintDeep, right: .butter)),
        ("journal", Theme(background: .butter, left: .butterDeep, right: .mint)),
        ("today-dark", Theme(background: .night, left: .nightCard, right: .brand, title: .white)),
    ]
}

struct Artwork: View {
    let shot: String
    let theme: Theme
    let content: Content
    let screen: NSImage

    private var headline: [String] { content.headlines[shot] ?? [] }

    /// One size for every line: the largest at which the longest line fits.
    private var headlineSize: CGFloat {
        let system = NSFont.systemFont(ofSize: 100, weight: .black)
        let font = system.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: 100) } ?? system
        let longest = headline.map { ($0 as NSString).size(withAttributes: [.font: font]).width }.max() ?? 1
        return min(42, 392 / longest * 100)
    }

    var header: some View {
        ZStack(alignment: .top) {
            VStack(spacing: -2) {
                ForEach(headline, id: \.self) { Text(verbatim: $0).font(.kp(headlineSize, .black)).lineLimit(1).fixedSize() }
            }
            .foregroundStyle(theme.title).frame(width: 440).padding(.top, 60)
            drawings
        }
        .frame(width: 440, height: 336, alignment: .top)
    }

    private func chip(_ text: String, icon: String? = nil, color: Color = .success) -> some View {
        Sticker {
            HStack(spacing: 6) {
                if let icon { Image(systemName: icon).font(.system(size: 17, weight: .bold)).foregroundStyle(color) }
                Text(verbatim: text).font(.kp(17, .heavy)).foregroundStyle(Color.ink)
            }
        }
    }

    @ViewBuilder private var drawings: some View {
        let c = content.chips
        switch shot {
        case "reflect":
            Face(tint: .mintDeep, happy: true).rotationEffect(.degrees(-9)).offset(x: -160, y: 200)
            chip(c.worth, icon: "hand.thumbsup.fill").rotationEffect(.degrees(7)).offset(x: 140, y: 226)
            FrogMascot(mood: .thinking, animated: false).frame(width: 160, height: 160).offset(y: 170)
        case "insights":
            chip(c.insight, icon: "chart.bar.fill").rotationEffect(.degrees(-7)).offset(x: -136, y: 214)
            Face(tint: .butter, happy: true).rotationEffect(.degrees(8)).offset(x: 162, y: 206)
            FrogMascot(mood: .celebrating, animated: false).frame(width: 160, height: 160).offset(y: 170)
        case "journal":
            Face(tint: .lavenderDeep, happy: false).rotationEffect(.degrees(-9)).offset(x: -162, y: 206)
            Face(tint: .mintDeep, happy: true).rotationEffect(.degrees(8)).offset(x: 162, y: 214)
            FrogMascot(mood: .greeting, animated: false).frame(width: 160, height: 160).offset(y: 170)
        case "today-dark":
            ForEach([CGPoint(x: -100, y: 170), CGPoint(x: 120, y: 180), CGPoint(x: 175, y: 250), CGPoint(x: -185, y: 270), CGPoint(x: 90, y: 270)], id: \.x) {
                Circle().fill(.white.opacity(0.75)).frame(width: 7).offset(x: $0.x, y: $0.y)
            }
            Image(systemName: "lock.shield.fill").font(.system(size: 38, weight: .bold)).foregroundStyle(Color.mint)
                .rotationEffect(.degrees(-8)).offset(x: -150, y: 210)
            FrogMascot(mood: .calm, animated: false).frame(width: 160, height: 160).offset(y: 170)
        default:
            Sticker {
                HStack(spacing: 6) { Flame(); Text(verbatim: c.streak).font(.kp(18, .heavy)).foregroundStyle(Color.ink) }
            }
            .rotationEffect(.degrees(-8)).offset(x: -148, y: 214)
            chip(c.nospend, icon: "checkmark.circle.fill").rotationEffect(.degrees(7)).offset(x: 122, y: 230)
            FrogMascot(mood: .greeting, animated: false).frame(width: 170, height: 170).offset(y: 164)
        }
    }

    var body: some View {
        let size = CGSize(width: 440, height: 956)
        ZStack(alignment: .top) {
            theme.background
            BackCard(color: theme.left, size: CGSize(width: 330, height: 430), angle: -16).offset(x: -size.width * 0.43, y: 323)
            BackCard(color: theme.right, size: CGSize(width: 320, height: 420), angle: 17).offset(x: size.width * 0.44, y: 450)
            Phone(screen: screen, width: 348).offset(y: 336)
            header
        }
        .frame(width: size.width, height: size.height).clipped()
        .environment(\.locale, Locale(identifier: content.locale))
        .environment(\.colorScheme, .light)
    }
}

struct Tablet: View {
    let screen: NSImage
    let width: CGFloat
    var body: some View {
        Image(nsImage: screen).resizable().interpolation(.high).aspectRatio(contentMode: .fit)
            .frame(width: width - 40)
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            .padding(20)
            .background(Color.ink, in: RoundedRectangle(cornerRadius: 44, style: .continuous))
            .shadow(color: .ink.opacity(0.22), radius: 34, y: 18)
    }
}

/// The same artwork on an iPad 13" canvas.
struct TabletArtwork: View {
    let artwork: Artwork

    var body: some View {
        let size = CGSize(width: 1032, height: 1376)
        ZStack(alignment: .top) {
            artwork.theme.background
            BackCard(color: artwork.theme.left, size: CGSize(width: 620, height: 760), angle: -16).offset(x: -size.width * 0.42, y: 500)
            BackCard(color: artwork.theme.right, size: CGSize(width: 600, height: 740), angle: 17).offset(x: size.width * 0.43, y: 700)
            Tablet(screen: artwork.screen, width: 800).offset(y: 520)
            artwork.header.scaleEffect(1.55, anchor: .top)
        }
        .frame(width: size.width, height: size.height).clipped()
        .environment(\.locale, Locale(identifier: artwork.content.locale))
        .environment(\.colorScheme, .light)
    }
}

@main
struct Compose {
    @MainActor static func write(_ view: some View, scale: CGFloat, to path: String) throws {
        let renderer = ImageRenderer(content: view)
        renderer.scale = scale
        renderer.isOpaque = true // App Store rejects transparency.
        guard let image = renderer.cgImage,
              let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else { throw CocoaError(.fileWriteUnknown) }
        let url = URL(fileURLWithPath: path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try png.write(to: url)
        print("\(path) \(image.width)x\(image.height)")
    }

    @MainActor static func main() throws {
        let arguments = CommandLine.arguments // content.json, screens dir, out dir
        let all = try JSONDecoder().decode([String: Content].self, from: Data(contentsOf: URL(fileURLWithPath: arguments[1])))
        for (language, content) in all.sorted(by: { $0.key < $1.key }) {
            for (index, item) in Theme.shots.enumerated() {
                let photo = "\(arguments[2])/\(language)-\(item.name).png"
                guard let screen = NSImage(contentsOfFile: photo) else { print("missing \(photo)"); continue }
                let artwork = Artwork(shot: item.name, theme: item.theme, content: content, screen: screen)
                let path = "\(arguments[3])/\(language)/\(index + 1)-\(item.name).png"
                if screen.size.width / screen.size.height > 0.7 { // iPad photo: 2064 x 2752
                    try write(TabletArtwork(artwork: artwork), scale: 2, to: path)
                } else {
                    try write(artwork, scale: 3, to: path)
                }
            }
        }
    }
}
