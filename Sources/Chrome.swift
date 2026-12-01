import AppKit
import ApplicationServices

struct ChromeProfile: Identifiable, Hashable {
    let id: String          // Chrome's folder name, or "label:<name>" ("label:<name>#2") when it's unknown
    let label: String       // the name Chrome shows in window titles and the Profiles menu
    let detail: String      // signed-in email, when known
    let dir: String?
    let colorHex: UInt32
    var windows = 0
    var recent: Double = 0
    var sharedName = false  // another profile has the same name
    var hidden = false      // left out of the switcher and chooser (Settings › Profiles)

    var initial: String { label.first.map { String($0).uppercased() } ?? "?" }

    var color: NSColor {
        NSColor(srgbRed: CGFloat((colorHex >> 16) & 0xff) / 255,
                green: CGFloat((colorHex >> 8) & 0xff) / 255,
                blue: CGFloat(colorHex & 0xff) / 255, alpha: 1)
    }
    func with(color: UInt32) -> ChromeProfile {
        var p = ChromeProfile(id: id, label: label, detail: detail, dir: dir, colorHex: color, windows: windows,
                              recent: recent, sharedName: sharedName)
        p.hidden = hidden
        return p
    }

    /// The name, plus the email when two profiles share the name.
    var display: String { sharedName && !detail.isEmpty ? "\(label) · \(detail)" : label }
}

struct ChromeWindow {
    let element: AXUIElement
    let title: String       // the page title
    let label: String       // the profile name Chrome adds to the window title
}

func later(_ seconds: Double, _ f: @escaping @MainActor () -> Void) {
    Task { @MainActor in
        try? await Task.sleep(for: .milliseconds(Int(seconds * 1000)))
        f()
    }
}

@MainActor
enum Chrome {
    static let bundleID = "com.google.Chrome"
    static var running: NSRunningApplication? {
        NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first
    }
    static var appURL: URL? { NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) }
    static var isFront: Bool { NSWorkspace.shared.frontmostApplication?.bundleIdentifier == bundleID }

    // MARK: Chrome's own profile list ("Local State")

    struct Entry {
        let dir: String
        let name: String
        let email: String
        let color: UInt32?
        let active: Double
    }

    /// Every profile with its folder, from Chrome's Local State file. Nil when macOS doesn't let us read it.
    static func localState() -> [Entry]? {
        let url = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/Google/Chrome/Local State")
        guard let d = try? Data(contentsOf: url),
              let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
              let cache = (j["profile"] as? [String: Any])?["info_cache"] as? [String: Any] else { return nil }
        return cache.compactMap { dir, value in
            guard let i = value as? [String: Any], let name = i["name"] as? String else { return nil }
            var color: UInt32?
            if let n = (i["profile_highlight_color"] as? NSNumber) ?? (i["default_avatar_fill_color"] as? NSNumber) {
                color = UInt32(truncatingIfNeeded: n.int64Value) & 0xFFFFFF
            }
            return Entry(dir: dir, name: name, email: (i["user_name"] as? String) ?? "",
                         color: color, active: (i["active_time"] as? Double) ?? 0)
        }
    }

    // MARK: Accessibility: windows and the Profiles menu

    static var trusted: Bool { AXIsProcessTrusted() }

    static func ax<T>(_ e: AXUIElement, _ attribute: String) -> T? {
        var v: CFTypeRef?
        guard AXUIElementCopyAttributeValue(e, attribute as CFString, &v) == .success, let v else { return nil }
        return v as? T
    }

    static func axApp() -> AXUIElement? {
        running.map { AXUIElementCreateApplication($0.processIdentifier) }
    }

    /// Chrome's windows, front to back, with the profile each one belongs to.
    static func windows() -> [ChromeWindow] {
        guard trusted, let app = axApp(), let ws: [AXUIElement] = ax(app, kAXWindowsAttribute) else { return [] }
        return ws.compactMap { w in
            guard let t: String = ax(w, kAXTitleAttribute) else { return nil }
            for sep in [" - Google Chrome – ", " - Google Chrome - "] {
                if let r = t.range(of: sep, options: .backwards) {
                    return ChromeWindow(element: w, title: String(t[..<r.lowerBound]), label: String(t[r.upperBound...]))
                }
            }
            for sep in ["Google Chrome – ", "Google Chrome - "] where t.hasPrefix(sep) {
                return ChromeWindow(element: w, title: "", label: String(t.dropFirst(sep.count)))
            }
            return nil   // e.g. the "Who's using Chrome?" picker
        }
    }

    /// The profile entries at the top of Chrome's Profiles menu.
    static func profilesMenu() -> [(title: String, element: AXUIElement)] {
        guard trusted, let app = axApp(), let bar: AXUIElement = ax(app, kAXMenuBarAttribute),
              let tops: [AXUIElement] = ax(bar, kAXChildrenAttribute) else { return [] }
        for top in tops where (ax(top, kAXTitleAttribute) as String?) == "Profiles" {
            guard let menus: [AXUIElement] = ax(top, kAXChildrenAttribute), let menu = menus.first,
                  let items: [AXUIElement] = ax(menu, kAXChildrenAttribute) else { return [] }
            var out: [(String, AXUIElement)] = []
            for item in items {
                let t: String = ax(item, kAXTitleAttribute) ?? ""
                if t.isEmpty { break }   // the separator before "Edit…" and "Add Profile…"
                out.append((t, item))
            }
            return out
        }
        return []
    }

    // MARK: Opening and switching

    static func activate() {
        guard let url = appURL else { return }
        let c = NSWorkspace.OpenConfiguration()
        c.activates = true
        NSWorkspace.shared.openApplication(at: url, configuration: c)
    }

    static func raise(_ w: ChromeWindow) {
        AXUIElementSetAttributeValue(w.element, kAXMinimizedAttribute as CFString, kCFBooleanFalse)
        AXUIElementPerformAction(w.element, kAXRaiseAction as CFString)
        AXUIElementSetAttributeValue(w.element, kAXMainAttribute as CFString, kCFBooleanTrue)
        activate()
    }

    /// Opens a link (or, with nil, a window) in a profile. Returns how it did it, for the log.
    @discardableResult
    static func open(_ url: URL?, in p: ChromeProfile) -> String {
        if let dir = p.dir, let app = appURL {
            // Chrome hands this to the copy that is already running, in the right profile.
            var args = ["-n", "-a", app.path, "--args", "--profile-directory=\(dir)"]
            if let url { args.append(url.absoluteString) }
            run("/usr/bin/open", args)
            return "folder"
        }
        // Without the folder name, go through Chrome's own windows and Profiles menu.
        if !p.sharedName, let w = windows().first(where: { $0.label == p.label }) {
            raise(w)
            if let url { waitFront(label: p.label, tries: 14) { ok in ok ? newTab(url, reuseBlank: false) : fallback(url, p) } }
            return "window"
        }
        if profilesMenu().contains(where: { $0.title == p.label }) {
            // Chrome only opens a profile from its menu while it is the app in front.
            activate()
            later(0.35) {
                guard pressProfile(p) else { if let url { fallback(url, p) }; return }
                guard let url else { return }
                waitFront(label: p.label, tries: 30) { ok in ok ? newTab(url, reuseBlank: true) : fallback(url, p) }
            }
            return "menu"
        }
        if let url { openPlain(url) }
        return "plain"
    }

    /// Opens the link in Chrome as usual (its last used profile).
    static func openPlain(_ url: URL) {
        guard let app = appURL else { return }
        NSWorkspace.shared.open([url], withApplicationAt: app, configuration: NSWorkspace.OpenConfiguration())
    }

    static func pressProfile(_ p: ChromeProfile) -> Bool {
        var nth = 1
        if let hash = p.id.range(of: "#", options: .backwards), let n = Int(p.id[hash.upperBound...]) { nth = n }
        let matches = profilesMenu().filter { $0.title == p.label }
        guard matches.count >= nth else { return false }
        return AXUIElementPerformAction(matches[nth - 1].element, kAXPressAction as CFString) == .success
    }

    /// Waits for a window of that profile to be in front; says whether it got there.
    static func waitFront(label: String, tries: Int, then: @escaping @MainActor (Bool) -> Void) {
        if windows().first?.label == label { then(true); return }
        if tries <= 0 { then(false); return }
        later(0.15) { waitFront(label: label, tries: tries - 1, then: then) }
    }

    /// Never lose a link: if the profile's window didn't come up, open it in Chrome as usual.
    static func fallback(_ url: URL, _ p: ChromeProfile) {
        openPlain(url)
        Log.line("\(url.host ?? "link"): \(p.label)'s window didn't come to the front, opened in Chrome as usual")
    }

    // MARK: AppleScript (the tab in front)

    private static func quoted(_ s: String) -> String {
        "\"" + s.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\""
    }

    @discardableResult
    static func script(_ source: String) -> (value: String?, error: Int?) {
        var err: NSDictionary?
        let r = NSAppleScript(source: source)?.executeAndReturnError(&err)
        return (r?.stringValue, err?[NSAppleScript.errorNumber] as? Int)
    }

    static func newTab(_ url: URL, reuseBlank: Bool) {
        let u = quoted(url.absoluteString)
        script("""
        tell application id "com.google.Chrome"
            if (count of windows) is 0 then make new window
            set t to active tab of front window
            if \(reuseBlank) and (URL of t starts with "chrome://newtab") then
                set URL of t to \(u)
            else
                tell front window to make new tab with properties {URL:\(u)}
            end if
        end tell
        """)
    }

    static func activeTabURL() -> String? {
        script("""
        tell application id "com.google.Chrome"
            if (count of windows) is 0 then return ""
            return URL of active tab of front window
        end tell
        """).value
    }

    /// Closes the tab in front, but only if it still shows this address.
    static func closeActiveTab(ifURL url: String) {
        script("""
        tell application id "com.google.Chrome"
            if (count of windows) is 0 then return
            set t to active tab of front window
            if URL of t is \(quoted(url)) then close t
        end tell
        """)
    }

    /// noErr = allowed, -1743 = refused, -1744 = not asked yet, -600 = Chrome isn't running.
    nonisolated static func automationStatus(ask: Bool) -> OSStatus {
        var target = AEAddressDesc()
        let id = Array("com.google.Chrome".utf8)
        let made = id.withUnsafeBufferPointer { AECreateDesc(typeApplicationBundleID, $0.baseAddress, $0.count, &target) }
        guard made == noErr else { return OSStatus(made) }
        defer { AEDisposeDesc(&target) }
        return AEDeterminePermissionToAutomateTarget(&target, typeWildCard, typeWildCard, ask)
    }

    static func run(_ path: String, _ args: [String]) {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: path)
        p.arguments = args
        try? p.run()
    }
}

/// The profile list the app works with, rebuilt from Chrome each time it's needed.
@MainActor
final class Profiles: ObservableObject {
    static let shared = Profiles()

    @Published private(set) var list: [ChromeProfile] = []
    @Published private(set) var folderReadable = false

    static let palette: [UInt32] = [0x7F77DD, 0x1D9E75, 0xD85A30, 0xD4537E, 0x378ADD, 0xBA7517, 0x639922, 0x888780, 0xE24B4A, 0x5DCAA5]

    static func color(for key: String) -> UInt32 {
        let h = key.utf8.reduce(UInt32(5381)) { ($0 &* 33) &+ UInt32($1) }
        return palette[Int(h % UInt32(palette.count))]
    }

    @discardableResult
    func reload() -> [ChromeProfile] {
        let entries = Chrome.localState()
        if folderReadable != (entries != nil) { folderReadable = entries != nil }
        let wins = Chrome.windows()
        var out: [ChromeProfile] = []

        if let entries, !entries.isEmpty {
            let nameCount = Dictionary(grouping: entries, by: \.name).mapValues(\.count)
            out = entries.map { e in
                ChromeProfile(id: e.dir, label: e.name, detail: e.email, dir: e.dir,
                              colorHex: e.color ?? Self.color(for: e.dir),
                              windows: wins.filter { $0.label == e.name }.count,
                              recent: e.active, sharedName: (nameCount[e.name] ?? 0) > 1)
            }
        } else {
            var labels = Chrome.profilesMenu().map(\.title)
            for w in wins where !labels.contains(w.label) { labels.append(w.label) }
            let counts = Dictionary(grouping: labels, by: { $0 }).mapValues(\.count)
            var seen: [String: Int] = [:]
            out = labels.map { l in
                seen[l, default: 0] += 1
                let shared = (counts[l] ?? 0) > 1
                return ChromeProfile(id: shared ? "label:\(l)#\(seen[l]!)" : "label:\(l)", label: l, detail: "", dir: nil,
                                     colorHex: Self.color(for: l), windows: wins.filter { $0.label == l }.count,
                                     sharedName: shared)
            }
        }

        if out.isEmpty {
            // Chrome is closed and its file can't be read: use the names seen last time.
            out = Store.shared.config.known.map {
                ChromeProfile(id: $0.id, label: $0.label, detail: $0.detail, dir: $0.id.hasPrefix("label:") ? nil : $0.id,
                              colorHex: Self.color(for: $0.id))
            }
        } else {
            remember(out)
        }

        // Colours picked in Settings › Profiles win; hidden profiles are marked.
        let cfg = Store.shared.config
        for i in out.indices {
            if let c = cfg.colors[out[i].id] { out[i] = out[i].with(color: c) }
            out[i].hidden = cfg.hidden.contains(out[i].id)
        }

        // Open profiles first, then the most recently used, then by name.
        out.sort { a, b in
            if (a.windows > 0) != (b.windows > 0) { return a.windows > 0 }
            if a.recent != b.recent { return a.recent > b.recent }
            return a.label.localizedCaseInsensitiveCompare(b.label) == .orderedAscending
        }
        // Publish only real changes, so open windows don't redraw for nothing.
        if out != list { list = out }
        return out
    }

    func useDemo(_ demo: [ChromeProfile]) { list = demo; folderReadable = true }

    /// The profile a rule points at: by folder first, then by name.
    /// Uses the list as it is; callers that need fresh data call reload() first (never from a view).
    func find(id: String, label: String) -> ChromeProfile? {
        list.first(where: { $0.id == id }) ?? list.first(where: { $0.label == label && !$0.sharedName })
            ?? list.first(where: { $0.label == label })
    }

    private func remember(_ out: [ChromeProfile]) {
        let store = Store.shared
        let known = out.map { KnownProfile(id: $0.id, label: $0.label, detail: $0.detail) }
            .sorted { $0.label < $1.label }
        var c = store.config
        if c.known != known { c.known = known }
        // Rules saved by name get pinned to a folder once the folder is known and the name is unique.
        for i in c.rules.indices where c.rules[i].profileID.hasPrefix("label:") {
            let same = out.filter { $0.label == c.rules[i].label && $0.dir != nil }
            if same.count == 1 { c.rules[i].profileID = same[0].id }
        }
        if c.known != store.config.known || c.rules != store.config.rules { store.config = c }
    }
}
