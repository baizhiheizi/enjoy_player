# Subscription & Pro upgrade

`accountSessionCtrlProvider` publishes account changes and cancels outstanding token reads. Tier reconciliation, store purchases and subscription status share its epoch. Profile edits within a session preserve pending purchases.

## Behavior

The credits wallet summary refreshes on account changes even while watched, so a new checkout does not inherit another account’s permanent balance.

External prepaid, auto-renew and credits checkout belong to the account session that started them. A switch or sign-out cancels outstanding work, including a return to the same account. Subscription baselines are captured before requesting the link. Only a successful browser launch in the same session registers a pending purchase or shows the redirect notice.

Signed-in users open **Subscription** from any of:

- Sidebar account row — Free users see an inline **Upgrade** pill that routes to `/subscription`.
- Profile → Account → **Subscription**.
- Direct route `/subscription`.
- AI credits-limit errors — **View plans & packages** → `/subscription`. Every Enjoy-hosted AI surface (lookup dictionary / translation / contextual translation, pronounce, transcript auto-translate, ASR generation, shadow-reading assessment, Craft translate / rewrite / capture / synthesize, vocabulary review dictionary + contextual tabs) shows the shared friendly credits message — with the worker's credit numbers (required vs. remaining) and reset time when provided — and this same one-tap CTA (spec 045). BYOK provider billing rejections never show this CTA.
- **Balance → credits transfer** (`balance_to_credits.dart`): surfaced only when `resolvePurchaseChannel() == PurchaseChannel.externalCheckout` (hidden in `storeIap` store builds). On desktop, transfers are not yet routable to the dedicated `/credits?transfer=1` page — the button surfaces a friendly notice instead, keeping the path visible until that page ships on desktop.

### All platforms

- Live status from `GET /api/v1/subscriptions` (tier, active/inactive, expiration, daily credits limit, optional nested `auto_renew` with `provider`, `currency`, and `management_url`).
- Free / Lite / Pro tier catalog (`TierCatalog`): a unified 3-card layout (Free / Lite / Pro) that mirrors the web catalog, defaulting the interval toggle to Yearly and highlighting Pro as Recommended. All tiers share the same AI feature set; differentiation is daily credits (**Free 1,000**, **Lite 20,000 = 20× Free**, **Pro 60,000 = 60× Free**, with plan-provided `daily_credits` preferred when present). The card CTAs come from the plans catalog (`GET /api/v1/subscriptions/plans`) — `Choose Lite` / `Extend Lite` (`subscriptionTierCatalogChooseLite` / `subscriptionTierCatalogExtendLite`) for the Lite card and the matching Pro strings for Pro — with a skeleton shown until the plan loads. Prices format dynamically from each plan's `currency` (fallback `USD`). The card tap surfaces `showUnifiedPurchaseSheet(onChoosePaid: …)` and is disabled until the catalog resolves. Prepaid checkout enforces a 3-month minimum duration for Lite. Paid tiers also advertise vocabulary flashcard download (Anki CSV, gated by `isPaidTier`) and more features coming.
- Auto-renew plan catalog from `GET /api/v1/subscriptions/plans` (monthly / yearly when configured).
- [`MembershipActions`](../../lib/features/subscription/application/membership_actions.dart) resolves purchase gates and paid-plan destinations. Store links must use HTTPS on the matching Apple or Google host with no user info and the standard port; otherwise the app uses the official subscription URL. Billing management on `SubscriptionStatusCard`: Stripe subscribers can open the Customer Portal (`management_url` or `POST /api/v1/subscriptions/portal`) or cancel at period end via `POST /api/v1/subscriptions/cancel`. Store-managed subscriptions (`provider == 'apple' || provider == 'google_play'`) display store management guidance and a store management link (`management_url`) instead of calling `/api/v1/subscriptions/cancel`, and keep Stripe checkout blocked while active.
- Credits packages section (`Starter` / `Standard` / `Pro Pack`, with currency-aware formatting and optional `name`, `bonus_percent`, and `recommended` metadata) from Rails `/api/v1/credits/packages`; standing from Worker `GET /credits/summary`.
- Pull-to-refresh on the subscription screen; automatic tier reconciliation on app resume and cold start (see [ADR-0041](../decisions/0041-unified-tier-reconciliation.md)).

### Tier source of truth

All tier indicators (sidebar chip, profile hero card, subscription screen, membership card) read the single synchronous `currentTierProvider`, which prefers live `subscriptionStatusProvider`'s `effectiveTier` (gating paid tiers on `subscriptionActive`, falling back to `free` when expired — consistent with `dailyCreditsLimit`) and falls back to the cached `UserProfile.subscriptionTier` while the live status is loading on cold start. Never read `UserProfile.subscriptionTier` directly in UI — it is a cache, not the source of truth. `subscriptionStatusProvider` is scoped to the signed-in auth user: it invalidates itself whenever the auth profile id changes (including sign-out), so one account's live status — and its `iapAccountToken` — is never served to the next account. The rich membership card (`SubscriptionStatusCard`) renders for any paid tier (Lite or Pro) — title and Pro / Lite badge are tier-aware, and the `isPaid` predicate is `status.isPaidTier` (true for either Lite or Pro). When rendered in the Free fallback state, `SubscriptionStatusCard` always displays `subscriptionNeverExpires` rather than a past paid expiration date, and `TierCatalog` uses `status.effectiveTier` for current-plan and downgrade checks.

The daily pool size has its own single source of truth, `dailyCreditsLimitProvider`, which applies the same precedence to the limit (`live status.dailyCreditsLimit ?? dailyCreditsLimitForTier(currentTierProvider)`). Credits surfaces — the lookup sheet chip, the profile credits card, the settings account section — read that provider rather than re-deriving the fallback.

Lifetime: both source-of-truth providers are declared `keepAlive: true`, as are `subscriptionStatusProvider` and `tierReconcileProvider`. This is a consistency policy, not a caching requirement — every one of them is a cheap synchronous derivation whose upstreams are themselves kept alive, so dropping the flag would free no resources and cost nothing but recomputation. Keeping them alive means the derived limit always resolves against the same tier snapshot the tier indicators render, even across a route transition where no consumer is mounted.

### Feature gating (paid-tier semantics)

The legacy `isPro` / `SubscriptionTier.pro` checks were unified into `isPaidTier` / `tier != free` so Lite members unlock the same features as Pro. Feature gating is gone from the client; the daily credit pool is the only thing that differs by tier. Notable call sites:

- `ProfileHeroCard` Upgrade CTA appears only for Free; the `SubscriptionChip` shows Pro / Lite / Free.
- `SidebarAccountChip` shows a paid badge for any paid tier and the Upgrade CTA for free.
- `VocabularyAnkiExport` (Pro Anki CSV) requires `isPaid`; throws `StateError('paid_required')` for free users, which the dialog surfaces as a friendly upgrade message.
- `ProfileContent` derives the daily credit limit from the live `SubscriptionStatus` rather than `UserProfile.subscriptionTier`.
- `PurchaseRequest` carries the chosen `tier`; `api.purchase` sends it in the body, and `prepaidUnitPriceForTier(tier, plans)` looks up the matching monthly plan from the catalog (replaces the hard-coded `kSubscriptionMonthlyPriceUsd`).
- `purchase_sheet.dart` is deprecated; new UI goes through `showUnifiedPurchaseSheet` with the tier from the catalog.

Legacy `purchase_sheet.dart` remains in the codebase but is no longer the entry point — new flows should call the catalog-driven unified sheet.

The unified modal is split by responsibility under `presentation/widgets/`, and only the two `show*` functions are imported by call sites (`subscription_screen.dart`, `subscription_status_card.dart`):

| File | Contents |
| --- | --- |
| `auto_renew_plan_sheet.dart` | Entry point — `showUnifiedPurchaseSheet`, the backwards-compatible `showAutoRenewPlanSheet`, and the mobile guard. |
| `unified_purchase_sheet_body.dart` | `UnifiedPurchaseSheetBody` — owns the selected `PaymentPath`, prepaid duration and processor, and dispatches both flows (auto-renew, prepaid) with their error mapping. |
| `payment_path_selector.dart` | `PaymentPath`, `PaymentPathSelector`, `PaymentOptionCard` — the adaptive auto-renew / pay-once choice. |
| `purchase_panels.dart` | `AutoRenewPanel`, `PrepaidPanel` — the per-path call-to-action blocks. |
| `purchase_sheet_helpers.dart` | `ActiveAutoRenewWarning`, `PlansLoadingPlaceholder` — the inline plans-fetch states. |
| `plans_unavailable_view.dart` | `PlansUnavailableView` — the single terminal empty/failed plans card (retry + optional message), shared by the purchase sheet and the tier catalog. |
| `purchase_amount_format.dart` | `formatCurrencyAmount`, `formatCurrencyAmountString`, and `normalizeCurrencyCode` — locale- and ISO-4217-aware amount formatting (`USD`, `SGD` as `S$`, etc.). |

The auto-renew card labels its price from the plan's own interval and currency: a yearly plan renders `subscriptionAutoRenewPriceYear` (`…/year`), a monthly one `subscriptionAutoRenewPriceMonth`. `launchPayUrl` throws `StateError` with the stable messages `'missing_pay_url'`, `'invalid_pay_url'`, and `'launch_failed'`, and all purchase/portal/cancel dispatches (`UnifiedPurchaseSheetBody`, `CreditsPackagesCard`, `SubscriptionStatusCard`) route errors through `showPurchaseErrorNotice` / `purchaseErrorMessage` in [`credits_failure_actions.dart`](../../lib/features/subscription/presentation/credits_failure_actions.dart) using typed `StateError(:final message)` matching rather than substring-matching `toString()` (issue #1224).

Every selectable option in the modal — both `PaymentOptionCard` paths, `PaymentProcessorOption`, and the `SubscriptionDurationSelector` chips — renders through the shared [`EnjoySelectableOptionCard`](../../lib/core/theme/widgets/enjoy_selectable_option_card.dart) (ADR-0018, issue #1634), so the selected treatment cannot drift between them: a `primaryContainer` fill behind a 2 px `primary` outline while selected, transparent behind a 1 px `outlineVariant` outline otherwise. Radius stays per surface (`radiusLg` for the payment paths, `radiusMd` for the processor option and the duration chips).

Only one non-terminal auto-renew subscription is allowed per account, so a second attempt surfaces the server's `SubscriptionConflictFailure` as an error notice instead of being swallowed; the modal shows `ActiveAutoRenewWarning` and disables the auto-renew CTA whenever `hasActiveAutoRenewPlan` is set.

### Credits error seam

[`credits_failure_actions.dart`](../../lib/features/subscription/presentation/credits_failure_actions.dart) is the single presentation seam for credits-exhausted rejections (spec 045). It owns the four pieces every AI surface needs:

| Export | Role |
|--------|------|
| `creditsFailureMessage` | The localized message — the worker's credit numbers (required vs. remaining) and reset time when the envelope was parsed, the generic `subscriptionCreditsLimitMessageWithPackages` copy otherwise. |
| `creditsCtaLabel` | The unified CTA label (`subscriptionViewPlansAndPackages`). |
| `CreditsCtaButton` | The CTA as a button: the label and the `/subscription` destination in one widget, in three treatments (`text` inline, `brand` as a callout's primary action, `ghost` in a failure card). |
| `creditsCtaAction` | The CTA as an `AppNotice` action record — the same label and destination for surfaces that report the failure as a toast. The caller passes the `GoRouter` so the action stays safe to press after the originating widget is gone. |
| `showCreditsFailureNotice` | The `AppNotice.error` snackbar with the one-tap CTA, for surfaces that report the failure as a toast rather than in place. |

`purchaseErrorMessage` / `showPurchaseErrorNotice` sit beside them for the checkout and cancellation flows, matching typed `StateError` pay-url sentinels and `SubscriptionConflictFailure` before falling back to the surface's own copy. A client-raised conflict carries an empty message (`SubscriptionConflictFailure('')` in `StoreIapCtrl.purchaseSubscription` when a non-store auto-renew plan is already active); empty and legacy `'stripe_active'` messages resolve to the localized `subscriptionStoreConflictStripeActive` copy rather than surfacing the raw sentinel.

Surfaces that show the CTA inline must use `CreditsCtaButton` (in place) or `creditsCtaAction` (in a toast) rather than reassembling the label and the destination — the destination is [`kSubscriptionRoutePath`](../../lib/core/routing/route_paths.dart), never a `'/subscription'` literal.

### Reconciliation & celebration

- `TierReconcileHost` (mounted in `RootShell`) is a global `WidgetsBindingObserver`. On `AppLifecycleState.resumed` it delegates to `TierReconcileCtrl.reconcileOnResume()`, which returns a `TierResumeResult` (`none`, `packageVerified`, `packageTimeout`, `subscriptionTimeout`) while keeping `TierReconcileHost` as a pure notice adapter; on (re)sign-in it runs `TierReconcileCtrl.reconcile()`, refreshing **both** the live status and the cached profile. `TierReconcileCtrl` listens to `authCtrlProvider` and resets pending purchase state, package baselines, and `_lastReconciledAt` whenever the signed-in account changes or signs out.
- When a genuine `free → any paid tier` transition is detected (Lite or Pro), a tier-aware `AppNotice.success` snackbar is shown: `"You're now Lite — enjoy!"` (`subscriptionUpgradedToLite`) or `"You're now Pro — enjoy!"` (`subscriptionUpgradedToPro`). Free members upgrading from Free to Lite get the Lite toast; Pro upgrades still get the Pro toast. The eager poll confirms only when the server status satisfies the pending checkout expectation: `effectiveTier` reaches the purchased target tier, or for same-tier extensions / auto-renew switches the expiration date or auto-renew state advances past the captured baseline. Pending (`incomplete`) or inactive auto-renew records never count as advancement, and a profile-only baseline (captured before the status snapshot loaded) requires an observed auto-renew change between poll samples so an existing record is not mistaken for a new activation. When no target tier is known (store-driven refresh), any paid tier confirms. When a Store IAP subscription verification succeeds, `TierReconcileCtrl.reconcileAfterStorePurchase()` suppresses `TierReconcileHost`'s duplicate upgrade celebration so only `StoreIapHost`'s activation/restore notice fires.
- App-initiated paid-tier checkout: `purchaseExternal(tier:)` / `startAutoRenewExternal(planId:)` call `markPurchasePending(targetTier:)`, which captures the pre-checkout tier, expiration date, and auto-renew baseline from the status snapshot when available (falling back to the profile tier/expiry) → eager resume poll via `_pollPaidOnce` / `_pollUntilPaidOrTimeout` until the expected transition is confirmed. `subscription_purchase_completed` fires only on confirmation and reports the confirmed tier; a paid user returning from a canceled checkout does not emit it, and an unconfirmed eager subscription poll reports `TierResumeResult.subscriptionTimeout`.
- **Checkout return deep link**: `PurchaseRequest`, auto-renew checkout, and credits-package checkout pass `client: "enjoy_player"` so Stripe return URLs land on the public `enjoy.bot/checkout/return` page and offer a one-click return via `enjoyplayer://checkout/return?result=...&kind=...` (routed back to `/subscription` or `/credits`). The tag has one home — `kNativeCheckoutClientTag` in [`checkout_client_tag.dart`](../../lib/data/api/checkout_client_tag.dart) — so every checkout endpoint stays in step with the `enjoy.bot` contract.
- App-initiated credits-package checkout: `markPackagePurchasePending(expectedCredits:, baselinePermanent:)` → eager poll of Worker credits summary until permanent credits increase.

### External checkout (`Windows`, `macOS direct`, `Linux`, `Android direct`)

- **Upgrade** (Free) opens the **auto-renew plan sheet** (primary): choose monthly or yearly, confirm, external Stripe Checkout via `pay_url`.
- **Pay for months once** (secondary on the plan sheet): prepaid months (minimum 3 months for Lite) — **hidden while an auto-renew plan is actively renewing** (`hasActiveAutoRenewPlan` or `hasActiveStoreManagedPlan`).
- **Paid membership card**: renew date / credits; **Manage billing** opens the Stripe Customer Portal (`POST /api/v1/subscriptions/portal`); **Cancel auto-renew** stays a low-emphasis text action for cancelable Stripe subscriptions; store-managed subscriptions (`apple` / `google_play`) show store guidance and a store management link instead.
- **Credits packages**: confirm price/credits → external Checkout; subscription unchanged.
- Channel gate: `resolvePurchaseChannel()` → `PurchaseChannel.externalCheckout` for Windows, Linux, `macOS` (`direct`), and `Android` (`direct`) ([ADR-0032](../decisions/0032-platform-scoped-subscription-purchase.md)).

> **Note** — the `mixin` value is preserved on the wire (Rails API still expects `processor=mixin`); only the UI label is **Cryptocurrency** (en) / **虚拟货币** (zh).

### Store builds (`iOS`, `Android store`, `macOS store`)

- Native StoreKit 2 (`in_app_purchase_storekit`) and Google Play Billing (`in_app_purchase_android`) purchases enabled strictly when `resolvePurchaseChannel() == PurchaseChannel.storeIap`.
- Canonical SKU IDs (`iap_catalog.dart`):
  - Auto-renewable subscriptions: `enjoy_lite_monthly`, `enjoy_lite_yearly`, `enjoy_pro_monthly`, `enjoy_pro_yearly`.
  - Consumable permanent credit packs: `enjoy_credits_starter` (550,000 credits), `enjoy_credits_standard` (1,700,000 credits), `enjoy_credits_pro` (6,000,000 credits).
- Global observer (`StoreIapHost` mounted beside `TierReconcileHost` in `RootShell`) starts `StoreIapCtrl` strictly in `storeIap` builds, binds `InAppPurchase.purchaseStream` for the session, passes the server-issued opaque `iapAccountToken` (`iap_account_token` from `GET /api/v1/subscriptions`) as `applicationUserName` / `obfuscatedExternalAccountId` (blocking store purchases if unavailable for the signed-in user), validates transaction account ownership before verification, verifies transactions with `/api/v1/iap/apple/verify` (iOS/macOS) or `/api/v1/iap/google_play/verify` (Android), and calls `completePurchase()` only after a `200` response. Per-account token caching, deferred purchase queueing, verification deduplication, and backend verification live in `StorePurchasePipeline` (`store_purchase_pipeline.dart`): an account switch calls `onAccountChanged()`, which bumps its `_tokenEpoch`, clears the `_cachedTokenUserId` / `_cachedAccountToken` cache, and wakes any in-flight token resolution with `null` (`_epochCancel`), so a resolution that started under the previous account can never bind a purchase to it. Start-up warm-up (`warmAccountToken`) seeds the cache only from a fresh `AsyncData` status for the current user before any account switch — a loading/error state that merely retains a previous account's value is never warmed.
- **Deferred purchases** (distinct from Play's `ReplacementMode.deferred` downgrade below): a purchased/restored transaction that arrives while signed out, while its account token is unavailable, or bound to a different account (`iapTransactionAccountToken` in `store_iap_purchase_helpers.dart` — StoreKit 2 `appAccountToken` / Play `obfuscatedAccountId` — mismatching the current user's `iapAccountToken`) is retained inside `StorePurchasePipeline` instead of being verified, completed, or dropped. Deferred transactions replay through `StorePurchasePipeline.replayDeferred` (invoked by `StoreIapCtrl` on start and on sign-in/account switch) — one pass at a time, with a follow-up pass queued if an auth switch lands mid-replay (`_replayingDeferred` / `_replayRequested`) — and each replay re-checks ownership against the now-current user, re-deferring (not discarding) a transaction that still belongs elsewhere. A deferred entry leaves the queue only once its verification actually begins (`StorePurchasePipeline.verifyPurchase` owns the defer/mismatch/dedupe/backend-verify/`completePurchase` sequence and returns an outcome; `StoreIapCtrl` delegates post-verify refresh to `TierReconcileCtrl.reconcileAfterStorePurchase` and applies notices and busy clearing). Restore sessions are owned by `StoreRestoreCoordinator` (`store_restore_coordinator.dart`): it tracks stream updates and in-flight verifications, drains them after the settle window, and is cancelled from the controller's auth listener and `onDispose`.
- Android Google Play upgrades and downgrades resolve the active subscription purchase owned by the signed-in account (`obfuscatedAccountId == iapAccountToken`) via `queryPastPurchases` and attach `GooglePlayPurchaseParam.changeSubscriptionParam` (`ReplacementMode.withTimeProration` for upgrades/interval changes, `ReplacementMode.deferred` for downgrades) together with the Play Billing `offerToken`. Consumables pass `autoConsume: false` on Android so backend verification consumes only after granting credits.
- Android `direct` flavor removes `com.android.vending.BILLING` via `tools:node="remove"` in `android/app/src/direct/AndroidManifest.xml` and uses external checkout.
- Compliance UI: `TierCatalog` and `CreditsPackagesCard` display localized real-time store `ProductDetails.price` strings, `StoreComplianceFooter` exposes **Restore purchases**, **Manage subscription** (`https://apps.apple.com/account/subscriptions` / `https://play.google.com/store/account/subscriptions`), auto-renewal terms, **Privacy Policy** (`https://enjoy.bot/privacy-policy`), and **Terms of Use** (`https://enjoy.bot/terms-of-service`). When an active Stripe subscription exists, `StoreStripeConflictBanner` blocks new store subscription purchases (`409` pre-check; consumables remain allowed), and `storeIap` surfaces omit Stripe Customer Portal / external checkout wording.

## API (client)

| Method | Path | Purpose |
|--------|------|---------|
| GET | `/api/v1/subscriptions` | Current subscription status (+ `auto_renew`, `iap_account_token`) |
| GET | `/api/v1/subscriptions/plans` | Auto-renew catalog (with `currency`) |
| POST | `/api/v1/subscriptions` | Prepaid months checkout (`months`, `processor`, `tier`, `client`) |
| POST | `/api/v1/subscriptions/auto_renew` | Start auto-renew (`plan_id`, `client`) |
| POST | `/api/v1/subscriptions/portal` | Create Stripe Customer Portal session (`client`, optional `return_url`) |
| POST | `/api/v1/subscriptions/cancel` | Cancel auto-renew at period end |
| POST | `/api/v1/iap/apple/verify` | Verify StoreKit 2 JWS transaction (`signed_transaction`, `transaction_id`, `product_id`) |
| POST | `/api/v1/iap/google_play/verify` | Verify Play Billing purchase token (`product_id`, `purchase_token`, `kind`) |
| GET | `/api/v1/credits/packages` | Credits package catalog (with `currency`) |
| POST | `/api/v1/credits/packages/purchases` | Start package checkout (`package_id`, `client`) |
| GET | `{AI}/credits/summary` | Worker daily + permanent wallet (post-package refresh) |

Rails API base URL (`apiClientProvider`); Worker via `aiApiClientProvider`; bearer auth required.

## Related

- [ADR-0032](../decisions/0032-platform-scoped-subscription-purchase.md) — platform-scoped purchase (incl. Linux).
- [ADR-0041](../decisions/0041-unified-tier-reconciliation.md) — unified tier reconciliation.
- [credits-usage.md](credits-usage.md) — usage audit; packages/summary also surface on `/subscription`.
