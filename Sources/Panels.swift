import AppKit
import SwiftUI

// Floating panels on real glass: the link note, the wrong-profile note, the chooser and the ⌥⌘P switcher.
// They don't activate the app, so Chrome stays the app in front.

final class FloatPanel: NSPanel {
    var keyable = false
    override var canBecomeKey: Bool { keyable }
    override var canBecomeMain: Bool { false }
}

@MainActor
func makePanel<V: View>(_ view: V, keyable: Bool, radius: CGFloat) -> FloatPanel {
    let p = FloatPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    p.keyable = keyable
    p.isFloatingPanel = true
    p.level = .statusBar
    p.backgroundColor = .clear
    p.isOpaque = false
    p.hasShadow = true
    p.hidesOnDeactivate = false
    p.isReleasedWhenClosed = false
    p.appearance = Theme.dark
    p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
    let size = NSHostingView(rootView: view).fittingSize
    p.contentView = glassContent(view, size: size, radius: radius)
    p.setContentSize(size)
    return p
}

@MainActor
func activeScreen() -> NSScreen {
    let m = NSEvent.mouseLocation
    return NSScreen.screens.first { NSMouseInRect(m, $0.frame, false) } ?? NSScreen.main ?? NSScreen.screens[0]
}

extension View {
    func panelChrome(radius: CGFloat) -> some View {
        background(Theme.glassTint)
            .overlay(RoundedRectangle(cornerRadius: radius).strokeBorder(
                LinearGradient(colors: [Color.white.opacity(0.22), Color.white.opacity(0.06)], startPoint: .top, endPoint: .bottom), lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: radius))
    }
}

// MARK: Corner notes (slide in from the right, slide out to the right)

@MainActor
final class NoteModel: ObservableObject {
    @Published var progress: CGFloat = 0.12   // KapiKat: a visible start, then 0.12 + 0.88·t^2.2
    @Published var hovering = false
}

@MainActor
enum Toast {
    private static var panel: FloatPanel?
    private static var task: Task<Void, Never>?

    /// Shows a note in the top-right corner. With a model, its progress bar runs for `seconds` (paused on hover);
    /// without one it stays for `seconds`.
    static func show<V: View>(_ view: V, seconds: Double, model: NoteModel? = nil) {
        hide(animated: false)
        let p = makePanel(view.frame(width: 360).panelChrome(radius: 16), keyable: false, radius: 16)
        let s = activeScreen().visibleFrame
        let end = NSPoint(x: s.maxX - p.frame.width - 12, y: s.maxY - p.frame.height - 8)
        p.setFrameOrigin(NSPoint(x: s.maxX + 8, y: end.y))
        p.alphaValue = 0
        p.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { c in
            c.duration = 0.28
            c.timingFunction = CAMediaTimingFunction(name: .easeOut)
            p.animator().setFrameOrigin(end)
            p.animator().alphaValue = 1
        }
        panel = p
        task = Task { @MainActor in
            var elapsed = 0.0
            let step = 1.0 / 60
            while elapsed < seconds {
                try? await Task.sleep(for: .milliseconds(16))
                if Task.isCancelled { return }
                if model?.hovering == true { continue }   // hovering holds the note
                elapsed += step
                if let model {
                    let t = min(1, elapsed / seconds)
                    model.progress = 0.12 + 0.88 * CGFloat(pow(t, 2.2))
                }
            }
            hide(animated: true)
        }
    }

    static func hide(animated: Bool = true) {
        task?.cancel(); task = nil
        guard let p = panel else { return }
        panel = nil
        guard animated else { p.orderOut(nil); return }
        let s = activeScreen().visibleFrame
        NSAnimationContext.runAnimationGroup({ c in
            c.duration = 0.24
            c.timingFunction = CAMediaTimingFunction(name: .easeIn)
            p.animator().setFrameOrigin(NSPoint(x: s.maxX + 8, y: p.frame.origin.y))
            p.animator().alphaValue = 0
        }, completionHandler: { p.orderOut(nil) })
    }
}

/// KapiKat's progress bar: fills left→right with an accent comet trail, a small halo at the tip that grows
/// with progress, and a tiny Octo riding the tip with a little hop.
struct RideBar: View {
    @ObservedObject var model: NoteModel
    var body: some View {
        GeometryReader { g in
            let w = g.size.width * model.progress
            ZStack(alignment: .bottomLeading) {
                Rectangle().fill(Color.white.opacity(0.06)).frame(height: 3)
                Rectangle()
                    .fill(LinearGradient(colors: [Theme.accent.opacity(0.18), Theme.accent.opacity(0.55), Theme.accentLight],
                                         startPoint: .leading, endPoint: .trailing))
                    .frame(width: w, height: 3)
                Circle().fill(Theme.accentLight).frame(width: 4, height: 4).blur(radius: 2)
                    .opacity(Double(model.progress)).offset(x: max(0, w - 3), y: 0.5)
                OctoMark(size: 12, color: Theme.nsAccentLight)
                    .offset(x: max(0, w - 7), y: -4 - hop)
                    .opacity(model.hovering ? 0 : 1)
            }
        }
        .frame(height: 18)
    }
    private var hop: CGFloat {   // speeds up as the bar fills, like KapiKat's cat
        let phase = Double(model.progress) * (8 + 16 * Double(model.progress)) * 2.2
        return CGFloat(abs(sin(phase))) * 3
    }
}

struct RoutedNote: View {
    let headline: String
    let profile: ChromeProfile
    let footnote: String
    var change: (() -> Void)?
    @ObservedObject var model: NoteModel
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Avatar(profile: profile, size: 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text(headline).font(.system(size: 12)).foregroundStyle(Theme.secondary)
                    Text(profile.display).font(.system(size: 14, weight: .medium)).foregroundStyle(Theme.text).lineLimit(1)
                    Text(footnote).font(.system(size: 12)).foregroundStyle(Theme.tertiary).lineLimit(1)
                }
                Spacer(minLength: 4)
                if let change { Button("Change", action: change).pill() }
            }
            .padding(.horizontal, 14).padding(.top, 14).padding(.bottom, 4)
            RideBar(model: model)
        }
        .onHover { model.hovering = $0 }
    }
}

struct NudgeNote: View {
    let site: String
    let here: ChromeProfile?
    let hereLabel: String
    let there: ChromeProfile
    let move: () -> Void
    let keep: () -> Void
    let quiet: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: "arrow.left.arrow.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.warn)
                    .frame(width: 28, height: 28).background(Circle().fill(Theme.warn.opacity(0.15)))
                Text("This tab lives in another profile").font(.system(size: 14, weight: .semibold)).foregroundStyle(Theme.text)
            }
            HStack(spacing: 10) {
                side(title: "You're in", avatar: here, name: hereLabel)
                Image(systemName: "arrow.right").font(.system(size: 12)).foregroundStyle(Theme.tertiary)
                side(title: "\(site) opens in", avatar: there, name: there.display)
            }
            .padding(10).frame(maxWidth: .infinity, alignment: .leading).card(radius: 12)
            HStack(spacing: 8) {
                Button("Move tab", action: move).pill(primary: true)
                Button("Keep here", action: keep).pill()
                Spacer()
                Button("Don't ask again", action: quiet).buttonStyle(.plain)
                    .font(.system(size: 12)).foregroundStyle(Theme.secondary).fixedSize()
                    .help("Never show this note for \(site)")
            }
        }
        .padding(16)
    }
    private func side(title: String, avatar: ChromeProfile?, name: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.system(size: 11)).foregroundStyle(Theme.tertiary).lineLimit(1)
            HStack(spacing: 6) {
                if let avatar { Avatar(profile: avatar, size: 18) }
                Text(name).font(.system(size: 12, weight: .medium)).foregroundStyle(Theme.text).lineLimit(1)
            }
        }
    }
}

// MARK: Chooser and switcher

@MainActor
final class PickModel: ObservableObject {
    @Published var query = "" { didSet { selection = 0 } }
    @Published var selection = 0
    @Published var remember = true
    let all: [ChromeProfile]
    init(_ all: [ChromeProfile]) { self.all = all }

    /// Open profiles first, then the rest; hidden ones only turn up when you search.
    var items: [ChromeProfile] {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return all.filter { !$0.hidden } }
        return all.filter { $0.label.localizedCaseInsensitiveContains(q) || $0.detail.localizedCaseInsensitiveContains(q) }
    }
    var openCount: Int { items.filter { $0.windows > 0 }.count }
}

struct ChooserView: View {
    @ObservedObject var model: PickModel
    let site: String
    let source: String?
    let title: String
    let pick: (ChromeProfile) -> Void
    @FocusState private var focused: Bool

    var body: some View {
        let items = model.items
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Image(systemName: "link").font(.system(size: 14, weight: .medium)).foregroundStyle(Theme.text)
                    .frame(width: 36, height: 36).card(radius: 10)
                VStack(alignment: .leading, spacing: 2) {
                    Text(site).font(.system(size: 16, weight: .semibold)).foregroundStyle(Theme.text).lineLimit(1)
                    Text((source.map { "From \($0) · " } ?? "") + title).font(.system(size: 12)).foregroundStyle(Theme.secondary).lineLimit(1)
                }
            }
            SearchField(placeholder: "Search \(model.all.count) profiles", text: $model.query, focused: $focused)
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 2) {
                        section("Open now", from: 0, items: Array(items.prefix(model.openCount)))
                        section(model.openCount > 0 ? "Others" : "Profiles", from: model.openCount, items: Array(items.dropFirst(model.openCount)))
                        if items.isEmpty {
                            Text("No profile matches").font(.system(size: 12)).foregroundStyle(Theme.secondary).padding(8)
                        }
                    }
                }
                .frame(height: min(CGFloat(items.count) * 46 + 48, 380))
                .onChange(of: model.selection) { _, s in proxy.scrollTo(s) }
            }
            Toggle(isOn: $model.remember) {
                Text("Always open \(site) in this profile").font(.system(size: 13)).foregroundStyle(Theme.text)
            }
            .toggleStyle(.checkbox).tint(Theme.accent)
            Divider().overlay(Theme.hairline)
            KeyHints(hints: [("↩", "Open"), ("1–9", "Pick"), ("↑↓", "Move"), ("esc", "Chrome as usual")])
        }
        .padding(18)
        .frame(width: 440)
        .panelChrome(radius: 18)
        .onAppear { later(0.05) { focused = true } }
    }

    @ViewBuilder
    private func section(_ title: String, from start: Int, items: [ChromeProfile]) -> some View {
        if !items.isEmpty {
            Text(title).font(.system(size: 11, weight: .medium)).foregroundStyle(Theme.tertiary).padding(.horizontal, 8).padding(.top, 4)
            ForEach(Array(items.enumerated()), id: \.element.id) { i, p in
                ProfileRow(profile: p, index: start + i, selected: start + i == model.selection, showKey: model.query.isEmpty,
                           sub: p.windows > 0 ? "\(p.windows) window\(p.windows == 1 ? "" : "s") open" : (p.detail.isEmpty ? "No windows open" : p.detail))
                    .id(start + i)
                    .onTapGesture { pick(p) }
            }
        }
    }
}

struct ProfileRow: View {
    let profile: ChromeProfile
    let index: Int
    let selected: Bool
    let showKey: Bool
    let sub: String
    var body: some View {
        HStack(spacing: 11) {
            Avatar(profile: profile, size: 28)
            VStack(alignment: .leading, spacing: 1) {
                Text(profile.display).font(.system(size: 13, weight: .medium)).foregroundStyle(Theme.text).lineLimit(1)
                Text(sub).font(.system(size: 11)).foregroundStyle(Theme.secondary).lineLimit(1)
            }
            Spacer(minLength: 4)
            if showKey && index < 9 { Keycap(key: "\(index + 1)") }
        }
        .padding(.horizontal, 8).frame(height: 46)
        .background(RoundedRectangle(cornerRadius: 10).fill(selected ? Theme.selection : .clear))
        .contentShape(Rectangle())
    }
}

struct SwitcherView: View {
    @ObservedObject var model: PickModel
    let windowTitles: [String: String]   // profile name → title of its front window
    let current: String?
    let pick: (ChromeProfile) -> Void
    @FocusState private var focused: Bool

    var body: some View {
        let items = model.items
        let open = Array(items.prefix(model.openCount))
        let others = Array(items.dropFirst(model.openCount))
        VStack(alignment: .leading, spacing: 16) {
            SearchField(placeholder: "Switch to a profile", text: $model.query, big: true, focused: $focused)
            if !open.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Open now · \(open.count) profile\(open.count == 1 ? "" : "s")").font(.system(size: 11, weight: .medium)).foregroundStyle(Theme.tertiary)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                        ForEach(Array(open.enumerated()), id: \.element.id) { i, p in tile(p, index: i).onTapGesture { pick(p) } }
                    }
                }
            }
            if !others.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text(open.isEmpty ? "Profiles" : "Others · opens a new window").font(.system(size: 11, weight: .medium)).foregroundStyle(Theme.tertiary)
                    Flow(spacing: 8) {
                        ForEach(Array(others.enumerated()), id: \.element.id) { i, p in chip(p, index: open.count + i).onTapGesture { pick(p) } }
                    }
                }
            }
            if items.isEmpty { Text("No profile matches").font(.system(size: 12)).foregroundStyle(Theme.secondary) }
            Divider().overlay(Theme.hairline)
            KeyHints(hints: [("1–9", "Jump"), ("↩", "Open"), ("←→", "Move"), ("esc", "Close")])
        }
        .padding(18)
        .frame(width: 700)
        .panelChrome(radius: 20)
        .onAppear { later(0.05) { focused = true } }
    }

    private func tile(_ p: ChromeProfile, index: Int) -> some View {
        let selected = index == model.selection
        let here = p.label == current
        let title = windowTitles[p.label] ?? ""
        let n = "\(p.windows) window\(p.windows == 1 ? "" : "s")"
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 9) {
                Avatar(profile: p, size: 30)
                Text(p.display).font(.system(size: 13, weight: .medium)).foregroundStyle(Theme.text).lineLimit(2)
                Spacer(minLength: 0)
                if model.query.isEmpty && index < 9 { Keycap(key: "\(index + 1)") }
            }
            Text(here ? "\(n) · you're here" : (title.isEmpty ? n : "\(n) · \(title)"))
                .font(.system(size: 11)).foregroundStyle(Theme.secondary).lineLimit(1)
        }
        .padding(12).frame(maxWidth: .infinity, minHeight: 92, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 14).fill(selected ? Theme.selection : Theme.card))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(selected ? Theme.accent.opacity(0.6) : Theme.hairline, lineWidth: 1))
        .contentShape(Rectangle())
    }

    private func chip(_ p: ChromeProfile, index: Int) -> some View {
        let selected = index == model.selection
        return HStack(spacing: 7) {
            Avatar(profile: p, size: 20)
            Text(p.display).font(.system(size: 12)).foregroundStyle(Theme.text).lineLimit(1)
            if model.query.isEmpty && index < 9 { Keycap(key: "\(index + 1)") }
        }
        .padding(.leading, 5).padding(.trailing, 10).frame(height: 30)
        .background(Capsule().fill(selected ? Theme.selection : Color.white.opacity(0.05)))
        .overlay(Capsule().strokeBorder(selected ? Theme.accent.opacity(0.6) : Theme.hairline, lineWidth: 1))
        .contentShape(Capsule())
    }
}

/// Hosts the chooser or the switcher: keys, outside clicks and focus loss.
@MainActor
enum PickPanel {
    private static var panel: FloatPanel?
    private static var keyMonitor: Any?
    private static var clickMonitor: Any?
    private static var resign: NSObjectProtocol?
    private static var onCancel: (() -> Void)?

    static var isOpen: Bool { panel != nil }

    static func show<V: View>(_ view: V, model: PickModel, radius: CGFloat, pick: @escaping (ChromeProfile) -> Void,
                              cancel: @escaping () -> Void) {
        close(runCancel: true)
        onCancel = cancel
        let p = makePanel(view, keyable: true, radius: radius)
        let s = activeScreen().visibleFrame
        p.setFrameTopLeftPoint(NSPoint(x: s.midX - p.frame.width / 2, y: s.maxY - s.height * 0.14))
        p.makeKeyAndOrderFront(nil)
        panel = p
        let done: (ChromeProfile) -> Void = { prof in close(runCancel: false); pick(prof) }

        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { e in
            let code = Int(e.keyCode)
            let chars = e.charactersIgnoringModifiers ?? ""
            let mods = e.modifierFlags.intersection([.command, .option, .control])
            let isPanel = e.window === panel
            let handled = MainActor.assumeIsolated { () -> Bool in
                guard isPanel else { return false }
                let items = model.items
                switch code {
                case 53: close(runCancel: true); return true                                        // esc
                case 125, 124: model.selection = min(model.selection + 1, max(items.count - 1, 0)); return true  // ↓ →
                case 126, 123: model.selection = max(model.selection - 1, 0); return true             // ↑ ←
                case 36, 76:
                    if items.indices.contains(model.selection) { done(items[model.selection]) }
                    return true
                default:
                    if model.query.isEmpty, mods.isEmpty, let n = Int(chars), (1...9).contains(n) {
                        if n <= items.count { done(items[n - 1]) }
                        return true
                    }
                    return false
                }
            }
            return handled ? nil : e
        }
        clickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { _ in
            MainActor.assumeIsolated { close(runCancel: true) }
        }
        resign = NotificationCenter.default.addObserver(forName: NSWindow.didResignKeyNotification, object: p, queue: .main) { _ in
            MainActor.assumeIsolated { close(runCancel: true) }
        }
    }

    static func close(runCancel: Bool) {
        guard let p = panel else { return }
        panel = nil
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        if let clickMonitor { NSEvent.removeMonitor(clickMonitor) }
        if let resign { NotificationCenter.default.removeObserver(resign) }
        keyMonitor = nil; clickMonitor = nil; resign = nil
        p.orderOut(nil)
        let cancel = onCancel
        onCancel = nil
        if runCancel { cancel?() }
    }
}
