import AppKit
import Carbon.HIToolbox
import ServiceManagement
import SwiftUI

// Octo: opens links in the right Chrome profile, jumps between profiles with ⌥⌘P,
// and says when a site is open in the wrong profile. Octo in the menu bar; nothing else on screen.

@main
@MainActor
enum OctoApp {
    static let delegate = AppDelegate()

    static func main() {
        let app = NSApplication.shared
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "--demo-assets"), i + 1 < args.count {
            app.setActivationPolicy(.prohibited)
            Snapshot.demoAssets(args[i + 1])
            exit(0)
        }
        if let i = args.firstIndex(of: "--snapshot"), i + 1 < args.count {
            app.setActivationPolicy(.prohibited)
            Snapshot.run(args[i + 1])
            exit(0)
        }
        app.setActivationPolicy(.accessory)
        app.delegate = delegate
        app.run()
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var status: NSStatusItem!
    private var timer: Timer?

    func applicationDidFinishLaunching(_ n: Notification) {
        Log.line("started \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] ?? "")")
        if CommandLine.arguments.contains("--open-at-login") {   // same as Settings › General › Open at login
            do { try SMAppService.mainApp.register() } catch { Log.line("open at login: \(error.localizedDescription)") }
            Log.line("open at login: \(SMAppService.mainApp.status == .enabled ? "on" : "status \(SMAppService.mainApp.status.rawValue)")")
        }
        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        status.button?.image = Octo.menuBarImage()
        let m = NSMenu()
        m.delegate = self
        status.menu = m
        Wiggle.button = status.button

        let ok = HotKeys.shared.register(keyCode: UInt32(kVK_ANSI_P), modifiers: UInt32(cmdKey | optionKey), id: 1) {
            Switcher.show()
        }
        if !ok { Log.line("⌥⌘P is taken by another app") }
        Perms.shared.refresh()
        let list = Profiles.shared.reload()
        Log.line("profiles: \(list.count), folder names known: \(Profiles.shared.folderReadable), accessibility: \(Chrome.trusted)")
        // Open Set up by itself only when something is really missing (Chrome control can't be checked while Chrome is closed).
        if !Perms.shared.accessibility || !Perms.shared.defaultBrowser { SettingsWindow.show(.permissions) }
        timer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { _ in
            MainActor.assumeIsolated { Nudge.tick() }
        }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls { Router.route(url) }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        SettingsWindow.show(nil)
        return false
    }

    // MARK: The menu (rebuilt each time it opens)

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let header = NSMenuItem()
        let hv = NSHostingView(rootView: MenuHeader(rules: Store.shared.config.rules.count, paused: Store.shared.isPaused,
                                                    until: Store.shared.config.pausedUntil))
        hv.frame = NSRect(x: 0, y: 0, width: 290, height: 54)
        header.view = hv
        menu.addItem(header)
        menu.addItem(.separator())

        let recent = Array(Store.shared.config.recent.prefix(3))
        if !recent.isEmpty {
            let title = NSMenuItem(title: "Recent links", action: nil, keyEquivalent: "")
            title.isEnabled = false
            menu.addItem(title)
            for r in recent {
                let item = NSMenuItem(title: "", action: #selector(openRules), keyEquivalent: "")
                item.target = self
                let p = Profiles.shared.find(id: r.profileID, label: r.label)
                item.image = MenuImages.avatar(initial: r.label.first.map { String($0).uppercased() } ?? "?",
                                               color: p?.color ?? NSColor(hex: Profiles.color(for: r.profileID)))
                let s = NSMutableAttributedString(string: r.site, attributes: [.font: NSFont.menuFont(ofSize: 13)])
                s.append(NSAttributedString(string: "  → \(r.label)", attributes: [.foregroundColor: NSColor.secondaryLabelColor,
                                                                                    .font: NSFont.menuFont(ofSize: 13)]))
                s.append(NSAttributedString(string: "  \(MenuImages.ago(r.at))", attributes: [.foregroundColor: NSColor.tertiaryLabelColor,
                                                                                              .font: NSFont.menuFont(ofSize: 11)]))
                item.attributedTitle = s
                menu.addItem(item)
            }
            menu.addItem(.separator())
        }

        add(menu, "Switch profile…", "rectangle.stack", #selector(openSwitcher), key: "p", mods: [.command, .option])
        add(menu, "Link rules…", "arrow.triangle.branch", #selector(openRules))
        if Store.shared.isPaused {
            add(menu, "Resume link routing", "play.circle", #selector(resume))
        } else {
            add(menu, "Pause for 1 hour", "pause.circle", #selector(pauseHour))
        }
        menu.addItem(.separator())
        add(menu, "Settings…", "gearshape", #selector(openSettings), key: ",")
        let quit = NSMenuItem(title: "Quit Octo", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quit.image = MenuImages.symbol("power")
        menu.addItem(quit)
    }

    private func add(_ menu: NSMenu, _ title: String, _ symbol: String, _ action: Selector, key: String = "",
                     mods: NSEvent.ModifierFlags = [.command]) {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.keyEquivalentModifierMask = mods
        item.target = self
        item.image = MenuImages.symbol(symbol)
        menu.addItem(item)
    }

    @objc private func openSwitcher() { Switcher.show() }
    @objc private func openRules() { SettingsWindow.show(.rules) }
    @objc private func openSettings() { SettingsWindow.show(nil) }
    @objc private func pauseHour() {
        Store.shared.config.pausedUntil = Date().addingTimeInterval(3600)
        Log.line("routing paused for 1 hour")
    }
    @objc private func resume() {
        Store.shared.config.pausedUntil = nil
        Store.shared.config.paused = false
        Log.line("routing resumed")
    }
}

struct MenuHeader: View {
    let rules: Int
    let paused: Bool
    let until: Date?
    var body: some View {
        HStack(spacing: 10) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 32, height: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text("Octo").font(.system(size: 13, weight: .semibold))
                HStack(spacing: 5) {
                    Circle().fill(paused ? Color.orange : Color.green).frame(width: 6, height: 6)
                    Text(statusLine).font(.system(size: 11)).foregroundStyle(.secondary)
                }
            }
            Spacer()
        }
        .padding(.horizontal, 14).padding(.vertical, 8)
    }
    private var statusLine: String {
        if paused, let until, until > Date() {
            let f = DateFormatter(); f.timeStyle = .short
            return "Paused until \(f.string(from: until))"
        }
        if paused { return "Paused" }
        return "Routing links · \(rules) rule\(rules == 1 ? "" : "s")"
    }
}

@MainActor
enum MenuImages {
    /// SF Symbols in one fixed 16×16 box, so every row's text starts at the same edge.
    static func symbol(_ name: String) -> NSImage? {
        let cfg = NSImage.SymbolConfiguration(pointSize: 13, weight: .regular)
        guard let sym = NSImage(systemSymbolName: name, accessibilityDescription: nil)?.withSymbolConfiguration(cfg) else { return nil }
        let img = NSImage(size: NSSize(width: 16, height: 16), flipped: false) { r in
            let s = sym.size
            sym.draw(in: NSRect(x: (r.width - s.width) / 2, y: (r.height - s.height) / 2, width: s.width, height: s.height))
            return true
        }
        img.isTemplate = true
        return img
    }

    static func avatar(initial: String, color: NSColor) -> NSImage {
        NSImage(size: NSSize(width: 16, height: 16), flipped: false) { r in
            color.setFill()
            NSBezierPath(ovalIn: r.insetBy(dx: 0.5, dy: 0.5)).fill()
            let a: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 9, weight: .semibold),
                                                    .foregroundColor: NSColor(hex: 0x121418)]
            let s = (initial as NSString).size(withAttributes: a)
            (initial as NSString).draw(at: NSPoint(x: r.midX - s.width / 2, y: r.midY - s.height / 2), withAttributes: a)
            return true
        }
    }

    static func ago(_ d: Date) -> String {
        let s = Int(Date().timeIntervalSince(d))
        if s < 60 { return "now" }
        if s < 3600 { return "\(s / 60) min" }
        if s < 86400 { return "\(s / 3600) h" }
        return "\(s / 86400) d"
    }
}

/// The menu-bar Octo gives a little wiggle each time it routes a link (KapiKat's cat blinks on capture).
@MainActor
enum Wiggle {
    static weak var button: NSStatusBarButton?
    static func run() {
        guard let button else { return }
        let angles: [CGFloat] = [-0.20, 0.20, -0.12, 0.12, -0.05, 0]
        for (i, a) in angles.enumerated() {
            later(Double(i) * 0.08) { button.image = Octo.menuBarImage(rotation: a) }
        }
    }
}

// MARK: Links from other apps

@MainActor
enum Router {
    static func route(_ url: URL) {
        let front = NSWorkspace.shared.frontmostApplication
        let source = front?.bundleIdentifier == Bundle.main.bundleIdentifier ? nil : front?.localizedName
        // Chrome closed: start it and wait for its Profiles menu, so the link can still reach the right profile.
        if Chrome.running == nil || (Chrome.trusted && Chrome.profilesMenu().isEmpty) {
            if Chrome.running == nil {
                Chrome.activate()
                Log.line("Chrome was closed: starting it for \(url.host ?? "a link")")
            }
            waitForChrome(tries: 40) { routeNow(url, source: source) }
            return
        }
        routeNow(url, source: source)
    }

    private static func waitForChrome(tries: Int, then: @escaping @MainActor () -> Void) {
        let ready = Chrome.running != nil && (!Chrome.trusted || !Chrome.profilesMenu().isEmpty)
        if ready || tries <= 0 { later(0.4) { then() }; return }
        later(0.25) { waitForChrome(tries: tries - 1, then: then) }
    }

    private static func routeNow(_ url: URL, source: String?) {
        let scheme = url.scheme?.lowercased() ?? ""
        guard scheme == "http" || scheme == "https" else { Chrome.openPlain(url); return }

        let store = Store.shared
        if store.isPaused { Chrome.openPlain(url); return }
        Profiles.shared.reload()
        let host = url.host ?? ""
        let site = Store.site(from: host) ?? host

        if let rule = store.rule(for: host) {
            if let p = Profiles.shared.find(id: rule.profileID, label: rule.label) {
                let how = Chrome.open(url, in: p)
                Log.line("\(host) -> \(p.label) [rule \(rule.site), \(how)]")
                opened(url: url, site: site, profile: p, source: source, footnote: "Rule: \(rule.site)")
                return
            }
            Log.line("\(host): the rule's profile \(rule.label) wasn't found")
        }

        if store.config.noRule != "ask", let p = Profiles.shared.list.first(where: { $0.id == store.config.noRule }) {
            let how = Chrome.open(url, in: p)
            Log.line("\(host) -> \(p.label) [no rule, default, \(how)]")
            opened(url: url, site: site, profile: p, source: source, footnote: "No rule, so your default profile")
            return
        }

        guard !Profiles.shared.list.isEmpty else { Chrome.openPlain(url); return }
        choose(url: url, site: site, source: source, title: "no rule yet. Which profile?") {
            Chrome.openPlain(url)
            Log.line("\(host) -> Chrome as usual [chooser closed]")
        }
    }

    /// The chooser for a link: picking can save a rule for the site.
    static func choose(url: URL, site: String, source: String?, title: String, cancel: @escaping () -> Void) {
        let model = PickModel(Profiles.shared.list)
        let host = url.host ?? site
        let pick: (ChromeProfile) -> Void = { p in
            if model.remember, Store.site(from: host) != nil { Store.shared.setRule(site: site, profile: p) }
            let how = Chrome.open(url, in: p)
            Log.line("\(host) -> \(p.label) [picked\(model.remember ? ", rule saved" : ""), \(how)]")
            opened(url: url, site: site, profile: p, source: source,
                   footnote: model.remember ? "Saved: \(site) opens here from now on" : site)
        }
        PickPanel.show(ChooserView(model: model, site: site, source: source, title: title, pick: { p in
            PickPanel.close(runCancel: false); pick(p)
        }), model: model, radius: 18, pick: pick, cancel: cancel)
    }

    static func opened(url: URL, site: String, profile: ChromeProfile, source: String?, footnote: String) {
        Store.shared.addRecent(site: site, profile: profile)
        Wiggle.run()
        guard Store.shared.config.notes else { return }
        let model = NoteModel()
        let headline = source.map { "\($0) link opened in" } ?? "Opened in"
        Toast.show(RoutedNote(headline: headline, profile: profile, footnote: footnote, change: {
            Toast.hide()
            choose(url: url, site: site, source: source, title: "open it in another profile instead?") {}
        }, model: model), seconds: 4, model: model)
    }
}

// MARK: ⌥⌘P

@MainActor
enum Switcher {
    static func show() {
        if PickPanel.isOpen { PickPanel.close(runCancel: true); return }
        let wins = Chrome.windows()
        let profiles = Profiles.shared.reload()
        guard !profiles.isEmpty else { SettingsWindow.show(.permissions); return }
        let front = wins.first?.label
        var titles: [String: String] = [:]
        for w in wins where !w.title.isEmpty && titles[w.label] == nil { titles[w.label] = w.title }
        let model = PickModel(profiles)
        let items = model.items
        if let i = items.firstIndex(where: { $0.label == front && $0.windows > 0 }), items.count > 1 {
            model.selection = i == 0 ? 1 : 0   // start on the profile you're most likely heading to
        }
        let pick: (ChromeProfile) -> Void = { p in
            if !p.sharedName, let w = Chrome.windows().first(where: { $0.label == p.label }) {
                Chrome.raise(w)
                Log.line("switched to \(p.label) [window]")
            } else {
                Log.line("switched to \(p.label) [\(Chrome.open(nil, in: p))]")
            }
        }
        PickPanel.show(SwitcherView(model: model, windowTitles: titles, current: front, pick: { p in
            PickPanel.close(runCancel: false); pick(p)
        }), model: model, radius: 20, pick: pick, cancel: {})
    }
}

// MARK: "Wrong profile?"

@MainActor
enum Nudge {
    private static var lastKey = ""
    private static var keptHere: Set<String> = []

    static func tick() {
        let store = Store.shared
        guard store.config.nudge, !store.isPaused, Chrome.isFront, Chrome.trusted, !PickPanel.isOpen else { return }
        guard Chrome.automationStatus(ask: false) == noErr else { return }
        if Profiles.shared.list.isEmpty { Profiles.shared.reload() }
        guard let w = Chrome.windows().first,
              let address = Chrome.activeTabURL(), let url = URL(string: address), let host = url.host,
              let rule = store.rule(for: host), !store.config.quietSites.contains(rule.site) else { return }
        guard let target = Profiles.shared.find(id: rule.profileID, label: rule.label), target.label != w.label else { return }
        let key = "\(w.label)|\(address)"
        guard key != lastKey, !keptHere.contains("\(w.label)|\(rule.site)") else { return }
        lastKey = key
        Log.line("nudge: \(rule.site) open in \(w.label), rule says \(target.label)")
        let here = Profiles.shared.list.first { $0.label == w.label && !$0.sharedName }
        Toast.show(NudgeNote(site: rule.site, here: here, hereLabel: w.label, there: target,
            move: {
                Toast.hide()
                Chrome.closeActiveTab(ifURL: address)
                Chrome.open(url, in: target)
                Wiggle.run()
                Log.line("moved a \(rule.site) tab from \(w.label) to \(target.label)")
            },
            keep: {
                keptHere.insert("\(w.label)|\(rule.site)")
                Toast.hide()
            },
            quiet: {
                Store.shared.config.quietSites.append(rule.site)
                Toast.hide()
                Log.line("won't ask again for \(rule.site)")
            }), seconds: 15)
    }
}

// MARK: Permissions

@MainActor
final class Perms: ObservableObject {
    static let shared = Perms()
    @Published var accessibility = false
    @Published var automation: OSStatus = -1744
    @Published var defaultBrowser = false

    var allSet: Bool { accessibility && automation == noErr && defaultBrowser }
    var doneCount: Int { [accessibility, automation == noErr, defaultBrowser].filter { $0 }.count }

    func refresh() {
        let a = AXIsProcessTrusted()
        if a != accessibility { accessibility = a }
        let s = Chrome.automationStatus(ask: false)
        if s != -600, s != automation { automation = s }   // -600: Chrome isn't running, keep the last answer
        let handler = NSWorkspace.shared.urlForApplication(toOpen: URL(string: "https://example.com")!)
        let d = handler?.standardizedFileURL.path == Bundle.main.bundleURL.standardizedFileURL.path
        if d != defaultBrowser { defaultBrowser = d }
    }

    func askAccessibility() {
        let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        if !AXIsProcessTrustedWithOptions(opts) {
            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
        }
    }

    func askAutomation() {
        if automation == -1743 {
            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation")!)
            return
        }
        if Chrome.running == nil { Chrome.activate() }
        Task.detached {
            let s = Chrome.automationStatus(ask: true)
            await MainActor.run { Perms.shared.automation = s; Log.line("chrome control: \(s)") }
        }
    }

    func makeDefaultBrowser() { setDefault(Bundle.main.bundleURL) }

    func setDefault(_ app: URL) {
        NSWorkspace.shared.setDefaultApplication(at: app, toOpenURLsWithScheme: "http") { err in
            Task { @MainActor in
                if let err { Log.line("default browser (http): \(err.localizedDescription)") }
                NSWorkspace.shared.setDefaultApplication(at: app, toOpenURLsWithScheme: "https") { _ in
                    Task { @MainActor in Perms.shared.refresh(); Log.line("default browser is us: \(Perms.shared.defaultBrowser)") }
                }
            }
        }
    }
}
