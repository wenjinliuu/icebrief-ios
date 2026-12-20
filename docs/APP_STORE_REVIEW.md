# App Store Review Notes — IceBrief (冰块简报)

> Copy-paste template for App Store Connect → App Review Information → Notes.

## Overview
**IceBrief** (`com.wenjinliu.icebrief`, Apple ID `6846419127`) is an informational market-statistics and AI supply-chain aggregation app designed for bilingual overseas US-equity researchers (distributed outside Mainland China). It presents objective activity metrics (−50° to +50° Ice Index), cross-asset delayed reference snapshots, public options volume distributions, public analyst target-price summaries, and original/public editorial digests. **IceBrief does not offer brokerage services, order execution, or personalized buy/sell investment advice.**

## 1. Guest Access (Guideline 5.1.1)
- No login is required to test the core experience. Upon launch, reviewers can immediately explore **Today (今日)**, **Ice Lab (冰度全景)**, **Explore (探索)**, **Digest (冰析)**, **Global Search (🔍)**, and **Stock Hub (个股中心)**.

## 2. Optional Sign-In & In-App Account Deletion (Guidelines 4.8 & 5.1.1(v))
- Optional cloud watchlist synchronization is available under **Today → Settings** using **Sign in with Apple** and **Google Sign-In** presented at equal prominence.
- Signed-in users can permanently delete their cloud account and all synced records inside the app via **Today → Settings → Delete Account (删除账号)**, which invokes `DELETE /app/v1/account` and immediately clears the user's records.

## 3. Subscriptions & StoreKit 2 (Guideline 3.1.2)
- Subscription Group: `IceBrief Pro`
  - Monthly: `com.wenjinliu.icebrief.pro.monthly`
  - Yearly: `com.wenjinliu.icebrief.pro.yearly`
- Includes optional 7-day introductory free trial, **Restore Purchases** button, auto-renewal disclosures, and direct links to Privacy Policy and Terms of Service.

## 4. Market Data Licensing & BYOK Architecture
- **Default Zero-Fee Mode**: Displays delayed public reference snapshots (macro indicators, premarket summaries, aggregated public options volume ratios, public analyst target ranges) with explicit delayed-reference labeling and one-tap deep links to Apple Stocks (`stocks.apple.com/symbol/<TICKER>`).
- **Optional BYOK Mode**: Advanced users may optionally enter their own personal free-tier API key (Massive / Finnhub / Twelve Data) in **Today → Settings → Manage API keys**. Keys are stored strictly in the device's local iOS Keychain and queried directly from the iPhone without proxying through IceBrief servers.
- **Public Content Whitelist**: The Digest feed strictly filters for explicitly authorized `app_public: true` original/public articles and blocks any private PDFs or unauthorized third-party content.

## 5. Testing Steps for Reviewer
1. Launch app → Observe cross-asset reference strip, 6-facet **Today Ice Index** card, and Watchlist Radar.
2. Tap the **Ice Index** card → Inspect the 6-facet Hexagon Radar Chart, Ice Cracks divergence cards, 30-day profile, and 8-tile matrix; tap any tile to drill into **Explore**.
3. Open **Search (🔍)** at the right of the tab bar → Type `2330` or `NVDA` → Tap result to open **Stock Hub** (expand valuation data and verify the Apple Stocks link, public target price distribution bar, and 14/30-day option activity chart).
4. Open **Watchlist (自选)** → Add a ticker, then use Edit to remove it.
5. Open **Today → Settings** using the gear at the top right. Test optional Apple/Google sign-in, in-app account deletion, BYOK key configuration, and StoreKit 2 paywall/restore flow.
