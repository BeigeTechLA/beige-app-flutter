# iOS Push Gap Fix Plan: biegeapp (client)

**Created:** 2026-12-03
**Status:** 2026-12-04: unsafe Phase 2 parts reverted, crash safety kept. Device check pending. Nothing committed.
**Sibling plan:** `biegeCPapp/docs/IOS_PUSH_GAP_FIX_PLAN.md`
**Basis:** static review of code and config. Nothing has been built or tested on a device.

Status key: 🔴 Not Started, 🟡 In Progress, 🟢 Completed

## Resume here (updated 2026-12-04)

User decision: revert the unsafe Phase 2 changes, keep crash safety. Done; nothing committed.

Reverted (both apps): `deleteToken()` changes, refresh gate, pending-deletion wait, 5s DELETE cap. Their tests were removed.
The original token gaps and possible logout deadlock remain, to be handled as a separate task with Android retesting.

Kept: logout cleanup continues when Firebase is missing; safer token retry; `AppDelegate` delegate.

Constraint: Android is tested and working and must not break. User's Firebase console is blocked (2-step verification),
so APNs key checks need another project Owner or Editor.
Simulator push check DONE 2026-12-04 (all pass; see `IOS_PUSH_SIM_TEST_REPORT_2026-12-04.md`).
Remaining: real-device push check, badge reset, privacy manifest (beige), entitlements (CP), prod builds, signed IPA check.

## Plan A — iOS-only fixes (approved 2026-12-04, started with A2)

No Dart, Gradle or Android files are touched in this plan.

| Task ID | Description | Files | Status |
|---|---|---|---|
| A2 | CP: align push entitlements with beige. Release-* → `RunnerProd.entitlements` (production), Debug-*/Profile-* → `Runner.entitlements` (development). Changes: Release-dev → production, Profile-prod → development. | `biegeCPapp/ios/Runner.xcodeproj/project.pbxproj` | 🟢 Completed |
| A1 | Both: clear the app icon badge when the app becomes active (`UIScene.didActivateNotification` observer in `AppDelegate`; no new file or plist change). Remove CP's dead `applicationDidBecomeActive` reset. | `ios/Runner/AppDelegate.swift` (both) | 🟢 Completed |
| A3 | Beige: add `PrivacyInfo.xcprivacy` with required-reason APIs UserDefaults `CA92.1` and FileTimestamp `C617.1`; collected-data entries wait for product/legal input. Add to Runner target resources. | `biegeapp/ios/Runner/PrivacyInfo.xcprivacy` (new), `biegeapp/ios/Runner.xcodeproj/project.pbxproj` | 🟢 Completed (API reasons only; collected data pending product/legal) |
| A4 | Both: prod-flavor iOS release build; verify signed app `aps-environment` = production (`codesign -d --entitlements`). Check only, no edits. | none | 🟢 Completed |

Manual test (after A1–A4): install the dev build, send a push, open the app → badge clears; Xcode archive of prod shows push entitlement `production`; App Store Connect upload has no privacy-manifest warning for beige; Android build unchanged (no Android files in diff).

### Earlier notes (2026-12-03, partly superseded)

Nothing is committed. Waiting for the user to choose:

1. **"iOS only" (recommended):** undo all our Dart changes (both apps), do only the Swift and privacy parts of Phase 3, build Android in both apps.
2. **"Undo Phase 2 only":** keep CP's Phase 1 init guards; retest CP Android startup and push taps.
3. **"Fix Phase 2":** keep it, fix the bugs below, fully retest Android logout and push.

User constraint: Android is already tested and working and must not break. Phase 3 was approved before this
constraint; it is on hold and not started. Phase 2 Dart code also runs on Android.

Phase 2 is **not verified**:
- The test run hung for over 6 minutes on the normal (capped) beige code. Cause unknown; prime suspect is the re-entrant
  DELETE test in `test/core/providers/push_session_end_test.dart`. The user declined the kill-and-diagnose command.
- The deadlock fix is unproven. The first version of that test passed even without the cap.
- Last full suites, before that test edit: beige 434 pass / 4 fail, CP 862 pass / 3 fail. No new failing tests versus Phase 1.
- iOS dev debug builds passed after Phase 1 only. No Android build and no device push test has been run.

Open review findings (code reading, not reproduced):
- Both, mainly Android: `deleteToken()` slower than 10s can register a token that then dies.
- The 5s cap does not cancel the DELETE. CP: a late or retried DELETE can remove the same user's new registration.
  Beige: a late expired reply can end a new session.
- Beige, low: a session ending mid-sync can still send a DELETE on expiry. Retry and refresh guards are untested.
- Beige open-chat suppression appears to miss pushed chats (go_router 18.1.1). Unverified.
- Task 3.2 audit supports UserDefaults CA92.1 and FileTimestamp C617.1 only. Collected-data entries need product/legal input.
- Upstream commit 461a210 (notification list) was pulled. It is not our change.

## Decisions (2026-12-03)

- Permission prompt stays at cold start.
- `ios/Podfile.lock` stays gitignored. Pod versions can differ between machines.
- On 401 session expiry, delete the FCM token on the device.
- Cover all gaps in both apps.

## Root cause of the critical gap

Under UIScene, plugins register after `didFinishLaunching`. No notification-center delegate is set by then, so
`firebase_messaging` makes itself the delegate. It answers callbacks itself and does not forward them to
`flutter_local_notifications`. Expected effect: foreground banners hidden and local-notification taps lost.

Fix: set `UNUserNotificationCenter.current().delegate = self` in `AppDelegate`. Flutter then fans callbacks out to both
plugins. Do not use `FLTFirebaseMessagingPlugin.configureNotificationCenterDelegate()`: Firebase stays the delegate.

## Plan

| Phase | Task | Work | Files | Done when | Status |
|---|---|---|---|---|---|
| 1 Critical | 1.0 | Pull the 1 upstream commit; keep the uncommitted `pubspec.yaml` version change | none | Branch up to date | 🟢 |
| 1 Critical | 1.1 | Set the delegate before `super.application(...)`; import `UserNotifications` | `ios/Runner/AppDelegate.swift` | Foreground banner shows and its tap routes | 🟡 |
| 1 Critical | 1.2 | Run `pod install` to completion (`Pods/Manifest.lock` is missing) | local only | `Manifest.lock` matches `Podfile.lock`; iOS dev build passes | 🟢 |
| 2 Tokens | 2.1 | Add `resetToken()`: clear the cached token, then `deleteToken()` with timeout and error guard | `lib/core/notifications/push_notification_service.dart` | Never throws or hangs logout | 🔴 (reverted) |
| 2 Tokens | 2.2 | Call it on logout (after backend DELETE) and on 401 expiry; DELETE failure must not skip it | `lib/core/providers/auth_state_provider.dart` | Old token dead after both paths; immediate re-login registers a new token | 🔴 (reverted) |
| 2 Tokens | 2.3 | Unit tests: success, Firebase error, timeout, DELETE failure, expiry, fast re-login | `test/core/notifications/`, `test/core/providers/` (new) | Pass | 🔴 (reverted) |
| 3 Parity | 3.1 | Clear badge on `UIApplication.didBecomeActiveNotification` (`applicationDidBecomeActive` is not called under UIScene) | `ios/Runner/AppDelegate.swift` | Badge is 0 after opening app | 🔴 |
| 3 Parity | 3.2 | Add a privacy manifest after auditing this app's own API use; add to Runner target | `ios/Runner/PrivacyInfo.xcprivacy` (new), `ios/Runner.xcodeproj/project.pbxproj` | File is in the built app | 🔴 |
| 4 Verify | 4.1 | `flutter analyze`, `flutter test`, dev and prod iOS builds | none | No new failures against baseline | 🔴 |
| 4 Verify | 4.2 | Run the manual tests below on a physical iPhone | none | All pass | 🔴 |

Entitlements need no change: Debug/Profile use development, Release uses production.

## Found in Phase 2

Awaiting the token DELETE during session end could deadlock: a DELETE that returns an expired-session code re-enters
`expireSession()` through the auth interceptor, which waits on the same cleanup. Logout DELETE is now capped at 5s.
Expiry never sends it. Local cleanup does not wait on Firebase; the next token fetch does.

## External checks (user/backend)

| # | Check | Status |
|---|---|---|
| E1 | APNs key uploaded in `biege-app` and `biege-app-live` | 🔴 |
| E2 | Push capability on `com.app.beige.dev` and `com.app.beige` | 🔴 |
| E3 | Backend uses matching Firebase credentials per environment | 🔴 |
| E4 | Payload type (alert or data-only). Data-only iOS pushes are throttled and not delivered after a force-quit | 🔴 |

## Manual Test Summary

| # | State | Steps | Expected |
|---|---|---|---|
| 1 | Foreground | Send alert push | One banner; tap opens target |
| 2 | Foreground | Push for the open chat | No banner |
| 3 | Background | Tap push | Target opens once |
| 4 | Killed | Tap push | Target opens after splash |
| 5 | Background | Data-only push, tap | Local banner; target opens |
| 6 | Any | Badge push, open app | Badge clears |
| 7 | Logged out | Log out, send to old token | No push |
| 8 | Expired | Force 401, send to old token | No push |
| 9 | Re-login | Log in right after logout | New token registered; push arrives |
| 10 | Dev + prod | Inspect signed IPA and push via TestFlight | `aps-environment` is production; push arrives |

## Rollback

Each phase is its own commit. Revert that commit.
