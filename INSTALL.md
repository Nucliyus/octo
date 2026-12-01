# Installing Octo

Octo is a small octopus in your menu bar that opens every link in the right Google Chrome profile.

**You need:** a Mac with macOS 14 (Sonoma) or newer, Apple silicon or Intel, and Google Chrome.

## 1. Put it in Applications
Open `Octo-….dmg` and drag **Octo** onto **Applications**. (Got the .zip? Double-click it, then drag Octo into Applications.)

## 2. Open it the first time
Octo isn't from the App Store, so macOS can't check it and blocks the first open:
1. Double-click Octo in Applications. When macOS says it can't be opened, click **Done** (not Move to Trash).
2. Open **System Settings › Privacy & Security** and scroll to the message about Octo.
3. Click **Open Anyway**, enter your Mac password, then click **Open Anyway** again.

(Terminal does the same thing: `xattr -dr com.apple.quarantine /Applications/Octo.app`)

## 3. Three switches
Octo's Set up page opens by itself:
1. **See Chrome's windows**: Allow, then switch on Octo in Privacy & Security › Accessibility.
2. **Read the tab in front**: Allow, then OK when macOS asks to let Octo control Google Chrome.
3. **Catch links from other apps**: Make default, then confirm "Use Octo".

Then add your link rules in Settings › Link rules. Full guide with screenshots: docs/TUTORIAL.md in the project.

Nothing leaves your Mac: Octo has no account and doesn't use the internet.
