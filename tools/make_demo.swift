// Renders the README demo video (1280×800, 30 fps, silent, captions) from Octo's own UI renders.
// Mock windows are generic: no real app logos or branding. Sample profile names only.
//
//   build/Octo.app/Contents/MacOS/Octo --demo-assets <assets>
//   mkdir -p build/demo-src && cp tools/make_demo.swift build/demo-src/main.swift
//   swiftc -O build/demo-src/main.swift Sources/Octo.swift -o build/make_demo
//   build/make_demo <assets> docs/images/icon.png out.mp4
import AppKit

let W = 1280, H = 800
let FPS = 30.0
let args = CommandLine.arguments
guard args.count >= 4 else { print("usage: make_demo <assets> <icon.png> <out.mp4>"); exit(2) }
let assets = args[1], iconPath = args[2], outPath = args[3]

// MARK: Drawing helpers (top-left origin)

let cs = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: W * 4, space: cs,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
ctx.translateBy(x: 0, y: CGFloat(H)); ctx.scaleBy(x: 1, y: -1)
NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: true)

func col(_ hex: UInt32, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 255) / 255, green: CGFloat((hex >> 8) & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: a)
}
func load(_ path: String) -> CGImage { NSImage(contentsOfFile: path)!.cgImage(forProposedRect: nil, context: nil, hints: nil)! }
func asset(_ name: String) -> CGImage { load(assets + "/" + name) }
func clamp(_ x: Double) -> Double { max(0, min(1, x)) }
func easeOut(_ t: Double) -> Double { 1 - pow(1 - clamp(t), 3) }
func easeInOut(_ t: Double) -> Double { let x = clamp(t); return x < 0.5 ? 4 * x * x * x : 1 - pow(-2 * x + 2, 3) / 2 }
func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }
/// 0 before `a`, fades to 1 over `f`, holds, fades back to 0 by `b`.
func window(_ t: Double, _ a: Double, _ b: Double, _ f: Double = 0.3) -> Double { min(clamp((t - a) / f), clamp((b - t) / f)) }

func fillRound(_ r: CGRect, _ radius: CGFloat, _ c: NSColor) {
    ctx.addPath(CGPath(roundedRect: r, cornerWidth: radius, cornerHeight: radius, transform: nil)); ctx.setFillColor(c.cgColor); ctx.fillPath()
}
func strokeRound(_ r: CGRect, _ radius: CGFloat, _ c: NSColor, _ w: CGFloat = 1) {
    ctx.addPath(CGPath(roundedRect: r.insetBy(dx: w / 2, dy: w / 2), cornerWidth: radius, cornerHeight: radius, transform: nil))
    ctx.setStrokeColor(c.cgColor); ctx.setLineWidth(w); ctx.strokePath()
}
func circle(_ c: CGPoint, _ r: CGFloat, _ color: NSColor) { ctx.setFillColor(color.cgColor); ctx.fillEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)) }
func image(_ im: CGImage, _ r: CGRect, alpha: CGFloat = 1) {
    ctx.saveGState(); ctx.setAlpha(alpha)
    ctx.translateBy(x: r.minX, y: r.maxY); ctx.scaleBy(x: 1, y: -1)
    ctx.interpolationQuality = .high
    ctx.draw(im, in: CGRect(x: 0, y: 0, width: r.width, height: r.height))
    ctx.restoreGState()
}
/// Draws text with its top-left at `p` (or centred on p.x when `center`). Returns its width.
@discardableResult
func text(_ s: String, _ p: CGPoint, _ size: CGFloat, _ weight: NSFont.Weight = .regular, _ c: NSColor = .white,
          center: Bool = false, underline: Bool = false) -> CGFloat {
    var a: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: c]
    if underline { a[.underlineStyle] = NSUnderlineStyle.single.rawValue }
    let str = NSAttributedString(string: s, attributes: a)
    let w = str.size().width
    str.draw(at: CGPoint(x: center ? p.x - w / 2 : p.x, y: p.y))
    return w
}
func group(_ alpha: Double, _ body: () -> Void) {
    guard alpha > 0.001 else { return }
    ctx.saveGState(); ctx.setAlpha(CGFloat(alpha)); ctx.beginTransparencyLayer(auxiliaryInfo: nil)
    body()
    ctx.endTransparencyLayer(); ctx.restoreGState()
}

// MARK: Pieces

struct Prof { let initial: String; let name: String; let color: UInt32; let email: String }
let studio = Prof(initial: "S", name: "Studio", color: 0xE5739B, email: "studio@example.com")
let work = Prof(initial: "W", name: "Work", color: 0x3DD6A8, email: "work@example.com")
let testing = Prof(initial: "T", name: "Testing", color: 0x9A9890, email: "testing@example.com")
let channel = Prof(initial: "C", name: "Channel", color: 0xE2764A, email: "channel@example.com")

func avatar(_ p: Prof, _ c: CGPoint, _ r: CGFloat) {
    circle(c, r, col(p.color))
    text(p.initial, CGPoint(x: c.x, y: c.y - r * 0.62), r * 1.05, .semibold, col(0x121418), center: true)
}

func wallpaper() {
    let g = CGGradient(colorsSpace: cs, colors: [col(0x231650).cgColor, col(0x0F1B3D).cgColor, col(0x0B0C14).cgColor] as CFArray, locations: [0, 0.55, 1])!
    ctx.drawLinearGradient(g, start: .zero, end: CGPoint(x: W, y: H), options: [])
    for (x, y, r, c) in [(260.0, 620.0, 420.0, 0x8A6CFF), (1080.0, 180.0, 380.0, 0x3DD6A8)] {
        let rg = CGGradient(colorsSpace: cs, colors: [col(UInt32(c), 0.22).cgColor, col(UInt32(c), 0).cgColor] as CFArray, locations: [0, 1])!
        ctx.drawRadialGradient(rg, startCenter: CGPoint(x: x, y: y), startRadius: 0, endCenter: CGPoint(x: x, y: y), endRadius: CGFloat(r), options: [])
    }
}

func darkBackground() {
    let g = CGGradient(colorsSpace: cs, colors: [col(0x14121F).cgColor, col(0x0A0A0E).cgColor] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: H), options: [])
    let rg = CGGradient(colorsSpace: cs, colors: [col(0x8A6CFF, 0.16).cgColor, col(0x8A6CFF, 0).cgColor] as CFArray, locations: [0, 1])!
    ctx.drawRadialGradient(rg, startCenter: CGPoint(x: 640, y: 300), startRadius: 0, endCenter: CGPoint(x: 640, y: 300), endRadius: 520, options: [])
}

var wiggleTimes: [Double] = []
func octoGlyph(_ center: CGPoint, _ size: CGFloat, _ t: Double) {
    var rot: CGFloat = 0
    let angles: [CGFloat] = [-0.22, 0.22, -0.14, 0.14, -0.06, 0]
    for w in wiggleTimes where t >= w && t < w + 0.48 { rot = angles[min(5, Int((t - w) / 0.08))] }
    ctx.saveGState()
    ctx.translateBy(x: center.x, y: center.y); ctx.rotate(by: rot); ctx.scaleBy(x: 1, y: -1)
    Octo.draw(in: ctx, rect: CGRect(x: -size / 2, y: -size / 2, width: size, height: size), color: NSColor.white.cgColor)
    ctx.restoreGState()
}

func menuBar(_ app: String, _ t: Double) {
    ctx.setFillColor(col(0x15151B, 0.82).cgColor); ctx.fill(CGRect(x: 0, y: 0, width: W, height: 28))
    var x: CGFloat = 18
    x += text(app, CGPoint(x: x, y: 6), 13.5, .bold) + 22
    for m in ["File", "Edit", "View", "Window"] { x += text(m, CGPoint(x: x, y: 6), 13.5, .regular, col(0xFFFFFF, 0.85)) + 20 }
    octoGlyph(CGPoint(x: CGFloat(W) - 150, y: 14), 17, t)
    text("Tue 10:42", CGPoint(x: CGFloat(W) - 118, y: 6), 13.5, .regular, col(0xFFFFFF, 0.9))
}

func appWindow(_ r: CGRect, _ title: String, _ body: (CGRect) -> Void) {
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: 14), blur: 40, color: col(0x000000, 0.55).cgColor)
    fillRound(r, 12, col(0x1E2026))
    ctx.restoreGState()
    ctx.saveGState()
    ctx.addPath(CGPath(roundedRect: r, cornerWidth: 12, cornerHeight: 12, transform: nil)); ctx.clip()
    ctx.setFillColor(col(0x272930).cgColor); ctx.fill(CGRect(x: r.minX, y: r.minY, width: r.width, height: 36))
    for (i, c) in [0xFF5F57, 0xFEBC2E, 0x28C840].enumerated() { circle(CGPoint(x: r.minX + 20 + CGFloat(i) * 20, y: r.minY + 18), 6, col(UInt32(c))) }
    if !title.isEmpty { text(title, CGPoint(x: r.midX, y: r.minY + 10), 13, .medium, col(0xFFFFFF, 0.7), center: true) }
    body(CGRect(x: r.minX, y: r.minY + 36, width: r.width, height: r.height - 36))
    ctx.restoreGState()
    strokeRound(r, 12, col(0xFFFFFF, 0.12))
}

enum Page { case voice, signInWrong, authorize, approved, launch, plan, notSignedIn }

func browser(_ r: CGRect, _ p: Prof, _ tab: String, _ url: String, _ page: Page) {
    appWindow(r, "") { b in
        // tab strip (title bar row) and profile chip
        let tabRect = CGRect(x: r.minX + 84, y: r.minY + 6, width: 230, height: 30)
        fillRound(tabRect, 8, col(0x1E2026))
        text(tab, CGPoint(x: tabRect.minX + 14, y: tabRect.minY + 7), 12.5, .regular, col(0xFFFFFF, 0.85))
        let chip = CGRect(x: r.maxX - 128, y: r.minY + 6, width: 116, height: 24)
        fillRound(chip, 12, col(p.color, 0.22))
        avatar(p, CGPoint(x: chip.minX + 13, y: chip.midY), 9)
        text(p.name, CGPoint(x: chip.minX + 28, y: chip.minY + 4), 12.5, .semibold, col(0xFFFFFF))
        // address bar
        let bar = CGRect(x: b.minX + 14, y: b.minY + 10, width: b.width - 28, height: 30)
        fillRound(bar, 15, col(0x2B2E36))
        text(url, CGPoint(x: bar.minX + 16, y: bar.minY + 7), 13, .regular, col(0xFFFFFF, 0.6))
        let c = CGRect(x: b.minX + 34, y: b.minY + 62, width: b.width - 68, height: b.height - 80)
        switch page {
        case .voice:
            text("ElevenLabs", CGPoint(x: c.minX, y: c.minY), 15, .semibold, col(0xFFFFFF, 0.55))
            text("Voice library", CGPoint(x: c.minX, y: c.minY + 26), 30, .bold)
            for i in 0..<3 {
                let row = CGRect(x: c.minX, y: c.minY + 84 + CGFloat(i) * 58, width: c.width, height: 46)
                fillRound(row, 10, col(0xFFFFFF, 0.05))
                circle(CGPoint(x: row.minX + 24, y: row.midY), 11, col([0x8A6CFF, 0x3DD6A8, 0xE8A23A][i], 0.8))
                text(["Take 12 · warm narrator", "Take 11 · upbeat", "Take 10 · calm"][i], CGPoint(x: row.minX + 46, y: row.minY + 14), 14, .medium, col(0xFFFFFF, 0.85))
            }
            signedIn(p, CGPoint(x: c.minX, y: c.maxY - 26))
        case .signInWrong:
            text("ElevenLabs", CGPoint(x: c.minX, y: c.minY), 15, .semibold, col(0xFFFFFF, 0.55))
            text("Sign in to continue", CGPoint(x: c.minX, y: c.minY + 26), 30, .bold)
            fillRound(CGRect(x: c.minX, y: c.minY + 90, width: c.width, height: 60), 12, col(0xFF6B6B, 0.12))
            strokeRound(CGRect(x: c.minX, y: c.minY + 90, width: c.width, height: 60), 12, col(0xFF6B6B, 0.6), 1.5)
            text("You're in Work (work@example.com).", CGPoint(x: c.minX + 18, y: c.minY + 101), 14, .semibold, col(0xFF9B9B))
            text("This account has no access to your voices.", CGPoint(x: c.minX + 18, y: c.minY + 122), 13, .regular, col(0xFFFFFF, 0.7))
        case .authorize:
            text("ElevenLabs", CGPoint(x: c.minX, y: c.minY), 15, .semibold, col(0xFFFFFF, 0.55))
            text("Allow AI app to use your account?", CGPoint(x: c.minX, y: c.minY + 26), 26, .bold)
            let acct = CGRect(x: c.minX, y: c.minY + 82, width: c.width, height: 56)
            fillRound(acct, 12, col(0xFFFFFF, 0.05))
            avatar(p, CGPoint(x: acct.minX + 28, y: acct.midY), 14)
            text(p.email, CGPoint(x: acct.minX + 52, y: acct.minY + 9), 14, .semibold)
            text("Signed in · \(p.name) profile", CGPoint(x: acct.minX + 52, y: acct.minY + 30), 12.5, .regular, col(0xFFFFFF, 0.6))
            fillRound(CGRect(x: c.maxX - 200, y: c.minY + 160, width: 90, height: 38), 19, col(0xFFFFFF, 0.08))
            text("Cancel", CGPoint(x: c.maxX - 155, y: c.minY + 170), 14, .medium, col(0xFFFFFF, 0.8), center: true)
            fillRound(CGRect(x: c.maxX - 100, y: c.minY + 160, width: 100, height: 38), 19, col(0xD9D0FF))
            text("Allow", CGPoint(x: c.maxX - 50, y: c.minY + 170), 14, .semibold, col(0x120B33), center: true)
        case .approved:
            text("ElevenLabs", CGPoint(x: c.minX, y: c.minY), 15, .semibold, col(0xFFFFFF, 0.55))
            circle(CGPoint(x: c.minX + 24, y: c.minY + 70), 20, col(0x34D399, 0.2))
            text("✓", CGPoint(x: c.minX + 24, y: c.minY + 56), 22, .bold, col(0x34D399), center: true)
            text("Connected", CGPoint(x: c.minX + 58, y: c.minY + 54), 26, .bold)
            text("You can go back to AI app.", CGPoint(x: c.minX, y: c.minY + 108), 15, .regular, col(0xFFFFFF, 0.7))
            signedIn(p, CGPoint(x: c.minX, y: c.maxY - 26))
        case .launch:
            text("Product launch", CGPoint(x: c.minX, y: c.minY + 6), 30, .bold)
            for i in 0..<4 { fillRound(CGRect(x: c.minX, y: c.minY + 64 + CGFloat(i) * 26, width: c.width * [0.9, 0.75, 0.82, 0.5][i], height: 12), 6, col(0xFFFFFF, 0.08)) }
            signedIn(p, CGPoint(x: c.minX, y: c.maxY - 26))
        case .plan:
            text("Quarterly plan", CGPoint(x: c.minX, y: c.minY + 6), 30, .bold)
            for i in 0..<4 { fillRound(CGRect(x: c.minX, y: c.minY + 64 + CGFloat(i) * 26, width: c.width * [0.8, 0.9, 0.6, 0.7][i], height: 12), 6, col(0xFFFFFF, 0.08)) }
            signedIn(p, CGPoint(x: c.minX, y: c.maxY - 26))
        case .notSignedIn:
            text("ElevenLabs", CGPoint(x: c.minX, y: c.minY), 15, .semibold, col(0xFFFFFF, 0.55))
            text("Sign in", CGPoint(x: c.minX, y: c.minY + 26), 30, .bold)
            for i in 0..<2 { fillRound(CGRect(x: c.minX, y: c.minY + 86 + CGFloat(i) * 52, width: 320, height: 40), 10, col(0xFFFFFF, 0.06)) }
            text("Not signed in to ElevenLabs in this profile", CGPoint(x: c.minX, y: c.maxY - 26), 13, .regular, col(0xFFFFFF, 0.5))
        }
    }
}

func signedIn(_ p: Prof, _ at: CGPoint) {
    circle(CGPoint(x: at.x + 5, y: at.y + 9), 4, col(0x34D399))
    text("Signed in as \(p.email)", CGPoint(x: at.x + 16, y: at.y), 13, .regular, col(0xFFFFFF, 0.65))
}

func chatWindow(_ r: CGRect, _ messages: [(String, UInt32, String, String)]) {
    appWindow(r, "Team chat") { b in
        ctx.setFillColor(col(0x18191E).cgColor); ctx.fill(CGRect(x: b.minX, y: b.minY, width: 170, height: b.height))
        text("Channels", CGPoint(x: b.minX + 18, y: b.minY + 16), 12, .semibold, col(0xFFFFFF, 0.45))
        for (i, ch) in ["# general", "# voice-team", "# launches"].enumerated() {
            let y = b.minY + 42 + CGFloat(i) * 30
            if i == 1 { fillRound(CGRect(x: b.minX + 8, y: y - 5, width: 154, height: 26), 6, col(0x8A6CFF, 0.35)) }
            text(ch, CGPoint(x: b.minX + 18, y: y), 13.5, i == 1 ? .semibold : .regular, col(0xFFFFFF, i == 1 ? 1 : 0.7))
        }
        let m = CGRect(x: b.minX + 170, y: b.minY, width: b.width - 170, height: b.height)
        text("# voice-team", CGPoint(x: m.minX + 22, y: m.minY + 14), 15, .bold)
        ctx.setFillColor(col(0xFFFFFF, 0.08).cgColor); ctx.fill(CGRect(x: m.minX, y: m.minY + 44, width: m.width, height: 1))
        for (i, msg) in messages.enumerated() {
            let y = m.minY + 64 + CGFloat(i) * 78
            circle(CGPoint(x: m.minX + 38, y: y + 18), 17, col(msg.1))
            text(String(msg.0.prefix(1)), CGPoint(x: m.minX + 38, y: y + 7), 17, .semibold, col(0x121418), center: true)
            let w = text(msg.0, CGPoint(x: m.minX + 66, y: y), 14, .bold)
            text("10:4\(i + 1)", CGPoint(x: m.minX + 74 + w, y: y + 2), 12, .regular, col(0xFFFFFF, 0.45))
            text(msg.2, CGPoint(x: m.minX + 66, y: y + 21), 14, .regular, col(0xFFFFFF, 0.85))
            if !msg.3.isEmpty { text(msg.3, CGPoint(x: m.minX + 66, y: y + 42), 14, .medium, col(0x7FB2FF), underline: true) }
        }
    }
}

/// Where a chat message's link sits, for the cursor.
func chatLink(_ r: CGRect, _ index: Int) -> CGPoint { CGPoint(x: r.minX + 170 + 66 + 120, y: r.minY + 36 + 64 + CGFloat(index) * 78 + 50) }

func aiWindow(_ r: CGRect, connectPressed: Bool) {
    appWindow(r, "AI app") { b in
        ctx.setFillColor(col(0x18191E).cgColor); ctx.fill(CGRect(x: b.minX, y: b.minY, width: 160, height: b.height))
        for (i, s) in ["New chat", "Projects", "Connectors"].enumerated() {
            let y = b.minY + 22 + CGFloat(i) * 32
            if i == 2 { fillRound(CGRect(x: b.minX + 8, y: y - 6, width: 144, height: 28), 6, col(0xFFFFFF, 0.1)) }
            text(s, CGPoint(x: b.minX + 20, y: y), 13.5, i == 2 ? .semibold : .regular, col(0xFFFFFF, i == 2 ? 1 : 0.7))
        }
        let m = CGRect(x: b.minX + 160, y: b.minY, width: b.width - 160, height: b.height)
        text("Connectors", CGPoint(x: m.minX + 26, y: m.minY + 20), 22, .bold)
        text("Connect tools (MCP servers) so the assistant can use them.", CGPoint(x: m.minX + 26, y: m.minY + 54), 13, .regular, col(0xFFFFFF, 0.6))
        let rows: [(String, String, String)] = [("ElevenLabs", "Make voice-overs", "Connect"), ("Figma", "Read designs", "Connected"), ("Notion", "Search your notes", "Connect")]
        for (i, row) in rows.enumerated() {
            let rr = CGRect(x: m.minX + 26, y: m.minY + 90 + CGFloat(i) * 66, width: m.width - 52, height: 54)
            fillRound(rr, 10, col(0xFFFFFF, 0.05))
            fillRound(CGRect(x: rr.minX + 12, y: rr.minY + 11, width: 32, height: 32), 8, col(0xFFFFFF, 0.1))
            text(String(row.0.prefix(1)), CGPoint(x: rr.minX + 28, y: rr.minY + 17), 15, .bold, col(0xFFFFFF, 0.8), center: true)
            text(row.0, CGPoint(x: rr.minX + 56, y: rr.minY + 9), 14, .semibold)
            text(row.1, CGPoint(x: rr.minX + 56, y: rr.minY + 29), 12.5, .regular, col(0xFFFFFF, 0.55))
            let btn = CGRect(x: rr.maxX - 112, y: rr.minY + 12, width: 100, height: 30)
            if row.2 == "Connected" {
                text("Connected", CGPoint(x: btn.midX, y: btn.minY + 7), 13, .medium, col(0x34D399), center: true)
            } else {
                let pressed = connectPressed && i == 0
                fillRound(btn, 15, pressed ? col(0xB9A9FF) : col(0xD9D0FF))
                text(pressed ? "Opening…" : "Connect", CGPoint(x: btn.midX, y: btn.minY + 7), 13, .semibold, col(0x120B33), center: true)
            }
        }
    }
}
func aiConnectButton(_ r: CGRect) -> CGPoint { CGPoint(x: r.maxX - 26 - 62, y: r.minY + 36 + 90 + 27) }

func cursor(_ p: CGPoint, clickAt: Double?, _ t: Double) {
    if let c = clickAt, t >= c, t < c + 0.45 {
        let k = (t - c) / 0.45
        ctx.setStrokeColor(col(0xFFFFFF, CGFloat(0.8 * (1 - k))).cgColor); ctx.setLineWidth(2.5)
        let r = CGFloat(8 + 22 * k)
        ctx.strokeEllipse(in: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2))
    }
    let pts: [CGPoint] = [CGPoint(x: 0, y: 0), CGPoint(x: 0, y: 22), CGPoint(x: 6, y: 17), CGPoint(x: 10, y: 26), CGPoint(x: 14, y: 24), CGPoint(x: 10, y: 15.5), CGPoint(x: 17, y: 15.5)]
    let path = CGMutablePath(); path.addLines(between: pts.map { CGPoint(x: p.x + $0.x, y: p.y + $0.y) }); path.closeSubpath()
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: 2), blur: 4, color: col(0x000000, 0.4).cgColor)
    ctx.addPath(path); ctx.setFillColor(NSColor.black.cgColor); ctx.fillPath()
    ctx.restoreGState()
    ctx.addPath(path); ctx.setFillColor(NSColor.black.cgColor); ctx.setStrokeColor(NSColor.white.cgColor); ctx.setLineWidth(1.6)
    ctx.setLineJoin(.round); ctx.drawPath(using: .fillStroke)
}
func move(_ a: CGPoint, _ b: CGPoint, _ t: Double, _ t0: Double, _ t1: Double) -> CGPoint {
    let k = easeInOut((t - t0) / (t1 - t0))
    return CGPoint(x: lerp(Double(a.x), Double(b.x), k), y: lerp(Double(a.y), Double(b.y), k))
}

func caption(_ s: String, _ alpha: Double, sub: String? = nil) {
    group(alpha) {
        let font = NSFont.systemFont(ofSize: 25, weight: .semibold)
        let w = NSAttributedString(string: s, attributes: [.font: font]).size().width
        let h: CGFloat = sub == nil ? 56 : 82
        let r = CGRect(x: CGFloat(W) / 2 - w / 2 - 28, y: CGFloat(H) - 40 - h, width: w + 56, height: h)
        fillRound(r, 18, col(0x0C0C10, 0.82))
        strokeRound(r, 18, col(0xFFFFFF, 0.12))
        text(s, CGPoint(x: r.midX, y: r.minY + 13), 25, .semibold, .white, center: true)
        if let sub { text(sub, CGPoint(x: r.midX, y: r.minY + 48), 16, .regular, col(0xFFFFFF, 0.7), center: true) }
    }
}

/// A note that slides in from the right at `t0` and out at `t1`, its progress frames in between.
func note(_ frames: [CGImage], _ t: Double, _ t0: Double, _ t1: Double) {
    guard t >= t0 && t < t1 + 0.3 else { return }
    let inK = easeOut((t - t0) / 0.3), outK = easeOut((t - t1) / 0.3)
    let size = CGSize(width: 360, height: 87)
    let x = CGFloat(W) - size.width - 16 + CGFloat(1 - inK) * 380 + CGFloat(outK) * 380
    let idx = min(frames.count - 1, max(0, Int(Double(frames.count) * (t - t0) / (t1 - t0))))
    image(frames[idx], CGRect(x: x, y: 38, width: size.width, height: size.height), alpha: CGFloat(inK * (1 - outK)))
}

// MARK: Assets

let icon = load(iconPath)
func notes(_ n: String) -> [CGImage] { (0..<7).map { asset("note-\(n)-\($0).png") } }
let noteChat = notes("chat"), noteAI = notes("ai"), noteSaved = notes("saved")
let chooser0 = asset("chooser-0.png"), chooser1 = asset("chooser-1.png")
let switcher = asset("switcher-clear.png"), nudge = asset("nudge-clear.png")

// MARK: Scenes (start, end) in seconds

let scenes: [(Double, Double)] = [(0, 4), (4, 9.5), (9.5, 17.5), (17.5, 25), (25, 30.5), (30.5, 35), (35, 40), (40, 44)]
let total = 44.0
wiggleTimes = [9.5 + 1.85, 17.5 + 1.75, 25 + 3.25, 35 + 2.25]

func scene0(_ t: Double) {
    darkBackground()
    let k = easeOut(t / 0.7)
    let s = CGFloat(lerp(0.86, 1, k)) * 210
    image(icon, CGRect(x: 640 - s / 2, y: 255 - s / 2, width: s, height: s), alpha: CGFloat(k))
    group(clamp((t - 0.5) / 0.5)) {
        text("Octo", CGPoint(x: 640, y: 392), 64, .bold, .white, center: true)
        text("Every link opens in the right Chrome profile.", CGPoint(x: 640, y: 478), 27, .regular, col(0xFFFFFF, 0.78), center: true)
        text("A tiny, free Mac menu-bar app", CGPoint(x: 640, y: 522), 18, .regular, col(0xD9D0FF, 0.8), center: true)
    }
}

func scene1(_ t: Double) {
    darkBackground()
    group(clamp(t / 0.4)) { text("Your accounts live in different Chrome profiles", CGPoint(x: 640, y: 92), 32, .bold, .white, center: true) }
    let rows: [(Prof, String)] = [(work, "Claude · Docs · Team chat"), (studio, "ElevenLabs · Higgsfield"), (channel, "YouTube Studio · Figma")]
    for (i, row) in rows.enumerated() {
        let a = easeOut((t - 0.35 - Double(i) * 0.3) / 0.4)
        group(a) {
            let r = CGRect(x: 120 + CGFloat(1 - a) * -30, y: 180 + CGFloat(i) * 92, width: 470, height: 74)
            fillRound(r, 16, col(0xFFFFFF, 0.05)); strokeRound(r, 16, col(0xFFFFFF, 0.1))
            avatar(row.0, CGPoint(x: r.minX + 40, y: r.midY), 20)
            text(row.0.name, CGPoint(x: r.minX + 74, y: r.minY + 13), 19, .bold)
            text("\(row.0.email)  →  \(row.1)", CGPoint(x: r.minX + 74, y: r.minY + 41), 14, .regular, col(0xFFFFFF, 0.65))
        }
    }
    group(clamp((t - 2.4) / 0.45)) {
        browser(CGRect(x: 650, y: 170, width: 520, height: 300), work, "ElevenLabs", "elevenlabs.io/app/voice-lab", .signInWrong)
        text("…but every link opens in the profile you used last.", CGPoint(x: 640, y: 540), 27, .semibold, col(0xFF9B9B), center: true)
        text("Copy, switch profile, paste. Twenty times a day.", CGPoint(x: 640, y: 584), 19, .regular, col(0xFFFFFF, 0.65), center: true)
    }
}

func scene2(_ t: Double) {
    wallpaper()
    let chat = CGRect(x: 70, y: 74, width: 640, height: 400)
    group(clamp(t / 0.35)) { chatWindow(chat, [("Sam", 0xB98CF5, "New voice take is ready, have a listen:", "elevenlabs.io/app/voice-lab/take-12")]) }
    let brK = easeOut((t - 2.05) / 0.35)
    group(brK) {
        let r = CGRect(x: 420, y: 190 + CGFloat(1 - brK) * 20, width: 780, height: 480)
        browser(r, studio, "Voice library", "elevenlabs.io/app/voice-lab/take-12", .voice)
    }
    menuBar(t < 2.05 ? "Team chat" : "Google Chrome", 9.5 + t)
    note(noteChat, t, 1.95, 5.6)
    let link = chatLink(chat, 0)
    let p = t < 0.6 ? CGPoint(x: 980, y: 640) : move(CGPoint(x: 980, y: 640), link, t, 0.6, 1.6)
    if t < 2.4 { cursor(p, clickAt: 1.8, t) }
    caption("A teammate shares an ElevenLabs link in team chat", window(t, 0.3, 1.9))
    caption("Octo opens it in Studio, where you're signed in", window(t, 2.3, 7.7), sub: "and Octo gives a little wiggle in the menu bar")
}

func scene3(_ t: Double) {
    wallpaper()
    let ai = CGRect(x: 90, y: 80, width: 660, height: 380)
    group(clamp(t / 0.35)) { aiWindow(ai, connectPressed: t > 1.7) }
    let page: Page = t < 4.0 ? .authorize : .approved
    let brK = easeOut((t - 1.95) / 0.35)
    group(brK) { browser(CGRect(x: 470, y: 210 + CGFloat(1 - brK) * 20, width: 720, height: 450), studio, "Authorize", "elevenlabs.io/oauth/authorize", page) }
    menuBar(t < 1.95 ? "AI app" : "Google Chrome", 17.5 + t)
    note(noteAI, t, 1.85, 5.4)
    let btn = aiConnectButton(ai)
    var p = t < 0.5 ? CGPoint(x: 1000, y: 650) : move(CGPoint(x: 1000, y: 650), btn, t, 0.5, 1.5)
    if t > 2.6 { p = move(btn, CGPoint(x: 470 + 720 - 34 - 50, y: 210 + 36 + 62 + 160 + 19), t, 2.6, 3.5) }
    cursor(p, clickAt: t < 2.6 ? 1.7 : 3.75, t)
    caption("Connecting an MCP server or connector?", window(t, 0.3, 1.8))
    caption("The sign-in opens in Studio, already signed in", window(t, 2.1, 7.2), sub: "No signing out, no authorising the wrong account")
}

func scene4(_ t: Double) {
    wallpaper()
    let chat = CGRect(x: 70, y: 74, width: 640, height: 400)
    group(clamp(t / 0.35)) {
        chatWindow(chat, [("Sam", 0xB98CF5, "New voice take is ready, have a listen:", "elevenlabs.io/app/voice-lab/take-12"),
                          ("Maya", 0x5AA2F0, "We're live today, upvote please:", "producthunt.com/posts/our-launch")])
    }
    let brK = easeOut((t - 3.35) / 0.35)
    group(brK) { browser(CGRect(x: 420, y: 200, width: 780, height: 470), work, "Product launch", "producthunt.com/posts/our-launch", .launch) }
    menuBar(t < 3.35 ? "Team chat" : "Google Chrome", 25 + t)
    let chK = window(t, 1.2, 3.25, 0.25)
    group(chK) {
        ctx.setFillColor(col(0x000000, 0.35).cgColor); ctx.fill(CGRect(x: 0, y: 28, width: W, height: H - 28))
        image(t < 2.3 ? chooser0 : chooser1, CGRect(x: 640 - 187, y: 96, width: 374, height: 496))
    }
    note(noteSaved, t, 3.3, 5.4)
    let link = chatLink(chat, 1)
    let p = t < 0.2 ? CGPoint(x: 980, y: 660) : move(CGPoint(x: 980, y: 660), link, t, 0.2, 0.9)
    if t < 1.3 { cursor(p, clickAt: 1.0, t) }
    caption("A site Octo hasn't seen yet?", window(t, 0.15, 1.2))
    caption("It asks once, then remembers", window(t, 1.35, 5.4), sub: "Number keys or arrows to pick; \"Always open here\" saves a rule")
}

func scene5(_ t: Double) {
    wallpaper()
    let r = CGRect(x: 150, y: 120, width: 980, height: 560)
    group(clamp(t / 0.35)) {
        if t < 2.9 { browser(r, testing, "Bug tracker", "tracker.example.com", .launch) } else { browser(r, work, "Quarterly plan", "docs.example.com/plan", .plan) }
    }
    menuBar("Google Chrome", 30.5 + t)
    let kc = window(t, 0.25, 1.25, 0.2)
    group(kc) {
        for (i, k) in ["⌥", "⌘", "P"].enumerated() {
            let kr = CGRect(x: 640 - 120 + CGFloat(i) * 84, y: 300, width: 72, height: 72)
            fillRound(kr, 14, col(0x2A2C33)); strokeRound(kr, 14, col(0xFFFFFF, 0.25), 1.5)
            text(k, CGPoint(x: kr.midX, y: kr.minY + 18), 30, .semibold, .white, center: true)
        }
    }
    let sw = window(t, 1.05, 2.85, 0.25)
    group(sw) {
        ctx.setFillColor(col(0x000000, 0.4).cgColor); ctx.fill(CGRect(x: 0, y: 28, width: W, height: H - 28))
        image(switcher, CGRect(x: 640 - 350, y: 140, width: 700, height: 435))
    }
    caption("⌥⌘P jumps to any profile", window(t, 0.2, 4.4), sub: "Open profiles show their windows; the rest open a new one")
}

func scene6(_ t: Double) {
    wallpaper()
    let r = CGRect(x: 60, y: 110, width: 820, height: 560)
    let moved = t > 2.35
    group(clamp(t / 0.35)) {
        if moved { browser(r, studio, "Voice library", "elevenlabs.io/app/voice-lab", .voice) }
        else { browser(r, testing, "ElevenLabs", "elevenlabs.io/app/voice-lab", .notSignedIn) }
    }
    menuBar("Google Chrome", 35 + t)
    // the nudge (360×168) slides in at the top right
    let inK = easeOut((t - 0.6) / 0.3), outK = easeOut((t - 2.3) / 0.3)
    if t > 0.6 && t < 2.7 {
        let x = CGFloat(W) - 376 + CGFloat(1 - inK) * 380 + CGFloat(outK) * 380
        image(nudge, CGRect(x: x, y: 38, width: 360, height: 168), alpha: CGFloat(inK * (1 - outK)))
    }
    let moveBtn = CGPoint(x: CGFloat(W) - 376 + 58, y: 38 + 140)
    let p = t < 1.2 ? CGPoint(x: 760, y: 560) : move(CGPoint(x: 760, y: 560), moveBtn, t, 1.2, 2.0)
    if t < 3.0 { cursor(p, clickAt: 2.2, t) }
    caption("Opened it in the wrong profile?", window(t, 0.3, 2.2))
    caption("One click moves the tab to the right one", window(t, 2.4, 5.0))
}

func scene7(_ t: Double) {
    darkBackground()
    let k = easeOut(t / 0.6)
    image(icon, CGRect(x: 640 - 75, y: 150, width: 150, height: 150), alpha: CGFloat(k))
    group(clamp((t - 0.3) / 0.5)) {
        text("Octo", CGPoint(x: 640, y: 318), 54, .bold, .white, center: true)
        text("Free and open source", CGPoint(x: 640, y: 392), 26, .regular, col(0xFFFFFF, 0.8), center: true)
        let pill = CGRect(x: 640 - 210, y: 450, width: 420, height: 58)
        fillRound(pill, 29, col(0x8A6CFF, 0.22)); strokeRound(pill, 29, col(0xD9D0FF, 0.5), 1.5)
        text("github.com/Nucliyus/octo", CGPoint(x: 640, y: 464), 25, .semibold, col(0xD9D0FF), center: true)
        text("macOS 14+ · Apple silicon and Intel · Google Chrome", CGPoint(x: 640, y: 540), 17, .regular, col(0xFFFFFF, 0.55), center: true)
    }
}

let drawers: [(Double) -> Void] = [scene0, scene1, scene2, scene3, scene4, scene5, scene6, scene7]

// MARK: Render into ffmpeg

let ff = Process()
ff.executableURL = URL(fileURLWithPath: "/opt/homebrew/bin/ffmpeg")
ff.arguments = ["-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgba", "-s", "\(W)x\(H)", "-r", "30", "-i", "-",
                "-c:v", "libx264", "-preset", "slow", "-crf", "18", "-pix_fmt", "yuv420p", "-movflags", "+faststart", outPath]
let pipe = Pipe()
ff.standardInput = pipe
try ff.run()
let frames = Int(total * FPS)
for f in 0..<frames {
    let t = Double(f) / FPS
    ctx.setFillColor(NSColor.black.cgColor); ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))
    if let i = scenes.firstIndex(where: { t >= $0.0 && t < $0.1 }) {
        let (s, e) = scenes[i]
        drawers[i](t - s)
        let a = min(clamp((t - s) / 0.35), clamp((e - t) / 0.35))
        if a < 1 { ctx.setFillColor(col(0x000000, CGFloat(1 - a)).cgColor); ctx.fill(CGRect(x: 0, y: 0, width: W, height: H)) }
    }
    let data = Data(bytes: ctx.data!, count: W * H * 4)
    pipe.fileHandleForWriting.write(data)
}
try pipe.fileHandleForWriting.close()
ff.waitUntilExit()
print("wrote \(outPath): \(frames) frames, \(total) s")
