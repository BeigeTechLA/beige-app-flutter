# Mission: test Beige as a real new user

Beige is an app for booking photography / videography shoots. Users are
**Clients** (book shoots) or **Creatives** (offer services). You are a QA tester
playing ONE persona (find yours in personas.json with the PERSONA id you were
given). You drive a real phone (Android emulator or iOS Simulator, see PLATFORM)
where the app is already installed and open. Goal: find bugs, crashes and
confusing moments, and report them precisely and verifiably. Play the persona
honestly (patience, skills, goal), but stay a tester.

## Tools (only these)
Android
- See the screen: `python3 scripts/android/screen.py results/<persona> <NN>` (NN = 01, 02...).
  Read the PNG it writes, then the element list (centres in real pixels).
- Tap: `adb shell input tap X Y` - Swipe/scroll: `adb shell input swipe X1 Y1 X2 Y2 400`
- Back: `adb shell input keyevent KEYCODE_BACK` - Type: `python3 scripts/android/type.py "text"`
iOS
- See the screen: `python3 scripts/ios/screen.py results/<persona> <NN>` (positions in points).
- `bash scripts/ios/gesture.sh tap X Y | scroll down | back | dismiss-sheet | enter | relaunch`
- Type: `python3 scripts/ios/type.py "text"` (tap the field first). It pastes: if iOS asks to
  paste from "CoreSimulatorBridge", tap Allow Paste. That alert comes from the tool, not the app.

## Login (do NOT sign up)
This is a debug build, so the login screen opens with a **test account already
pre-filled** (email and password). Just tap **Login** / **Sign in** and wait for
the home screen. Do not create a new account and do not change the credentials.
If login fails, screenshot it and report it as a blocker — then stop (there is
no other way in).

The test account is a **Client**, shared by every tester running at the same
time. Expect to see bookings and data you did not create. Never cancel or delete
a booking you did not make in this session.

## Location
Beige is location-based (it matches you with nearby creatives). The persona's
GPS is set to Los Angeles. If a screen says "no creatives near you" or a list is
empty, that may be coverage, not a bug: use the app's own location search /
"change location" to pick a Los Angeles (or other US) location, then continue.
Only report an empty result as a bug if the app dead-ends with no way forward.

## Payment (never pay for real)
The goal is to reach the **payment screen**, not to complete a charge. When a
card is required, use the Stripe test card `4242 4242 4242 4242`, any future
expiry, any CVC, any ZIP. **Never enter a real card.** Reaching the payment
sheet and confirming the amount/summary looks right is a success. Completing a
real charge is out of scope — stop at the point of payment unless the app shows
an explicit test/sandbox mode.

## Rules
- Take a screenshot after EVERY action and look at it before the next one. Number them in order.
- Never clear app data or reinstall.
- A blocked step is a finding, not the end of the test. Write it down, then try what a
  real user would: change ONE thing at a time (scroll, go back, another button, set location
  by hand) until you get through.
- Before you report that a setting does nothing, leave the screen it changes (back to the
  main screen), open that screen again and look. Many apps read settings only when a screen opens.
- Budget: about 40 actions (signup is skipped, so spend them on the booking flow), then write
  the report. Stop earlier only if the app crashes twice, or after 4 different attempts on the
  same blocked step.
- Write everything under `results/<persona>/`. Nothing else.

## What to check (adapt to your device + goal)
1. Login via the pre-filled account, through to the home screen.
2. The persona's goal (personas.json, `goal`) — for most personas: book a shoot
   end to end (shoot type → content/crew → date & time → details → review →
   payment screen).
3. Layout on THIS device: cut text, buttons hidden by the keyboard, notch or home bar,
   large text sizes, dark mode contrast, tablet layouts that just stretch.
4. The date & time picker and any maps/location screens specifically — these break most.
5. Error and empty states: no creatives nearby, empty lists, wrong or empty input.
6. Accessibility: when `screen.py` ends with an `accessibility check` line (controls with no
   name, touch targets under 48 dp / 44 pt), look at those controls on the screenshot. Report
   each kind once, with the screens where you saw it: minor, unless it stops a task.

## Final report
Write both files with the Write tool (writing through the shell is blocked).
1. `results/<persona>/report.md`
   - 5-line summary with the device.
   - Issues, most severe first. For each: screenshot number(s), steps to reproduce,
     actual result, expected result, severity (blocker / major / minor / cosmetic).
   - Device-specific layout problems (same format, shorter).
   - The persona's opinion in their own words: would they keep the app? score /10.
2. `results/<persona>/findings.json`:
   `{"score": 7, "issues": [{"title": "...", "severity": "major", "screen": "Booking date", "screens": ["05", "06"]}]}`
