import AppKit
import SwiftUI

// Octo' look, from KapiKat's Theme.swift: calm charcoal over real window glass, hairline
// borders, quiet grey labels, pill buttons, and one accent taken from the icon (Octo's frosted lavender).

enum Theme {
    static let glassTint = Color(hex: 0x15171B, alpha: 0.84)
    static let rail = Color(hex: 0x15171B, alpha: 0.35)
    static let card = Color.white.opacity(0.045)
    static let cardHover = Color.white.opacity(0.075)
    static let hairline = Color(hex: 0xDBDEE3, alpha: 0.14)
    static let hairlineStrong = Color(hex: 0xDBDEE3, alpha: 0.22)
    static let text = Color(hex: 0xF2F3F5)
    static let secondary = Color(hex: 0xDBDEE3, alpha: 0.65)
    static let tertiary = Color(hex: 0x8B92A0)
    static let accent = Color(hex: 0x8A6CFF)
    static let accentLight = Color(hex: 0xD9D0FF)
    static let accentInk = Color(hex: 0x120B33)
    static let selection = Color(hex: 0x8A6CFF, alpha: 0.20)
    static let ok = Color(hex: 0x34D399)
    static let warn = Color(hex: 0xFFB454)
    static let danger = Color(hex: 0xFF8A8A)
    static let nsAccentLight = NSColor(hex: 0xD9D0FF)
    static let dark = NSAppearance(named: .darkAqua)
    static let profileSwatches: [UInt32] = [0xE5739B, 0x3DD6A8, 0xE8A23A, 0x5AA2F0, 0xB98CF5, 0xE2764A, 0x8BC34A, 0x9A9890]
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(.sRGB, red: Double((hex >> 16) & 255) / 255, green: Double((hex >> 8) & 255) / 255,
                  blue: Double(hex & 255) / 255, opacity: alpha)
    }
}

extension NSColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(srgbRed: CGFloat((hex >> 16) & 255) / 255, green: CGFloat((hex >> 8) & 255) / 255,
                  blue: CGFloat(hex & 255) / 255, alpha: alpha)
    }
}

/// Real window glass behind SwiftUI content: the desktop shows through, blurred.
@MainActor
func glassContent<V: View>(_ view: V, size: NSSize, radius: CGFloat) -> NSView {
    let fx = NSVisualEffectView(frame: NSRect(origin: .zero, size: size))
    fx.material = .hudWindow
    fx.blendingMode = .behindWindow
    fx.state = .active
    fx.appearance = Theme.dark
    if radius > 0 { fx.maskImage = roundedMask(radius) }
    let host = NSHostingView(rootView: view.environment(\.colorScheme, .dark))
    host.frame = fx.bounds
    host.autoresizingMask = [.width, .height]
    fx.addSubview(host)
    return fx
}

func roundedMask(_ r: CGFloat) -> NSImage {
    let img = NSImage(size: NSSize(width: r * 2 + 1, height: r * 2 + 1), flipped: false) { rect in
        NSColor.black.setFill()
        NSBezierPath(roundedRect: rect, xRadius: r, yRadius: r).fill()
        return true
    }
    img.capInsets = NSEdgeInsets(top: r, left: r, bottom: r, right: r)
    img.resizingMode = .stretch
    return img
}

// MARK: Small shared pieces

/// A profile as a coloured circle with its initial, the same on every screen.
struct Avatar: View {
    let profile: ChromeProfile
    var size: CGFloat = 28
    var body: some View {
        Circle().fill(Color(nsColor: profile.color))
            .frame(width: size, height: size)
            .overlay(Text(profile.initial).font(.system(size: size * 0.43, weight: .semibold)).foregroundStyle(Color(hex: 0x121418)))
    }
}

struct Keycap: View {
    let key: String
    var body: some View {
        Text(key).font(.system(size: 11, weight: .medium)).foregroundStyle(Theme.secondary)
            .padding(.horizontal, 5).frame(minWidth: 18, minHeight: 18)
            .background(RoundedRectangle(cornerRadius: 5).fill(Color.white.opacity(0.06)))
            .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(Theme.hairlineStrong, lineWidth: 0.5))
    }
}

/// A row of key hints at the bottom of a panel: "↩ Open · 1–9 Pick · esc Close".
struct KeyHints: View {
    let hints: [(String, String)]
    var body: some View {
        HStack(spacing: 14) {
            ForEach(Array(hints.enumerated()), id: \.offset) { _, h in
                HStack(spacing: 5) { Keycap(key: h.0); Text(h.1).font(.system(size: 11)).foregroundStyle(Theme.tertiary) }
            }
            Spacer(minLength: 0)
        }
    }
}

struct PillButtonStyle: ButtonStyle {
    var primary = false
    var danger = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: primary ? .semibold : .medium))
            .foregroundStyle(primary ? Theme.accentInk : (danger ? Theme.danger : Theme.text))
            .padding(.horizontal, 13).frame(height: 28)
            .background(Capsule().fill(primary ? Theme.accentLight : Color.white.opacity(configuration.isPressed ? 0.10 : 0.0)))
            .overlay(Capsule().strokeBorder(primary ? Color.clear : (danger ? Theme.danger.opacity(0.5) : Theme.hairlineStrong), lineWidth: 1))
            .opacity(configuration.isPressed ? 0.85 : 1)
            .contentShape(Capsule())
    }
}

extension View {
    func pill(primary: Bool = false, danger: Bool = false) -> some View { buttonStyle(PillButtonStyle(primary: primary, danger: danger)) }
    /// Glass card: a whisper of white with a hairline.
    func card(radius: CGFloat = 14) -> some View {
        background(RoundedRectangle(cornerRadius: radius).fill(Theme.card))
            .overlay(RoundedRectangle(cornerRadius: radius).strokeBorder(Theme.hairline, lineWidth: 1))
    }
}

/// The search field used by the chooser and the switcher.
struct SearchField: View {
    let placeholder: String
    @Binding var text: String
    var big = false
    var focused: FocusState<Bool>.Binding
    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").font(.system(size: big ? 16 : 13)).foregroundStyle(Theme.tertiary)
            TextField("", text: $text, prompt: Text(placeholder).foregroundStyle(Theme.tertiary))
                .textFieldStyle(.plain).font(.system(size: big ? 17 : 13)).foregroundStyle(Theme.text)
                .focused(focused)
        }
        .padding(.horizontal, 12).frame(height: big ? 48 : 36)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.06)))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.accent.opacity(0.7), lineWidth: 1))
    }
}

/// Lays children out in rows, wrapping to the next line (profile chips).
struct Flow: Layout {
    var spacing: CGFloat = 8
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 600
        var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0
        for s in subviews {
            let sz = s.sizeThatFits(.unspecified)
            if x > 0 && x + sz.width > width { x = 0; y += row + spacing; row = 0 }
            x += sz.width + spacing; row = max(row, sz.height)
        }
        return CGSize(width: width, height: y + row)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, row: CGFloat = 0
        for s in subviews {
            let sz = s.sizeThatFits(.unspecified)
            if x > bounds.minX && x + sz.width > bounds.maxX { x = bounds.minX; y += row + spacing; row = 0 }
            s.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(sz))
            x += sz.width + spacing; row = max(row, sz.height)
        }
    }
}

/// Octo as a SwiftUI image (awake or asleep), for empty states and the progress bar.
struct OctoMark: View {
    var size: CGFloat = 56
    var color: NSColor = Theme.nsAccentLight
    var sleepy = false
    var body: some View {
        Image(nsImage: Octo.image(size: size, color: color, sleepy: sleepy)).frame(width: size, height: size)
    }
}

/// "No rules yet": a sleepy Octo with a line under it.
struct SleepyEmpty: View {
    let title: String
    let line: String
    var body: some View {
        VStack(spacing: 8) {
            ZStack(alignment: .topTrailing) {
                OctoMark(size: 56, color: Theme.nsAccentLight.withAlphaComponent(0.85), sleepy: true)
                Text("z").font(.system(size: 15, weight: .heavy)).foregroundStyle(Theme.accentLight.opacity(0.8)).offset(x: 12, y: -6)
            }
            Text(title).font(.system(size: 13, weight: .medium)).foregroundStyle(Theme.text)
            Text(line).font(.system(size: 12)).foregroundStyle(Theme.secondary).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 22)
    }
}
