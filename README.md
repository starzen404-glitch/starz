# STARZ — Private Browser for iPhone & iPad

STARZ is a personal, privacy-first web browser built natively with **SwiftUI** and Apple's **WebKit**.
It has a dark charcoal interface with dusty-pink accents, and adapts its layout to iPhone and iPad.

## Highlights

- **Open All Websites.** One button opens every selected website in the active workspace, each in its own tab.
  Choose the websites in the app: no code changes needed.
- **Workspaces.** Separate collections of website shortcuts, for example Main, Study, Entertainment and Work.
  You can add, edit, delete, reorder and pick the icon of each website.
- **Full browser.** Multiple tabs, a tab switcher, private tabs, back / forward / reload / stop, an address and search bar,
  bookmarks, history, desktop-site mode, find on page, pull to refresh, and link context menus.
- **Privacy.**
  - Everything is stored on the device: no accounts, cloud sync, analytics or telemetry.
  - Private tabs use a throw-away data store.
  - Tracking parameters are stripped from links (utm_*, fbclid, gclid …).
  - You can clear history, cookies and cache, and set camera, microphone, JavaScript and ad permissions per website.
- **Built-in blocker.** Blocks ads, trackers and pop-ups through WebKit content rules. Each part can be switched on or off,
  and you can allow ads on individual sites.
- **Downloads.**
  - Detects videos, audio and files on a page.
  - Downloads show animated progress, with pause, resume and cancel.
  - Files are saved to *Files › On My iPhone/iPad › STARZ › Downloads*, and *Save to Files…* copies them anywhere else.
- **Backup & Restore.** Exports your workspaces, bookmarks and settings to a file, as a safety net.

## Using Open All Websites

1. On the start page, choose a workspace with the **Workspace** picker.
2. Tap **Open All Websites**.

To change which websites open:

- **On the start page:** tap **Edit** next to *Quick Access*, then tap the pink check on a tile to include or exclude it.
  Tap **+ Add** to add a website.
- **In Settings › Workspaces & Open All:** tap a workspace, then switch websites on or off, reorder them, edit them or add new ones.
  Open All options are also here:
  - replace your current tabs,
  - show the first website,
  - load background tabs only when you open them.

## Building the IPA with GitHub Actions

The workflow in `.github/workflows/build.yml` runs on a macOS runner on every push to `main`
(and on pull requests, tags and manual runs). It works like this:

1. Installs [XcodeGen](https://github.com/yonaskolb/XcodeGen) and generates `STARZ.xcodeproj` from `project.yml`.
2. Builds the app for `iphoneos` without code signing.
3. Packages `Payload/STARZ.app` into `STARZ.ipa` and uploads it as the **STARZ-ipa** artifact.
   If you push a tag like `v1.0.0`, the IPA is also attached to a GitHub Release.

To download it, open the **Actions** tab, select the latest run, and download **STARZ-ipa** (a zip that contains `STARZ.ipa`).

If a build fails, the full Xcode log is uploaded as the **xcodebuild-log** artifact.

## Installing with Sideloadly

1. Unzip the artifact and drag `STARZ.ipa` into Sideloadly.
2. Sign with your Apple ID and install.

**Keeping your data:** STARZ stores everything inside its app container. iOS keeps that data across re-signing and updates as long as:

- the **bundle identifier stays `com.starz.browser`**. In Sideloadly's advanced options, don't change or randomise the bundle ID;
- you **install over the existing app** rather than deleting it first.

With a free Apple ID the signature expires after 7 days. Re-sign and install over the top, and your workspaces, bookmarks,
history and downloads stay. For extra safety, use **Settings › Backup & Restore**.

## Building locally (optional)

```bash
brew install xcodegen
```

```bash
xcodegen generate
```

```bash
open STARZ.xcodeproj
```

Requires Xcode 15 or later. The app targets iOS 17.0 and later.

## Project layout

```
project.yml                  XcodeGen project definition (bundle ID, deployment target)
STARZ/
  App/                       App entry, AppStore (local data), Router (navigation)
  Browser/                   BrowserTab (WKWebView), TabManager (tabs, Open All), content blocker, scripts
  Downloads/                 DownloadManager (URLSession + WKDownload)
  Models/                    Workspaces, shortcuts, bookmarks, history, settings
  Support/                   Storage, URL helpers, UIKit presenter
  Theme/                     Colours, typography, shared components and animations
  Views/                     Home, iPhone and iPad layouts, tabs, library, menu, settings
  Resources/Assets.xcassets  App icon and colours
```

## Where your data lives

| Data | Location |
| --- | --- |
| Workspaces, bookmarks, history, settings, permissions, open tabs | `Library/Application Support/STARZ/*.json` (private to the app) |
| Downloads | `Documents/Downloads` (visible in the Files app) |
| Cookies & website data | WebKit's default data store; clear it in Settings |
| Private tabs | In memory only; erased when the last private tab closes |
