# Keepi — Redesign & Feature Plan (Dec 2026)

Source: `COMPETITORS.md` plus a full read of the codebase (branch `feat/deep-redesign`, from `keepi_plus`).

## Where Keepi stands

- **Product:** a manual "spending journal". Each entry has an amount, an envelope, a feeling (5 faces), planned/impulsive/unsure, and a "why" note. Pending reflections, CSV import into a review inbox, a weekly reflection, insights and a small widget. Firebase (anonymous auth plus Firestore) stores the data.
- **Live listing:** "Keepi: Mindful finance tracker", v2.1, English only, no ratings, no IAPs live yet. Keepi Plus (`premiumMonthly`) only exists in code and StoreKit config.
- **Design debt:**
  - The app is forced to light mode.
  - Raw colours and magic numbers in every view.
  - Bitmap mascot and empty-state images.
  - Dense ~110 pt transaction cards.
  - 4 duplicated green headers.
  - Hard-coded English strings, no localization.
- **Bugs found while reading:**
  1. **The feeling scale means three different things.** The face assets run 0 = sad (red) … 4 = delighted. `Feeling.swift` names 0 "happy". The Reflect screen saves "Good = 0, Regret = 3". The analytics engines treat 3 as "regret" and show 0 as 😍. So every "regret" insight is computed on the *happy* face. Fix: one canonical `FeelingKind` enum that follows the faces the main add flow has always saved (0 sad, 1 uneasy, 2 okay, 3 good, 4 great). "Regret" now comes from the explicit `worthIt == false` answer (or feeling ≤ 1 as a fallback).
  2. The splash blocks for 2.5 s on every launch.
  3. The onboarding paywall appears before the user has seen the app.
  4. The paywall says "Keepi Premium", gives no trial or price clarity, and offers monthly only.

## Gap analysis (summary)

| Need (research) | Competitors | Keepi today | Action |
|---|---|---|---|
| Log in seconds | Monefy amount-first, widgets, Siri | 2-step sheet, 6 fields | **Quick log**: amount-first single sheet, recent "repeat" chips, feeling optional |
| Real regret vs in-the-moment feeling | Mindspend look-back | Feeling only at purchase time | **Daily look-back** ("Still worth it?") 2–7 days later |
| A reason to come back without shame | RegretIt streak, MoodWallet daily ritual | None | **Gentle streak** (days you logged *or* marked a no-spend day) |
| Remember to log | Most apps | None | **Daily reminder** (local notification, user-chosen time) |
| Siri / Shortcuts / Action button | YNAB, Fineyo | None | **"Log a purchase" App Intent** plus an App Shortcut |
| Glanceable + quick add | RegretIt, Buddy | One small widget | **Widget redesign**: small, medium, Lock Screen accessories; streak plus quick add |
| Trust: own your data | Cashew, Goodbudget | No export | **CSV export** (share sheet) |
| Honest paywall, no-subscription option | Cashew, RegretIt lifetime | Monthly only | **Paywall**: yearly (trial if eligible), monthly, lifetime; only the products that load are shown |
| pt-BR / es | Mobills, Monefy | English only | **String Catalog** en / pt-BR / es |

## Prioritized plan (impact × effort)

| # | Item | Impact | Effort | Status |
|---|---|---|---|---|
| 1 | Design system (tokens, components, code-drawn frog mascot, feeling faces, artwork), dark mode | High | M | build |
| 2 | Fix feeling-scale semantics + regret logic | High (correctness) | S | build |
| 3 | Quick log sheet (amount-first, repeat chips) + edit reuse | High | M | build |
| 4 | Today redesign: hero, streak, look-back, pending, compact 2-line rows | High | M | build |
| 5 | Daily look-back ("Still worth it?") | High | S | build |
| 6 | Gentle streak + no-spend day | Med–High | S | build |
| 7 | Daily reminder | Med | S | build |
| 8 | App Intent "Log a purchase" + App Shortcuts (queue via App Group) | Med–High | M | build |
| 9 | Widget redesign + Lock Screen accessories | Med | S–M | build |
| 10 | Onboarding redo (4 steps, ends in app, paywall after first entry rather than at launch) | High | M | build |
| 11 | Paywall redo (Keepi Plus, yearly/monthly/lifetime, trial clarity) | High (revenue) | M | build |
| 12 | CSV export | Med | S | build |
| 13 | Localization en / pt-BR / es + Dynamic Type + VoiceOver labels | High | M | build |
| 14 | Store screenshots + metadata (3 languages) | High | M | build |
| — | iCloud/multi-device, partner budgets, Watch app, wishlist/pause, Wrapped recap, receipt photo, AI quick add | Med | L | later |

## Free vs Keepi Plus (proposal)

- **Free (the habit):** logging, feelings, envelopes and budgets, Today, reflect-later, daily look-back, streak, reminders, widgets, Shortcuts, CSV export, **one** pattern insight.
- **Keepi Plus (the understanding):** all insights (feelings, intent, envelope × feeling), the weekly reflection, CSV import plus review inbox, smart categorization.

Paywall moments:
- after onboarding, dismissible, with "Not now" visible;
- on tapping a locked insight or import;
- never mid-logging.
