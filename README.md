# Drive tracker for iPhone

Working name: Roadprint. Press one button, drive, and the route is drawn on a map of everywhere the car has been.

**State:** built, not on the App Store. On December 24 the price changed from one payment to $4.99 a month with monthly road posters. The rules in `Core/` pass their tests. The new screens still have to pass the Mac check, and nothing has been tried in a real car yet. `design/app-screens.jpg` shows the version before this change.

## How it is put together

- `Core/`: the rules, with nothing from Apple's screens in them. Test them anywhere: `swift test`
- `Roadprint/`: the app (SwiftUI, iOS 18 and later). `Recording/Recorder.swift` listens to the GPS
- `Widgets/`: the miles on the Lock Screen and the Lock Screen button
- `project.yml`: the Xcode project is made from this with `xcodegen generate`
- Mac check: Actions, Check, Run workflow. By hand only. It goes through a list of iPhones and an iPad (`ci/devices.sh`), and makes sure the customer version holds no test data (`ci/customer-version.sh`). Results land on `check-results-26` and `check-results-27`
- Test launches: `-freshStart`, `-demo 21`, `-parked`, `-cutOff` (debug builds only)
- Plan: `roadprint.allroads.month`, "All Roads", $4.99 a month, no trial. It opens drives older than the latest 10 and lets people share road posters. When it ends, older drives turn gray, stay saved and can still be exported
- Road posters: `Roadprint/Posters/`, one file per style, drawn without any map. Version 1.0 has Highway sign and Night drive. Each month's update adds one: move its file from `Later/` into `Roadprint/Posters/` and put it first in `PosterStyle.all`. `Later/` is only built into the tests, never into the app (`ci/customer-version.sh` checks). Five are waiting there. The app never locks anything by date and never lists what is coming
- The price screen opens by itself once ever: `Core/PriceMoment.swift`. Not within three minutes of driving, not with the plan, not without a price
- `docs/testers.md`: a dated record of in-house and outside testing and what changed because of it. Never a name, and nothing made up

## Design

- `design/five-looks.jpg`, `design/five-logos.jpg`, `design/every-step-road-signs.jpg` (current), `design/plan-and-posters.jpg`, `design/seven-posters.jpg`, `design/paywall.png`
- `design/logos/`: the five logos as SVG
- `design/source/`: scripts that draw the mockups (their paths point at `/tmp/w`)

## Rules

- Ready for translation: sentences made in code go through `say(…)` (`Core/Say.swift`), the rest are SwiftUI texts. Spanish (Mexico), Portuguese (Brazil) and Japanese come with the first real update.
- No server, no account, no outside packages. Apple's built-in maps only.
- "While Using" location only, never "Always". Never show or share top speed.
- Mac builds are started by hand, a few at a time.
- This repo is public: no secrets, names, email addresses or private notes.

## Credits for the mockups

Contains modified Copernicus Sentinel data 2026. Roads © OpenStreetMap contributors, via Overture Maps.
Terrain from Mapzen Terrain Tiles on AWS. Sample drives are made up. The app itself uses Apple's maps.
