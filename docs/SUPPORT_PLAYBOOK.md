# Yawmi support playbook

Post-launch support for a static app with ~200 users and no server: there is no
database to breach and no user data on our side — notes live on each device. Most
support is "how does this work" and "my notes disappeared" (almost always Safari
eviction). This playbook is the knowledge base that turns problems into minutes.

## How users report problems

- **Contact address** in the app: Settings → Privacy & terms. Most users will come
  through the committee or WhatsApp — that is fine; log the answer here.
- **GitHub Issues** for defects: https://github.com/Uzayr13/asu_planner/issues —
  app version + steps to reproduce. **Never paste note content, backups or any
  user-written text** — the repository is public.

## Tiers

**Known → fix from the playbook and ship. Unknown → gather the facts and ask the
owner. Multiple users affected, or data/security at risk → roll back the website
to the last good tag, ship the fix as the next version, and tell the committee.**

The one Tier-3 command that matters (or: Cloudflare dashboard → Pages → `yawmi` →
Deployments → Rollback):

```bash
git checkout v<last-good> && sh tool/build_web.sh / && \
npx wrangler pages deploy build/web --project-name=yawmi --branch=main && git checkout main
```

Never re-use a version number after a bad release — the fix ships as the next one.
Android/Windows users keep whatever they downloaded until the next release reaches
them; the release notes must say so.

## Standing rule

**Every feature that ships adds an entry below in the same commit.** Use the
template; keep entries to 3–6 lines. Fixing a real problem? Update its entry (or
add one) in the fix's commit.

## Per-feature playbook

### First-run guide
- Symptom: the guide never appears, or reappears after a restore.
- Likely cause: `ui:gettingStartedSeen` absent (cleared by design on exact restore),
  or the post-intro gate raced a cold start.
- Tier: 1 (user question) / 2 (gate itself dead).
- Fix: re-open via Settings → Getting started; if the gate is dead check
  `_NoticeGate` → `GettingStarted.maybeShow` in lib/main.dart + lib/pages/getting_started.dart.
- Prevention: `ui:` keys are excluded from backups by design — document, don't "fix".

### Backup export and import
- Symptom: "Could not save the backup", "Not a valid backup file", import seems to
  lose rows.
- Likely cause: storage full; hand-edited or non-UTF8 file; reserved `backup:`/`ui:`
  keys or a flag/text type mismatch in a hand-made file.
- Tier: 1 (error message) / 2 (any suspected data loss).
- Fix: export before import; use Settings → Restore snapshot (the pre-import undo);
  parser errors name the offending key — hand it back to the user.
- Prevention: never bypass `encodeBackup`/`decodeBackup`; the snapshot must save
  before any merge.

### Update banner
- Symptom: banner never shows although a newer release exists; or "Could not open
  the update".
- Likely cause: GitHub rate limit (60 unauthenticated/hour) or offline — the check
  fails silently by design; or the device has no browser handler for the link.
- Tier: 1.
- Fix: confirm the release exists (`gh release view`); check `kAppVersion` matches
  pubspec (pinned by test/version_test.dart); tell the user to open the release page
  manually.
- Prevention: update-check failures must stay silent — never "fix" them into errors.

### Arabic keyboard panels
- Symptom: panel won't close, wrong letter inserted, cursor jumps.
- Likely cause: cluster (multi-letter) deletion handled wrong, or an external edit
  overwrote in-flight typing.
- Tier: 1.
- Fix: see lib/widgets/arabic_keyboard.dart (clusters delete whole) and the
  EditableBox write chain in lib/widgets/common.dart; re-run test/arabic_keyboard_test.dart
  and test/editable_box_test.dart.
- Prevention: every new typing surface goes through EditableBox + the keyboard tests.

### Habit ticks
- Symptom: dots don't stick, or land on the wrong day/week.
- Likely cause: key shape mismatch — `habit:<monday>:<0-6>` with `weekday - 1`
  (habitKey in lib/widgets/common.dart); a flag read as text or vice versa.
- Tier: 1.
- Fix: verify the key against habitKey; restore the day from backup/snapshot if the
  value was lost.
- Prevention: new flag families must join the typed-key lists in lib/backup/backup.dart.

### Word audio (Hear now)
- Symptom: "Hear now" is silent, or sticks on "Stop".
- Likely cause: missing/corrupt asset under assets/audio/words/, or the player state
  not resetting after a platform error.
- Tier: 1.
- Fix: confirm `NN.mp3` exists for the word index (zero-padded, 25 files); check the
  toggle in lib/audio/word_audio.dart; web assets are bundled — rebuild, don't hotfix.
- Prevention: re-recordings keep the `NN` naming and the 25-file set.

### Offline and service worker
- Symptom: blank page offline; stale build after a deploy.
- Likely cause: sw.js cache keyed to an old version.json; or the worker was
  unregistered. Blank WITH network usually means CanvasKit was loaded from a CDN.
- Tier: 1 (one user) / 3 (deployed bundle broken for everyone).
- Fix: rebuild with `sh tool/build_web.sh /` and redeploy; user hard-reloads once to
  swap the cache; verify with `node tool/offline_check.mjs`.
- Prevention: never build without the canonical tool/build_web.sh (it pins
  `--no-web-resources-cdn`); sw cache identity tracks version.json.

### Install (APK, ZIP, Home Screen)
- Symptom: install option missing; iPhone notes vanish after ~7 days.
- Likely cause: iOS Safari eviction in a normal tab (not a bug — Home Screen install
  is required); stale release assets.
- Tier: 1 (question) / 2 (release asset missing).
- Fix: point at Settings → Getting started; for assets check `gh release view` and
  the CI run — asset names `app-release.apk` / `windows.zip` must match lib/links.dart.
- Prevention: never rename release assets; the Getting started guide carries the
  iPhone warning.

### Storage-full banner
- Symptom: "Storage is full — export a backup from Settings".
- Likely cause: browser/localStorage quota — a write failed (reported once per
  session via Store.onWriteError).
- Tier: 1 (one user) / 3 (many users after a release).
- Fix: user exports a backup and frees space (old snapshots, huge notes); data typed
  after the banner may not have saved — say so plainly.
- Prevention: writes never throw at call sites; keep the one-banner-per-session rule.

### Scroll hint
- Symptom: the "more below" hint sticks on screen, or never appears.
- Likely cause: content genuinely fits (hint correctly absent), or a scroll-metrics
  edge in ScrollMore.
- Tier: 1 (cosmetic).
- Fix: see ScrollMore in lib/widgets/common.dart; pin with test/scroll_more_test.dart.
- Prevention: wrap scrollables in ScrollMore — don't copy its painting elsewhere.

## Alerts (who watches what)

- **GitHub Actions failures** — GitHub emails the repo owner: Settings →
  Notifications → enable "Workflows" failure emails. A red run = a broken build or
  release; treat as Tier 1/2 depending on what broke.
- **Site down** — UptimeRobot (free): New Monitor → type HTTPS → URL
  `https://yawmi.org` → 5-minute interval → Alert Contacts → your email → enable
  "Down". Expect an email within ~10 minutes of an outage.
- **Fixes** — ask Claude Code ("run the support playbook on <symptom>"); this
  playbook is what makes those sessions fast.

## Grow triggers (when the scaled system stops being enough)

- Several user reports a week → add the in-app "Report a problem" prefilled mailto.
- A real security incident, or a support team forms → lockdown matrix + incident
  brief templates (roll back, rotate tokens, audit).
- Multiple maintainers → a pin test enforcing playbook entries per feature.
- Enough signal volume to watch → a standing agent sweep of CI/issues/releases.

## Playbook changelog

| Date | What | Tag |
|------|------|-----|
| 2026-12-06 | Playbook created (scaled support system) | — |
| 2026-12-14 | Arabic keyboard uses the standard layout; settings sheet got a close button | v1.0.1 |
