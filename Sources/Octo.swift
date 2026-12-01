import AppKit

/// Octo's shape, the same geometry tools/make_icon.swift uses for the app icon (1024 space, y up).
enum Octo {
    static let armWidth: CGFloat = 92

    static func body() -> CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 336, y: 418))
        p.addCurve(to: CGPoint(x: 287, y: 650), control1: CGPoint(x: 300, y: 476), control2: CGPoint(x: 287, y: 560))
        p.addCurve(to: CGPoint(x: 512, y: 860), control1: CGPoint(x: 287, y: 782), control2: CGPoint(x: 392, y: 860))
        p.addCurve(to: CGPoint(x: 737, y: 650), control1: CGPoint(x: 632, y: 860), control2: CGPoint(x: 737, y: 782))
        p.addCurve(to: CGPoint(x: 688, y: 418), control1: CGPoint(x: 737, y: 560), control2: CGPoint(x: 724, y: 476))
        p.addCurve(to: CGPoint(x: 336, y: 418), control1: CGPoint(x: 616, y: 360), control2: CGPoint(x: 408, y: 360))
        p.closeSubpath()
        return p
    }

    static func arms() -> CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 372, y: 420))
        p.addCurve(to: CGPoint(x: 236, y: 236), control1: CGPoint(x: 352, y: 320), control2: CGPoint(x: 236, y: 330))
        p.addCurve(to: CGPoint(x: 318, y: 196), control1: CGPoint(x: 236, y: 168), control2: CGPoint(x: 300, y: 160))
        p.move(to: CGPoint(x: 462, y: 400))
        p.addCurve(to: CGPoint(x: 422, y: 190), control1: CGPoint(x: 466, y: 320), control2: CGPoint(x: 422, y: 280))
        p.move(to: CGPoint(x: 562, y: 400))
        p.addCurve(to: CGPoint(x: 602, y: 190), control1: CGPoint(x: 558, y: 320), control2: CGPoint(x: 602, y: 280))
        p.move(to: CGPoint(x: 652, y: 420))
        p.addCurve(to: CGPoint(x: 788, y: 236), control1: CGPoint(x: 672, y: 320), control2: CGPoint(x: 788, y: 330))
        p.addCurve(to: CGPoint(x: 706, y: 196), control1: CGPoint(x: 788, y: 168), control2: CGPoint(x: 724, y: 160))
        return p
    }

    static let eyes = [CGRect(x: 422, y: 572, width: 40, height: 92), CGRect(x: 562, y: 572, width: 40, height: 92)]

    /// Draws Octo filled with the current colour, eyes cut out, scaled into `rect`.
    static func draw(in ctx: CGContext, rect: CGRect, color: CGColor, sleepy: Bool = false) {
        // The figure spans x 190…834 and y 114…860 (arms included) in icon space.
        let figure = CGRect(x: 190, y: 114, width: 644, height: 746)
        let s = min(rect.width / figure.width, rect.height / figure.height)
        ctx.saveGState()
        ctx.translateBy(x: rect.midX, y: rect.midY)
        ctx.scaleBy(x: s, y: s)
        ctx.translateBy(x: -figure.midX, y: -figure.midY)
        ctx.setFillColor(color); ctx.setStrokeColor(color)
        ctx.addPath(body()); ctx.fillPath()
        ctx.addPath(arms())
        ctx.setLineWidth(armWidth); ctx.setLineCap(.round); ctx.setLineJoin(.round)
        ctx.strokePath()
        ctx.setBlendMode(.clear)
        if sleepy {   // closed eyes: two small downward curves
            ctx.setLineWidth(24)
            for e in eyes {
                ctx.addArc(center: CGPoint(x: e.midX, y: e.midY + 14), radius: 34, startAngle: .pi * 1.15, endAngle: .pi * 1.85, clockwise: false)
                ctx.strokePath()
            }
        } else {
            for e in eyes { ctx.addPath(CGPath(roundedRect: e, cornerWidth: 20, cornerHeight: 20, transform: nil)) }
            ctx.fillPath()
        }
        ctx.restoreGState()
    }

    /// The menu-bar icon: a template image, so macOS tints it for light and dark menu bars.
    /// `rotation` (radians) tilts it for the little wiggle after a link is routed.
    static func menuBarImage(rotation: CGFloat = 0) -> NSImage {
        let img = image(size: 18, color: .black, rotation: rotation, inset: 0.5)
        img.isTemplate = true
        img.accessibilityDescription = "Octo"
        return img
    }

    static func image(size: CGFloat, color: NSColor, sleepy: Bool = false, rotation: CGFloat = 0, inset: CGFloat? = nil) -> NSImage {
        NSImage(size: NSSize(width: size, height: size), flipped: false) { r in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            if rotation != 0 {
                ctx.translateBy(x: r.midX, y: r.midY); ctx.rotate(by: rotation); ctx.translateBy(x: -r.midX, y: -r.midY)
            }
            let i = inset ?? size * 0.04
            draw(in: ctx, rect: r.insetBy(dx: i, dy: i), color: color.cgColor, sleepy: sleepy)
            return true
        }
    }
}
