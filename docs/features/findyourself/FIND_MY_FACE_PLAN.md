# Find My Face — Plan (v2)

> Status: **CODE-COMPLETE 2026-12-17 — only device QA left** (`FIND_MY_FACE_QA_CHECKLIST.md`) · Branch: `find-my-face` · not yet committed
> Sources: `docs/features/findyourself/Find Yourself API Flow.md`, 3 web screenshots, UX review (7 points) + follow-up decisions D1–D6.
> v2 changes vs v1: photo preview + explicit search, simpler first screen, folder recognisability, scan summary + retry, lifecycle rules, bigger photos, accessibility/permissions, consent, folder cap, `photo_view`.

## 1. Goal

User chooses shoot folders → adds a selfie/photo → previews it → taps **"Find my photos"** → backend runs one face-scan job per folder → app shows combined matches → user views (zoom), downloads, shares.

Entry: **side drawer** (`DrawerScreen`). Bottom nav unchanged. **Client app only** — no role gating needed (`DioClient` hardcodes `user_type: 3`).

## 2. Entry & routing

| Topic | Decision |
|-------|----------|
| Drawer item | After "File Manager", label **"Find My Face"**, `Icons.search`. `_DrawerMenuItemData` gains optional `IconData? icon` (tint active `AppColors.white` / inactive `AppColors.white70`) |
| Guest | Login dialog — existing drawer guard (`route != '/'`) covers it |
| Screen route | `/find-my-face`, name `find_my_face`, Drawer section of `router.dart` (~line 1010), opened via `context.goNamed` like File Manager |
| Viewer route | `/find-my-face/photo`, name `find_my_face_photo`, opened with **`context.pushNamed`** (screen stays mounted underneath → state preserved, see §7) |

## 3. User flow

```
Choose folders ─► Add photo (Take selfie | Choose photo) ─► Preview ─► "Find my photos"
                                                              │
                                              Change photo ◄──┘
   first search only: Consent sheet ─► Agree & continue
   ─► Uploading photo ─► Searching (n of m folders) ─► Results (+ Retry failed folders)
```

## 4. Screens

### 4.1 FindMyFaceScreen — states

**A. Start (nothing chosen)** — task-first, no noise:

```
┌──────────────────────────────┐
│ ←  Find My Face              │  back = SvgPicture.asset(AppAssets.back, height: 24)
├──────────────────────────────┤
│ Find photos of yourself      │  titleLarge
│ Choose your shoot folders and│  bodyMedium, secondary colour
│ add a selfie to get started. │
│                              │
│ Folders                      │  titleSmall
│ ┌──────────────────────────┐ │
│ │ Choose folders         ▾ │ │  tap → FolderPickerSheet
│ └──────────────────────────┘ │
│ Choose at least one folder.  │  bodySmall, NEUTRAL colour (not amber)
│                              │
│ Your photo                   │  titleSmall
│ ┌────────────┐┌────────────┐ │
│ │📷 Take     ││🖼 Choose   │ │  ≥48dp, disabled until ≥1 folder
│ │  selfie    ││  photo     │ │
│ └────────────┘└────────────┘ │
└──────────────────────────────┘
```
- No background-indexing text, no candidate caption (dropped — D6), no empty results card. Results section appears only once a search starts.

**B. Folders chosen** — field reads "3 folders selected"; below it chips for first **2** + "+1 more" chip (tap → opens sheet). Chips show `projectName` (fallback `folderName`), removable (✕, 48dp hit area).

**C. Preview (photo chosen, not searched)**:
```
│ ┌────────┐  Use a clear photo with  │  bodySmall guidance
│ │ selfie │  only your face visible. │
│ │preview │  [Change photo]          │  text button
│ └────────┘                          │
│ ┌──────────────────────────────────┐│
│ │        Find my photos            ││  primary filled button, full width (with gutter)
│ └──────────────────────────────────┘│
```
- Validation at pick time (before preview): JPEG/PNG, ≤ 5MB; HEIC/other re-encoded to JPEG (`image_picker` `maxWidth: 1600, imageQuality: 85`). Too large → inline error under preview area (this is a real problem → error styling allowed).
- "Find my photos" disabled if 0 folders.

**D. Searching** — inputs locked (folder field + Change photo disabled), "Cancel search" text button. Results section appears full-width:
```
│ Uploading photo…                     │  stage 1 (LinearProgressIndicator, determinate from onSendProgress)
│ ── then ──                           │
│ Searching 2 of 4 folders · 12 photos found   ▾ │  summary row, tap to expand
│   ✓ Corporate Shoot – Harsh  · 8 photos        │  expanded folder rows: icon + TEXT status
│   ⟳ Wedding – Rach           · Searching       │
│   ⏱ Wedding – Rach #5979     · Taking longer than usual │
│   ⚠ Event – X                · Couldn't search  │
│ [grid of matches so far — grows as folders complete] │
```
- Stages are distinct strings: **"Uploading photo"**, **"Searching"**, **"Taking longer than usual"** (soft, after 60s; polling continues).
- Hard stop at 5 min per job → folder status "Still processing" + **"Check again"** action (re-polls same `jobId`). Copy never claims the backend stopped.

**E. Done**
- Summary: "12 photos found in 4 folders" (or "… · 1 folder couldn't be searched").
- **"Retry failed folders"** button when ≥1 folder failed/timed-out. Completed matches stay visible.
- Empty: "No photos found" **only** when every folder completed with 0 matches. Partial failure never shows the no-match state.
- Face guidance (D5): `noFaceDetectedInScanImage` → "We couldn't find a face in your photo. Use a clear, front-facing photo." + Change photo. `queryFacesDetected > 1` → results shown + notice "More than one face detected — results may include other people. Use a photo with only your face."
- Inputs unlocked. Changing folders/photo after results → results kept, banner **"Selection changed · Search again"** (results are labelled as from the previous search; never silently re-meaning).

### 4.2 FolderPickerSheet (`DraggableScrollableSheet`)
- Data: workspaces API returns **all folders in one response** (backend confirmed, D1) → search and selection always cover the whole library. No paging.
- Search field "Search folders" → filters `projectName` + `folderName`. Empty result: "No folders match "<query>"" (definitive is correct — full list).
- Row: checkbox · **`projectName`** (bodyMedium, wraps, primary) · `folderName` underneath (bodySmall, secondary, wraps) · trailing status label. **No "Project" chip.**
- Status label = icon + text, understandable without colour: "⟳ Preparing" / "✓ Ready" / "⚠ Indexing failed". Unknown/error → no label. Fetched lazily per visible row, cached per `externalId`, in-flight dedupe, max 4 concurrent.
- **Cap 10 folders per search** (D2): at 10, unchecked rows disabled + hint "Up to 10 folders per search". "Select all" shown only when total folders ≤ 10. "Clear" disabled when none selected.
- Sticky "Done (n)" button.

### 4.3 FaceMatchViewerScreen
- `photo_view` `PhotoViewGallery` (new dependency, D4): pinch-to-zoom, double-tap zoom, swipe disabled while zoomed (handled by package).
- App bar: "3 of 12".
- Original image via view URL `thumbnail:false`.
- Actions: **Download** — button shows progress ("Downloading 45%"), then success snackbar "Saved to Downloads" / failure "Couldn't download · Retry" (reuse `FmDownloadsSaver`; add progress callback if it lacks one). **Share** — `share_plus`.
- **No score badge** (score is not a user-meaningful probability).

### 4.4 Consent sheet (D3)
- One-time bottom sheet before first search: what's uploaded (one photo of your face), why (to find you in your selected folders), retention (copy **TBD by product/legal**). "Agree & continue" / "Not now".
- Acceptance stored in SharedPreferences (`find_my_face_consent_v1`). Version suffix lets us re-prompt if copy changes.

### 4.5 Camera / photo permission
- Camera denied (`PlatformException` `camera_access_denied`) → inline message "Camera access is off." + **"Choose photo"** (alternative) + "Open Settings".
- Gallery uses system picker (no permission on iOS 14+/Android 13+ photo picker); on failure show "Couldn't open your photos. Try again."

## 5. Design rules
- Existing `AppTextStyles` / `textTheme` with modest size + weight steps (title → body → small); colour for secondary emphasis, not the only signal.
- Dark surfaces (`AppColors.surfaceAbyss` + card tokens), `AppSpacing` 4/8 grid, 16dp gutters, ≥48dp touch targets.
- Warning/error styling only for real problems. Neutral guidance by default.
- All text wraps (folder names, status, summary); verify at large text scale (respect existing `ScaleClampedText` limits); no fixed-height text containers.
- Results grid full-width (outside card): **2 columns < 400dp width, 3 columns ≥ 400dp**; square tiles, `cached_network_image`, thumbnail URLs.
- No inline `Color(...)` / `TextStyle(...)`; missing status tokens added to `AppColors`.

## 6. API → code mapping

Base `Env.apiUrl` (backend proxies to `/v1`); auth via `DioClient`.

| # | Call | Endpoint const | Notes |
|---|------|----------------|-------|
| 1 | `GET external-file-manager/workspaces` | `fmWorkspaces` ✅ exists | All folders in one response. New lightweight model (`externalId`, `folderName`, `projectName`, `fileCount`) |
| 2 | `GET …/face-scan/index-status/{externalId}` | **new** `faceScanIndexStatus(id)` | Lazy per visible row |
| 3 | `POST …/face-scan/query-upload-policy` | **new** `faceScanUploadPolicy` | Once per photo, first selected `externalId` |
| 3b | `POST {url}` multipart: every `fields` entry + `file` last → expect **201** | n/a (GCS) | New `uploadWithPostPolicy()` on a raw storage `Dio` (pattern of `UploadRemoteSource._storageDio`) — **no auth header to GCS**. `onSendProgress` → upload progress |
| 4 | `POST …/face-scan/jobs` | **new** `faceScanJobs` | One per folder, same `scanImagePath` |
| 5 | `GET …/face-scan/jobs/{jobId}?externalId=` | **new** `faceScanJob(jobId)` | Poll |
| 7 | `POST …/file-view-url` `{filepath, thumbnail}` | `fmFileViewUrl` ✅ exists | Own datasource call (FM `viewUrl()` lacks `thumbnail`) |

`FaceScanConfig`: `threshold 0.78, minScore 0.78, maxResults 60, candidateLimit 50, fallbackCandidateLimit 70, backgroundReindex true, backgroundBatchLimit 120, backgroundConcurrency 2, maxFolders 10, pollInterval 3s, slowAfter 60s, hardStopAfter 5min, maxPhotoBytes 5MB`.

## 7. State & lifecycle (precise)

| Situation | Behaviour |
|-----------|-----------|
| Open photo in viewer → back | Viewer is `pushNamed` over the screen; screen + autoDispose providers stay alive. Grid, scroll position (`PageStorageKey`), summary, expanded state all preserved. Polling continues if still searching |
| App backgrounded during search | `AppLifecycleListener`: on `paused` stop poll timers; on `resumed` immediately poll all unfinished jobs, then resume 3s cadence. Elapsed time for "longer than usual"/hard-stop uses wall clock, so long background → may land in "Still processing · Check again" |
| Upload in progress when backgrounded | Let request continue; if it fails → stage error "Couldn't upload photo · Try again" |
| User leaves screen during search (back / drawer) | `PopScope` confirm: "Stop searching? Results found so far will be lost." Stop → cancel tokens + timers, state disposed. Server jobs continue server-side (harmless) |
| User leaves after search done | No prompt. State disposed (fresh next visit) |
| Re-entering screen | Fresh: no folders, no photo, no results (consent remembered) |
| Change folders/photo during search | Not possible — inputs locked; "Cancel search" first |
| Change folders/photo after search | Old results kept + "Selection changed · Search again" banner |
| Cancel search | Cancel tokens + timers; keep matches so far, labelled "Search cancelled · n photos found"; inputs unlock |

## 8. Scan orchestration (`FaceScanNotifier`, autoDispose)

```
idle ─► photoSelected(preview) ─► uploading(progress) ─► searching(jobs: Map<externalId, FolderJob>)
     ─► done(matches, folderOutcomes) | cancelled | uploadError
FolderJob.status: creating | queued | processing | slow | stillProcessing | completed(matches) | failed(msg)
```
1. Validate photo (format/size) at pick → preview.
2. On "Find my photos": consent check → policy once → GCS upload once (progress).
3. Create jobs in parallel (max 4 concurrent requests). Creation failure → that folder `failed`.
4. Poll unfinished jobs every 3s; 60s → `slow`; 5 min → `stillProcessing` (stop polling that job; "Check again" restarts polling same `jobId`).
5. Matches merged incrementally as each folder completes; **dedupe by `path`** (keep highest score); sort by score desc (score used only for ordering, never shown).
6. **Retry failed folders**: create new jobs for failed folders with same `scanImagePath`. If job creation fails with an invalid/missing-image error → automatically re-run policy + upload from the same local file, then create jobs. (Backend retention of query photo unconfirmed — fallback makes it safe.)
7. Face flags evaluated from completed results (§4.1 E).

Thumbnails: `faceMatchUrlProvider(path, thumbnail)` family — cached 5 min, one refetch on load error.

## 9. Feature module — `lib/features/find_my_face/`

```
data/
  datasources/find_my_face_remote_datasource.dart
  models/ scan_folder_model, index_status_model, upload_policy_model, scan_job_model,
          scan_result_model, face_match_model, view_url_model
  repositories/find_my_face_repository_impl.dart        # guardAsync + _assertNoError (success:false)
domain/
  entities/ scan_folder, folder_index_status, scan_job, face_match, signed_view_url
  repositories/find_my_face_repository.dart
presentation/
  providers/ scan_folders_notifier, face_scan_notifier (+ state), face_match_url_provider,
             face_scan_consent_provider
  screens/   find_my_face_screen, face_match_viewer_screen
  widgets/   find_my_face_intro, folder_select_field, selected_folder_chips, folder_picker_sheet,
             folder_row, index_status_label, photo_source_buttons, photo_preview_card,
             consent_sheet, scan_summary_row, folder_progress_list, selection_changed_banner,
             face_match_grid, face_match_tile, find_my_face_empty_state, camera_denied_notice
             (one widget per file)
```

## 10. Files touched outside the module
- `pubspec.yaml`: **add `photo_view`** (latest stable; check iOS 16 / Flutter 3.47 compat).
- `lib/core/network/api_endpoints.dart`: 4 face-scan constants.
- `lib/app/route_names.dart`: `findMyFace`, `findMyFacePhoto`.
- `lib/app/router.dart`: 2 routes (Drawer section).
- `lib/features/app_drawer/screen/drawer_screen.dart`: item + `IconData` support + `'/find-my-face'` branch.
- `lib/features/file_manager/data/util/fm_downloads_saver.dart`: progress callback only if missing (non-breaking).
- `lib/app/colors.dart`: status tokens only if missing.
- `ios/Runner/Info.plist`: camera/photo usage strings mention finding your photos.

## 11. Analytics
`face_scan_started` (folderCount, source camera/gallery), `face_scan_completed` (matchCount, failedFolders, durationMs), `face_scan_retry` (folderCount), `face_scan_cancelled`, `face_match_downloaded`, `face_match_shared`, `face_scan_consent` (accepted bool). No image data, paths or folder names.

## 12. Testing (mocktail, ≥3 cases/function, `fake_async` for timers)
- Repository: each method happy / `success:false` / network; GCS 201 vs non-201.
- `FaceScanNotifier`: single + multi folder; incremental merge + dedupe; partial failure keeps matches; all-zero → no-match; no-face + multi-face flags; slow (60s) + stillProcessing (5 min) + Check again; retry failed + re-upload fallback; cancel; background pause/resume; dispose cancels everything.
- `ScanFoldersNotifier`: search filter, 10-folder cap, select all (≤10 only), clear, status cache + concurrency.
- Photo validation: JPEG/PNG ok, HEIC converted, > 5MB rejected.
- Widgets: start state (neutral guidance, buttons disabled), preview, searching summary, done + retry, selection-changed banner, camera-denied notice, consent sheet, folder sheet (wrap, cap), viewer ("3 of 12", download progress). Large text scale golden/no-overflow check.
- Integration: `/find-my-face` in `route_load_test.dart` + guard test.

## 13. Phases

| Phase | Work |
|-------|------|
| 1 ✅ 2026-12-17 | Endpoints, models, datasource (incl. GCS POST upload), repo + unit tests — 56 tests pass; analyze clean. Job/policy POSTs use `skipRetry` (no duplicate jobs). Storage upload accepts any 2xx (201 expected) |
| 2 ✅ 2026-12-17 | Notifiers (folders, scan orchestration, lifecycle, consent) + unit tests — 104 feature tests pass (48 new); analyze clean. Added `fake_async` dev dep. Photo format detected from file signature bytes. Screen must call `faceScanProvider.notifier.pause()/resume()` from an `AppLifecycleListener` (Phase 3) and check `faceScanConsentProvider` before `startSearch` |
| 3 ✅ 2026-12-17 | Screen states A–E, folder sheet, preview, consent, permission handling + widget tests — 126 feature tests pass (22 new: 16 screen widget + 6 copy); analyze clean. `FindMyFaceScreen(onOpenMatch:)` callback is the viewer hook for Phase 4. Photo buttons stack below 420dp width / >1.3× text. Back uses `Navigator.maybePop` so `PopScope` can confirm "Stop searching?" → Phase 4 must open the screen with **`pushNamed`** (a `goNamed` top-level route would leave nothing to pop back to). No new `AppColors` tokens needed |
| 4 ✅ 2026-12-17 | Drawer item, routes, viewer (`photo_view`, download progress, share), analytics — 147 feature+drawer tests pass (21 new); analyze clean; full suite = same 4 baseline fails. `photo_view ^0.15.0` added. Drawer item pushes (`pushNamed`) so Back works. Viewer "Save" downloads the original (view URL `thumbnail:false`) via the storage Dio to `FmDownloadsSaver` location (Android app `Download/`, iOS Files) — **not** the Photos gallery (would need a new plugin; decide in QA). Share downloads to temp then opens share sheet with the file (signed URLs expire, so never shared as links). Analytics: 7 `face_*` events, no paths/names/images. Integration route + guard lists updated (viewer without extra → "Photo unavailable") |
| 5 🟡 2026-12-17 | Automated gate ✅: `flutter analyze` 56 issues = pre-existing baseline, 0 in new code · `flutter test` 501 pass / 4 pre-existing fails (account_deletion, 2× meetings notifier, widget_test) · Android prod release APK ✅ 102.9MB · iOS prod release (no codesign) ✅ 105.2MB. iOS `NSCameraUsageDescription` / `NSPhotoLibraryUsageDescription` updated to mention Find My Face (App Review). Verified Android `image_picker` re-encodes HEIC→JPEG when `maxWidth` set. **Remaining: on-device QA** — `FIND_MY_FACE_QA_CHECKLIST.md` (needs real devices + client account with folders) + decisions: Save-to-gallery vs Files, consent copy (legal) |

## 14. Decision log

| # | Topic | Decision |
|---|-------|----------|
| Q1 | Candidate limit | Send `candidateLimit: 50`. Caption **dropped** (D6) |
| Q2 | Photo | JPEG/PNG ≤ 5MB; HEIC → JPEG |
| Q3 | View-URL expiry | Unknown unit → cache 5 min + refetch on error |
| Q4 | Folder paging | ~~Infinite scroll~~ → superseded by D1: **all folders in one response** |
| Q5 | Status label | All visible rows, lazy, cached, max 4 concurrent |
| Q6 | Persistence | Fresh each visit — precise rules in §7 |
| Q7 | Audience | Client app only — no gating |
| R1–R7 | UX review | Adopted: preview + explicit search; simplified start; projectName-first rows, no Project chip, 2 chips + "+n more"; summary + retry + staged progress; lifecycle rules; full-width 2/3-col grid, zoom, "n of m", download feedback, no score; type-scale hierarchy, wrapping, non-colour status, camera-denied fallback |
| D1 | Folder search scope | Backend returns all folders at once → full-library search/select |
| D2 | Folder cap | 10 per search; Select all only when ≤ 10 folders |
| D3 | Consent | One-time consent sheet (copy TBD product/legal) |
| D4 | Zoom | Add `photo_view` |
| D5 | Face issues | Show results + guidance (no-face / multi-face) |
| D6 | Backend unknowns | Drop caption; retry with auto re-upload fallback |

### Still TBD (non-blocking)
- Consent copy + retention statement (product/legal).
- Backend: real expiry unit of `duration`; whether query photo is retained (fallback covers it).
