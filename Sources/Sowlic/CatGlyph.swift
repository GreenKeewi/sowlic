import AppKit

/// The menu bar cat. Drawn in code so it stays sharp at any size and follows the menu bar's color.
enum CatGlyph {
    enum Mood: CaseIterable {
        case asleep, oneEyeOpen, awake
    }

    static let size = CGSize(width: 19, height: 17)

    static func image(_ mood: Mood) -> NSImage {
        let image = NSImage(size: size, flipped: false) { _ in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            context.addPath(path(mood))
            context.fillPath()
            return true
        }
        image.isTemplate = true
        return image
    }

    static func path(_ mood: Mood) -> CGPath {
        let center = size.width / 2
        let left = CGPoint(x: center - 3.9, y: 7.7)
        let right = CGPoint(x: center + 3.9, y: 7.7)
        var cat: CGPath = head()
        for (eye, open) in [(left, mood != .asleep), (right, mood == .awake)] {
            cat = open ? cat.subtracting(circle(eye, 2.7)).union(circle(eye, 1.3)) : cat.subtracting(closedEye(eye))
        }
        return cat.subtracting(nose(center))
    }

    /// Drawn as a right half and its mirror image, so the two sides always match.
    private static func head() -> CGPath {
        let mid = size.width / 2
        let half = CGMutablePath()
        half.move(to: CGPoint(x: mid, y: 12.9))
        half.addQuadCurve(to: CGPoint(x: mid + 3.6, y: 12.5), control: CGPoint(x: mid + 1.9, y: 12.9))
        half.addLine(to: CGPoint(x: mid + 6.6, y: 15.9))
        half.addQuadCurve(to: CGPoint(x: mid + 7.9, y: 15.4), control: CGPoint(x: mid + 7.6, y: 16.7))
        half.addLine(to: CGPoint(x: mid + 8.4, y: 10.2))
        half.addCurve(
            to: CGPoint(x: mid, y: 0.8), control1: CGPoint(x: mid + 9.1, y: 3.6), control2: CGPoint(x: mid + 5.6, y: 0.8))
        half.closeSubpath()
        var mirror = CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: size.width, ty: 0)
        return half.union(half.copy(using: &mirror)!)
    }

    private static func circle(_ center: CGPoint, _ radius: CGFloat) -> CGPath {
        CGPath(
            ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2),
            transform: nil)
    }

    private static func closedEye(_ center: CGPoint) -> CGPath {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: center.x - 2.4, y: center.y + 0.3))
        path.addQuadCurve(
            to: CGPoint(x: center.x + 2.4, y: center.y + 0.3), control: CGPoint(x: center.x, y: center.y - 2.7))
        return path.copy(strokingWithWidth: 1.4, lineCap: .round, lineJoin: .round, miterLimit: 1)
    }

    private static func nose(_ x: CGFloat) -> CGPath {
        let path = CGMutablePath()
        path.addLines(between: [CGPoint(x: x - 1.1, y: 5.1), CGPoint(x: x + 1.1, y: 5.1), CGPoint(x: x, y: 3.9)])
        path.closeSubpath()
        return path
    }
}
