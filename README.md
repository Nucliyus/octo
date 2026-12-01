<p align="center"><img src="docs/images/icon.png" width="140" alt="Octo icon: a frosted lavender octopus"></p>

<h1 align="center">Octo</h1>
<p align="center"><b>Every link opens in the right Chrome profile.</b><br>A tiny Mac menu-bar app for people who live in several Google Chrome profiles.</p>

<p align="center"><a href="docs/demo.mp4"><img src="docs/demo.gif" width="760" alt="Octo demo: a team-chat link and an MCP connector sign-in both open in the Studio profile, a new site asks once, ⌥⌘P switches profiles, and a tab in the wrong profile moves with one click"></a><br><sub>44-second demo with sample profiles · <a href="docs/demo.mp4">watch the MP4</a></sub></p>

## Why

If you use Chrome profiles, you know this one. Your accounts live in different profiles: your work email in one, a client in another, and the tool accounts (ElevenLabs, Higgsfield, Figma, a second Google account) in a third. But every link you click in Slack, Mail, WhatsApp or Notion opens in **whichever profile you used last**. So you land signed in as the wrong person, copy the link, switch profiles, paste it, and do that again twenty times a day.

It gets worse with AI apps. When you **connect an MCP server or a connector** in Claude (desktop or Claude Code), Cursor, ChatGPT and others, the app opens a sign-in page in your default browser. If that page opens in the profile where you're logged in to a different account, you either authorise the wrong account or have to sign out and back in. Claude on one email and ElevenLabs on another means every connection is a fight.

Octo fixes it. You tell it once that `elevenlabs.io` belongs to your *Studio* profile and `claude.ai` to *Work*, and from then on those links, including connector sign-ins, open straight in the profile that's already signed in. A site Octo hasn't seen yet asks you once and remembers.

## What it does

| | |
|---|---|
| <img src="docs/images/chooser.png" width="300" alt="Chooser"> | **New site? It asks once.** Pick a profile, tick "Always open here", done. Number keys and arrows work. |
| <img src="docs/images/switcher.png" width="300" alt="Switcher"> | **⌥⌘P jumps between profiles.** Open profiles show their windows; the rest open a new window. |
| <img src="docs/images/nudge.png" width="300" alt="Wrong profile note"> | **Wrong profile? It says so.** Opened ElevenLabs in the wrong profile from inside Chrome? One click moves the tab. |
| <img src="docs/images/menu.png" width="300" alt="Menu"> | **Octo lives in the menu bar.** Recent links, pause for an hour, settings. It gives a little wiggle each time it routes a link. |

Settings are one window: link rules, a colour for each profile, which profiles show in the switcher, and a first-run setup.

<p align="center"><img src="docs/images/settings-rules.png" width="640" alt="Settings, Link rules"></p>

**Full walkthrough with screenshots: [docs/TUTORIAL.md](docs/TUTORIAL.md)**

## Install

1. Download `Octo-1.0.dmg` from [Releases](../../releases), open it and drag **Octo** into **Applications**.
2. Octo isn't from the App Store, so the first time macOS blocks it: open **System Settings › Privacy & Security** and click **Open Anyway**.
3. Octo's Set up screen walks you through three switches: see Chrome's windows (Accessibility), read the tab in front (Automation for Chrome), and make Octo your default browser. It only sorts links; Chrome still opens them.

Details and troubleshooting: [INSTALL.md](INSTALL.md).

**Needs:** a Mac with macOS 14 (Sonoma) or newer, Apple silicon or Intel, and Google Chrome. Mac only.

## Privacy

- **No internet.** Octo has no network code, no account and no analytics.
- It reads three things: Chrome's window titles (to know which profile a window belongs to), the address of the tab in front while Chrome is the active app (for the wrong-profile note), and the names in Chrome's Profiles menu.
- It never touches passwords, cookies, history or page content.
- Your rules live in `~/Library/Application Support/Octo/config.json`; a small log of which site went to which profile is in `~/Library/Logs/Octo.log`.
- Links are handed to Chrome as plain data through macOS, never through a shell.

## How it works

- Octo registers as the default browser, so macOS hands it every `http(s)` link clicked outside Chrome.
- It matches the link's site against your rules (a rule for `elevenlabs.io` also covers `app.elevenlabs.io`; the most specific rule wins).
- It opens the link in that profile: by raising one of the profile's windows and adding a tab, by picking the profile from Chrome's Profiles menu when it has no window open, or with `--profile-directory` when Chrome's profile list is readable. If anything fails, the link opens in Chrome as usual. A link is never lost.
- Links you click inside Chrome stay in Chrome; that's what the wrong-profile note is for.

## Build from source

```bash
git clone https://github.com/Nucliyus/octo.git && cd octo
./build.sh install        # builds Octo.app, copies it to /Applications and starts it
./share.sh                # universal build plus dist/Octo-<version>.dmg and .zip
```

Plain `swiftc`, no Xcode project and no dependencies. `tools/make_icon.swift` draws the icon; `Octo.app/Contents/MacOS/Octo --snapshot <folder>` renders every screen with sample profiles (that's how the screenshots here were made), and `tools/make_demo.swift` turns `--demo-assets` renders into the demo video (instructions at the top of the file).

## Known limits

- Two Chrome profiles with the same name can't be told apart from window titles: rename one.
- ⌥⌘P is also Finder's "Show Path Bar" shortcut; Octo takes it while running.
- Not notarized by Apple (that needs a paid developer account), hence the one-time Open Anyway.

## Licence

MIT. See [LICENSE](LICENSE).
