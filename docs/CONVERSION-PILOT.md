# Sonance EQ for Mac conversion pilot

Prepared December 21, 2026. Review January 20, 2027. The candidate is based on the first-listen branch at 55509cf. The App Store release is still 1.0.8 build 11. These changes are unpublished.

## App Review

The November 18 review of version 1.0.9 build 13 cited Guideline 5.2.5 for the use of Mac in the subtitle. The eight additional locale drafts shared this issue, including inflected forms in Polish and Hungarian. The English and French subtitles did not contain the term. Compare the eight corrected source files with the actual pending localizations before resubmitting. Native language review is outstanding. The German experiment is intentionally separate.

## Shipping observations and scope

A December 21 check of the signed 1.0.8 build 11 showed that Headphones opens the one-time purchase sheet before search. The sheet loaded the US price and Restore Purchase control. Dismissing the sheet returned to the stopped screen. No transaction or account restore was attempted. The candidate shows the selected model and measurement source locally above checkout. Its benefit list describes applying a correction without relying on a fixed library count.

On the signed build the OS requested Audio Capture at startup of the audio route. After Stop, the app remained responsive but could not start another route while Core Audio waited. The captured stack showed AudioDeviceCreateIOProcIDWithBlock. This observation does not establish a failure after a grant. The candidate adds conditional help during cleanup and counts a stopped route still pending after three seconds only for opted-in users. Leave route serialization intact. Verify a grant and denial separately and check that the prompt resolves, cleanup finishes and Start becomes available again. No production listening claim is justified yet.

## First session and checkout

1. Use a clean free account. Confirm permission denial, retry and a valid route. Compare the built-in Flat and Treble presets with unprotected audio. Verify that Bypass, changing outputs and stopping EQ work. Record listener confirmation separately from software callbacks.
2. Open Headphones. Search for an exact model, inspect the source and generation and check that a missing model offers no purchase action. Compare AirPods Pro 3 with a deliberate miss. Opening the browser, entering a query and changing filters must never alter EQ.
3. Try applying a correction. Cancel and verify the old settings remain. Repeat with a local StoreKit purchase. Check that the selection is preserved. Require an explicit Apply after purchase or restore to avoid a sudden change in audio. A refund must block subsequent applications. Check restore after reinstall with the same test account.
4. Run the serial SonanceEQ-StoreKit scheme and ProductJourneyTrackerTests before distribution. Keep all StoreKitTest activity separate from revenue. No live charge is required to run the tests.

### Reproducing the local purchase check

The default suite retains the off-device SKTestSession path. On macOS 26.6.1 with Xcode 27.2 the local service reported a purchase configuration decoding error. To use the alternative in-app path set SONANCE_STOREKIT_IN_APP=1 alongside SONANCE_STOREKIT_TESTS=1 in the test action. On macOS 15.2 or later this requires a verified Xcode AppTransaction before opening a local Product purchase, and verifies the returned product and environment. Older systems use the default path.

A diagnostic host can use the distinct bundle ID com.isaiahdupree.SonanceEQ.StoreKitGate20261221 and compile with SONANCE_ISOLATED_STOREKIT. That build accepts only local Xcode transactions matching both this ID and the running bundle. Keep this flag out of every shipping and standard scheme. The regular reader continues to require the shipping ID. A local receipt validates app policy but cannot prove the production RevenueCat exchange, real price, permission grant or customer experience. The price in the local fixture is deliberately excluded from revenue reporting.

### Check consent over real process exits

On a Mac with the local Xcode tools run `python3 Tools/tests/verify_journey_restart.py` from the repository root. It launches ad hoc signed, isolated apps with the Mac App Store sandbox entitlements. Eight optimized launches check the off state, first consent, queued events, return visit, opt-out and a new consent period. Ten Debug launches also use a local HTTP receiver to reject and then accept the same batch. The receiver checks event IDs and payloads. No remote analytics token, checkout or audio permission is used. The probe calls the real tracker directly. It does not test the About panel UI, App Store signing or a production receipt.

The first sandbox experiment with preferences lost the queue after process exit even though reads succeeded inside the writing process. The Mac logged rejected preference writes. This is a local observation, with no evidence that it affected customers. The candidate now stores the opt-in and queue together in a private Application Support file. The unshipped preferences experiment grants no consent to the new implementation. Start a new consent period explicitly. An unusable file disables sharing. If the cleanup warning appears, restore writable storage and choose Try again in About before quitting. Confirm the saved state is gone on relaunch. Purchase processing and Pro access stay independent.

## Measurement

Keep collection off until the user opts in. No query, preset name, device name, audio sample or raw receipt belongs in tracking. Do not activate an external collector without the required service and privacy approvals. Retain the store environment, app version, build and a pseudonymous consent subject. First consent can occur after download. Do not call that event first install.

| Stage | Evidence | Denominator |
| --- | --- | --- |
| Exposure | Search impressions, first downloads by direct and product-page source | Same source and time window |
| First consent | first_consented_session, return_session | Distinct consenting subjects per version |
| Audio | eq_startRequested, eq_startAttempted, eq_permissionDenied, eq_permissionTimeout, eq_routeFailed, eq_stopStillPending, onboarding_step with valid_audio_route_callbacks | Subjects requesting start |
| Preset use | eq_presetDuringFlow | Subjects with callbacks, no audibility inference |
| Lookup | eq_finderOpened, eq_resultsFound, eq_noResults, eq_filteredOut, eq_showAllMatches | Consenting finder visitors who searched |
| Purchase intent | eq_applyRequested, eq_headphonePaywall, eq_paywallShown | Visitors with a matching result, separate browsing without queries |
| Checkout | eq_checkoutStarted, eq_checkoutCancelled, eq_checkoutFailed, eq_checkoutCallback | Subjects who saw the feature paywall |
| Fulfillment | eq_correctionApplied and restore outcomes | Entitled subjects attempting application |
| Purchase | Verified production transaction history, deduplicated by original transaction key | First observed consenting subjects with seven days elapsed |
| Refund | Apple Sales and Trends negative units, plus current revocation status where verifiable | Positive units in the stated window |

A checkout callback, shared entitlement and restore are never sales. Count each subject once per stage. A search match is a nonempty result list, which can include related models. Report both hits and misses when a subject tries multiple queries. Use signed production data or owner-confirmed purchase evidence for D30 retention. Missing joins are unknown. Opt-out deletes unsent data. Keep raw user events and reports outside the repository.

### Filter and checkout acceptance

Search for WH1000XM5 and confirm three distinct sources. Choose In-Ear. The results are hidden by the category. Show all matches must keep the search text, clear the filter and restore all three choices without applying any correction. Select Rtings and verify the model and source on the Pro sheet. Cancel and confirm the same results and EQ settings. WF1000XM6 has no matches in the pilot catalog. It must offer neither the filter recovery button nor a purchase action in the results area. The search field should remain still throughout.

Separate eq_filteredOut from eq_noResults. Measure how many consenting subjects select eq_showAllMatches after eq_filteredOut in the same session, then reach eq_resultsFound and eq_applyRequested. Record only event names. A later result can belong to another query. Never infer exact model coverage from these events. The offline checkout must keep Unlock Pro disabled until a package is available. Confirm the price and purchase separately on a connected, signed build.

### Interpreting a return visit

Use the first consented session as time zero. Keep one row per consent period and one row per verified transaction key. Deduplicate retries by event UUID. Exclude tests, unknown environments, incomplete reads and non-production transactions from paid counts. Show the number of consenting users separately from total Apple F1 units. No individual Apple download can be joined to this opt-in sample from these reports.

* At seven elapsed days, count distinct subjects with a verified purchase in the first 168 hours and divide by subjects with at least 168 hours of follow-up. Keep a separate count of later purchases. Correct for subsequent revocations using the purchase key. Never add a restored or family entitlement to the numerator.
* A complete read can send one `purchase_revoked` for an observed transaction even after the original event has been delivered. Match it by store environment and hashed transaction key. A local revocation alone does not prove that Apple issued a monetary refund. Report negative Apple units separately.
* A complete read at least 720 hours after first consent can send one `purchase_observed_active_d30` for an eligible first-week purchase still owned at that read. Retain the observation date. If the user returns on day 42, record day 42. Never impute ownership on day 30 from silence. If a later revocation arrives, retain both observations.
* Report eligible purchases, follow-ups observed, revocations and unknown outcomes. If the local queue overflowed, consent ended, the client never returned, or a first session date is missing, coverage can be incomplete. Never infer a retained dollar amount. Reconcile net proceeds separately against Apple.

Before enabling event delivery, verify the destination, retention settings, public disclosure, localized consent copy and Apple privacy answers. Keep the endpoint disabled for this review. [Privacy and data use](../PRIVACY.md) describes the optional payload.

## Three separate experiments

| Test | Control | Treatment | Decision |
| --- | --- | --- | --- |
| US store visual | Existing first curve screenshot | Actual Flat and Treble windows side by side, caption “Compare Flat and Treble” | Hold price, subtitle and later screenshots fixed. Compare Search first downloads per 1,000 Search impressions over matched windows. Track direct downloads separately. |
| Germany listing | Current fallback product page | [German copy and three screenshots](EXPERIMENT-DE-LOCALIZATION.md) after 1.1.0 | Use a later version with equivalent behavior. Hold pricing and promotion fixed. Measure the listing package in matched German search windows. Use the US as a directional comparison only. |
| Organic | Actual visible Flat/Treble comparison first | Exact-model lookup first | Same channel, duration, proof, call to action and matched posting time. Compare qualified store visits per 1,000 reached after 72 hours. No audio-improvement claim from a graph. |

Use genuine audio at matched levels for any listening claim. Capture the signed app and visible model result, with no unrelated windows or account details. Require the existing research, rights and copy receipts before producing or publishing any new promotional media.

On December 21 App Store Connect generated eight private review links. The website placements use sonance_web_start and sonance_web_lookup. Direct placements use sonance_ig_curve, sonance_ig_lookup, sonance_fb_curve and sonance_fb_lookup. Shared profiles use sonance_ig_profile or sonance_fb_profile. Keep the actual Apple URL and media type intact. The private preview uses the two website links. The public repository still uses the plain app URL. Use a distinct link for each directly linkable placement. If only a shared profile link is available, report one channel total and leave creative attribution unknown. Check the exact destination at placement time and keep the release time and test window with the link receipt. Never infer a specific Reel from a shared profile link. Retain post ID, version, publication timestamp, outbound URL and evidence for each approved placement. Apple's [campaign requirements](https://developer.apple.com/help/app-store-connect-analytics/acquisition/campaign-links/) can suppress small cells. Record those as unknown. A custom URL alone is never proof of attribution.

Measure direct placements by channel and creative when a unique link exists. Keep the localized Search comparisons in App Analytics rather than attributing them to campaign links. Store links cannot identify individual in-app events. Suppressed cells, unverified handoffs and missing history remain unknown.

## Decision rules

Log the actual activation time for each change, storefront, version, source, campaign, eligibility, observed counts, unavailable cells and follow-up end date. First run an unchanged baseline after any reliability fixes. Compare equal weekday windows, one change at a time. A metadata localization can reach people outside Germany. Analyze the German storefront separately and flag crossover. Changes in search composition or seasonality can explain differences. Do not declare a winner from a single sale.

Review weekly. Compare Apple F1 app units with positive and negative IA1-M units, using disjoint report periods. Treat 12 net Pro units per 100 app units as a directional goal only. Report units and uncertainty. Check refunds, support incidents and confirmed successful applications. Hold distribution on broken audio or an unusable paid entitlement. Keep price fixed and paid media at zero. After a release, allow at least 30 days of follow-up for each cohort. January 20 is an interim review for any immature cohort.
