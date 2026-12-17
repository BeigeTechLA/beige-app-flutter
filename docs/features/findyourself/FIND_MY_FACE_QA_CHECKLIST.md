# Find My Face — Device QA Checklist

> Phase 5 of `FIND_MY_FACE_PLAN.md`. Run on **one iPhone (iOS 16+) and one Android phone**, logged in as a client with at least 2 shoot folders that contain photos of you.
> Mark each item ✅ / ❌ (+ note). Automated coverage already in place: 147 unit/widget tests (`test/features/find_my_face`, drawer test) — these items are what tests cannot prove.

## 1. Entry & navigation
- [ ] Drawer shows **Find My Face** (search icon) after File Manager; icon white when active, grey otherwise.
- [ ] Tapping it opens the screen; **Back** returns to the previous screen (not a blank stack).
- [ ] Guest (onboarding "Skip") → tapping it shows the login dialog.
- [ ] Android system back gesture behaves the same as the app-bar back.

## 2. Start screen (task-first)
- [ ] Shows "Find photos of yourself" + one-line instruction; no indexing/candidate text, no empty results card.
- [ ] "Choose at least one folder." is neutral grey (not amber/red).
- [ ] Take selfie / Choose photo disabled until a folder is selected.
- [ ] Real fonts: nothing clipped at default text size on a small phone (iPhone SE / 360dp Android).

## 3. Folder picker
- [ ] All folders load at once (no paging); project name on top, technical folder name below; no "Project" chip.
- [ ] Status labels appear as rows scroll into view (Preparing / Ready / Indexing failed) with icon + text.
- [ ] Search matches project and folder names; non-matching query says `No folders match "…"`.
- [ ] Selecting 10 folders shows "Up to 10 folders per search." and blocks an 11th.
- [ ] "Select all" only visible when there are ≤ 10 folders; "Clear" disabled when none selected.
- [ ] Done → main screen shows 2 chips + "+n more"; chip ✕ removes; "+n more" reopens the sheet.
- [ ] Folder API down (airplane mode) → "Couldn't load your folders" with Retry that works after reconnecting.

## 4. Photo
- [ ] **Take selfie** opens the **front** camera.
- [ ] **Camera permission denied** (deny on first prompt, or turn off in Settings) → notice with "Choose photo" and "Open Settings"; Open Settings lands on the app's settings page.
- [ ] **Choose photo** — gallery HEIC (iPhone default) is accepted (re-encoded to JPEG), preview shows.
- [ ] PNG screenshot accepted.
- [ ] Very large photo: picker downsizes (≤1600px) so it's accepted; if a > 5MB file still gets through → "This photo is over 5MB…" inline error.
- [ ] Preview shows guidance "Use a clear photo with only your face visible." + Change photo.

## 5. Consent
- [ ] First "Find my photos" → consent sheet. "Not now" → nothing uploads.
- [ ] "Agree & continue" → search starts; consent not shown again (also after app restart).
- [ ] **Product/legal**: confirm consent copy + retention statement (currently provisional, no retention claim).

## 6. Searching
- [ ] "Uploading photo" progress bar moves, then "Searching x of n folders · y photos found".
- [ ] Tap summary → per-folder rows (Waiting / Searching / n photos / error text).
- [ ] Inputs locked during search (folder field, chips, Change photo); "Cancel search" works and keeps matches found so far.
- [ ] Back during search → "Stop searching?"; Keep searching stays; Stop leaves the screen.
- [ ] Matches appear incrementally as each folder completes.
- [ ] Slow folder (> 60 s) → "Taking longer than usual"; > 5 min → "Still processing" + **Check again** resumes.
- [ ] **Background the app mid-search** (30 s+), return → status refreshes immediately, search continues.
- [ ] Network drop mid-search → polling recovers when network returns (no crash, no false "No photos found").

## 7. Results
- [ ] Grid is 2 columns on a normal phone (3 on wide devices/tablets); faces recognisable.
- [ ] Thumbnails load; scroll is smooth with 60 results.
- [ ] Leave the screen open > 5 min (signed URL expiry) → tiles still load / recover on their own or via tap-to-retry.
- [ ] One folder you lack access to → that folder shows its error; other matches stay; "Retry failed folders" works.
- [ ] Every folder empty → "No photos found" (only then).
- [ ] Photo with no face (e.g. landscape) → "We couldn't find a face…" + Change photo.
- [ ] Group photo → results shown + "More than one face detected…" notice.
- [ ] After results, change folders or photo → "Selection changed · Search again" banner; old results stay until searching again.
- [ ] Leave the screen and come back → fresh start (no folders/photo/results), consent remembered.

## 8. Viewer
- [ ] Tap a tile → full-screen viewer at that photo, title "n of m".
- [ ] Pinch-zoom and double-tap zoom; swipe between photos only when not zoomed.
- [ ] Back from viewer → grid, scroll position and results unchanged; search (if still running) continued.
- [ ] **Save** → "Downloading n%" → "Saved to Downloads" (Android) / "Saved to Files" (iOS); file opens from Files app / Downloads.
- [ ] **Decision:** is saving to Files/Downloads acceptable, or must photos go to the Photos gallery? (Gallery needs a new plugin.)
- [ ] **Share** → share sheet with the image file (not a link); cancel the sheet → no error message.
- [ ] Save with no network → "Couldn't save this photo. Try again."

## 9. Accessibility
- [ ] Largest system text size: all text wraps, buttons stack, nothing clipped; status still readable without colour.
- [ ] VoiceOver / TalkBack: folder rows announce name + checked state; tiles announce "Photo n"; progress announced.

## 10. Backend / analytics sanity
- [ ] Scan jobs are not duplicated (job-create POST is not auto-retried).
- [ ] Firebase DebugView (release/profile build): `face_scan_started`, `face_scan_completed`, `face_match_downloaded`, etc. carry no paths / folder names.

## Sign-off
| Platform | Device / OS | Tester | Date | Result |
|----------|-------------|--------|------|--------|
| iOS | | | | |
| Android | | | | |
