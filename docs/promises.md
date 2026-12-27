# What the app promises, and what checks it

**Why someone comes back next week:** they are about to drive somewhere, and one press adds that road to the map of everywhere their car has been. A farther place than before also moves onto their road sign.

**The first two minutes:** the first screen shows an example drive on a map and one button. "Look around first" opens an example drive, road sign and poster without driving (`testLookingAroundWithoutDriving`). A real drive takes longer than two minutes, so the first real step is recording. `testARealDrive` fails if a new person isn't recording within two minutes of opening the app.

## When something gets in the way

| What happens | What the app does | Checked by |
| --- | --- | --- |
| No internet | Records as usual. The drive gets a plain name until places can be looked up | A real iPhone, still to do |
| No GPS signal for a while | Carries on where the signal comes back | `testLosingTheSignalKeepsTheDriveGoing` |
| No signal, or parked, for 20 minutes | Saves the drive. "Keep going" carries the same drive on | `testForgettingToEndSavesItAndKeepGoingCarriesOn` |
| A phone call or another app in front | Keeps recording in the background | Locked phone in `testARealDrive`. A real call: a real iPhone, still to do |
| The app is closed or the battery dies | Every point is already written down. Opening the app carries on, or saves the drive if it is over | `testADeadBatteryLosesNothing`, `-cutOff` |
| Location is turned off, or Precise Location is | Saves the drive up to there and says what to turn on | `testSwitchingLocationOffMidDriveSavesWhatThereIs`, `testSwitchingPreciseLocationOffMidDriveSavesWhatThereIs` |
| The phone is full | Says so. The unfinished drive stays, a new start can't write over it, and it is saved once there is room | `testAFullPhoneLosesNothing` |
| The plan ends | Older drives turn gray. They stay saved, and export and delete stay free. Touching and holding a drive in the list deletes it, gray or not | `PurchaseTests`, `testWhenThePlanEnds`, `testFromTheEleventhDriveToEveryDrive`, `testTidyingUpGrayDrives`, `ScreenWordsTests` |
| Low Power Mode, a long drive on a warm phone | Times come from the clock, never from counting. A simulator can't show heat or battery | A real iPhone, still to do |

## Where the plan, the ten free drives and saving are used

`ci/broken_lines.py` lists every such place in Core and in the app, with the test that watches it. `check` fails when a new place isn't in the list, `core` and `app` break the lines one by one and see that the test fails. The screens only pass taps on to `Model`, and `Model` to `DriveBook` in Core, so nearly everything can be tried without an iPhone. In `PostersScreen`, `ShareScreen`, `RecordingScreen`, `SavedScreen`, `SettingsScreen`, `SignScreen` and `DriveScreen` the list holds every line that shows a value, keeps a choice or decides something, also when it has nothing to do with the plan. `UITests/ScreenTests.swift` has a walk for each. What a robot can't see is in `NOT_BROKEN` with the reason: no internet, and the file that leaves through Apple's share sheet. `check` also runs on Linux after every push (`.github/workflows/lists.yml`). The recorder works the same way: `Recording` in Core decides when a drive is written down and when it ends.

`ci/every_line.py` doesn't choose its breaks. It takes every line of Core, about 670 small changes in 10 minutes, and lists the ones no test notices. Changes that make no difference are in `ci/makes_no_difference.txt`, each with the reason. Run it for a file in Core after changing it.

## What it never shows

Top speed. A drive has an average only, and no speed is written down: `testTopSpeedIsNeverShownOrKept`, and `ci/texts.py check` fails if a text about it gets in.

## How drives are kept

- One file for each drive, in the app's own folder on the phone, and in the phone's own backup. No server.
- Each file has a `format` number, now 1. It goes up when the way drives are kept changes.
- Every update has to open the files of all earlier versions. `testOpensDrivesSavedByVersionOne` holds files exactly as version 1.0 writes them. Add new ones, never change old ones.
- A file the app can't read is left alone, so a later update can still open it.
- The oldest iOS version is 18.0.
