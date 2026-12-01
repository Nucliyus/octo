// Soft 3D "Octo" icons for Chrome Profiles, drawn the same way as KapiKat's tools/make_icon_soft.swift:
// a squishy toy-like octopus with a body gradient, inner shade, top rim light, glossy highlight,
// optional glow and profile-coloured arm tips.
// Usage: swift tools/make_icon.swift out.png <style>
// Styles: frosted, frostedtips, jelly, nighttips, sky, skywhite, toy, clay, mesh
import AppKit

let args = CommandLine.arguments
let out = args.count > 1 ? args[1] : "octo.png"
let styleName = args.count > 2 ? args[2] : "frosted"
let N = 1024

func hex(_ s: String, _ a: CGFloat = 1) -> CGColor {
    let v = Int(s, radix: 16) ?? 0
    return CGColor(srgbRed: CGFloat((v >> 16) & 255) / 255, green: CGFloat((v >> 8) & 255) / 255,
                   blue: CGFloat(v & 255) / 255, alpha: a)
}
let srgb = CGColorSpace(name: CGColorSpace.sRGB)!
func gradient(_ colors: [CGColor], _ locs: [CGFloat]? = nil) -> CGGradient {
    CGGradient(colorsSpace: srgb, colors: colors as CFArray, locations: locs)!
}

enum Background { case linear(String, String), solid(String), mesh(String, [String]) }
enum Eyes { case glossy, pill(String), deboss(String) }
struct Style {
    var bg: Background
    var top: String, bottom: String
    var innerShade = "000000"
    var shadeAlpha: CGFloat = 0.22
    var rim: CGFloat = 0.55
    var gloss: CGFloat = 0.55
    var eyes: Eyes = .glossy
    var smile = true
    var blush = true
    var glow: String? = nil
    var tips = false              // arm tips in profile colours
    var tipAlpha: CGFloat = 1
    var tipRadius: CGFloat = 120
    var jellyCore: String? = nil
    var bodyAlpha: CGFloat = 1
}
let tipColours = ["FF6F9C", "33D6A6", "FFB23E", "4FA3FF"]

let styles: [String: Style] = [
    "frosted": Style(bg: .linear("161424", "07070B"), top: "D9D0FF", bottom: "7E66FF", innerShade: "2E1A8A", rim: 0.8, gloss: 0.7,
                     eyes: .pill("FFFFFF"), smile: false, blush: false, glow: "8A6CFF", bodyAlpha: 0.93),
    "frostedtips": Style(bg: .linear("161424", "07070B"), top: "D9D0FF", bottom: "7E66FF", innerShade: "2E1A8A", rim: 0.8, gloss: 0.7,
                         eyes: .pill("FFFFFF"), smile: false, blush: false, glow: "8A6CFF", tips: true, bodyAlpha: 0.93),
    "frostedhint": Style(bg: .linear("161424", "07070B"), top: "D9D0FF", bottom: "7E66FF", innerShade: "2E1A8A", rim: 0.8, gloss: 0.7,
                         eyes: .pill("FFFFFF"), smile: false, blush: false, glow: "8A6CFF", tips: true, tipAlpha: 0.55, tipRadius: 96, bodyAlpha: 0.93),
    "jelly": Style(bg: .linear("16121F", "08060C"), top: "C68BFF", bottom: "8A3DF2", innerShade: "3B0A7A", rim: 0.75, gloss: 0.75,
                   eyes: .pill("FFFFFF"), smile: false, blush: false, glow: "A35BFF", jellyCore: "FF8FB8", bodyAlpha: 0.95),
    "nighttips": Style(bg: .linear("232A5C", "0E1230"), top: "C9C0FF", bottom: "8C7BF5", innerShade: "2A1E7A", rim: 0.7, gloss: 0.6,
                       eyes: .pill("16163A"), smile: false, blush: false, tips: true),
    "sky": Style(bg: .linear("26CBFF", "0A63FF"), top: "FFB3C8", bottom: "FF6F9C", innerShade: "B0275A"),
    "skywhite": Style(bg: .linear("26CBFF", "0A63FF"), top: "FFFFFF", bottom: "E4E1EE", innerShade: "6B6290", shadeAlpha: 0.18),
    "toy": Style(bg: .solid("F4F1EA"), top: "C9B8FF", bottom: "8F78F0", innerShade: "4C2EB0", eyes: .pill("17171A"), smile: true, blush: false, tips: true),
    "clay": Style(bg: .linear("E9E8EC", "CFCED6"), top: "FBFBFD", bottom: "DCDBE3", innerShade: "6E6A80", shadeAlpha: 0.2,
                  gloss: 0.35, eyes: .deboss("C9C7D2"), smile: false, blush: false),
    "mesh": Style(bg: .mesh("8A6CFF", ["B9A6FF", "FF8FB8", "6FD6FF", "FFC27A"]), top: "FFFFFF", bottom: "F2EEF8",
                  innerShade: "6A4C9A", shadeAlpha: 0.16, eyes: .pill("7E66FF"), smile: false, blush: false),
]
guard let style = styles[styleName] else { print("unknown style \(styleName)"); exit(2) }

// Octopus geometry (y up): one smooth bell-shaped body, lifted a little to sit in the middle of the tile.
let armWidth: CGFloat = 92
let place = CGAffineTransform(translationX: 0, y: 34)
func body() -> CGPath {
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
func arms() -> CGPath {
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
let tipPoints = [CGPoint(x: 300, y: 186), CGPoint(x: 422, y: 186), CGPoint(x: 602, y: 186), CGPoint(x: 724, y: 186)]

func drawOcto(_ ctx: CGContext, extra: CGFloat = 0) {
    ctx.saveGState()
    ctx.concatenate(place)
    ctx.addPath(body()); ctx.fillPath()
    if extra > 0 { ctx.addPath(body()); ctx.setLineWidth(extra * 2); ctx.setLineJoin(.round); ctx.strokePath() }
    ctx.addPath(arms())
    ctx.setLineWidth(armWidth + extra * 2)
    ctx.setLineCap(.round); ctx.setLineJoin(.round)
    ctx.strokePath()
    ctx.restoreGState()
}
func rgbaContext() -> CGContext {
    CGContext(data: nil, width: N, height: N, bitsPerComponent: 8, bytesPerRow: 0, space: srgb,
              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
}
func octoMask() -> CGImage {
    let c = CGContext(data: nil, width: N, height: N, bitsPerComponent: 8, bytesPerRow: 0,
                      space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)!
    c.setFillColor(gray: 1, alpha: 1); c.setStrokeColor(gray: 1, alpha: 1)
    drawOcto(c)
    return c.makeImage()!
}
func octoSolid(_ color: CGColor, extra: CGFloat = 0) -> CGImage {
    let c = rgbaContext()
    c.setFillColor(color); c.setStrokeColor(color)
    drawOcto(c, extra: extra)
    return c.makeImage()!
}
func outsideOcto() -> CGImage {
    let c = rgbaContext()
    c.setFillColor(hex("000000")); c.fill(CGRect(x: -200, y: -200, width: N + 400, height: N + 400))
    c.setBlendMode(.clear); c.setFillColor(hex("000000")); c.setStrokeColor(hex("000000"))
    drawOcto(c)
    return c.makeImage()!
}
let full = CGRect(x: 0, y: 0, width: N, height: N)
let mask = octoMask()

// Tile: drop shadow, background, soft top sheen.
let base = rgbaContext()
let squircle = CGPath(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824), cornerWidth: 186, cornerHeight: 186, transform: nil)
base.saveGState()
base.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: hex("000000", 0.30))
base.addPath(squircle); base.setFillColor(hex("000000")); base.fillPath()
base.restoreGState()
base.saveGState()
base.addPath(squircle); base.clip()
switch style.bg {
case .linear(let a, let b):
    base.drawLinearGradient(gradient([hex(a), hex(b)]), start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 100), options: [])
case .solid(let a):
    base.setFillColor(hex(a)); base.fill(full)
case .mesh(let b, let blobs):
    base.setFillColor(hex(b)); base.fill(full)
    let spots: [(CGFloat, CGFloat, CGFloat)] = [(260, 820, 520), (820, 860, 460), (380, 200, 520), (800, 260, 480)]
    for (i, s) in spots.enumerated() {
        let c = hex(blobs[i % blobs.count])
        base.drawRadialGradient(gradient([c, c.copy(alpha: 0)!]), startCenter: CGPoint(x: s.0, y: s.1), startRadius: 0,
                                endCenter: CGPoint(x: s.0, y: s.1), endRadius: s.2, options: [])
    }
}
base.drawLinearGradient(gradient([hex("FFFFFF", 0.16), hex("FFFFFF", 0)]), start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 640), options: [])
base.restoreGState()

// The octopus layer.
let cg = rgbaContext()
if let glow = style.glow {
    cg.saveGState()
    cg.setShadow(offset: .zero, blur: 90, color: hex(glow, 0.9))
    cg.draw(octoSolid(hex(glow, 0.9)), in: full)
    cg.restoreGState()
}
cg.saveGState()
cg.setShadow(offset: CGSize(width: 0, height: -26), blur: 46, color: hex("000000", 0.28))
cg.draw(octoSolid(hex(style.bottom)), in: full)
cg.restoreGState()

cg.saveGState()
cg.clip(to: full, mask: mask)
cg.setAlpha(style.bodyAlpha)
let topPt = CGPoint(x: 512, y: 850).applying(place), botPt = CGPoint(x: 512, y: 150).applying(place)
cg.drawLinearGradient(gradient([hex(style.top), hex(style.bottom)]), start: topPt, end: botPt,
                      options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
cg.setAlpha(1)
if let core = style.jellyCore {
    let c = CGPoint(x: 512, y: 560).applying(place)
    cg.drawRadialGradient(gradient([hex(core, 0.8), hex(core, 0)]), startCenter: c, startRadius: 0, endCenter: c, endRadius: 220, options: [])
}
if style.tips {
    for (i, t) in tipPoints.enumerated() {
        let c = t.applying(place)
        let col = tipColours[i]
        let a = style.tipAlpha
        cg.drawRadialGradient(gradient([hex(col, a), hex(col, a * 0.95), hex(col, 0)], [0, 0.55, 1]), startCenter: c, startRadius: 0,
                              endCenter: c, endRadius: style.tipRadius, options: [])
    }
}
let outside = outsideOcto()
if style.shadeAlpha > 0 {
    cg.saveGState()
    cg.setShadow(offset: CGSize(width: 0, height: 34), blur: 70, color: hex(style.innerShade, style.shadeAlpha * 2))
    cg.draw(outside, in: full)
    cg.restoreGState()
}
if style.rim > 0 {
    cg.saveGState()
    cg.setShadow(offset: CGSize(width: 0, height: -22), blur: 34, color: hex("FFFFFF", style.rim))
    cg.draw(outside, in: full)
    cg.restoreGState()
}
cg.saveGState()
cg.setBlendMode(.destinationOut)
cg.draw(outside, in: full)
cg.restoreGState()
if style.gloss > 0 {
    let c = CGPoint(x: 404, y: 742).applying(place)
    cg.saveGState()
    cg.translateBy(x: c.x, y: c.y); cg.scaleBy(x: 1.6, y: 1); cg.translateBy(x: -c.x, y: -c.y)
    cg.drawRadialGradient(gradient([hex("FFFFFF", style.gloss), hex("FFFFFF", 0)]), startCenter: c, startRadius: 0,
                          endCenter: c, endRadius: 110, options: [])
    cg.restoreGState()
}
cg.restoreGState()

// Face.
cg.saveGState()
cg.concatenate(place)
let eyeL = CGPoint(x: 442, y: 618), eyeR = CGPoint(x: 582, y: 618)
switch style.eyes {
case .glossy:
    for e in [eyeL, eyeR] {
        let r = CGRect(x: e.x - 36, y: e.y - 46, width: 72, height: 92)
        cg.saveGState()
        cg.addEllipse(in: r); cg.clip()
        cg.drawRadialGradient(gradient([hex("4A4A52"), hex("0B0B0F")]), startCenter: CGPoint(x: e.x - 12, y: e.y + 22), startRadius: 0,
                              endCenter: CGPoint(x: e.x, y: e.y), endRadius: 62, options: [.drawsAfterEndLocation])
        cg.restoreGState()
        cg.setFillColor(hex("FFFFFF", 0.95))
        cg.fillEllipse(in: CGRect(x: e.x + 4, y: e.y + 12, width: 23, height: 23))
        cg.setFillColor(hex("FFFFFF", 0.6))
        cg.fillEllipse(in: CGRect(x: e.x - 16, y: e.y - 25, width: 10, height: 10))
    }
case .pill(let color):
    for e in [eyeL, eyeR] {
        let r = CGRect(x: e.x - 20, y: e.y - 46, width: 40, height: 92)
        cg.addPath(CGPath(roundedRect: r, cornerWidth: 20, cornerHeight: 20, transform: nil))
        cg.setFillColor(hex(color)); cg.fillPath()
    }
case .deboss(let color):
    for e in [eyeL, eyeR] {
        let r = CGRect(x: e.x - 20, y: e.y - 46, width: 40, height: 92)
        let p = CGPath(roundedRect: r, cornerWidth: 20, cornerHeight: 20, transform: nil)
        cg.addPath(p); cg.setFillColor(hex(color)); cg.fillPath()
        cg.saveGState()
        cg.addPath(p); cg.clip()
        cg.setShadow(offset: CGSize(width: 0, height: -8), blur: 10, color: hex("000000", 0.35))
        let ring = CGMutablePath(); ring.addRect(r.insetBy(dx: -40, dy: -40)); ring.addPath(p)
        cg.addPath(ring); cg.setFillColor(hex(color)); cg.fillPath(using: .evenOdd)
        cg.restoreGState()
    }
}
if style.blush {
    for c in [CGPoint(x: 366, y: 548), CGPoint(x: 658, y: 548)] {
        cg.saveGState()
        cg.translateBy(x: c.x, y: c.y); cg.scaleBy(x: 1.6, y: 1); cg.translateBy(x: -c.x, y: -c.y)
        cg.drawRadialGradient(gradient([hex("FF6F91", 0.45), hex("FF6F91", 0)]), startCenter: c, startRadius: 0,
                              endCenter: c, endRadius: 38, options: [])
        cg.restoreGState()
    }
}
if style.smile {
    cg.setStrokeColor(hex("2A2240", 0.85)); cg.setLineWidth(11); cg.setLineCap(.round)
    cg.addArc(center: CGPoint(x: 512, y: 572), radius: 24, startAngle: .pi * 1.2, endAngle: .pi * 1.8, clockwise: false)
    cg.strokePath()
}
cg.restoreGState()

// Composite and save.
let layer = cg.makeImage()!
base.saveGState()
base.addPath(squircle); base.clip()
base.draw(layer, in: full)
base.restoreGState()
let rep = NSBitmapImageRep(cgImage: base.makeImage()!)
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
