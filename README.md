# Drive tracker for iPhone

Working name: Roadprint. Press one button, drive, and the route is drawn on a map of everywhere the car has been.

**State:** built. All 14 tests pass in the iPhone 17 size simulator (Xcode 26.2); real screens in `design/app-screens.jpg`. Still to check: iPhone SE size (the pay button may need a scroll), a real iPhone in a real car, battery. Look 4 "Road signs", logo D, the 18 steps and the price ($14.99 a year or $34.99 once) are approved. Not on the App Store, and not yet tried in a real car.

## How it is put together

- `Core/`: the rules, with nothing from Apple's screens in them. Test them anywhere: `swift test`
- `Roadprint/`: the app (SwiftUI, iOS 18 and later). `Recording/Recorder.swift` listens to the GPS
- `Widgets/`: the miles on the Lock Screen and the Lock Screen button
- `project.yml`: the Xcode project is made from this with `xcodegen generate`
- Mac check: Actions, Check, Run workflow. By hand only. Results land on the `check-results` branch
- Test launches: `-freshStart`, `-demo 21`, `-parked`, `-cutOff` (debug builds only)
- Purchases: `roadprint.map.yearly` and `roadprint.map.once`

## Design

- Plan: https://claude.ai/artifact/AqMj5qukhZpeCD4qBFbeGf
- Design page: https://claude.ai/artifact/1MZLAS68mKCmm9QBpe3sEy
- `design/five-looks.jpg`, `design/five-logos.jpg`, `design/every-step-road-signs.jpg` (current), `design/paywall.png`
- `design/logos/`: the five logos as SVG
- `design/source/`: scripts that draw the mockups (their paths point at `/tmp/w`)

## Rules

- No server, no account, no outside packages. Apple's built-in maps only.
- "While Using" location only, never "Always". Never show or share top speed.
- Mac builds are started by hand only, to stay inside the free minutes.

## Credits for the mockups

Contains modified Copernicus Sentinel data 2026. Roads © OpenStreetMap contributors, via Overture Maps.
Terrain from Mapzen Terrain Tiles on AWS. Sample drives are made up. The app itself uses Apple's maps.
