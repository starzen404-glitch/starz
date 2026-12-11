# STARZ — Private Browser for iPhone & iPad

STARZ is a personal, privacy-first web browser built natively with **SwiftUI** and Apple's **WebKit**.
It has a compact navy-black console interface with six colour themes and technical fonts, and adapts its
layout to iPhone and iPad.

## Highlights

- **Open All Websites.** One button opens every selected website in the active collection, each in its own tab,
  after a confirmation that lists them. Choose the websites in the app: no code changes needed.
- **Collections.** Separate sets of website shortcuts, for example Main, Study, Entertainment and Work.
  You can add, edit, delete, reorder and pick the icon of each website.
- **Full browser.** Multiple tabs, a tab switcher, private tabs, back / forward / reload / stop, an address and search bar,
  bookmarks, history, desktop-site mode, find on page, pull to refresh, and link context menus.
- **Privacy.**
  - Everything is stored on the device: no accounts, cloud sync, analytics or telemetry.
  - Private tabs use a throw-away data store.
  - Tracking parameters are stripped from links (utm_*, fbclid, gclid …).
  - You can clear history, cookies and cache, and set camera, microphone, JavaScript and ad permissions per website.
- **Ad and tracker blocker.** See [Ad blocker](#ad-blocker) below.
- **Appearance.** Themes (Arctic, Matrix, Nebula, Titanium, Crimson, Pink), accent colours, fonts (Futuristic,
  Orbitron, Rajdhani, Share Tech Mono, System, SF Mono), font size and control size.
- **Downloads.**
  - Detects videos, audio and files on a page.
  - Before a download starts, STARZ shows its file name (editable), title, format and size, or *Unknown* when the
    server doesn't say.
  - Downloads show animated progress, with pause, resume and cancel.
  - Files are saved to *Files › On My iPhone/iPad › STARZ › Downloads*, and *Save to Files…* copies them anywhere else.
- **Backup & Restore.** Exports your collections, bookmarks and settings to a file, as a safety net.

## Using Open All Websites

1. On the start page, tap a collection in the **Collections** list.
2. Tap **Open All Websites**, check the list and tap **Open All**.

To change which websites open:

- **On the start page:** tap **Edit** next to the collection's websites, then tap the check on a tile to include or
  exclude it. Tap **+ Add** to add a website.
- **In Settings › Collections & Open All:** tap a collection, then switch websites on or off, reorder them, edit them or add new ones.
  Open All options are also here:
  - replace your current tabs,
  - show the first website,
  - load background tabs only when you open them.

## Ad blocker

Blocking runs inside WebKit as compiled content rules, so blocked requests never leave the device.

| Level | What it adds |
| --- | --- |
| Off | Nothing is blocked |
| Low | STARZ's own ad and tracker server lists, URLhaus malware domains, your own filters and added lists |
| Balanced (default) | EasyList and EasyPrivacy: most ads, trackers and pop-unders |
| High | Site-specific element hiding, Fanboy's Annoyances, cross-site script pop-ups and tab-under redirects blocked |
| Extreme | All third-party scripts, frames and cookies, and all script pop-ups. Breaks many sites |

- **Filter lists** are bundled (`STARZ/Resources/FilterLists`) and update automatically every 4 days, or with
  *Update Lists Now*. You can add lists by URL (Adblock Plus syntax or hosts files) and write your own filters.
- **Pop-ups and redirects:** pages can't open windows without a tap; pop-ups and redirects to ad or malware servers
  are stopped at every level.
- **Block App Redirects** keeps YouTube, Google and App Store links in STARZ. A page can open another app only
  after you tap a link and confirm.
- **Allowlist and JavaScript:** switch blocking or JavaScript off per site from the page menu or in Settings.
- **Statistics** count blocked ads, trackers, malware, pop-ups, redirects and app launches. WebKit doesn't report
  what its content rules block, so request counts come from matching the hosts a page asks for. They're a minimum.

What WebKit can't do: scriptlets and procedural cosmetic filters (`#?#`, `##+js`, `:has-text`) are skipped and counted
as unsupported; YouTube's own in-video ads are served from the same servers as the video and can't be blocked by URL.

Filter lists: EasyList, EasyPrivacy (easylist.to) and Fanboy's Annoyance List (fanboy.co.nz), GPLv3 / CC BY-SA 3.0;
URLhaus (abuse.ch), CC0. Fonts: Orbitron, Rajdhani, Share Tech Mono, SIL Open Font License (`STARZ/Resources/Fonts`).

### Checking the blocker on Linux

```bash
swiftc STARZ/Browser/FilterConverter.swift Tools/FilterChecks/main.swift -o /tmp/filterchecks && /tmp/filterchecks STARZ/Resources/FilterLists/*.txt
```

```bash
Tools/BlockerChecks/build.sh /tmp/blockerchecks && /tmp/blockerchecks/blockerchecks
```

The first checks the list converter and prints per-list statistics. The second runs the real `ContentBlocker` pipeline
(compile, cache, levels, custom filters, updates) against a stand-in WebKit store.

## Building the IPA with Codemagic

Codemagic is the only service used to build the iOS app. The `starz-unsigned-ipa` workflow in `codemagic.yaml`
runs on a Mac mini M2 and builds the `claude/starz-browser` branch:

1. Installs [XcodeGen](https://github.com/yonaskolb/XcodeGen) and generates `STARZ.xcodeproj` from `project.yml`.
2. Builds the app for `iphoneos` without code signing.
3. Packages `Payload/STARZ.app` into `STARZ.ipa`, which Codemagic keeps as the build artifact.

Start builds manually from the Codemagic website and download `STARZ.ipa` from the finished build.

## Installing with Sideloadly

1. Unzip the artifact and drag `STARZ.ipa` into Sideloadly.
2. Sign with your Apple ID and install.

**Keeping your data:** STARZ stores everything inside its app container. iOS keeps that data across re-signing and updates as long as:

- the **bundle identifier stays `com.starz.browser`**. In Sideloadly's advanced options, don't change or randomise the bundle ID;
- you **install over the existing app** rather than deleting it first.

With a free Apple ID the signature expires after 7 days. Re-sign and install over the top, and your collections, bookmarks,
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
  Browser/                   BrowserTab (WKWebView), TabManager (tabs, Open All), content blocker,
                             filter-list converter, scripts
  Downloads/                 DownloadManager (URLSession + WKDownload)
  Models/                    Collections, shortcuts, bookmarks, history, settings
  Support/                   Storage, URL helpers, UIKit presenter
  Theme/                     Colours, typography, shared components and animations
  Views/                     Home, iPhone and iPad layouts, tabs, library, menu, settings
  Resources/                 App icon, bundled filter lists and fonts
Tools/                       Linux self-checks for the ad blocker
```

## Where your data lives

| Data | Location |
| --- | --- |
| Collections, bookmarks, history, settings, permissions, open tabs, filter lists, blocker statistics | `Library/Application Support/STARZ/*.json` (private to the app) |
| Downloads | `Documents/Downloads` (visible in the Files app) |
| Cookies & website data | WebKit's default data store; clear it in Settings |
| Private tabs | In memory only; erased when the last private tab closes |
