# Sonance EQ for Mac · Privacy and data use

Updated December 21, 2026 for the conversion pilot under review. The optional PostHog measurement described below is unconfigured in the inspected App Store build 1.0.8 (11) and is off by default in the candidate.

## Audio and headphone search

Sonance EQ processes audio on your Mac. Audio Capture permission lets the app process supported system playback. Starting EQ does not save an audio file. If you explicitly start the recorder, it writes to the file you choose. The headphone library is searched on your Mac. Audio samples, headphone models, device names and search terms are excluded from the optional usage events.

## Purchases

Apple processes payment for the one-time Pro unlock. RevenueCat helps determine which features you can use and restore. Purchase processing is separate from optional usage metrics. The app keeps local diagnostic records of actions and may read verified StoreKit history. Local purchase evidence uses a hashed transaction key, product ID, dates, ownership, store environment and revocation information. A restored entitlement is not a new sale. Sonance EQ keeps RevenueCat’s anonymous customer identifier in private Application Support storage so it can check access again after a restart. This file contains no receipt or unlock flag and is separate from optional usage metrics.

## Optional usage metrics in a configured build

In About, the **Share usage metrics** setting is available when a destination is configured or a previous opt-in is still active. A configured build sends these metrics to PostHog only if you turn sharing on.

* A random identifier for your consent period connects sessions. Each event has an identifier, time, app version and build where available.
* Events describe setup, audio routing, preset use, whether a search produced matches, applying a correction, paywall interactions, checkout and restore outcomes.
* For qualifying purchases after consent, events can include a hashed transaction key, product identifier, store environment, verification status, purchase time, revocation and a follow-up observation. The usage payload excludes raw receipts, payment details, Apple account identifiers and raw transaction numbers.
* If you open a supported campaign link in the app after consent, events can include proposed campaign and click identifiers. These labels alone cannot establish which promotion led to a purchase.

The app keeps your choice to share and up to 100 unsent observations together in its private Application Support folder. Turning sharing off cancels pending delivery, removes the queue and resets the consent identifier and deduplication history. If the file cannot be saved or cleared, sharing stops in the current session. An earlier choice may remain on disk. Use **Try again** in About to clear saved metrics before quitting. Turning sharing off cannot recall a request already received. This setting does not erase Apple or RevenueCat purchase records or revoke Pro access.

[Sonance privacy information and retention policy](https://isaiahdupree.github.io/sonance-apps/privacy/#sonance-analytics) · [Contact the developer](mailto:isaiahdupree33@gmail.com?subject=Sonance%20EQ%20privacy)
