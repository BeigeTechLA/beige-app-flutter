# Commas to Whop payment migration plan

Status: Whop sandbox flow implemented and committed as `3a1463d`; follow-up alignment with the confirmed backend contract is in progress.

Scope: Migrate both the current booking review flow and the older shoot review payment entry point to shared Whop checkout logic.

Status key: Complete | Not started | Awaiting backend | Awaiting integration verification.

## Required payment flow

1. Submit the booking successfully.
2. Call `POST /api/bookings/:bookingId/paymentsheet` with `{"payment_method":"whop"}`.
3. Read `data.account_id` and `data.checkout_session_id` and initialize the Whop secure card element.
4. Obtain a `confirmation_token` from the element.
5. Call `POST /api/payment/whop/sandbox/:checkoutId/confirm` with `{"confirmation_token":"ctok_..."}`.
6. Retain the returned `data.paymentId`.
7. Poll `GET /api/payment/whop/sandbox/:checkoutId/status?payment_id=pay_...`.
8. Show booking success only when the backend returns `confirmed == true`.

The mapping of `:checkoutId` to `checkout_session_id` and the status response envelope must be confirmed with the backend. Supplied endpoints are sandbox endpoints; production behavior is not yet specified.

## Payment outcome rules

| Event | App behavior |
|---|---|
| Card input validation error | Keep checkout open and display the element's validation feedback. |
| Token created | Submit it once to the backend; do not show success. |
| Confirmation returns payment ID | Start status verification. |
| Explicit terminal decline/failure | Display a safe message and allow only the documented retry flow. |
| Additional authentication required | Perform the supported element authentication flow, then verify backend status. |
| `confirmed: true` | Show booking success. |
| `confirmed: false` without terminal failure | Keep the payment pending. |
| Network error or confirmation timeout | Treat the outcome as unknown and recover status before allowing another charge. |
| Polling timeout | Show pending confirmation with a Check status action. |
| WebView closes after submission | Preserve payment identifiers and verify status on return. |
| WebView load error before submission | Offer reload; do not classify it as a payment decline. |

Raw card details remain inside the secure element. Do not log confirmation tokens. WebView events and redirects do not independently authorize booking success.

## Phase 1 — Confirm API and checkout contracts

| Task | Status |
|---|---|
| Identify Commas entry points, routes, repositories, and polling | Complete |
| Establish submit → paymentsheet → token → confirm → status sequence | Complete |
| Confirm checkout ID mapping and response schemas | Awaiting backend |
| Confirm failure, authentication, retry, and recovery behavior | Awaiting backend |
| Verify Whop element initialization and Flutter WebView requirements | Awaiting integration verification |
| Confirm sandbox and production configuration | Awaiting backend |

Completion criteria: Documented request/response examples and a defined action for each payment outcome. Verify that the element supports the proposed WebView host before committing to its asset implementation.

## Phase 2 — Add Whop models and API methods

| Task | Status |
|---|---|
| Create a Whop checkout model with account and session identifiers | Not started |
| Create typed confirmation and status models | Not started |
| Send `payment_method: whop` to paymentsheet | Not started |
| Add confirmation request | Not started |
| Add status request with `payment_id` query parameter | Not started |
| Validate fields and map documented errors to app states | Not started |

Completion criteria: Session creation, confirmation, and status checks work independently of screen code.

## Phase 3 — Build secure checkout

| Task | Status |
|---|---|
| Add WhopCheckoutScreen using the existing WebView dependency where supported | Not started |
| Initialize the secure element from backend session data | Not started |
| Add a controlled bridge for readiness, validation, and token events | Not started |
| Send only the confirmation token to backend confirmation | Not started |
| Add loading, validation, submission, and recoverable error states | Not started |
| Prevent duplicate taps and repeated confirmation submissions | Not started |
| Implement additional authentication using the verified contract | Awaiting backend |

Completion criteria: Card entry and submission work with clear validation feedback and supported authentication handling. Restrict bridge messages and navigation to the intended checkout context.

## Phase 4 — Verify payment outcomes and recover interruptions

| Task | Status |
|---|---|
| Retain booking, checkout, and payment identifiers for recovery | Not started |
| Check immediately after confirmation, then poll every three seconds | Not started |
| Prevent overlapping requests | Not started |
| Gate success strictly on `confirmed == true` | Not started |
| Handle documented terminal failures separately from pending | Not started |
| Treat network errors and polling timeout as unresolved outcomes | Not started |
| Add a pending state with Check status | Not started |
| Stop polling on disposal/background and resume verification on return | Not started |
| Recover payment ID when confirmation response is lost | Awaiting backend |

Proposed polling limit: Two minutes per active verification period, followed by a pending state. A status retry must query the existing payment, not create another charge. Recovery should survive app restart using non-sensitive identifiers scoped to the signed-in user; final behavior depends on backend lookup support.

Completion criteria: Delayed webhooks and interrupted checkout cannot cause false success, false decline, or an automatic duplicate charge.

## Phase 5 — Connect booking flows and remove Commas

| Task | Status |
|---|---|
| Connect current review flow to shared Whop payment logic | Complete |
| Update older shoot review flow and verify booking submission prerequisite | Complete |
| Replace checkout routes and arguments | Complete |
| Change payment metadata to `whop` | Complete |
| Remove Commas redirect classification and summary-based checkout polling | Complete |
| Remove obsolete Commas models and methods after migrating references | Complete |

Completion criteria: Both entry points use the same payment outcome rules. Booking summaries may still supply display data, but do not replace the required Whop status check.

## Phase 6 — Test and validate

| Task | Status |
|---|---|
| Test requests, response parsing, and missing required fields | Complete |
| Test pending → confirmed and pending → explicit failure | Not started |
| Test declines, invalid tokens, expired sessions, and authentication | Not started |
| Test interrupted confirmation, duplicate taps, dismissal, and resume | Complete in mocked tests; backend recovery remains unverified |
| Verify redirects, WebView errors, and false confirmation never trigger success | Complete in mocked tests |
| Test polling cancellation and non-overlapping requests | Complete |
| Run relevant Flutter tests and static analysis | Partial; focused pass, full suite has unrelated failures |
| Exercise sandbox checkout on Android and iOS | Pending real backend session; iOS fixture passes |
| Validate production configuration before production rollout | Awaiting backend |

Completion criteria: Relevant automated checks pass and documented sandbox scenarios pass on both mobile platforms.

## Backend open questions and blockers

These are contract questions, not permission requests. Planning and isolated scaffolding can proceed, but complete checkout behavior cannot be finalized without the relevant answers.

| ID | Question | Impact / blocker |
|---|---|---|
| B1 | Does `:checkoutId` equal `data.checkout_session_id`? Provide complete paymentsheet, confirm, and status examples, including HTTP errors. | Blocks final request wiring and response parsing. |
| B2 | Where is `confirmed` located? What documented statuses distinguish pending, failed, canceled, expired, and authentication required? | Blocks reliable terminal failure handling. `confirmed: false` alone is insufficient. |
| B3 | Which error codes, user-safe messages, and retry eligibility fields are returned? | Blocks precise error presentation and retry decisions. |
| B4 | How does confirmation request 3DS/additional authentication, and which fields must the element consume? How is cancellation reported? | Blocks payments requiring additional authentication. |
| B5 | Does confirmation support idempotency? How is an attempt identified, and what is returned for repeated requests? | Blocks safe confirmation retry behavior. |
| B6 | Can status/payment ID be recovered by checkout ID or booking ID when the confirm response is lost? | Blocks reliable recovery after an ambiguous timeout or app restart. |
| B7 | After a decline or expiry, must the app create a new token, session, or both? Can the submitted booking be reused? | Blocks final retry implementation. |
| B8 | Does `confirmed: true` guarantee payment completion and booking confirmation? | Blocks validating the booking success guarantee. |
| B9 | How are delayed/failed webhooks reconciled? What polling interval/rate limits and pending duration should the app expect? | Determines pending/reconciliation behavior. |
| B10 | What are the production endpoints and element environment settings? | Blocks production rollout; sandbox work can proceed. |
| B11 | Which sandbox test cases cover success, declines, authentication, and delayed confirmation? | Blocks complete end-to-end acceptance testing. |

### Integration verification outside the backend contract

- Obtain the exact Whop secure-element SDK/example supported by this backend flow, including how `account_id` and `checkout_session_id` are supplied.
- Verify supported WebView origins, HTTPS/hosting requirements, navigation, and authentication callbacks on Android and iOS.
- Decide between a bundled HTML host and a controlled HTTPS checkout page based on verified SDK requirements. A hosted page is an additional deliverable if required.
- Reference consulted during planning: [Whop payment component guide](https://whop.com/network/components/checkout/). Exact session initialization and mobile support still need verification.

## Code file change table

Paths are relative to the repository root. New names are proposed and may be refined after contract verification.

| File | Planned change |
|---|---|
| `lib/core/network/api_endpoints.dart` | Add Whop confirm/status endpoint builders. |
| `lib/features/payment/domain/entities/whop_checkout.dart` (new) | Parse and validate session details. |
| `lib/features/payment/domain/entities/whop_payment_result.dart` (new) | Model confirmation, status, and documented errors. |
| `lib/features/payment/domain/entities/commas_checkout.dart` | Remove after migration. |
| `lib/features/payment/domain/repositories/payment_repository.dart` | Define Whop session, confirmation, and status operations. |
| `lib/features/payment/data/repositories/payment_repository_impl.dart` | Implement Whop operations and mapping. |
| `lib/features/payment/data/datasources/payment_remote_datasource.dart` | Send Whop requests and replace Commas defaults. |
| `lib/features/payment/presentation/providers/payment_providers.dart` | Wire shared dependencies. |
| `lib/features/payment/presentation/providers/whop_checkout_notifier.dart` (new) | Own checkout state, confirmation, retries, and recovery. |
| `lib/features/payment/presentation/providers/checkout_status_poller.dart` | Support confirmation, terminal failure, timeout, and cancellation. |
| `lib/features/booking/presentation/screens/whop_checkout_screen.dart` (new) | Display secure checkout and outcome states. |
| `assets/payment/whop_checkout.html` (conditional new) | Host the element and bridge only if a bundled host is supported. |
| `lib/features/booking/presentation/screens/commas_checkout_screen.dart` | Remove when Whop is connected. |
| `lib/features/booking/presentation/screens/review_confirm_v2_screen.dart` | Replace Commas navigation and summary verification. |
| `lib/features/booking/presentation/providers/review_v2_notifier.dart` | Delegate payment operations to shared logic. |
| `lib/features/booking/presentation/screens/shoot_review_screen.dart` | Migrate older entry point and payment metadata. |
| `lib/features/booking/presentation/providers/booking_review_notifier.dart` | Replace Commas creation and status checks. |
| `lib/features/booking/domain/repositories/booking_repository.dart` | Update payment documentation; remove duplication if consolidated. |
| `lib/features/booking/data/datasources/booking_remote_datasource.dart` | Align paymentsheet handling with shared payment logic. |
| `lib/app/route_names.dart` | Replace Commas checkout route name. |
| `lib/app/router.dart` | Register checkout with validated session arguments. |
| `pubspec.yaml` | Register checkout asset if required. |
| `test/features/booking/review_v2_notifier_test.dart` | Update booking/payment handoff tests. |
| `test/features/booking/checkout_status_poller_test.dart` | Cover confirmation, failure, timeout, and stopped polling. |
| `test/features/booking/commas_checkout_screen_test.dart` | Replace obsolete redirect tests with Whop screen tests. |
| `test/features/payment/…` (new) | Add model, API, and payment-state tests. |
| `integration_test/whop_checkout_test.dart` (new) | Cover sandbox success, failure, and recovery scenarios. |
