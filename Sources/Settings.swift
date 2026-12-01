import AppKit
import ServiceManagement
import SwiftUI

enum SettingsPage: String, CaseIterable, Identifiable {
    case rules, profiles, general, permissions
    var id: String { rawValue }
    var title: String {
        switch self {
        case .rules: return "Link rules"
        case .profiles: return "Profiles"
        case .general: return "General"
        case .permissions: return "Set up"
        }
    }
    var symbol: String {
        switch self {
        case .rules: return "arrow.triangle.branch"
        case .profiles: return "person.2"
        case .general: return "slider.horizontal.3"
        case .permissions: return "checkmark.shield"
        }
    }
}

@MainActor
final class SettingsNav: ObservableObject {
    static let shared = SettingsNav()
    @Published var page: SettingsPage = .rules
}

@MainActor
enum SettingsWindow {
    private static var window: NSWindow?

    static func show(_ page: SettingsPage?) {
        Perms.shared.refresh()
        Profiles.shared.reload()
        if let page { SettingsNav.shared.page = page }
        if window == nil {
            let size = NSSize(width: 900, height: 620)
            let w = NSWindow(contentRect: NSRect(origin: .zero, size: size),
                             styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView], backing: .buffered, defer: false)
            w.title = "Octo"
            w.titlebarAppearsTransparent = true
            w.titleVisibility = .hidden
            w.isMovableByWindowBackground = true
            w.isOpaque = false
            w.backgroundColor = .clear
            w.appearance = Theme.dark
            w.contentView = glassContent(SettingsView(), size: size, radius: 0)
            w.isReleasedWhenClosed = false
            w.center()
            window = w
        }
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
        window?.orderFrontRegardless()
    }
}

struct SettingsView: View {
    @ObservedObject private var nav = SettingsNav.shared
    @ObservedObject private var store = Store.shared
    @ObservedObject private var perms = Perms.shared
    private let tick = Timer.publish(every: 2, on: .main, in: .common).autoconnect()

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Rectangle().fill(Theme.hairline).frame(width: 1)
            Group {
                switch nav.page {
                case .rules: RulesPage()
                case .profiles: ProfilesPage()
                case .general: GeneralPage()
                case .permissions: SetupPage()
                }
            }
            .padding(.horizontal, 28).padding(.top, 30).padding(.bottom, 22)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(width: 900, height: 620)
        .background(Theme.glassTint)
        .foregroundStyle(Theme.text)
        .onReceive(tick) { _ in perms.refresh() }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 9) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 30, height: 30)
                Text("Octo").font(.system(size: 13, weight: .semibold))
            }
            .padding(.horizontal, 8).padding(.top, 44).padding(.bottom, 14)
            ForEach(SettingsPage.allCases) { page in
                Button { nav.page = page } label: {
                    HStack(spacing: 10) {
                        Image(systemName: page.symbol).font(.system(size: 13))
                            .foregroundStyle(nav.page == page ? Theme.accentLight : Theme.secondary)
                            .frame(width: 18, height: 18)
                        Text(page.title).font(.system(size: 13))
                            .foregroundStyle(nav.page == page ? Theme.text : Theme.secondary)
                        Spacer()
                        if page == .permissions && !perms.allSet {
                            Text("\(perms.doneCount) of 3").font(.system(size: 10, weight: .medium)).foregroundStyle(Theme.warn)
                        }
                    }
                    .padding(.horizontal, 10).frame(height: 32)
                    .background(RoundedRectangle(cornerRadius: 8).fill(nav.page == page ? Theme.selection : .clear))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            Spacer()
            HStack(spacing: 8) {
                Circle().fill(store.isPaused ? Theme.warn : Theme.ok).frame(width: 7, height: 7)
                Text(store.isPaused ? "Routing paused" : "Routing on").font(.system(size: 12))
                Spacer()
                Toggle("", isOn: Binding(get: { !store.isPaused }, set: { on in
                    store.config.paused = !on
                    if on { store.config.pausedUntil = nil }
                }))
                .toggleStyle(.switch).labelsHidden().controlSize(.mini).tint(Theme.accent)
            }
            .padding(.horizontal, 12).padding(.vertical, 11).card(radius: 12)
        }
        .padding(.horizontal, 12).padding(.bottom, 22)
        .frame(width: 214)
        .background(Theme.rail)
    }
}

private func pageHeader(_ title: String, _ line: String) -> some View {
    VStack(alignment: .leading, spacing: 4) {
        Text(title).font(.system(size: 20, weight: .semibold))
        Text(line).font(.system(size: 13)).foregroundStyle(Theme.secondary).fixedSize(horizontal: false, vertical: true)
    }
}

private struct FieldBox: View {
    let placeholder: String
    @Binding var text: String
    var submit: () -> Void
    var body: some View {
        TextField("", text: $text, prompt: Text(placeholder).foregroundStyle(Theme.tertiary))
            .textFieldStyle(.plain).font(.system(size: 13)).onSubmit(submit)
            .padding(.horizontal, 12).frame(height: 34)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.06)))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.hairline, lineWidth: 1))
    }
}

// MARK: Link rules

private struct RulesPage: View {
    @ObservedObject private var store = Store.shared
    @ObservedObject private var profiles = Profiles.shared
    @State private var newSite = ""
    @State private var newProfile = ""
    @State private var error = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            pageHeader("Link rules", "Links you click in Slack, Mail, WhatsApp or any other app open in the profile you pick here.")
            HStack(spacing: 8) {
                FieldBox(placeholder: "Add a site, like figma.com", text: $newSite, submit: add)
                    .onChange(of: newSite) { _, _ in error = "" }
                Picker("", selection: $newProfile) {
                    ForEach(profiles.list) { p in Text(p.display).tag(p.id) }
                }
                .labelsHidden().frame(width: 220)
                Button("Add rule", action: add).pill(primary: true)
            }
            if !error.isEmpty { Text(error).font(.system(size: 12)).foregroundStyle(Theme.danger) }
            if store.config.rules.isEmpty {
                SleepyEmpty(title: "No rules yet", line: "Add a site above, or pick a profile the next time a new link asks.").card()
            } else {
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(Array(store.config.rules.enumerated()), id: \.element.id) { i, rule in
                            row(rule)
                            if i < store.config.rules.count - 1 { Rectangle().fill(Theme.hairline.opacity(0.6)).frame(height: 1) }
                        }
                    }
                }
                .frame(maxHeight: 300).card()
            }
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Links with no rule").font(.system(size: 13, weight: .medium))
                    Text("A rule for a site also covers its subdomains.").font(.system(size: 11)).foregroundStyle(Theme.tertiary)
                }
                Spacer()
                Picker("", selection: $store.config.noRule) {
                    Text("Ask me each time").tag("ask")
                    Divider()
                    ForEach(profiles.list) { p in Text(p.display).tag(p.id) }
                }
                .labelsHidden().frame(width: 220)
            }
            .padding(.horizontal, 14).padding(.vertical, 12).card()
        }
        .onAppear { if newProfile.isEmpty { newProfile = profiles.list.first?.id ?? "" } }
    }

    private func row(_ rule: Rule) -> some View {
        let p = profiles.find(id: rule.profileID, label: rule.label)
        return HStack(spacing: 12) {
            Text(rule.site.prefix(1).uppercased()).font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.secondary)
                .frame(width: 30, height: 30).background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.07)))
            VStack(alignment: .leading, spacing: 2) {
                Text(rule.site).font(.system(size: 13, weight: .medium))
                Text(note(rule.site)).font(.system(size: 11)).foregroundStyle(Theme.tertiary)
            }
            Spacer()
            Image(systemName: "arrow.right").font(.system(size: 11)).foregroundStyle(Theme.tertiary)
            if let p { Avatar(profile: p, size: 20) } else { Circle().fill(Theme.tertiary).frame(width: 20, height: 20) }
            Picker("", selection: binding(rule)) {
                if p == nil { Text("\(rule.label) (not found)").tag(rule.profileID) }
                ForEach(profiles.list) { q in Text(q.display).tag(q.id) }
            }
            .labelsHidden().frame(width: 210)
            Button { store.config.rules.removeAll { $0.id == rule.id } } label: {
                Image(systemName: "xmark").font(.system(size: 11)).foregroundStyle(Theme.tertiary).frame(width: 26, height: 26)
            }
            .buttonStyle(.plain).help("Remove this rule")
        }
        .padding(.horizontal, 14).frame(height: 56)
    }

    private func note(_ site: String) -> String {
        let parts = site.split(separator: ".")
        if parts.count >= 3 { return "Only this part of \(parts.suffix(2).joined(separator: "."))" }
        return "Covers its subdomains too"
    }

    private func binding(_ rule: Rule) -> Binding<String> {
        Binding(
            get: { profiles.find(id: rule.profileID, label: rule.label)?.id ?? rule.profileID },
            set: { id in
                guard let i = store.config.rules.firstIndex(where: { $0.id == rule.id }),
                      let p = profiles.list.first(where: { $0.id == id }) else { return }
                store.config.rules[i].profileID = p.id
                store.config.rules[i].label = p.label
            })
    }

    private func add() {
        guard let site = Store.site(from: newSite) else { error = "Enter a site, like figma.com"; return }
        guard let p = profiles.list.first(where: { $0.id == newProfile }) ?? profiles.list.first else {
            error = "Open Chrome first so the app can see your profiles"; return
        }
        store.setRule(site: site, profile: p)
        newSite = ""
    }
}

// MARK: Profiles

private struct ProfilesPage: View {
    @ObservedObject private var store = Store.shared
    @ObservedObject private var profiles = Profiles.shared

    var body: some View {
        let list = profiles.list.sorted { a, b in
            if (a.windows > 0) != (b.windows > 0) { return a.windows > 0 }
            return a.label.localizedCaseInsensitiveCompare(b.label) == .orderedAscending
        }
        let shared = Array(Set(list.filter(\.sharedName).map(\.label))).sorted()
        VStack(alignment: .leading, spacing: 14) {
            pageHeader("Profiles", "Give each profile a colour, and give it the same colour in Chrome (Customize Chrome › Color) so every window shows where you are. Hide the ones you never switch to.")
            if !shared.isEmpty {
                HStack(spacing: 10) {
                    Image(systemName: "exclamationmark.triangle").foregroundStyle(Theme.warn)
                    Text("Two profiles share each of these names: \(shared.joined(separator: ", ")). Rename one of each in Chrome (click the profile picture › Customize profile) so windows can be told apart.")
                        .font(.system(size: 12)).foregroundStyle(Color(hex: 0xFFCB85)).fixedSize(horizontal: false, vertical: true)
                }
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 12).fill(Theme.warn.opacity(0.10)))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.warn.opacity(0.28), lineWidth: 1))
            }
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(Array(list.enumerated()), id: \.element.id) { i, p in
                        row(p)
                        if i < list.count - 1 { Rectangle().fill(Theme.hairline.opacity(0.6)).frame(height: 1) }
                    }
                }
            }
            .card()
        }
    }

    private func row(_ p: ChromeProfile) -> some View {
        let rules = store.config.rules.filter { $0.profileID == p.id || ($0.label == p.label && !p.sharedName) }.count
        var parts: [String] = []
        if p.windows > 0 { parts.append("\(p.windows) window\(p.windows == 1 ? "" : "s") open") }
        if rules > 0 { parts.append("\(rules) rule\(rules == 1 ? "" : "s")") }
        let sub = p.hidden ? "Hidden from the switcher" : (p.sharedName ? "Same name as another profile" : (parts.isEmpty ? (p.detail.isEmpty ? "Not open" : p.detail) : parts.joined(separator: " · ")))
        return HStack(spacing: 12) {
            Avatar(profile: p, size: 28)
            VStack(alignment: .leading, spacing: 1) {
                Text(p.display).font(.system(size: 13, weight: .medium)).lineLimit(1)
                Text(sub).font(.system(size: 11)).foregroundStyle(p.sharedName && !p.hidden ? Theme.warn : Theme.tertiary)
            }
            Spacer(minLength: 8)
            HStack(spacing: 6) {
                ForEach(Theme.profileSwatches, id: \.self) { c in
                    Circle().fill(Color(hex: c)).frame(width: 15, height: 15)
                        .overlay(Circle().strokeBorder(Color.white, lineWidth: p.colorHex == c ? 2 : 0).padding(-3))
                        .onTapGesture {
                            store.config.colors[p.id] = c
                            Profiles.shared.reload()
                        }
                }
            }
            Toggle("", isOn: Binding(get: { !p.hidden }, set: { show in
                if show { store.config.hidden.removeAll { $0 == p.id } } else if !store.config.hidden.contains(p.id) { store.config.hidden.append(p.id) }
                Profiles.shared.reload()
            }))
            .toggleStyle(.switch).labelsHidden().controlSize(.mini).tint(Theme.accent).help("Show in the switcher and chooser")
            .padding(.leading, 8)
        }
        .padding(.horizontal, 14).frame(height: 52)
        .opacity(p.hidden ? 0.55 : 1)
    }
}

// MARK: General

private struct GeneralPage: View {
    @ObservedObject private var store = Store.shared
    @State private var openAtLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            pageHeader("General", "How Octo behaves day to day.")
            VStack(spacing: 0) {
                toggleRow("Say when a site is open in the wrong profile", "A note offers to move the tab to the right profile.", $store.config.nudge)
                line
                toggleRow("Show a note after a link is routed", "Slides in at the top right for a few seconds, with a Change button.", $store.config.notes)
                line
                toggleRow("Open at login", "Starts quietly in the menu bar when you log in.", $openAtLogin)
                    .onChange(of: openAtLogin) { _, on in
                        do { if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() } }
                        catch { Log.line("open at login: \(error.localizedDescription)") }
                    }
            }
            .card()
            VStack(spacing: 0) {
                HStack {
                    Text("Switch profile").font(.system(size: 13))
                    Spacer()
                    HStack(spacing: 4) { Keycap(key: "⌥"); Keycap(key: "⌘"); Keycap(key: "P") }
                }
                .padding(.horizontal, 14).frame(height: 46)
                line
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Sites where the wrong-profile note stays quiet").font(.system(size: 13))
                        Text(store.config.quietSites.isEmpty ? "None" : store.config.quietSites.joined(separator: ", "))
                            .font(.system(size: 11)).foregroundStyle(Theme.tertiary).lineLimit(1)
                    }
                    Spacer()
                    if !store.config.quietSites.isEmpty { Button("Reset") { store.config.quietSites = [] }.pill() }
                }
                .padding(.horizontal, 14).frame(height: 56)
            }
            .card()
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Uninstall Octo").font(.system(size: 13, weight: .medium))
                    Text("Links go back to Chrome as usual; its settings, log and the app move to the Trash.")
                        .font(.system(size: 11)).foregroundStyle(Theme.tertiary)
                }
                Spacer()
                Button("Uninstall…") { Uninstaller.run() }.pill(danger: true)
            }
            .padding(.horizontal, 14).padding(.vertical, 12).card()
        }
    }

    private var line: some View { Rectangle().fill(Theme.hairline.opacity(0.6)).frame(height: 1) }

    private func toggleRow(_ title: String, _ note: String, _ on: Binding<Bool>) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 13))
                Text(note).font(.system(size: 11)).foregroundStyle(Theme.tertiary)
            }
            Spacer()
            Toggle("", isOn: on).toggleStyle(.switch).labelsHidden().controlSize(.small).tint(Theme.accent)
        }
        .padding(.horizontal, 14).frame(height: 56)
    }
}

// MARK: Set up (first run)

private struct SetupPage: View {
    @ObservedObject private var perms = Perms.shared
    @ObservedObject private var profiles = Profiles.shared

    var body: some View {
        let shared = Array(Set(profiles.list.filter(\.sharedName).map(\.label))).sorted()
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 14) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 56, height: 56)
                VStack(alignment: .leading, spacing: 3) {
                    Text(perms.allSet ? "You're all set" : "Set up Octo").font(.system(size: 20, weight: .semibold))
                    Text(perms.allSet ? "Links now go to the right profile. Octo wiggles in the menu bar each time."
                                      : "Three switches, about a minute. Nothing ever leaves your Mac.")
                        .font(.system(size: 13)).foregroundStyle(Theme.secondary)
                }
            }
            HStack(spacing: 10) {
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.white.opacity(0.08))
                        Capsule().fill(LinearGradient(colors: [Theme.accent, Theme.accentLight], startPoint: .leading, endPoint: .trailing))
                            .frame(width: g.size.width * CGFloat(perms.doneCount) / 3)
                    }
                }
                .frame(height: 4)
                Text("\(perms.doneCount) of 3 done").font(.system(size: 12)).foregroundStyle(Theme.secondary)
            }
            VStack(spacing: 0) {
                step(1, done: perms.accessibility, title: "See Chrome's windows",
                     note: "So ⌥⌘P knows which window belongs to which profile.", action: "Allow") { perms.askAccessibility() }
                line
                step(2, done: perms.automation == noErr, title: "Read the tab in front",
                     note: perms.automation == -1743 ? "Turned off. Switch on Octo › Google Chrome in Automation settings."
                                                      : "Spots a site open in the wrong profile and moves the tab.",
                     action: perms.automation == -1743 ? "Open settings" : "Allow") { perms.askAutomation() }
                line
                step(3, done: perms.defaultBrowser, title: "Catch links from other apps",
                     note: "Makes it your default browser. It sorts links; Chrome opens them.", action: "Make default") { perms.makeDefaultBrowser() }
            }
            .card()
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("\(profiles.list.count) Chrome profiles found").font(.system(size: 13, weight: .medium))
                    Spacer()
                    HStack(spacing: -6) {
                        ForEach(profiles.list.prefix(8)) { p in Avatar(profile: p, size: 24).overlay(Circle().strokeBorder(Color(hex: 0x1C1F25), lineWidth: 2)) }
                    }
                    if profiles.list.count > 8 {
                        Text("+\(profiles.list.count - 8)").font(.system(size: 11)).foregroundStyle(Theme.secondary)
                            .padding(.horizontal, 7).frame(height: 22).background(Capsule().fill(Color.white.opacity(0.08)))
                    }
                }
                if !shared.isEmpty {
                    Label("Two profiles share each of these names: \(shared.joined(separator: ", ")). Rename one of each in Chrome.",
                          systemImage: "exclamationmark.triangle")
                        .font(.system(size: 12)).foregroundStyle(Theme.warn)
                }
                if !profiles.folderReadable {
                    Text("macOS doesn't let the app read Chrome's profile list, so it works through Chrome's windows and Profiles menu. Everything still works.")
                        .font(.system(size: 11)).foregroundStyle(Theme.tertiary).fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(14).card()
        }
    }

    private var line: some View { Rectangle().fill(Theme.hairline.opacity(0.6)).frame(height: 1) }

    private func step(_ n: Int, done: Bool, title: String, note: String, action: String, perform: @escaping () -> Void) -> some View {
        HStack(spacing: 12) {
            ZStack {
                if done {
                    Circle().fill(Theme.ok.opacity(0.16))
                    Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).foregroundStyle(Theme.ok)
                } else {
                    Circle().strokeBorder(Theme.accentLight.opacity(0.8), lineWidth: 1.5)
                    Text("\(n)").font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.accentLight)
                }
            }
            .frame(width: 26, height: 26)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 14, weight: .medium))
                Text(note).font(.system(size: 12)).foregroundStyle(Theme.secondary)
            }
            Spacer()
            if done { Text("Allowed").font(.system(size: 12)).foregroundStyle(Theme.ok) } else { Button(action, action: perform).pill(primary: true) }
        }
        .padding(.horizontal, 14).frame(height: 64)
    }
}

// MARK: Uninstall

@MainActor
enum Uninstaller {
    static func run() {
        let a = NSAlert()
        a.messageText = "Uninstall Octo?"
        a.informativeText = "Links go back to opening in Chrome as usual. Your link rules, settings, log and the app move to the Trash, and it quits. You can put them back from the Trash."
        a.alertStyle = .warning
        a.addButton(withTitle: "Uninstall")
        a.addButton(withTitle: "Cancel")
        NSApp.activate()
        guard a.runModal() == .alertFirstButtonReturn else { return }
        Log.line("uninstall started")
        try? SMAppService.mainApp.unregister()
        if Perms.shared.defaultBrowser, let chrome = Chrome.appURL {
            // macOS asks you to confirm; the rest waits for the answer.
            NSWorkspace.shared.setDefaultApplication(at: chrome, toOpenURLsWithScheme: "http") { _ in
                NSWorkspace.shared.setDefaultApplication(at: chrome, toOpenURLsWithScheme: "https") { _ in
                    Task { @MainActor in trashAndQuit() }
                }
            }
        } else {
            trashAndQuit()
        }
    }

    private static func trashAndQuit() {
        let fm = FileManager.default
        let items = [Store.shared.folder, Log.url, Bundle.main.bundleURL].filter { fm.fileExists(atPath: $0.path) }
        NSWorkspace.shared.recycle(items) { _, err in
            Task { @MainActor in
                if let err { Log.line("uninstall: \(err.localizedDescription)") }
                later(0.5) { NSApp.terminate(nil) }
            }
        }
    }
}
