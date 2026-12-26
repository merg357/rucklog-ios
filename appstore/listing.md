# RuckLog: GPS Ruck Log — App Store Connect listing pack (paid-upfront copy, 2026-12-26)

Copy mirrors the live Google Play listing for the same app (source:
`/home/hatch/workspace/google-play-apps/rucklog/release/listing/listing-text.md`),
with store wording adapted for the App Store. Pricing verified
2026-12-26 from the shipped UNLOCKED core: $0.99 PAID-UPFRONT —
every feature included (GPS recording, full history, all three
challenges, CSV export, backup & restore, unlimited crews).
NO in-app purchases.

## Identity
- **Name:** `RuckLog: GPS Ruck Log` (21)
- **Subtitle:** `Distance, climb & honest math` (29)
- **Bundle ID:** com.mergifystudios.rucklog
- **SKU:** rucklog-ios
- **Categories:** Health & Fitness / Sports
- **Price:** $0.99 paid download. No IAP, no subscriptions, no ads.
- **Age rating:** expected 4+ (questionnaire at submission; no objectionable content).

## Promotional text (170 chars)
GPS ruck log with honest calorie math. Recording, history, all three challenges, CSV export, backup and unlimited crews — pay once, everything included.

## Description
RuckLog is a GPS ruck log for people who walk under load — firefighters, soldiers, GORUCK athletes and anyone training with a weighted pack. Tap start, walk, tap finish: distance, elevation gain, pace and an honest calorie estimate, kept in a logbook that lives on your phone and nowhere else.

No account. No subscription. No social feed. No ads. Pay once — recording, history, every challenge, CSV export, backup & restore, and unlimited crews are all included.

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
• CSV export and a backup file you own — included
• Unlimited crews — included
• Dark and light themes
• Works fully offline

ONE PRICE, EVERYTHING INCLUDED
RuckLog is a paid app, bought once at download for $0.99. Every
feature is unlocked from the first open. There are no in-app purchases,
no subscription, and no features held back behind a second paywall.
What you buy is the whole app.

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
- All other data types: none. No account, no ads, no analytics, no
  in-app purchases, no third-party SDKs that collect data.
- Location permission strings shipped in the binary:
  NSLocationWhenInUseUsageDescription +
  NSLocationAlwaysAndWhenInUseUsageDescription (finishing a ruck
  already in progress if the app moves to the background),
  UIBackgroundModes = location.

## App Review Information
- **Sign-in required:** No.
- **Notes:** Paid-upfront build — no paywall, no IAP, nothing held back;
  every feature is unlocked. Recording is user-started: open the Ruck
  tab, enter pack + body weight, tap Start ruck (grant location when
  asked), walk at least ~0.05 mi, tap Finish — the ruck lands in
  History. Grandfathering surface is preserved in the core
  (firstInstallTime / gfPro), and entitlement is pinned included in
  this iOS build, so a fresh iOS install has everything on. See
  BUILD-RECORD-IOS.md for the bridge surface and the iOS cuts applied
  to the core.
