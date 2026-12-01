import AppKit
import SwiftUI

/// `Octo --snapshot <folder>` draws every window and note to a PNG with made-up profiles,
/// so the layout can be checked without touching Chrome. Glass is shown over a plain dark backdrop.
@MainActor
enum Snapshot {
    static let demo: [ChromeProfile] = [
        ChromeProfile(id: "Profile 4", label: "Studio", detail: "", dir: "Profile 4", colorHex: 0xE5739B, windows: 1, recent: 9),
        ChromeProfile(id: "Profile 2", label: "Work", detail: "", dir: "Profile 2", colorHex: 0x3DD6A8, windows: 1, recent: 8),
        ChromeProfile(id: "Profile 7", label: "Testing", detail: "", dir: "Profile 7", colorHex: 0x9A9890, windows: 2, recent: 7),
        ChromeProfile(id: "Default", label: "Alex", detail: "alex@home.example", dir: "Default", colorHex: 0xE8A23A, windows: 1, recent: 6, sharedName: true),
        ChromeProfile(id: "Profile 3", label: "Channel", detail: "", dir: "Profile 3", colorHex: 0xE2764A, windows: 1, recent: 5),
        ChromeProfile(id: "Profile 9", label: "Alex", detail: "alex@agency.example", dir: "Profile 9", colorHex: 0x5AA2F0, recent: 4, sharedName: true),
        ChromeProfile(id: "Profile 5", label: "Media", detail: "", dir: "Profile 5", colorHex: 0xB98CF5, recent: 3),
        ChromeProfile(id: "Profile 6", label: "Tools", detail: "", dir: "Profile 6", colorHex: 0x8BC34A, recent: 2),
        ChromeProfile(id: "Profile 8", label: "Side project", detail: "", dir: "Profile 8", colorHex: 0x4CC9D9, recent: 1),
    ]

    static func run(_ folder: String) {
        let out = URL(fileURLWithPath: folder)
        try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        // Sample settings only (never saved): real sites, made-up profile names.
        Store.shared.readOnly = true
        var c = Config()
        func r(_ site: String, _ i: Int) -> Rule { Rule(site: site, profileID: demo[i].id, label: demo[i].label) }
        c.rules = [r("claude.ai", 1), r("elevenlabs.io", 0), r("higgsfield.ai", 0), r("docs.google.com", 1), r("figma.com", 4)]
        c.recent = [RecentLink(site: "elevenlabs.io", profileID: demo[0].id, label: demo[0].label, at: Date()),
                    RecentLink(site: "claude.ai", profileID: demo[1].id, label: demo[1].label, at: Date().addingTimeInterval(-600)),
                    RecentLink(site: "figma.com", profileID: demo[4].id, label: demo[4].label, at: Date().addingTimeInterval(-3900))]
        Store.shared.config = c
        Profiles.shared.useDemo(demo)
        let pm = PickModel(demo)
        save(ChooserView(model: pm, site: "producthunt.com", source: "Slack", title: "no rule yet. Which profile?", pick: { _ in }),
             out.appendingPathComponent("chooser.png"))
        let sm = PickModel(demo); sm.selection = 0
        save(SwitcherView(model: sm, windowTitles: ["Studio": "Image tool", "Work": "Quarterly plan",
                                                    "Testing": "Bug tracker", "Channel": "YouTube"],
                          current: "Testing", pick: { _ in }), out.appendingPathComponent("switcher.png"))
        let nm = NoteModel(); nm.progress = 0.62
        save(RoutedNote(headline: "Claude link opened in", profile: demo[0], footnote: "Rule: elevenlabs.io", change: {}, model: nm)
                .frame(width: 340).panelChrome(radius: 16), out.appendingPathComponent("note.png"))
        save(NudgeNote(site: "elevenlabs.io", here: demo[2], hereLabel: "Testing", there: demo[0], move: {}, keep: {}, quiet: {})
                .frame(width: 340).panelChrome(radius: 16), out.appendingPathComponent("nudge.png"))
        for page in SettingsPage.allCases {
            SettingsNav.shared.page = page
            save(SettingsView(), out.appendingPathComponent("settings-\(page.rawValue).png"))
        }
        save(MenuHeader(rules: 4, paused: false, until: nil).frame(width: 290).background(Color(hex: 0x2A2C33)),
             out.appendingPathComponent("menu-header.png"))
        save(MenuMock().frame(width: 320), out.appendingPathComponent("menu.png"))
        glyph(out.appendingPathComponent("menubar-glyph.png"))
    }

    /// Extra pieces for the README demo video: notes at several progress points and the chooser before and
    /// after a pick, with transparent corners. Sample names only.
    static func demoAssets(_ folder: String) {
        let out = URL(fileURLWithPath: folder)
        try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        run(folder)   // the regular screens, with sample settings
        let notes: [(String, String, Int, String)] = [
            ("chat", "Team chat link opened in", 0, "Rule: elevenlabs.io"),
            ("ai", "AI app link opened in", 0, "Rule: elevenlabs.io"),
            ("saved", "Team chat link opened in", 1, "Saved: producthunt.com opens here from now on"),
        ]
        for (name, headline, who, foot) in notes {
            for (i, p) in [0.12, 0.25, 0.4, 0.55, 0.7, 0.85, 1.0].enumerated() {
                let m = NoteModel(); m.progress = CGFloat(p)
                saveClear(RoutedNote(headline: headline, profile: demo[who], footnote: foot, change: {}, model: m)
                            .frame(width: 360).panelChrome(radius: 16), out.appendingPathComponent("note-\(name)-\(i).png"))
            }
        }
        for sel in [0, 1] {
            let m = PickModel(demo); m.selection = sel; m.remember = true
            saveClear(ChooserView(model: m, site: "producthunt.com", source: "Team chat", title: "no rule yet. Which profile?", pick: { _ in }),
                      out.appendingPathComponent("chooser-\(sel).png"))
        }
        let sm = PickModel(demo); sm.selection = 1
        saveClear(SwitcherView(model: sm, windowTitles: ["Studio": "Voice library", "Work": "Quarterly plan", "Testing": "Bug tracker", "Channel": "Video analytics"],
                               current: "Testing", pick: { _ in }), out.appendingPathComponent("switcher-clear.png"))
        saveClear(NudgeNote(site: "elevenlabs.io", here: demo[2], hereLabel: "Testing", there: demo[0], move: {}, keep: {}, quiet: {})
                    .frame(width: 360).panelChrome(radius: 16), out.appendingPathComponent("nudge-clear.png"))
    }

    static func saveClear<V: View>(_ view: V, _ url: URL) {
        let host = NSHostingView(rootView: view.environment(\.colorScheme, .dark))
        let size = host.fittingSize
        let w = NSWindow(contentRect: NSRect(x: -6000, y: -6000, width: size.width, height: size.height),
                         styleMask: [.borderless], backing: .buffered, defer: false)
        w.isOpaque = false
        w.backgroundColor = .clear
        w.appearance = Theme.dark
        w.contentView = host
        w.orderFrontRegardless()
        host.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return }
        host.cacheDisplay(in: host.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: url)
        w.orderOut(nil)
    }

    static func save<V: View>(_ view: V, _ url: URL) {
        let host = NSHostingView(rootView: view.padding(1).background(Color(hex: 0x30323A)).environment(\.colorScheme, .dark))
        let size = host.fittingSize
        let w = NSWindow(contentRect: NSRect(x: -6000, y: -6000, width: size.width, height: size.height),
                         styleMask: [.borderless], backing: .buffered, defer: false)
        w.appearance = Theme.dark
        w.contentView = host
        w.orderFrontRegardless()
        host.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.4))
        guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return }
        host.cacheDisplay(in: host.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: url)
        w.orderOut(nil)
    }

    /// The menu-bar Octo at 1x, 2x and 5x on dark and light menu bars.
    static func glyph(_ url: URL) {
        let w = 560, h = 200
        let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        for (i, dark) in [true, false].enumerated() {
            let y = CGFloat(i * 100)
            ctx.setFillColor(dark ? NSColor(white: 0.12, alpha: 1).cgColor : NSColor(white: 0.92, alpha: 1).cgColor)
            ctx.fill(CGRect(x: 0, y: y, width: CGFloat(w), height: 100))
            let ink = dark ? NSColor.white.cgColor : NSColor.black.cgColor
            for (j, size) in [18.0, 36.0, 88.0].enumerated() {
                let x = [30.0, 90.0, 180.0][j]
                Octo.draw(in: ctx, rect: CGRect(x: x, y: y + (100 - size) / 2, width: size, height: size), color: ink)
            }
        }
        try? NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])?.write(to: url)
    }
}

/// A drawing of Octo's menu for the docs (the real one is a macOS menu and can't be snapshotted).
struct MenuMock: View {
    var body: some View {
        let recent = Store.shared.config.recent
        VStack(alignment: .leading, spacing: 0) {
            MenuHeader(rules: Store.shared.config.rules.count, paused: false, until: nil)
            sep
            Text("Recent links").font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary).padding(.horizontal, 14).padding(.vertical, 3)
            ForEach(recent, id: \.self) { r in
                HStack(spacing: 8) {
                    Image(nsImage: MenuImages.avatar(initial: String(r.label.prefix(1)), color: Profiles.shared.find(id: r.profileID, label: r.label)?.color ?? .gray))
                    Text(r.site).font(.system(size: 13))
                    Text("→ \(r.label)").font(.system(size: 13)).foregroundStyle(.secondary)
                    Text(MenuImages.ago(r.at)).font(.system(size: 11)).foregroundStyle(.tertiary)
                }
                .padding(.horizontal, 14).frame(height: 24)
            }
            sep
            item("rectangle.stack", "Switch profile…", "⌥⌘P", highlighted: true)
            item("arrow.triangle.branch", "Link rules…", "")
            item("pause.circle", "Pause for 1 hour", "")
            sep
            item("gearshape", "Settings…", "⌘,")
            item("power", "Quit Octo", "⌘Q")
        }
        .padding(.vertical, 5)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color(hex: 0x2A2B30)))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
        .padding(10)
    }
    private var sep: some View { Rectangle().fill(Color.white.opacity(0.1)).frame(height: 1).padding(.horizontal, 14).padding(.vertical, 5) }
    private func item(_ symbol: String, _ title: String, _ key: String, highlighted: Bool = false) -> some View {
        HStack(spacing: 8) {
            Image(systemName: symbol).font(.system(size: 12)).frame(width: 16)
            Text(title).font(.system(size: 13))
            Spacer()
            Text(key).font(.system(size: 12)).foregroundStyle(highlighted ? Color.white.opacity(0.8) : .secondary)
        }
        .padding(.horizontal, 10).frame(height: 24)
        .background(RoundedRectangle(cornerRadius: 5).fill(highlighted ? Color.accentColor.opacity(0.85) : .clear))
        .padding(.horizontal, 4)
    }
}
