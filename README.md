# يَوْمي
Bilingual Arabic/English digital planner 2027 for the Arabic Speaking Union — Mauritius.

## Supported platforms

| Platform | How it ships | Notes |
|---|---|---|
| **Web** | Hosted URL | Primary channel. No install |
| **iOS** | Web app, Add to Home Screen | Not a native app. See the storage note below |
| **macOS** | Web app in a browser, or Add to Dock | Not a native app |
| **Android** | Sideload APK + web fallback | Native. Enable install from unknown sources |
| **Windows** | Native zip + web fallback | Native. Built in CI |
| **Linux** | — | **Deliberately out of scope** |

iOS and macOS deliberately have **no native build**. Reaching them as web apps
avoids a full Xcode install, code signing, and the 7-day expiry free Apple IDs
impose. WebKit exempts home-screen web apps from its 7-day storage eviction, so
planner notes survive — **users must add the app to the home screen**. Opening
it in a Safari tab alone is not safe: Safari website data is deleted after
seven days without interaction.

## Run

```bash
flutter pub get
flutter test          # date-math + layout smoke tests
flutter run           # picks a connected device
```

Web is the fastest way to see it in a browser:

```bash
flutter run -d web-server --web-port 8080 --web-hostname 127.0.0.1
```

Note that a debug web build sits blank for ~8s while it compiles; the release
build below paints in about 2s.

## Build for distribution

```bash
zsh tool/build_web.sh             # web   -> build/web
flutter build apk --release       # android -> app-release.apk
flutter build windows --release   # windows -> build/windows/x64/runner/Release
```

Use `tool/build_web.sh` rather than a bare `flutter build web` — it passes
`--no-web-resources-cdn`, without which the app fetches its renderer from
`www.gstatic.com` and renders a **blank page** wherever that host is
unreachable. The script output makes zero external requests.

### How a user gets it

| Platform | Give them | Caveat |
|---|---|---|
| Web | The URL | Easiest. Add to Home Screen on iOS |
| Android | The APK | Must enable install from unknown sources |
| Windows | Zip the release folder | SmartScreen warns first run — More info → Run anyway |
| macOS | Open the URL | Add to Dock for an app-like window |
| iOS | The URL | **Add to Home Screen.** No native app exists |

Android release builds are signed with a real keystore configured in
`android/key.properties` (see `android/key.properties.example`). Without that
file the build falls back to debug signing and is for local testing only.

### CI

`.github/workflows/build.yml` builds web, Android and Windows on every push and
runs the tests first. Windows can only be compiled on a Windows runner, so CI
is the only place it is proven. Each green run attaches the three artifacts
(`web`, `android-apk`, `windows-zip`), downloadable from the run's Artifacts
section for 90 days.

### Hosting the web build

The build is a static folder — `build/web` — that loads no third-party content,
so it can go anywhere you control. The only outbound call is the update check
to GitHub's API (see Security).

**The site lives at `https://yawmi.org`** — Cloudflare Pages behind the domain
the committee directed (Dec 2026). GitHub Pages publishing has been removed and
the site there is disabled: a `github.io` URL is public regardless of this repo
being private, and the planner content is ASU's. The deploy runbook is build
then direct upload:

    sh tool/build_web.sh /
    npx wrangler pages deploy build/web --project-name=yawmi --branch=main

`web/_headers`, `web/robots.txt` and `web/404.html` ride along in every build:
the headers pin the security policy (no framing, no MIME sniffing, and a
content policy that allows the app itself plus the one GitHub call and nothing
else — kept honest by `test/csp_headers_test.dart`), `robots.txt` tells every
crawler to stay out — this is a tool people open from a QR code, not a site to
index — and the 404 page is a branded bilingual dead end with a way home.

Other options if Cloudflare changes:

- **Any static host behind auth** — nginx, Caddy or a NAS on a LAN or VPN.
  Serve `build/web` as the document root.
- **A private server** — `python3 -m http.server 8080 --directory build/web` is
  enough for a trusted network.

Whatever you pick, the base href must match where it is served. Build with
`sh tool/build_web.sh /` for a domain root, or `sh tool/build_web.sh /some/path/`
for a subpath.

## Install and offline

The web build is installable and works with no network. Flutter 3.47 ships a
service worker that unregisters itself, so this is done by two files of our
own: `web/sw.js` (a real offline-first worker) and `web/flutter_bootstrap.js`
(registers it, and deliberately omits `serviceWorkerSettings` — that path is
deprecated and would register Flutter's stub over ours).

**On iOS and macOS — Add to Home Screen.** Share → Add to Home Screen. This is
not optional: Safari deletes website data after seven days in a normal tab, and
only a home-screen install is exempt. A two-card **Getting started** guide
covers this on first visit (re-openable from Settings → Getting started):
card 1 — the right version per platform; card 2 — how Export/Import keeps
your notes safe.

**On Android** the browser offers Install, or Settings has the APK.
**On Windows** Settings has the zip, or just use the web build.

After the first visit the app runs from cache — including the fonts and the
CanvasKit renderer — so it opens with no connection. A new build replaces the
cache on the next online visit.

Verify the offline claim any time:

```bash
sh tool/build_web.sh /
python3 -m http.server 8080 --directory build/web &
node tool/offline_check.mjs
```

It warms the cache, kills the server, reloads, and fails unless the app renders.

## Security

**What this app is.** Notes are stored on your device and nowhere else. There is
no server, no account, and nothing is uploaded. The web build bundles its fonts
and renderer, so no third party is in the path; the app's only network call is a
version check against GitHub when the planner opens, which carries nothing you
write and fails silently offline. Text is drawn to a canvas rather than the DOM,
so notes cannot be interpreted as markup. Settings carries the full privacy and
terms notice.

**What it is not.** There is no app lock: anyone who can unlock the device or
open the browser profile can read the notes. This is a decision, not an
oversight — the committee considered a PIN lock and decided against it
(12 Nov 2026). Treat device access as the trust boundary.

**Backups are the trust boundary.** Importing a JSON file writes into the
store. The parser rejects files that are oversized, malformed, from a future
format version, or that try to write reserved `backup:`/`ui:` keys; nothing is
applied unless the whole file validates, and a snapshot is taken first. Still:
import a file only from someone you trust.

**Signing keys.** The Android release keystore lives outside the repo in
`android/key.properties` (gitignored). Back it up — losing it means users
cannot update without uninstalling, which erases their notes.

## Reverting

Every change is its own commit, tagged and pushed, so you can go back to any
point by name:

```bash
git tag --list 'v*'      # see the list
git checkout v0.2.4      # the state where the month grid first fitted the viewport
git revert <commit>      # undo just that one change
```

The version in `pubspec.yaml` is the single source of truth and bumps with each
tag.

## Responsive layout

The planner fits 320pt phones through desktop and web, portrait and landscape.
`lib/layout/layout.dart` is the single authority for that: width bands, spacing
tokens, and the formulas for month row height, mini-month markers and habit
dots. Breakpoints only change structure; everything else derives from the
available space.

`tool/screenshot_matrix.mjs` screenshots every view at ten viewport sizes into
`shots/` — the only visual regression check, since the UI renders to canvas and
cannot be asserted on directly.

## Structure

```text
lib/
  main.dart               app shell, cover, bottom view bar (Year/Month/Week/Day/Notes/Words)
  theme.dart              colours + fonts (Playfair / Lato / Amiri / Noto Naskh)
  store.dart              shared_preferences autosave (all user text + toggles)
  links.dart              the project's external links + openExternalLink
  layout/layout.dart      the one authority for breakpoints, spacing and row heights
  backup/backup.dart      pure-Dart JSON encode / decode / merge for notes
  backup/backup_io.dart   the thin file-picker edge
  data/content.dart       months, days, the 25-word schedule, ASU events
  data/holidays.dart      Mauritius public holidays 2027 + Christmas 2026
  audio/word_audio.dart   "Hear now" playback (looks for recordings in assets/audio/words)
  widgets/holiday_widgets.dart  holiday list card + day labels
  data/calendar_math.dart Monday-first grid, 57 planner weeks (Dec 2026 - Dec 2027)
  widgets/common.dart     tabs, footer, headers, EditableBox, WordCard, ScrollMore (the subtle more-below hint)
  pages/                  cover, year, month, week, day, notes, words, settings, getting-started guide

web/
  sw.js                   offline-first service worker
  flutter_bootstrap.js    loader; registers sw.js, leaves Flutter's stub alone
LICENSES/
  OFL-1.1.txt             SIL Open Font License for the four bundled fonts
  fonts-notice.txt        the fonts' copyright notices (from the TTFs)
tool/
  build_web.sh            the canonical web release build
  offline_check.mjs       proves the app renders with no server
  screenshot_matrix.mjs   screenshots every view at ten viewport sizes
```

## Views (Dec 2026 - Dec 2027)

| View | Swipe through | Tap to go deeper |
|---|---|---|
| Month | 13 months (Dec 2026 - Dec 2027) | date number -> Day view |
| Week | 57 weeks (Week 1 = 28 Dec 2026 - 3 Jan 2027; the four December lead-in weeks read 49-52; days outside 1 Dec 2026 - 31 Dec 2027 greyed) | day name -> Day view |
| Day | 396 days (1 Dec 2026 - 31 Dec 2027) | - |

The selected date is shared: swiping in one view and switching to another opens
the same date. The app opens on today (clamped to the planner span); switching
tabs after that keeps whatever date you browsed to. Today's date number wears a
navy ring in the Month grid wherever it is visible. The day note is stored once
(`day:<date>`), so it shows identically in the Month cell, the Week row and the
Day page. The Day page's "one Arabic word today" box types through the built-in
Arabic keyboard — the same one the Words page's الكلمة column uses — so it works
even on devices with no Arabic system keyboard; tap the box to type. The ✓
beside it and the week strip's dots are one tracker: ticking either side ticks
the other for that day.

## Public holidays

17 days in `lib/data/holidays.dart`: 16 in 2027 from the Cabinet decision of
28 Aug 2026 (15 holidays; Ganesh Chaturthi falls on a Sunday so Mon 6 Sep is
also off), plus Christmas Day 2026 on the December 2026 page (an annual
statutory holiday).
They show in red: tinted day cells (a marker on phone-width cells, the name
beside the date where the cell is wide enough), red circles in the Year view,
a list under each month, week rows, and a banner on the Day page.
**Eid-Ul-Fitr (10 Mar) is provisional** (moon sighting) and is marked with `*`.
Arabic holiday names are drafts for the ASU team to review. Verify the list
against the Government Information Service / Gazette before release.
World Arabic Language Day (18 Dec, 2026 and 2027) is shown in gold as an ASU
event, not a holiday.

## The word schedule

Twenty-five words on a semi-monthly schedule: one for the launch month of
December 2026 (Market covers the whole month, so early testers see it in
action from 1 Dec), then two per calendar month through 2027. The Month view shows
both words of the month side by side at the top; Week and Day show whichever
word covers the selected date.

Audio is named by **slot number** — `01.mp3` … `25.mp3` in `assets/audio/words/`
(see the README.txt there for the full list). The slot number is the only thing
linking a recording to a word, so it must match the schedule exactly. Until a
file exists the button says "Recording coming soon"; no code change is needed to
add one.

## Backup and restore

The gear on the bottom view bar opens Settings. From there you can move notes
between devices, keep a copy safe, and read the privacy and terms notice.

**To move to a new device**

1. Old device: **Export my notes** → save the `.json` somewhere both devices can
   reach (Drive, email it to yourself, USB).
2. New device: open or install the app → **Import from a file** → pick that file.

Every note travels: day notes, both notes pages, the vocabulary table, week and
day priorities, the schedule, habit dots and checkboxes. The same file works
across platforms — export from the Android APK and import into the web app.

**What import does**

Importing **merges**, it never wipes the device. Where both have a note for the
same key, the **backup wins**. Anything the device has that the file does not
mention is left alone. Before anything is written, a snapshot of the current
notes is kept and the app tells you what will change ("12 to add · 3 to
replace").

**If an import goes wrong**

**Restore snapshot** puts things back. It is a swap: restoring makes the state
it replaced the new snapshot, so tapping restore again undoes the restore.
Note the slot is one-deep — a second import overwrites it. For a permanent copy
keep the exported `.json` file, which is why the sheet says to export before
importing.

**Not automatic sync.** Export copies the data at that moment; it does not link
devices. If you re-import an old file later, it overwrites whatever you changed
since. The habit that avoids surprises: export just before you switch, import
just after.

## Support

Problems go to the contact address in Settings → Privacy & terms, or GitHub
Issues for defects (version + repro steps — never paste note content). Fixes and
known issues live in [`docs/SUPPORT_PLAYBOOK.md`](docs/SUPPORT_PLAYBOOK.md) —
every feature ships a playbook entry alongside its code.

## Known gaps / next steps

- **No automatic sync.** Notes are local; moving devices means export then
  import (see Backup and restore). PDF export and cloud sync remain Phase 2 in
  the spec.
- **Word schedule:** all 25 words are in, from the committee's list. Have the
  ASU team proof-read the Arabic diacritics and notes in `lib/data/content.dart`.
- **Eid-Ul-Fitr (10 Mar 2027) is provisional** (moon sighting) and the Arabic
  holiday names are drafts. Verify against the Gazette before release.
- Page layouts follow the screenshots by eye; compare on a device and fine-tune spacing.
- Not yet built (Phase 2): reminders, PDF export, streak counter, backup/sync.
- **It is a 2027 planner.** `planYear` and the holiday table are hardcoded;
  2028 needs new data and a re-check of the 57-week maths.
- **No app lock — by decision.** The committee considered a PIN lock and
  decided against it (12 Nov 2026); device access is the trust boundary.
  Revisit only if the committee reopens it.
