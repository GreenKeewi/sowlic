// Draws every image Sowlic ships from art/icon.png and art/scene.png. Run it with scripts/art.sh.
import SwiftUI

let icon = NSImage(contentsOfFile: "art/icon.png")!
let scene = NSImage(contentsOfFile: "art/scene.png")!

let deepSky = Color(red: 0.247, green: 0.490, blue: 0.710)
let sky = Color(red: 0.490, green: 0.706, blue: 0.871)
let paleSky = Color(red: 0.835, green: 0.914, blue: 0.969)
let night = Color(red: 0.090, green: 0.235, blue: 0.365)
let meadow = Color(red: 0.545, green: 0.784, blue: 0.459)

func squircle(_ radius: CGFloat) -> RoundedRectangle { RoundedRectangle(cornerRadius: radius, style: .continuous) }

/// The cat in macOS's icon shape.
struct AppIcon: View {
    let side: CGFloat
    var body: some View {
        Image(nsImage: icon).resizable().interpolation(.high)
            .frame(width: side, height: side)
            .clipShape(squircle(side * 0.225))
            .overlay(squircle(side * 0.225).strokeBorder(
                .white.opacity(0.25),
                lineWidth: max(0.5, side * 0.004)))
    }
}

/// The cat on its laptop, anchored to the bottom so the ground always shows.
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

struct Wordmark: View {
    let size: CGFloat
    var body: some View {
        VStack(alignment: .leading, spacing: size * 0.02) {
            Text("Sowlic").font(.system(size: size, weight: .bold, design: .rounded)).foregroundStyle(.white)
            Text(acronym).font(.system(size: size * 0.34, weight: .medium, design: .rounded))
        }
    }
}

/// "Stay On When Lid Is Closed" with the initials that spell the name picked out.
var acronym: AttributedString {
    var text = AttributedString()
    for word in ["Stay", "On", "When", "Lid", "Is", "Closed"] {
        var first = AttributedString(String(word.prefix(1)))
        first.foregroundColor = .white
        var rest = AttributedString(word.dropFirst() + " ")
        rest.foregroundColor = paleSky
        text += first + rest
    }
    return text
}

// MARK: - Three modes

struct ModeCard: View {
    let mood: CatGlyph.Mood
    let title: String
    let detail: String
    var body: some View {
        VStack(spacing: 0) {
            Cat(mood: mood, scale: 5).fill(.white.opacity(mood == .asleep ? 0.45 : 1))
            Text(title).font(.system(size: 23, weight: .semibold, design: .rounded)).padding(.top, 24)
            Text(detail).font(.system(size: 16)).opacity(0.8).multilineTextAlignment(.center).lineSpacing(3).padding(.top, 7)
        }
        .foregroundStyle(.white)
        .frame(width: 330, height: 262)
        .background(night.opacity(0.92), in: squircle(30))
        .overlay(squircle(30).strokeBorder(.white.opacity(0.22), lineWidth: 1))
        .compositingGroup()
        .shadow(color: night.opacity(0.3), radius: 18, y: 8)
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
        .background(LinearGradient(colors: [deepSky, sky], startPoint: .top, endPoint: .bottom))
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
    // Finder labels are black in light mode and white in dark mode; this blue is readable under both.
    private let pad = deepSky
    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                LinearGradient(colors: [sky, paleSky], startPoint: .top, endPoint: .bottom)
                meadow.frame(height: 64)
            }
            VStack(spacing: 4) {
                Text("Sowlic").font(.system(size: 30, weight: .bold, design: .rounded))
                Text("Drag the cat into Applications").font(.system(size: 14, weight: .medium)).opacity(0.7)
            }
            .foregroundStyle(night).position(x: 330, y: 62)
            ForEach([180.0, 480.0], id: \.self) { x in
                squircle(32).fill(pad)
                    .shadow(color: night.opacity(0.25), radius: 12, y: 6)
                    .frame(width: 184, height: 184).position(x: x, y: 222)
            }
            Image(systemName: "arrow.right").font(.system(size: 32, weight: .bold)).foregroundStyle(night).position(x: 330, y: 212)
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
        write(Modes(), "assets/modes.png", scale: 2)
        write(Social(), "assets/social.png", scale: 1)
        write(Installer(), "\(temporary)/installer.png", scale: 1)
        write(Installer(), "\(temporary)/installer@2x.png", scale: 2)
    }
}
