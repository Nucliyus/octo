# Octo tutorial

A step-by-step guide, from download to never thinking about Chrome profiles again. The screenshots use made-up profile names: **Work**, **Studio**, **Testing**, **Channel**, **Alex**.

## The problem in one picture

Say you have three Chrome profiles:

| Profile | Signed in as | Used for |
|---|---|---|
| Work | you@company.com | Claude, Google Docs, Slack |
| Studio | studio@company.com | ElevenLabs, Higgsfield |
| Channel | channel@company.com | YouTube Studio, Figma |

Without Octo, a teammate's ElevenLabs link in Slack opens in whichever profile you used last, say *Work*, where you're not signed in to ElevenLabs. Connecting ElevenLabs to Claude as an MCP connector is the same story: Claude opens the sign-in page in your default browser, it lands in the wrong profile, and you authorise the wrong account or start signing out and in.

With Octo you set `elevenlabs.io → Studio` once. Every ElevenLabs link, including the connector's sign-in page, now opens in *Studio*, where you're already signed in.

## 1. Install

1. Download **Octo-1.0.dmg** from the Releases page and open it.
2. Drag **Octo** onto **Applications**.
3. Double-click Octo. macOS says it can't check it, because it isn't from the App Store. Click **Done**.
4. Open **System Settings › Privacy & Security**, scroll to the message about Octo and click **Open Anyway**.

Octo appears in the menu bar as a small octopus.

## 2. Set up (about a minute)

The Set up page opens by itself the first time.

![Set up page with three steps](images/settings-permissions.png)

1. **See Chrome's windows**: click *Allow*, then switch on **Octo** in *System Settings › Privacy & Security › Accessibility*. Octo uses this only to read Chrome's window titles (they end in the profile's name) and its Profiles menu.
2. **Read the tab in front**: click *Allow* and choose **OK** when macOS asks to let Octo control Google Chrome. This powers the wrong-profile note.
3. **Catch links from other apps**: click *Make default* and confirm **Use Octo** in the macOS dialog. Octo becomes your default browser; it only sorts links, and Chrome still opens them.

If Chrome shows "Google Chrome isn't your default browser", close the banner, but don't click *Set as default*, or links will skip Octo.

## 3. Give each profile a colour

*Settings › Profiles.* Each profile shows as a coloured initial everywhere in Octo. Pick a colour, then give the profile the same colour in Chrome (*Customize Chrome › Color*) and you'll always know which window you're in. Switch off profiles you never use; they disappear from the switcher and chooser (searching still finds them).

![Profiles page with colour swatches](images/settings-profiles.png)

If two profiles have the same name, Octo warns you. Rename one in Chrome (click the profile picture › *Customize profile*).

## 4. Add your rules

*Settings › Link rules.* Type a site, pick the profile, click **Add rule**.

![Link rules](images/settings-rules.png)

Good first rules:

- Each **AI tool** goes to the profile signed in to it: `elevenlabs.io`, `higgsfield.ai`, `claude.ai`, `chatgpt.com`, `cursor.com`.
- **Work documents** go to the work profile: `docs.google.com`, `notion.so`, `figma.com`.
- **Your channel** goes to its own profile: `studio.youtube.com`.

A rule covers subdomains (`elevenlabs.io` also matches `app.elevenlabs.io`). `docs.google.com` only matches Docs, not Gmail or Drive.

**Links with no rule** can either ask you each time (the default) or always go to one profile.

You don't have to add everything now. A site with no rule asks you once (step 5).

## 5. Everyday use

**A link with a rule** opens in its profile, and a note slides in at the top right. Octo rides the progress bar, and hovering holds the note. **Change** sends the link to a different profile and updates the rule.

![Link opened note](images/note.png)

**A site with no rule** brings up the chooser. Profiles with open windows come first. Press a number, use the arrows and Return, or type to search. Leave *Always open … in this profile* ticked and it won't ask again. Esc opens the link in Chrome as usual.

![Chooser](images/chooser.png)

**⌥⌘P** opens the switcher from anywhere. It jumps to a profile's window, or opens one if the profile has none.

![Switcher](images/switcher.png)

**Inside Chrome**, links stay in the profile you're in, because macOS doesn't hand them to Octo. If you open a site that has a rule in the wrong profile, Octo offers to move the tab. *Don't ask again* turns this off for that site.

![Wrong profile note](images/nudge.png)

**The menu-bar Octo** shows your recent links, *Pause for 1 hour* (links go to Chrome as usual) and Settings. It gives a little wiggle each time it routes a link.

![Menu](images/menu.png)

## 6. Walkthrough: connecting an MCP server without the account mix-up

1. Make sure the tool's own account is signed in in one profile, for example ElevenLabs in *Studio*.
2. Add the rule `elevenlabs.io → Studio`.
3. In your AI app (Claude desktop or Claude Code, Cursor, ChatGPT…), add the connector or MCP server and click *Connect*.
4. The app opens the sign-in or approval page in your default browser, which is Octo. Octo sends it to *Studio*, where you're already signed in. Approve it and go back to the app.

If the sign-in page sits on a shared domain such as `accounts.google.com`, don't make a rule for that domain: it would send every Google sign-in to one profile. Leave it without a rule, and the chooser will ask you each time.

## 7. Settings › General

![General](images/settings-general.png)

- Switch the wrong-profile note and the link note on or off.
- **Open at login** keeps Octo in the menu bar after a restart. Even when it's off, macOS starts Octo when a link is clicked.
- **Uninstall…** hands links back to Chrome, moves Octo's settings, log and the app to the Trash, and quits.

## Troubleshooting

| What you see | What to do |
|---|---|
| "Octo can't be opened" | System Settings › Privacy & Security › Open Anyway (step 1). |
| Links from Slack still open in Chrome's last profile | Octo isn't the default browser: Settings › Set up › Make default. |
| A link opened in the wrong profile | Click **Change** on the note. To fix it for good, edit the rule in Settings › Link rules. |
| ⌥⌘P does nothing in a window | Another app has the shortcut. Close it, or use the menu: Octo › Switch profile. |
| Set up shows a step as not done after an update | Builds that aren't signed with a fixed certificate lose permissions after an update. Switch Octo off and on again in Accessibility. |
| Two profiles look the same | Rename one in Chrome. Window titles only carry the profile's name. |
