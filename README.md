# Drive tracker for iPhone

Working name: Roadprint. Press one button, drive, and the route is drawn on a map of everywhere the car has been.

**State:** built. All tests passed in the iPhone 16 simulator (Xcode 26.2) before the yearly plan was taken out on December 24; `design/app-screens.jpg` still shows the old pay screen, `design/paywall.png` the new one. Still to check on the Mac: the new pay screen, iPhone SE size, a real iPhone in a real car, battery. Look 4 "Road signs", logo D, the 18 steps and the price are approved. Not on the App Store, and not yet tried in a real car.

## How it is put together

- `Core/`: the rules, with nothing from Apple's screens in them. Test them anywhere: `swift test`
- `Roadprint/`: the app (SwiftUI, iOS 18 and later). `Recording/Recorder.swift` listens to the GPS
- `Widgets/`: the miles on the Lock Screen and the Lock Screen button
- `project.yml`: the Xcode project is made from this with `xcodegen generate`
- Mac check: Actions, Check, Run workflow. By hand only. It goes through a list of iPhones and an iPad (`ci/devices.sh`), and makes sure the customer version holds no test data (`ci/customer-version.sh`). Results land on `check-results-26` and `check-results-27`
- Test launches: `-freshStart`, `-demo 21`, `-parked`, `-cutOff` (debug builds only)
- Purchase: `roadprint.map.once`, $34.99 paid once. No subscription

## Design

- `design/five-looks.jpg`, `design/five-logos.jpg`, `design/every-step-road-signs.jpg` (current), `design/paywall.png`
- `design/logos/`: the five logos as SVG
- `design/source/`: scripts that draw the mockups (their paths point at `/tmp/w`)

## Rules

- No server, no account, no outside packages. Apple's built-in maps only.
- "While Using" location only, never "Always". Never show or share top speed.
- Mac builds are started by hand, a few at a time.
- This repo is public: no secrets, names, email addresses or private notes.

## Credits for the mockups

Contains modified Copernicus Sentinel data 2026. Roads © OpenStreetMap contributors, via Overture Maps.
Terrain from Mapzen Terrain Tiles on AWS. Sample drives are made up. The app itself uses Apple's maps.
