# Drive tracker for iPhone

Name: Roadquilt (called Roadprint until December 24, 2026, when an app with that name turned up in the App Store). Press one button, drive, and the route is drawn on a map of everywhere the car has been.

**State:** built, not on the App Store. On December 24 the price changed from one payment to $4.99 a month with monthly road posters. The rules in `Core/` pass their tests. Every walk through the app passes on a simulated iPhone 17 (iOS 27.2); every line that shows, keeps or decides something has a test that notices when it breaks (`ci/broken_lines.py`). Nothing has been tried in a real car yet. `design/app-screens.jpg` shows the version before this change.

## How it is put together

- `Core/`: the rules, with nothing from Apple's screens in them. Test them anywhere: `swift test`
- `Roadquilt/`: the app (SwiftUI, iOS 18 and later). `Recording/Recorder.swift` listens to the GPS
- `Widgets/`: the miles on the Lock Screen and the Lock Screen button
- `project.yml`: the Xcode project is made from this with `xcodegen generate`
- Mac check: Actions, Check, Run workflow. By hand only. It goes through a list of iPhones and an iPad (`ci/devices.sh`), and makes sure the customer version holds no test data (`ci/customer-version.sh`). Results land on `check-results-26` and `check-results-27`
- Test launches: `-freshStart`, `-demo 21`, `-parked`, `-cutOff`, `-underWay`, `-short`, `-again` (debug builds only)
- The road sign: `Core/RoadSign.swift` and `Screens/SignScreen.swift`, the farthest places the person drove to. None of the drive trackers we compared on December 24, 2026 states this on its store page
- Before the first drive an example drive, sign and poster can be opened with "Look around first" (`Look/ExampleDrive.swift`). It is part of the app for everyone, not test code
- Starting and ending with the car: `Shared/StartDriveIntent.swift` and `App/DriveShortcuts.swift` (with `App/EndDriveIntent.swift`), set up by the person in Apple's Shortcuts app
- Plan: `roadquilt.allroads.month`, "All Roads", $4.99 a month, no trial. It opens drives older than the latest 10 and lets people share road posters. When it ends, older drives turn gray, stay saved and can still be exported
- Road posters: `Roadquilt/Posters/`, one file per style, drawn without any map. Version 1.0 has Highway sign and Night drive. Each month's update adds one: move its file from `Later/` into `Roadquilt/Posters/` and put it first in `PosterStyle.all`. `Later/` is only built into the tests, never into the app (`ci/customer-version.sh` checks). Five are waiting there. The app never locks anything by date and never lists what is coming
- The price screen opens by itself once ever: `Core/PriceMoment.swift`. Not within three minutes of driving, not with the plan, not without a price
- Languages: `Translations/` holds ten. Spanish (Latin America), Portuguese (Brazil), Japanese and German come with the first update after four weeks, French, Spanish (Spain), Italian, Korean, Traditional Chinese and Arabic with the next one. `project.yml` leaves them out, so version 1.0 is English only and `ci/customer-version.sh` fails if one gets in. `translated.yml` makes the app with them, for the tests `iPhone 17@27.2=languages` and `iPhone 17@26.2=arabic` (every screen from right to left) and for those updates (take out the languages that aren't due yet). Everything is marked "needs review": a fluent reader has to read the payment texts before release
- Store pages: `docs/store/`, one file per language, each with search words from that country's own App Store. `ci/texts.py check` also checks Apple's length limits there
- Store pictures: the screens come from `iPhone 18 Pro Max@27.2=store`, and `design/store-pictures/make.js` puts the captions on them
- `docs/promises.md`: why people come back, what happens when something interrupts a drive, how drives are kept, and which test covers it

## Design

- `design/five-looks.jpg`, `design/five-logos.jpg`, `design/every-step-road-signs.jpg` (current), `design/plan-and-posters.jpg`, `design/seven-posters.jpg`, `design/paywall.png`
- `design/logos/`: the five logos as SVG
- `design/source/`: scripts that draw the mockups (their paths point at `/tmp/w`)

## Rules

- Every text is translated: sentences made in code go through `say(…)` (`Core/Say.swift`), the rest are SwiftUI texts. After changing a text, change `Translations/` too and run `python3 ci/texts.py check`.
- No server, no account, no outside packages. Apple's built-in maps only.
- "While Using" location only, never "Always". Never show or share top speed.
- Mac builds are started by hand, a few at a time.
- This repo is public: no secrets, names, email addresses or private notes.

## Credits for the mockups

Contains modified Copernicus Sentinel data 2026. Roads © OpenStreetMap contributors, via Overture Maps.
Terrain from Mapzen Terrain Tiles on AWS. Sample drives are made up. The app itself uses Apple's maps.
