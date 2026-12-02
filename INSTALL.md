# Installing Cap

Cap is free and open source. It is signed with an Apple Developer ID and notarized by Apple, so it installs like any other Mac app you download.

## Before you start

- macOS 13 or later, on an Apple silicon Mac (M1 or newer).
- Claude Code or the Claude desktop app, signed in with a **Pro, Max or Ultra** plan.

## Step 1. Download

Download `Cap-<version>.dmg` from [cap.kelson.ai](https://cap.kelson.ai) or the [Releases](../../releases) page.

The first time, Safari may ask whether to allow downloads. Release files are served by GitHub from `release-assets.githubusercontent.com`. Click **Allow**.

## Step 2. Move Cap into Applications

Open the downloaded file and drag **Cap** onto **Applications**.

<img src="assets/install/01-dmg-window.png" width="420" alt="The Cap installer window: the Cap icon on the left, an arrow pointing to the Applications folder on the right, and the words Drag Cap to Applications.">

## Step 3. Open Cap

Open **Cap** from Applications. macOS asks once: “Cap” is an app downloaded from the Internet. Are you sure you want to open it? It adds that Apple checked it for malicious software and none was detected. Click **Open**.

Once Cap is running from Applications, it may ask whether to eject the installer disk and move the file you downloaded to the Trash. Click **Eject and Move to Trash** to clear both, or **Not Now** to keep them. macOS may ask whether Cap can access your Downloads folder so it can move the file. If you say no, the disk is still ejected, the file stays where it is, and Cap tells you so, so you can delete it yourself. Cap asks once.

<img src="assets/install/06-eject-installer.png" width="300" alt="A macOS dialog titled Eject the Cap installer? It says Cap is installed and can eject the installer disk, with two buttons: Eject and Move to Trash, and Not Now.">

Then Cap's welcome window takes it from here.

## Check your download (optional)

- **Fingerprint.** Each release page shows a SHA-256 fingerprint. In Terminal, run `shasum -a 256 ~/Downloads/Cap-<version>.dmg` and compare. If they differ, do not open it.
- **Apple's check.** Run `spctl -a -vv /Applications/Cap.app`. It should say `source=Notarized Developer ID`.
- **The code.** All of it is in this repository, and you can [build it yourself](README.md).

## Other messages you can expect

- **"Cap would like to send you notifications."** This is your choice. Cap uses them for limit alerts and sign-in reminders. You can change it later in Cap's Settings.
- **"Cap can run in the background."** If you turn on "Open Cap at login", macOS tells you about it. That is expected.
- **A Claude sign-in window.** If you are signed out of Claude Code, Cap asks Claude Code to start its normal browser sign-in. You sign in with Claude directly. Cap never sees your password.

<!-- SCREENSHOT STILL NEEDED: notifications prompt, background banner (capture during the clean-user test) -->

## Updates

If you turn on automatic checks, Cap asks cap.kelson.ai once a day and shows a small red dot on its Settings icon when a new version is out. You can also check by hand at any time. Click **Install update** in Settings, Updates: Cap downloads the new version, checks its signature and restarts itself. (If you are on version 1.1.0 or older, update by hand once: quit Cap, open the new download, drag **Cap** onto **Applications** and choose **Replace**. After that, updates are one click.)

## Something not working?

Open an [issue](../../issues) and say what you saw. Please do not include your Claude login, tokens or conversations. Cap never needs them. To remove Cap, see "Uninstall" in the [README](README.md).
