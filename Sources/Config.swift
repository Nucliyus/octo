import Foundation

/// "Links to this site open in this profile."
struct Rule: Codable, Identifiable, Hashable {
    var id = UUID()
    var site: String        // "elevenlabs.io" (also matches app.elevenlabs.io)
    var profileID: String   // Chrome's folder name ("Profile 3") when known, else "label:<name>"
    var label: String       // the profile's name as Chrome shows it

    enum CodingKeys: String, CodingKey { case id, site, profileID, label }

    init(site: String, profileID: String, label: String) {
        self.site = site
        self.profileID = profileID
        self.label = label
    }

    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(UUID.self, forKey: .id)) ?? UUID()
        site = try c.decode(String.self, forKey: .site)
        label = try c.decode(String.self, forKey: .label)
        profileID = (try? c.decode(String.self, forKey: .profileID)) ?? "label:" + label
    }
}

/// A profile seen before, so the rules window still lists it while Chrome is closed.
struct KnownProfile: Codable, Hashable {
    var id: String
    var label: String
    var detail: String
}

struct Config: Codable {
    var rules: [Rule] = []
    var noRule = "ask"      // "ask", or the id of the profile that gets links with no rule
    var nudge = true        // "Wrong profile?" note when a site opens in the wrong profile
    var notes = true        // small corner note after a link is routed
    var paused = false      // send every link to Chrome as usual
    var known: [KnownProfile] = []
    var colors: [String: UInt32] = [:]     // profile id → colour picked in Settings › Profiles
    var hidden: [String] = []              // profile ids left out of the switcher and chooser
    var quietSites: [String] = []          // "Don't ask for this site" on the wrong-profile note
    var recent: [RecentLink] = []          // last links routed (site names only), newest first
    var pausedUntil: Date? = nil           // "Pause for 1 hour"

    init() {}

    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        rules = (try? c.decode([Rule].self, forKey: .rules)) ?? []
        noRule = (try? c.decode(String.self, forKey: .noRule)) ?? "ask"
        nudge = (try? c.decode(Bool.self, forKey: .nudge)) ?? true
        notes = (try? c.decode(Bool.self, forKey: .notes)) ?? true
        paused = (try? c.decode(Bool.self, forKey: .paused)) ?? false
        known = (try? c.decode([KnownProfile].self, forKey: .known)) ?? []
        colors = (try? c.decode([String: UInt32].self, forKey: .colors)) ?? [:]
        hidden = (try? c.decode([String].self, forKey: .hidden)) ?? []
        quietSites = (try? c.decode([String].self, forKey: .quietSites)) ?? []
        recent = (try? c.decode([RecentLink].self, forKey: .recent)) ?? []
        pausedUntil = try? c.decode(Date.self, forKey: .pausedUntil)
    }
}

struct RecentLink: Codable, Hashable {
    var site: String
    var profileID: String
    var label: String
    var at: Date
}

@MainActor
final class Store: ObservableObject {
    static let shared = Store()

    @Published var config = Config() { didSet { save() } }
    var readOnly = false   // snapshots use sample settings and must never write them to disk
    let folder: URL
    private var file: URL { folder.appendingPathComponent("config.json") }

    init() {
        let support = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support")
        folder = support.appendingPathComponent("Octo")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        // Settings from before the rename (when the app was called "Chrome Profiles") move over once.
        let older = support.appendingPathComponent("Chrome Profiles/config.json")
        if !FileManager.default.fileExists(atPath: file.path), FileManager.default.fileExists(atPath: older.path) {
            try? FileManager.default.copyItem(at: older, to: file)
        }
        if let d = try? Data(contentsOf: file), let c = try? JSONDecoder().decode(Config.self, from: d) {
            config = c
        } else {
            config = Config()   // no rules yet: the first link to each site asks where it goes
            save()
        }
    }

    func save() {
        if readOnly { return }
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let d = try? e.encode(config) { try? d.write(to: file, options: .atomic) }
    }

    /// "https://www.figma.com/file/x" or "figma.com/x" -> "figma.com". Nil when it isn't a site.
    static func site(from text: String) -> String? {
        var s = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if let u = URL(string: s), let h = u.host { s = h } else { s = s.components(separatedBy: "/").first ?? s }
        if s.hasPrefix("www.") { s.removeFirst(4) }
        guard s.contains("."), !s.contains(" "), !s.hasPrefix("."), !s.hasSuffix(".") else { return nil }
        return s
    }

    /// The rule for a host; the most specific site wins (mail.google.com over google.com).
    func rule(for host: String) -> Rule? {
        var h = host.lowercased()
        if h.hasPrefix("www.") { h.removeFirst(4) }
        return config.rules
            .filter { h == $0.site || h.hasSuffix("." + $0.site) }
            .max { $0.site.count < $1.site.count }
    }

    /// Routing is off: paused by hand, or for an hour from the menu.
    var isPaused: Bool {
        if config.paused { return true }
        if let until = config.pausedUntil { return until > Date() }
        return false
    }

    func addRecent(site: String, profile: ChromeProfile) {
        var r = config.recent.filter { $0.site != site }
        r.insert(RecentLink(site: site, profileID: profile.id, label: profile.label, at: Date()), at: 0)
        config.recent = Array(r.prefix(8))
    }

    func setRule(site: String, profile: ChromeProfile) {
        if let i = config.rules.firstIndex(where: { $0.site == site }) {
            config.rules[i].profileID = profile.id
            config.rules[i].label = profile.label
        } else {
            config.rules.append(Rule(site: site, profileID: profile.id, label: profile.label))
        }
    }
}
