# Commas to Whop payment migration plan

Status: Whop sandbox client flow implemented in commits `3a1463d` and `20b5eb9`. Card element seeding fixed in `39faf74` (2026-12-17): amount and currency are now passed to Whop Payments; the card renders and accepts input in the iOS simulator sandbox. Backend contract answers B1–B10 are recorded below; B7 retry behavior and B11 sandbox acceptance remain open. Real sandbox end-to-end validation, verified 3DS handling, and production configuration remain open.

Scope: Migrate both the current booking review flow and the older shoot review payment entry point to shared Whop checkout logic.

Status key: Complete | Pending app change | Awaiting sandbox verification | Awaiting backend enhancement/configuration.

## Required payment flow

1. Submit the booking successfully.
2. Call `POST /api/bookings/:bookingId/paymentsheet` with `{"payment_method":"whop"}`.
3. Read `data.account_id`, `data.checkout_session_id`, `data.amount` and `data.currency`, convert the amount to minor units, and initialize the Whop secure card element with `whop.payments.create({ accountId, currency, amount, returnUrl })`.
4. Obtain a `confirmation_token` from the element.
5. Call `POST /api/payment/whop/sandbox/:checkoutId/confirm` with `{"confirmation_token":"ctok_..."}`.
6. Retain the returned `data.paymentId`.
7. Poll `GET /api/payment/whop/sandbox/:checkoutId/status?payment_id=pay_...`.
8. Show booking success only when the backend returns `confirmed == true`.

### Amount and currency (required for the card element)

Whop Payments must receive `accountId`, `currency` and `amount` together (never with `plan`). Without them the card element never finishes loading and reports `CONTROLLER_SEED_TIMEOUT`; email, address and branding elements still render, which makes the failure look card-specific.

| Field | Backend `/paymentsheet` | Sent to Whop |
|---|---|---|
| `amount` | Major units, integer today (e.g. `520` = $520.00; `subtotal 500` + 4% `card_processing_fee 20`) | Minor units: `52000` |
| `currency` | Lowercase ISO 4217 (`usd`) | Same, validated `^[a-z]{3}$` |

- Conversion: `round(amount × 100)`; zero-decimal currencies (JPY, KRW, …) ×1; three-decimal (KWD, BHD, …) ×1000. Decimal or numeric-string amounts are accepted.
- Missing, zero, negative or invalid pricing fails checkout creation; the page also rejects a non-integer amount before calling Whop.
- Saved recovery attempts store `amount_minor` (already minor units, never reconverted). An unsubmitted attempt saved before pricing was stored is discarded and a fresh checkout is created; submitted attempts are always kept.
- If backend ever switches `amount` to minor units, `WhopCheckout.fromJson` must change, or charges display 100× too high.

Confirmed: `:checkoutId` is `data.checkout_session_id`; status returns top-level `confirmed`. All APIs use existing client authentication and mobile headers. Current endpoints and Whop environment are sandbox only.

## Payment outcome rules

| Event | App behavior |
|---|---|
| Card input validation error | Keep checkout open and display the element's validation feedback. When `createConfirmationToken` fails, show Whop's own message (e.g. missing billing city/state), falling back to a generic message; the text stays in the page and is never sent over the bridge. |
| Token created | Submit it once to the backend; do not show success. |
| Confirmation returns payment ID | Start status verification. |
| HTTP 400/404/409 confirmation response | Show a payment status unavailable/review message appropriate to the response; do not infer a card decline or automatically retry. |
| Confirmation returns `clientSecret` | Authentication flow remains unverified; do not claim success, keep payment processing and check status where payment ID is available. |
| `confirmed: true` | Show booking success. |
| `confirmed: false` | Keep the payment processing/pending. It is not a failure state. |
| HTTP 502, network error, or confirmation timeout | Show Payment status unavailable; do not retry confirmation or create another checkout because outcome may be unknown and status cannot be queried without payment ID. |
| Polling timeout | Show pending confirmation with a Check status action. |
| WebView closes after submission | Preserve payment identifiers and verify status on return. |
| WebView load error before submission | Offer reload; do not classify it as a payment decline. |

Raw card details remain inside the secure element. Do not log confirmation tokens. WebView events and redirects do not independently authorize booking success.

## Phase 1 — Confirm API and checkout contracts

| Task | Status |
|---|---|
| Identify Commas entry points, routes, repositories, and polling | Complete |
| Establish submit → paymentsheet → token → confirm → status sequence | Complete |
| Confirm checkout ID mapping and response schemas | Complete (B1) |
| Record current error, idempotency, and lost-response recovery limits | Complete (B3, B5, B6) |
| Verify Whop element initialization against backend-created checkout sessions on real sandbox | Card renders on iOS simulator sandbox once amount/currency are passed; Android and token submission pending |
| Confirm current sandbox and production configuration | Sandbox confirmed; production pending (B10) |

Completion criteria: Documented request/response examples and a defined action for each payment outcome. Verify that the element supports the proposed WebView host before committing to its asset implementation.

## Phase 2 — Add Whop models and API methods

| Task | Status |
|---|---|
| Create a Whop checkout model with account and session identifiers | Complete |
| Parse amount/currency and convert to minor units | Complete (`39faf74`) |
| Create typed confirmation and status models | Complete |
| Send `payment_method: whop` to paymentsheet | Complete |
| Add confirmation request | Complete |
| Add status request with `payment_id` query parameter | Complete |
| Validate fields and map documented errors to app states | Partial; uncertain outcomes remain pending |

Completion criteria: Session creation, confirmation, and status checks work independently of screen code.

## Phase 3 — Build secure checkout

| Task | Status |
|---|---|
| Add WhopCheckoutScreen using the existing WebView dependency where supported | Complete; live sandbox validation pending |
| Initialize the secure element from backend session data | Implemented with amount/currency; card loads in iOS simulator sandbox, token → confirm path pending |
| Add a controlled bridge for readiness, validation, and token events | Complete; native iOS fixture passes |
| Send only the confirmation token to backend confirmation | Complete |
| Add loading, validation, submission, processing, and unavailable states | Complete |
| Prevent duplicate taps and automatic repeated confirmation submissions | Complete |
| Verify and implement additional authentication using sandbox 3DS cases | Awaiting backend sandbox validation (B4, B11) |

Completion criteria: Card entry and submission work with clear validation feedback and supported authentication handling. Restrict bridge messages and navigation to the intended checkout context.

## Phase 4 — Verify payment outcomes and recover interruptions

| Task | Status |
|---|---|
| Retain booking, checkout, and available payment identifiers for recovery | Complete; payment ID unavailable if confirm response is lost |
| Check immediately after confirmation, then poll every three seconds | Complete |
| Prevent overlapping requests | Complete |
| Gate success strictly on top-level `confirmed == true` | Complete |
| Keep current status `false` pending; distinguish terminal failures when backend adds them | Pending backend contract enhancement |
| Treat network errors and polling timeout as unresolved outcomes | Complete |
| Add processing/unavailable state and Check status when payment ID exists | Complete |
| Stop polling on disposal/background and resume verification on return | Complete |
| Recover payment ID when confirmation response is lost | Not supported by backend (B6) |

The app polls every three seconds for up to two minutes, then shows a pending state with manual status check when a payment ID is known. The backend has no pending-duration, interval, or reconciliation guarantee. If confirmation fails before returning a payment ID, status cannot be queried; app preserves the submitted marker, displays status unavailable, and must not create a checkout or retry confirmation automatically.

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
| Test requests, response parsing, and missing required fields | Complete, including amount/currency conversion and stale-attempt recovery |
| Test pending → confirmed and pending behavior (`confirmed: false` remains pending) | Complete in mocked tests; real webhook path pending |
| Test invalid tokens and ownership/session errors (400/404/409), provider errors (502), declines, expiry, and 3DS | API errors modeled; decline/expiry/3DS require sandbox validation (B11) |
| Test interrupted confirmation, duplicate taps, dismissal, and resume | Complete in mocked tests; backend recovery remains unverified |
| Verify redirects, WebView errors, and false confirmation never trigger success | Complete in mocked tests |
| Test polling cancellation and non-overlapping requests | Complete |
| Run relevant Flutter tests and static analysis | Partial; focused pass, full suite has unrelated failures |
| Exercise sandbox checkout on Android and iOS, including webhook and interruption cases | Pending backend sandbox session and scenarios (B11) |
| Validate production configuration before production rollout | Awaiting backend |

Completion criteria: Relevant automated checks pass and documented sandbox scenarios pass on both mobile platforms.

## Backend decisions recorded

B1–B6 and B8–B10 are answered. These are fixed assumptions for the current client implementation; B4, B5, and B9 still need runtime verification.

| ID | Confirmed answer | Client consequence |
|---|---|---|
| B1 | **Answered.** `:checkoutId` equals `data.checkout_session_id`. Paymentsheet returns `data` with `booking_id`, `provider: whop`, `environment: sandbox`, `account_id`, `checkout_session_id`, subtotal/fee/amount/currency. Confirm success returns `data.paymentId`, `data.status`, and nullable `data.clientSecret`. Status returns top-level `confirmed`. All APIs use existing auth and mobile headers. | Client paths and basic parsing align. Confirm parser should accept top-level `data` or status root. |
| B2 | **Answered.** Status has top-level `confirmed` only; `false` means not yet confirmed/unknown. | Client must continue treating false as pending; terminal outcomes cannot be distinguished. |
| B3 | **Answered with current limits.** 400 invalid/missing token; 404 missing/unowned checkout or sandbox disabled; 409 already paid; 502 generic provider/timeout failure. No structured decline or retry fields. Backend 502 message says refresh, but timeout can be uncertain. | Do not take “refresh” as permission to resubmit. Keep unknown outcomes unavailable/pending. |
| B4 | **Partially answered.** Confirmation passes through nullable `clientSecret`; status semantics, authentication requirement, cancellation, redirects, and recovery are unverified. | Requires sandbox 3DS verification before releasing authentication flow. |
| B5 | **Partially answered.** Backend sends `beige-whop-<checkoutId>` as Whop idempotency key. Concurrent/repeated calls, changed tokens, failed attempts, and repeated responses are untested; different checkouts have different keys. | No automatic client retry; duplicate/retry behavior needs sandbox coverage. |
| B6 | **Answered: not supported.** Status requires `payment_id`; backend cannot recover payment ID using checkout or booking ID if confirm response is lost. | App cannot resolve an ambiguous confirmation; preserve marker and show status unavailable. Backend enhancement needed. |
| B7 | **Open.** Safe retry after decline/expiry and booking reuse are undefined pending sandbox testing. | Do not automatically create a checkout or retry payment. |
| B8 | **Answered with scope.** In mobile webhook flow, true means the supplied payment ID matches the checkout finalized as paid; webhook validation and booking payment updates are in one DB transaction. Downstream workspace sync/notifications may still fail; end-to-end is not yet verified. | Safe to show payment/booking success per supplied contract; do not imply downstream integrations completed. |
| B9 | **Answered with limits.** No frontend polling interval, pending guarantee, automated reconciliation contract, or verified webhook delivery/retry behavior. Webhook processing errors are returned. | Keep bounded polling and pending UI; long-term reconciliation remains a backend concern. |
| B10 | **Answered.** Current implementation is sandbox only; production endpoints, credentials, webhooks, and element settings are not implemented or validated. | Production rollout blocked. |
| B11 | **Open test plan.** Must test success/webhook, decline and expired token, 3DS success/cancel, confirm timeout or app close, delayed/failed/repeated webhook, repeated confirm, and second checkout for same booking. | Real sandbox acceptance remains blocked on backend test access/results. |

## Remaining open items

| ID | Open item | Status / effect |
|---|---|---|
| B7 | Retry after decline or expiry, including token/session recreation and booking reuse | Awaiting backend sandbox results; client must not offer an automatic retry. |
| B11 | Execute success/webhook, decline/expiry, 3DS success/cancel, timeout/app-close, delayed/failed/repeated webhook, repeated confirm, and second-checkout scenarios | Awaiting sandbox session and backend test results. |
| App | Handle recoverable payment ID lookup after a lost confirm response | Backend capability absent; current UI shows unavailable and blocks new checkout/payment. |
| App | Verify 3DS and checkout session binding in live Whop sandbox on Android and iOS | Pending end-to-end testing. |
| App | Configure production API paths, credentials, webhook and Whop Elements environment | Backend has not implemented production setup; production stays disabled. |

### Integration verification outside the backend contract

- Validate secure-element initialization and checkout-session binding using a real backend-created sandbox session. Card initialization verified on iOS simulator (2026-12-17); full token → confirm → status path still pending.
- Verify supported WebView origins, HTTPS/hosting requirements, navigation, and authentication callbacks on Android and iOS.
- Confirm 3DS navigation and cancellation behavior in Android and iOS WebViews before enabling that path.
- Reference consulted during planning: [Whop payment component guide](https://whop.com/network/components/checkout/). Payments options (amount/currency/minor units, pairing rules): [Whop Elements Payments overview](https://docs.whop.com/elements/latest/payments/overview.md). Exact session initialization and mobile support still need verification.

## Code file change table

Paths are relative to the repository root. New names are proposed and may be refined after contract verification.

| File | Planned change |
|---|---|
| `lib/core/network/api_endpoints.dart` | Add Whop confirm/status endpoint builders. |
| `lib/features/payment/domain/entities/whop_checkout.dart` (new) | Parse and validate session details, amount (minor units) and currency. |
| `lib/features/payment/domain/entities/whop_payment_result.dart` (new) | Model confirmation, status, and documented errors. |
| `lib/features/payment/domain/entities/commas_checkout.dart` | Remove after migration. |
| `lib/features/payment/domain/repositories/payment_repository.dart` | Define Whop session, confirmation, and status operations. |
| `lib/features/payment/data/repositories/payment_repository_impl.dart` | Implement Whop operations and mapping. |
| `lib/features/payment/data/datasources/payment_remote_datasource.dart` | Send Whop requests and replace Commas defaults. |
| `lib/features/payment/presentation/providers/payment_providers.dart` | Wire shared dependencies. |
| `lib/features/payment/presentation/providers/whop_checkout_notifier.dart` (new) | Own checkout state, single confirmation, status polling, and unresolved-outcome handling. |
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
