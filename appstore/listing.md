# RuckLog: GPS Ruck Log — App Store Connect listing pack (PREPARED, not submitted)

Copy mirrors the live Google Play listing for the same app (source:
`/home/hatch/workspace/google-play-apps/rucklog/release/listing/listing-text.md`,
pricing-model lines updated for the v1.1.0 flip, 2026-12-04), with store
wording adapted for the App Store. The shipped core is Android
**v1.1.0 (vc2)** — the flip build: filed on Play 2026-12-02 as v1.0.0
paid-upfront, then the flip was EXECUTED in Play Console on 2026-12-04
(RuckLog ~11:36–11:52 ET: `pro_unlock` created + verified ACTIVE at
$0.99, price flipped Paid → FREE permanently, v1.1.0 update sent for
review — memory 2026-12-04 / PAID-FLIP-LEDGER completion section).
apps-source.json's RuckLog record still describes the 2026-12-02
v1.0.0 paid-upfront live check and is stale on pricing.

## Identity
- **Name:** `RuckLog: GPS Ruck Log` (21)
- **Subtitle:** `Distance, climb & honest math` (29)
- **Bundle ID:** com.mergifystudios.rucklog
- **SKU:** rucklog-ios
- **Categories:** Health & Fitness / Sports
- **Price:** Free app + one $0.99 non-consumable IAP `rucklog_pro_unlock`
  (StoreKit product submitted with the version; paywall screenshot in
  the review pack). No subscriptions. (Android product ID is
  `pro_unlock`; Apple requires account-unique IDs, hence the prefix —
  same per-app pattern as the other fleet ports.)
- **Age rating:** expected 4+ (questionnaire at submission; no objectionable content).

## Promotional text (170 chars)
GPS ruck log with honest calorie math. Recording, history and all three challenges are free — Pro ($0.99 once) adds CSV export, backup & restore and unlimited crews.

## Description
RuckLog is a GPS ruck log for people who walk under load — firefighters, soldiers, GORUCK athletes and anyone training with a weighted pack. Tap start, walk, tap finish: distance, elevation gain, pace and an honest calorie estimate, kept in a logbook that lives on your phone and nowhere else.

No account. No subscription. No social feed. No ads. Free to download — recording, history and every challenge are in; Pro ($0.99 once) adds CSV export, backup & restore, and unlimited crews.

HONEST CALORIE MATH
Most fitness apps hide their calorie math. RuckLog shows its work. Estimates use the Pandolf load-carriage equation — the published U.S. Army Research Institute formula for the energy cost of walking with a load — applied segment by segment to your actual speed and the actual grade you climbed, using your body weight and your pack weight. The full formula, its terrain factors and a worked example are inside the app, and every ruck in your history shows the exact inputs behind its number. An estimate, stated like one.

LOCATION ONLY WHILE YOU RUCK
RuckLog asks for location when you tap Start and collects it only while that ruck is recording. Finish or discard and it stops — the app never tracks you between rucks. Route points do the math, then they're dropped; the log keeps totals, not a map of where you went. Your rucks cannot leave your phone through the app.

THREE CHALLENGES BUILT IN
• Stair-Climb Prep — every foot you climb feeds a ladder to 1,362 vertical feet: the 110 stories, 2,200 steps, that firefighters climb each September in honor of the 343.
• 9/11 Memorial Ruck — complete a single 9.11-mile ruck during September.
• Station vs. Station — create or join a crew with an invite code, tag your rucks, and stack your crew's miles. (Crews live on your phone — no server, no account; totals are the miles logged on your device under your crew code.)

EVERYTHING ELSE YOU'D EXPECT
• Full history, kept forever, no cap
• Pack weight, terrain selection (road, dirt, trail, brush, sand — each with its real Pandolf terrain factor)
• CSV export and a backup file you own (Pro)
• Dark and light themes
• Works fully offline

RuckLog is a training log, not a medical device. Calorie figures are estimates from a published formula, not measurements. Train smart, hydrate, and build load gradually.

Built by Mergify Studios — one person, honest pricing, no games.

## Keywords (100 chars)
rucking,ruck log,gps tracker,weighted walk,goruck,calorie calculator,pandolf,firefighter fitness

## URLs
- **Privacy Policy URL:** https://mergifystudios.com/rucklog/privacy.html
- **Support URL:** https://mergifystudios.com/ (fleet site; app page where published)

## App Privacy label
NOT "Data Not Collected" — this app uses location. Declare:
- **Location → Precise Location** (and Approximate Location): collected
  = on-device only framing per the ASC questionnaire at submission —
  the truth to preserve: location is processed on the device only
  while a ruck the user started is recording; it is never transmitted
  off the device (no server exists), never shared, never used for
  tracking. Purpose: App Functionality. Linked to identity: No.
  Tracking: No.
- **Purchase history:** purchases are processed by the App Store; the
  app receives only the entitlement signal (Pro owned / not owned).
  Declare per ASC guidance for StoreKit IAP at submission.
- All other data types: none. No account, no ads, no analytics, no
  third-party SDKs that collect data.
- Location permission strings shipped in the binary:
  NSLocationWhenInUseUsageDescription +
  NSLocationAlwaysAndWhenInUseUsageDescription (finishing a ruck
  already in progress if the app moves to the background),
  UIBackgroundModes = location.

## App Review Information
- **Sign-in required:** No.
- **Notes:** Recording is user-started: open the Ruck tab, enter pack +
  body weight, tap Start ruck (grant location when asked), walk at
  least ~0.05 mi, tap Finish — the ruck lands in History. The Pro
  unlock is the $0.99 non-consumable `rucklog_pro_unlock`; the paywall
  is on the Pro screen (More → See Pro). Grandfathering: installs whose
  firstInstallTime predates the 2026-12-05 flip cutoff keep Pro — the
  iOS bridge supplies this install's first-launch time natively, so a
  fresh iOS install correctly receives no grant. See
  BUILD-RECORD-IOS.md for the bridge surface and the iOS cuts applied
  to the core.
