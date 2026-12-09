# TuneIndex — project brief

**Working app name:** TuneIndex
**Local project:** `iOS/Utilities/MusicFileDiscovery` (`MusicFileDiscovery`)
**Portfolio priority:** 12 of 13
**Brief status:** build-ready local product brief; demand is directional, not validated.

## Product and audience

**Niche:** DJs, teachers, and independent producers cataloging personal music files by musical descriptors.

**User job:** Search a selected local catalog by key, tempo, structure, pace, instruments, and loudness.

**Product promise:** “Find a track you already own by how it sounds and moves.”

**Demand evidence:** `music-key-tempo-practice; music-practice. Results overlap with music discovery, tuner, and practice apps, so a separate catalog audience is not proven.` in [`localized-search-evidence-2026-12-06.tsv`](../../data/localized-search-evidence-2026-12-06.tsv). The store evidence is query/result visibility and competitor adoption, not keyword volume or sales demand. See [demand ranking](../../demand-ranking.md) for the method and localized caveats.

## First-release workflow

1. Import selected tracks to a private local catalog.
2. Run on-device Music Understanding analysis and keep only user-approved files.
3. Filter, sort, favorite, and export catalog metadata.
4. Search descriptors from an App Shortcut when requested.

## iOS 27 capability and product limits

**Capability:** Music Understanding and App Intents over files selected by the user.

**Boundary:** No subscription catalog scanning, protected audio access, claims of harmonic compatibility, or server-side audio upload. Analysis may be unavailable or inconclusive.

The app stays useful when an optional model, HealthKit permission, framework feature, or source file is unavailable. Explain missing capability clearly; do not silently switch to a metered cloud provider. Generated or recognized content is reviewable and never saved or shared without an explicit user action.

## Localization and store discovery

**First localization wave:** en-US/en-GB, de-DE, and ja-JP first; additional locales after testing how local musicians describe tempo, key, and instruments.

**Apple / Google Play query cluster:** Use “search my music files by BPM/key” only where supported; specify local library selection and avoid implying an online catalog.

**Google Search and AI Search page:** Document actual DJ/teacher catalog tasks with user-supplied files; avoid a generic “AI playlist finder” promise.

The localized phrase list is in the evidence table. Store listing keywords, titles, and screenshots need native-speaker review before release. Google's AI Search guidance recommends ordinary Search fundamentals and useful content; it does not provide an app-store ranking shortcut. The iOS binary is not a Google Play listing; Android distribution is a separate product/build decision.

## Product requirements

- Keep primary workflows available offline where the OS supports the selected feature.
- Select all media and documents through system pickers or permission prompts initiated by the user.
- Provide a readable empty state, loading/cancel state, and recovery message for unavailable framework/model support.
- Make generated suggestions editable, attributable to their source where possible, and explicitly saved by the user.
- Provide VoiceOver labels, dynamic type support, and a clear destructive-action confirmation.
- Store private content in the app container with file protection and backup behavior documented in the existing implementation; never add analytics or a network dependency without a separately approved privacy/product decision.
- Provide export only through explicit share/save actions, with content preview and predictable file scope.

## Validation plan

Interview DJs/teachers and observe their current file tagging workflow. Keep the separate app only if they need catalog management distinct from practice.

After a future authorized release, use first-party Apple/Google store conversion and query reporting to validate acquisition by locale. Do not treat search placement, install bands, or web impressions as equivalent to willingness to pay.

## Monetization hypothesis

Test whether the audience values one-time purchase, paid advanced workflows, or a subscription before choosing a model. No price or revenue forecast is supported by this research. Keep the core workflow demonstrable before adding a paywall.

## Current local implementation and open gates

**Local MVP implementation:** User-selected audio import through coordinated, 500 MB-bounded copies (20 files per batch), local audio validation, six on-device Music Understanding dimensions when available, cancellable sequential analysis, multi-field search/filter/sort, favorites, descriptor detail, authenticated App Shortcut search, and CSV preview/export of visible catalog metadata. Complete file protection and backup-exclusion requests are applied to app storage and re-applied after writes. Damaged/newer indexes and storage-protection failures preserve data and switch to a visible read-only state; missing/unsafe audio paths remain visible with recovery guidance. The app has Dynamic Type-aware text, VoiceOver actions, a scene privacy cover, and a source-level [privacy/data-flow review](../../Utilities/MusicFileDiscovery/PRIVACY-DATA-REVIEW.md).

**Runtime/release gates:** Test coordinated file-provider imports, size limits and cancellation, codecs, framework readiness/output/performance, App Intent authentication and Siri response, file protection while locked, actual backup treatment, export destinations, accessibility, localized DJ vocabulary, and privacy/store declarations on supported devices. Apple's current documentation marks `analyze(for:)` Beta. The product question of keeping TuneIndex standalone or combining its catalog with Track Study still requires DJ/teacher workflow interviews.

**Local build:** `bash iOS/MarketMap/build-portfolio-apps.sh --project MusicFileDiscovery` from the repository root. This compiles for the generic Simulator target only; it does not run tests, launch a simulator, install an app, sign for distribution, publish, deploy, or start a cloud build. The local MVP is complete and this bounded build passed with the installed iOS 27.2 SDK on 2026-12-08; no tests or device install were performed.

## Product decision

This project is included in the local portfolio. Its independent-app status should follow the validation plan and the rank above. Shared workflows should be consolidated where that reduces user setup without obscuring a distinct audience or job.
