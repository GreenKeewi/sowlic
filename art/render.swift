// Draws every image Sowlic ships from art/icon.png and art/scene.png. Run it with scripts/art.sh.
import SwiftUI

let icon = NSImage(contentsOfFile: "art/icon.png")!
let scene = NSImage(contentsOfFile: "art/scene.png")!

let cream = Color(red: 0.965, green: 0.933, blue: 0.882)
let oat = Color(red: 0.914, green: 0.855, blue: 0.765)
let terracotta = Color(red: 0.80, green: 0.42, blue: 0.25)
let espresso = Color(red: 0.231, green: 0.165, blue: 0.133)

func squircle(_ radius: CGFloat) -> RoundedRectangle { RoundedRectangle(cornerRadius: radius, style: .continuous) }

/// The cat in macOS's icon shape.
struct AppIcon: View {
    let side: CGFloat
    var body: some View {
        Image(nsImage: icon).resizable().interpolation(.high)
            .frame(width: side, height: side)
            .clipShape(squircle(side * 0.225))
            .overlay(squircle(side * 0.225).strokeBorder(
                espresso.opacity(0.08),
                lineWidth: max(0.5, side * 0.004)))
    }
}

/// The cat on its laptop, anchored to the bottom so the table always shows.
struct Scene: View {
    var body: some View {
        Color.clear.overlay(alignment: .bottom) {
            Image(nsImage: scene).resizable().interpolation(.high).scaledToFill()
        }.clipped()
    }
}

struct Cat: Shape {
    let mood: CatGlyph.Mood
    var scale: CGFloat = 1
    func path(in rect: CGRect) -> Path {
        Path(CatGlyph.path(mood)).applying(CGAffineTransform(a: scale, b: 0, c: 0, d: -scale, tx: 0, ty: rect.height))
    }
    func sizeThatFits(_ proposal: ProposedViewSize) -> CGSize {
        CGSize(width: CatGlyph.size.width * scale, height: CatGlyph.size.height * scale)
    }
}

// MARK: - Mac desktop

struct MenuBar: View {
    var body: some View {
        HStack(spacing: 17) {
            Spacer()
            Cat(mood: .awake)
                .padding(.horizontal, 9).padding(.vertical, 4)
                .background(espresso.opacity(0.12), in: Capsule())
            Image(systemName: "battery.75percent")
            Image(systemName: "wifi")
            Image(systemName: "switch.2")
            Text("Tue Dec 29  11:48 PM").monospacedDigit()
        }
        .font(.system(size: 13.5, weight: .medium))
        .foregroundStyle(espresso)
        .padding(.horizontal, 20)
        .frame(height: 34)
        .background(.white.opacity(0.4))
    }
}

struct MenuRow: View {
    var symbol: String?
    let title: String
    var checked = false
    var selected = false
    var badge: String?
    var key: String?
    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).opacity(checked ? 1 : 0).frame(width: 13)
            if let symbol { Image(systemName: symbol).font(.system(size: 13)).frame(width: 18) }
            Text(title)
            Spacer()
            if let badge {
                Text(badge).font(.system(size: 11, weight: .semibold))
                    .padding(.horizontal, 7).padding(.vertical, 2)
                    .background(.white.opacity(0.25), in: Capsule())
            }
            if let key { Text(key).opacity(0.5) }
        }
        .font(.system(size: 13.5))
        .padding(.horizontal, 8).frame(height: 26)
        .foregroundStyle(selected ? .white : espresso)
        .background(selected ? terracotta : .clear, in: squircle(8))
    }
}

struct MenuPanel: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Keeping your Mac awake").font(.system(size: 13.5)).opacity(0.55)
                .padding(.leading, 28).frame(height: 26)
            divider
            MenuRow(symbol: "moon.zzz", title: "Off")
            MenuRow(symbol: "bolt", title: "Keep Awake")
            MenuRow(symbol: "sparkles", title: "While Agents Run", checked: true, selected: true, badge: "2 working")
            divider
            MenuRow(title: "Launch at Login", checked: true)
            MenuRow(title: "Quit Sowlic", key: "⌘Q")
        }
        .foregroundStyle(espresso)
        .padding(7)
        .frame(width: 296)
        .background(Color(red: 1, green: 0.992, blue: 0.976), in: squircle(15))
        .overlay(squircle(15).strokeBorder(espresso.opacity(0.12), lineWidth: 0.75))
        .compositingGroup()
        .shadow(color: espresso.opacity(0.2), radius: 24, y: 12)
    }
    private var divider: some View {
        Rectangle().fill(espresso.opacity(0.1)).frame(height: 1).padding(.horizontal, 10).padding(.vertical, 5)
    }
}

struct Wordmark: View {
    let size: CGFloat
    var body: some View {
        VStack(alignment: .leading, spacing: size * 0.02) {
            Text("Sowlic").font(.system(size: size, weight: .bold, design: .rounded)).foregroundStyle(espresso)
            Text(acronym).font(.system(size: size * 0.34, weight: .medium, design: .rounded))
        }
    }
}

/// "Stay On When Lid Is Closed" with the initials that spell the name picked out.
var acronym: AttributedString {
    var text = AttributedString()
    for word in ["Stay", "On", "When", "Lid", "Is", "Closed"] {
        var first = AttributedString(String(word.prefix(1)))
        first.foregroundColor = terracotta
        var rest = AttributedString(word.dropFirst() + " ")
        rest.foregroundColor = espresso.opacity(0.7)
        text += first + rest
    }
    return text
}

struct Hero: View {
    var body: some View {
        ZStack(alignment: .topLeading) {
            Scene()
            Wordmark(size: 82).padding(.leading, 84).padding(.top, 200)
            MenuBar()
            MenuPanel().frame(maxWidth: .infinity, alignment: .trailing).padding(.trailing, 92).padding(.top, 41)
        }
        .frame(width: 1200, height: 720)
        .clipShape(squircle(34))
    }
}

// MARK: - Three modes

struct ModeCard: View {
    let mood: CatGlyph.Mood
    let title: String
    let detail: String
    var body: some View {
        VStack(spacing: 0) {
            Cat(mood: mood, scale: 5).fill(mood == .asleep ? espresso.opacity(0.35) : espresso)
            Text(title).font(.system(size: 23, weight: .semibold, design: .rounded)).padding(.top, 24)
            Text(detail).font(.system(size: 16)).opacity(0.65).multilineTextAlignment(.center).lineSpacing(3).padding(.top, 7)
        }
        .foregroundStyle(espresso)
        .frame(width: 330, height: 262)
        .background(Color(red: 1, green: 0.992, blue: 0.976), in: squircle(30))
        .compositingGroup()
        .shadow(color: espresso.opacity(0.1), radius: 18, y: 8)
    }
}

struct Modes: View {
    var body: some View {
        HStack(spacing: 28) {
            ModeCard(mood: .asleep, title: "Off", detail: "Cat nap.\nYour Mac sleeps as usual.")
            ModeCard(mood: .oneEyeOpen, title: "Waiting for Agents", detail: "One eye open.\nReady when they start.")
            ModeCard(mood: .awake, title: "Awake", detail: "Fully caffeinated,\nlid open or closed.")
        }
        .frame(width: 1200, height: 380)
        .background(cream)
        .clipShape(squircle(34))
    }
}

// MARK: - GitHub share card and installer

struct Social: View {
    var body: some View {
        ZStack(alignment: .topLeading) {
            Scene()
            Wordmark(size: 104).padding(.leading, 90).padding(.top, 150)
        }
        .frame(width: 1280, height: 640)
    }
}

/// Matches the window and icon positions in scripts/dmg-settings.py.
struct Installer: View {
    // Finder labels are black in light mode and white in dark mode; this brown is readable under both.
    private let pad = Color(red: 0.663, green: 0.443, blue: 0.294)
    var body: some View {
        ZStack {
            VStack(spacing: 0) { cream; oat.frame(height: 72) }
            VStack(spacing: 4) {
                Text("Sowlic").font(.system(size: 30, weight: .bold, design: .rounded))
                Text("Drag the cat into Applications").font(.system(size: 14, weight: .medium)).opacity(0.7)
            }
            .foregroundStyle(espresso).position(x: 330, y: 62)
            ForEach([180.0, 480.0], id: \.self) { x in
                squircle(32).fill(pad)
                    .shadow(color: espresso.opacity(0.18), radius: 12, y: 6)
                    .frame(width: 184, height: 184).position(x: x, y: 222)
            }
            Image(systemName: "arrow.right").font(.system(size: 32, weight: .bold)).foregroundStyle(terracotta).position(x: 330, y: 212)
        }
        .frame(width: 660, height: 400)
    }
}

// MARK: - Output

@MainActor func write(_ view: some View, _ path: String, scale: CGFloat) {
    let renderer = ImageRenderer(content: view.environment(\.colorScheme, .light))
    renderer.scale = scale
    // Redraw as plain 8-bit sRGB; the renderer's own output is far larger for no visible gain.
    let image = renderer.cgImage!
    let context = CGContext(
        data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    let bitmap = NSBitmapImageRep(cgImage: context.makeImage()!)
    try! bitmap.representation(using: .png, properties: [:])!.write(to: URL(filePath: path))
    print("\(path)  \(bitmap.pixelsWide)x\(bitmap.pixelsHigh)")
}

@main struct Render {
    @MainActor static func main() {
        let temporary = CommandLine.arguments[1]
        // Apple's grid: an 824-point shape on a 1024-point canvas.
        let tile = AppIcon(side: 824).shadow(color: .black.opacity(0.3), radius: 14, y: 10).frame(width: 1024, height: 1024)
        for points in [16, 32, 128, 256, 512] {
            for scale in [1, 2] {
                let name = "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"
                write(tile, "\(temporary)/AppIcon.iconset/\(name)", scale: CGFloat(points * scale) / 1024)
            }
        }
        write(AppIcon(side: 512), "assets/logo.png", scale: 1)
        write(Hero(), "assets/hero.png", scale: 2)
        write(Modes(), "assets/modes.png", scale: 2)
        write(Social(), "assets/social.png", scale: 1)
        write(Installer(), "\(temporary)/installer.png", scale: 1)
        write(Installer(), "\(temporary)/installer@2x.png", scale: 2)
    }
}
