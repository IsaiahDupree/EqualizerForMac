# German product page for Sonance EQ

Prepared 1 January 2027 for the Mac App Store. This is a draft for a later version. Keep 1.1.0 (15), its manual release, the English fallback and the [existing conversion study](CONVERSION-PILOT.md) unchanged. On the preparation date, 1.0.8 (11) was public and 1.1.0 (15) was waiting for review. Neither listing had de-DE.

## Listing handoff

Use the [German fields](../AppStore/experiments/de-DE.json) and these three APP_DESKTOP images, in order. The images show genuine 1.1.0 (15) development-build captures, taken on December 23. Each full window is at its original pixel size. Each detail is a 2× crop of that same window. The search and correction screens come from the test purchase flow. The audio test ran muted and establishes the UI state only.

| Position | German caption | Evidence on screen |
| --- | --- | --- |
| [1](../AppStore/experiments/de-DE/screenshots/01-sonance-de-hoehen.png) | Höhen mit „Treble“ anheben | Treble, the raised high frequencies and the Bypass switch |
| [2](../AppStore/experiments/de-DE/screenshots/02-sonance-de-suche.png) | Dein Kopfhörermodell finden | Three measurements for a single search, with application locked |
| [3](../AppStore/experiments/de-DE/screenshots/03-sonance-de-korrektur.png) | Kopfhörerprofil mit Pro anwenden | The selected measurement, Pro badge and editable response curve |

The title stays unchanged. The subtitle omits the platform name following the prior review issue. Use the release note only if it describes the actual later update. Recheck that the target build still offers free search, requires Pro for applying a correction, and matches all three images. The public 1.0.8 build places checkout before search. Keep this draft off that listing.

The captions and listing are German. The captured UI is English and the binary has no German UI. Verify the default language, purchase screen, system permission prompt, support link and native German wording before launch. Keep the one-time purchase and regional price unchanged. Adding a [metadata language](https://developer.apple.com/help/app-store-connect/manage-app-information/localize-app-information/) can affect shared app information and other storefronts. Check the full scope in App Store Connect. Avoid the legacy English-only screenshot uploader. Target the later editable Mac version and de-DE explicitly, then verify the three [processed screenshots](https://developer.apple.com/help/app-store-connect/manage-app-information/upload-app-previews-and-screenshots/) in order.

## Separate the launch from localization

1. Record the first verified public day R of 1.1.0 (15) in Germany with English fallback. Save the German storefront URL, timestamp, version, build and live listing. Exclude review, sandbox, release approval and first app activity as substitutes for storefront evidence. Continue the existing 30-day release study independently.
2. Leave the fallback stable for at least 35 full days after R. Keep price, product behavior, paid media, campaigns, other storefront creative and the US visual test fixed. Archive Apple's daily reports weekly so the original days remain available. Treat December as historical context only.
3. Use a later [editable version](https://developer.apple.com/help/app-store-connect/update-your-app/create-a-new-version/) with equivalent functionality. Check its changes against the control build. Log the first verified German-language public day T, its version and a separate screenshot receipt. Make sure the actual German listing, keywords in Connect, and image order match. If exposure is partial, record the transition and wait for a stable window. A different build with changes to audio, onboarding or checkout confounds the comparison.
4. Compare T−28 through T−1 with T+7 through T+34, inclusive. These are 28-day windows, exactly five weeks apart at the start. Exclude launch day through day six. T must be at least R+36. Wait for complete reports covering both windows. If the rollout overlaps the release or no stable interval exists, defer the comparison.
5. Use DE as the primary territory. Report the same two windows for the US as a directional check and log spillover in Austria and Switzerland. Check for language fallback, source mix, promotions, seasonality and competing releases. The combined treatment covers text, indexed fields, German captions and updated captures. It cannot isolate a single element or establish causality.

## Readout

* **Primary** — German App Store search first-time downloads per 1,000 German search impressions. Divide the two observed totals from App Analytics, filtered to Desktop, DE, App Store search. Show both counts, the absolute difference in rates and the change in US rates. Keep direct search downloads separate from product-page downloads. Report page views and search impressions separately to reveal changes in reach.
* **Commercial outcomes** — Use Sales and Trends F1 first downloads and positive paid IA1-M units for Sonance EQ Pro. Show refunds separately, net units and net units per 100 first downloads. Those purchases can be from earlier installs. Person-level purchase conversion and retention remain unknown. Recheck refunds 30 days after the end of the observation period.
* **Integrity** — Use event dates and the [latest revision of each daily batch](https://developer.apple.com/documentation/analytics-reports/data-completeness-corrections). Keep Apple Analytics and Sales and Trends on their own reporting calendars. Do not add daily unique counts. Leave missing, suppressed or zero-denominator rates unreported. Reconcile source discrepancies without assigning unmatched units to search.
* **Decision** — Review counts weekly and wait for the matched periods. Treat small samples as directional. Report a possible improvement only if German search yield rises relative to its own baseline and improves more than the US trend, with no material deterioration in net units, refunds or support issues. Preserve an inconclusive result if coverage or version equivalence fails. Do not infer lift from one or two purchases.
