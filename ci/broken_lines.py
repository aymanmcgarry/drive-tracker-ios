#!/usr/bin/env python3
"""Breaks one line at a time and sees that a test notices.

  broken_lines.py check       every line of the app that uses the plan is in the list below, on Linux
  broken_lines.py core        breaks the rules in Core, on Linux with Docker
  broken_lines.py app [N]     breaks the app's own lines from number N on, or only 27,28 and so on. On a Mac after a build (ID is the simulator)

Each entry: file, the line's own words, what they are broken into, and the test that has to fail.
After that can come the names of other tests that fail without this line too. Then those aren't used in the same build.
ALONE: too many to name, so nothing else is broken at the same time.
"""
import os, re, subprocess, sys, time

os.chdir(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
BOOK, PLAN, POSTER, WORDS = "Core/DriveBook.swift", "Core/Plan.swift", "Core/PosterContent.swift", "Core/DriveWords.swift"
CORE = [
    (BOOK, "        try keep(drive)\n        files.dropCurrent()", "        files.dropCurrent()\n        try keep(drive)"),
    (BOOK, "color: drives.count % 3", "color: 0"),
    (BOOK, "            files.dropCurrent()\n            return nil", "            return nil"),
    (BOOK, "        drive.hasOwnName = true\n", ""),
    (BOOK, "String(clean.prefix(40))\n        drive.needsName = false", "String(clean.prefix(40))"),
    (BOOK, "clean.prefix(40)", "clean.prefix(400)"),
    (BOOK, "guard var drive = drive(id), drive.needsName else", "guard var drive = drive(id) else"),
    (BOOK, "drive.name = name\n        drive.needsName = false", "drive.name = name"),
    (BOOK, "drive.name = name\n", "drive.name = name\n        drive.hasOwnName = true\n"),
    (BOOK, ".prefix(5)", ".prefix(4)"),
    (BOOK, "        try files.delete(id)\n", ""),
    (BOOK, "        drives.removeAll { $0.id == id }\n", ""),
    (BOOK, "if knewGray {", "if false {"),
    (BOOK, "if knewGray {", "if true {"),
    (BOOK, "        defer { drives = files.load() }\n", ""),
    (BOOK, "        preferences.lookedAround = false\n", ""),
    (BOOK, "        try files.save(drive)\n", ""),
    (BOOK, "        drives.removeAll { $0.id == drive.id }\n", ""),
    (BOOK, "GPX.file(list(nil).drives)", "GPX.file(list(nil).open)"),
    (BOOK, "guard !drives.isEmpty else { return nil }", ""),
    (BOOK, "plan?.isPaid ?? preferences.hadPlan", "plan?.isPaid ?? false"),
    (BOOK, "plan?.isPaid ?? preferences.hadPlan", "preferences.hadPlan"),
    (BOOK, "preferences.hadPlan && plan == .ended", "plan == .ended"),
    (BOOK, "preferences.hadPlan && plan == .ended", "preferences.hadPlan"),
    (BOOK, "if plan?.isPaid == true { preferences", "if plan != nil { preferences"),
    (BOOK, "justPaid: justPaid, planJustEnded: hasJustEnded(plan)", "justPaid: false, planJustEnded: hasJustEnded(plan)"),
    (BOOK, "planJustEnded: hasJustEnded(plan)", "planJustEnded: false"),
    (BOOK, "knownGray: preferences.knownGray", 'knownGray: ""'),
    (BOOK, "closedLockScreenTip: preferences.closedLockScreenTip", "closedLockScreenTip: true"),
    (BOOK, "case .planEnded: preferences.hadPlan = false", "case .planEnded: break"),
    (BOOK, 'case .gray: preferences.knownGray = list(plan).gray.first?.id.uuidString ?? ""', "case .gray: break"),
    (BOOK, "case .lockScreen: preferences.closedLockScreenTip = true", "case .lockScreen: break"),
    (BOOK, "guard list(plan).isGray(drive) else { return .open }", ""),
    (BOOK, "stillOpen: false) ? .managePlan : .price", "stillOpen: false) ? .price : .price"),
    (BOOK, "alreadySeen: preferences.sawPrice", "alreadySeen: false"),
    (BOOK, "hasPlan: plan != PlanState.none || preferences.hadPlan", "hasPlan: plan != PlanState.none"),
    (BOOK, "hasPlan: plan != PlanState.none || preferences.hadPlan", "hasPlan: preferences.hadPlan"),
    (BOOK, "hasPrice: hasPrice, isRecording: isRecording", "hasPrice: true, isRecording: isRecording"),
    (BOOK, "hasPrice: hasPrice, isRecording: isRecording", "hasPrice: hasPrice, isRecording: false"),
    (BOOK, "driveEnded: drive.end", "driveEnded: drive.start"),
    (BOOK, "[5, 25, 100]", "[5, 25]"),
    (PLAN, ".renews, .open, .paymentFailed(stillOpen: true): true", ".renews, .open, .paymentFailed: true"),
    (PLAN, "case .none, .paymentFailed(stillOpen: false), .ended: false", "case .none, .paymentFailed(stillOpen: false): false\n        case .ended: true"),
    (PLAN, "case .none, .ended: false\n        case .renews", "case .none: false\n        case .ended, .renews"),
    (PLAN, "{ isPaid ? say(", "{ self != .none ? say("),
    (PLAN, "gray.count - 2", "gray.count - 1"),
    (POSTER, "Drive.count(month.drives.count)", "Drive.count(roads.count)"),
    (POSTER, "distance.number(month.meters)", "distance.number(roads.reduce(0) { $0 + $1.drive.meters })"),
    (POSTER, "drive.sharedPath(hidesEnds: hidesEnds)", "drive.sharedPath(hidesEnds: false)"),
    (POSTER, "month.month.year.plain()", "month.month.month.plain()"),
    (WORDS, 'count == 1 ? say("1 drive")', 'count == 0 ? say("1 drive")'),
    (PLAN, "end + 60", "end + 1"),
    (PLAN, "end + 1", "end - 1"),
    (PLAN, "extraDaysEnd.map { $0 + 1 }", "nil"),
    ("Core/Drive.swift", "static let freeDrives = 10", "static let freeDrives = 11"),
    ("Core/Drive.swift", "drives.reduce(0) { $0 + $1.meters }", "open.reduce(0) { $0 + $1.meters }"),
]
MODEL, TILL, HOME = "Roadquilt/App/Model.swift", "Roadquilt/Store/Purchases.swift", "Roadquilt/Screens/HomeScreen.swift"
ALONE = "alone"
RECORDER = "Roadquilt/Recording/Recorder.swift"
SETTINGS, PAY, POSTERS = "Roadquilt/Screens/SettingsScreen.swift", "Roadquilt/Screens/PayScreen.swift", "Roadquilt/Screens/PostersScreen.swift"
BUY, REC, WALK = "RoadquiltTests/PurchaseTests/", "RoadquiltTests/RecorderTests/", "RoadquiltUITests/WalkthroughTests/"
PAGE, DRAWN = "RoadquiltUITests/ScreenTests/", "RoadquiltTests/PosterTests/"
SHARE, DRIVING, SAVED, SIGN, DRIVE = (f"Roadquilt/Screens/{name}Screen.swift" for name in ("Share", "Recording", "Saved", "Sign", "Drive"))
START, ROOT, CARD, WELCOME = "Roadquilt/App/RoadquiltApp.swift", "Roadquilt/Screens/RootView.swift", "Widgets/RoadquiltWidgets.swift", "Roadquilt/Screens/WelcomeScreen.swift"
LIVE, NAMES, MAP, PIECES = "Roadquilt/Recording/LiveMiles.swift", "Roadquilt/Recording/PlaceNames.swift", "Roadquilt/Look/RoadMap.swift", "Roadquilt/Look/Pieces.swift"
SHORTCUTS = "Roadquilt/App/DriveShortcuts.swift"
APP = [
    (MODEL, "{ purchases.hasLooked ? purchases.plan : nil }", "{ purchases.plan }", BUY + "testNothingTurnsGrayForABlink"),
    (MODEL, "{ book.list(plan) }", "{ book.list(nil) }", BUY + "testDrivesTurnGrayAgainButStayAndCanBeExported"),
    (MODEL, "{ book.hasJustEnded(plan) }", "{ book.hasJustEnded(nil) }", BUY + "testDrivesTurnGrayAgainButStayAndCanBeExported"),
    (MODEL, "{ book.card(plan, justPaid: justPaid) }", "{ book.card(plan, justPaid: false) }", BUY + "testDrivesTurnGrayAgainButStayAndCanBeExported"),
    (MODEL, "{ book.door(to: id, plan: plan) }", "{ book.door(to: id, plan: nil) }", BUY + "testDrivesTurnGrayAgainButStayAndCanBeExported"),
    (MODEL, "{ book.export() }", "{ nil }", BUY + "testDrivesTurnGrayAgainButStayAndCanBeExported"),
    (MODEL, "saved = Saved(id: drive.id, by: by)", "saved = Saved(id: drive.id, by: .you)", REC + "testForgettingToEndSavesItAndKeepGoingCarriesOn"),
    (MODEL, "        delete(saved.id)\n", "", REC + "testForgettingToEndSavesItAndKeepGoingCarriesOn"),
    (MODEL, "$0.by != .interrupted && isPriceMoment(after: $0.id)", "isPriceMoment(after: $0.id)", BUY + "testThePriceIsDueAfterADriveThatWentWell"),
    (MODEL, "$0.by != .interrupted && isPriceMoment(after: $0.id)", "$0.by != .interrupted && false", BUY + "testThePriceIsDueAfterADriveThatWentWell"),
    (MODEL, "{ _ = keep { try book.rename(id, to: name) } }", "{ _ = keep { try book.suggest(name, for: id) } }", REC + "testRenamingAndDeleting"),
    (MODEL, "try book.delete(id, plan: plan)", "try book.delete(id, plan: .renews(.now))", BUY + "testTidyingUpGrayDrives"),
    (MODEL, "try book.suggest(name, for: drive.id)", "try book.rename(drive.id, to: name)", REC + "testNamesAreLookedUpLater"),
    (MODEL, "hasPrice: !purchases.price.isEmpty", "hasPrice: true", BUY + "testThePriceOpensByItselfOnlyWhenTheStoreHasOne"),
    (MODEL, "isRecording: recorder.isRecording", "isRecording: false", BUY + "testThePriceOpensByItselfOnlyWhenTheStoreHasOne"),
    (MODEL, "{ justPaid = true }", "{}", BUY + "testDrivesTurnGrayAgainButStayAndCanBeExported"),
    (MODEL, "{ book.note(plan) }", "{}", BUY + "testDrivesTurnGrayAgainButStayAndCanBeExported"),
    (MODEL, "        justPaid = false\n        book.close", "        book.close", BUY + "testDrivesTurnGrayAgainButStayAndCanBeExported"),
    (MODEL, "        book.close(card, plan: plan)\n", "", BUY + "testDrivesTurnGrayAgainButStayAndCanBeExported"),
    (MODEL, "guard book.isRatingMoment else {", "guard false else {", REC + "testTheRatingQuestionComesAfterFiveDrives"),
    ("Roadquilt/Look/RoadMap.swift", "isGray: list.isGray($0)", "isGray: false", BUY + "testDrivesTurnGrayAgainButStayAndCanBeExported"),
    (TILL, "var isPaid: Bool { plan.isPaid }", "var isPaid: Bool { plan != .none }", BUY + "testWhenThePlanEndsItCanBeStartedAgain"),
    (TILL, "        await refresh()\n        return plan\n", "        await refresh()\n        return plan == .none ? .none : .renews(.now)\n", BUY + "testWhenThePlanEndsItCanBeStartedAgain"),
    (TILL, "        if state == .inBillingRetryPeriod { return .paymentFailed(stillOpen: false) }\n", "", BUY + "testARefusedCardClosesThePlan"),
    (TILL, "{ $0 <= now }", "{ $0 >= now }", BUY + "testAnOldMonthIsNotTakenForANewOne"),
    (TILL, "        lookAgain(at: plan.nextLook(extraDaysEnd: renewal?.gracePeriodExpirationDate))\n", "", WALK + "testThePlanEndsWhileTheAppIsOpen"),
    (SETTINGS, "await model.purchases.restore().restoreNote", "await model.purchases.restore() != .none ? PlanState.none.restoreNote : PlanState.none.restoreNote", WALK + "testRestoring"),
    (SETTINGS, "if hasPlan { managePlan() } else { sheet = .paywall }", "managePlan()", WALK + "testRestoring"),
    (SETTINGS, "Text(hasPlan ? ", "Text(!hasPlan ? ", WALK + "testRestoring"),
    (SETTINGS, "Text(model.purchases.plan.note())", "Text(PlanState.none.note())", WALK + "testRestoring"),
    (SETTINGS, "{ model.purchases.plan.isRunning }", "{ model.purchases.plan.isPaid }", WALK + "testARefusedCard"),
    (SETTINGS, 'if hasPlan { tapRow("Manage plan")', 'if !hasPlan { tapRow("Manage plan")', WALK + "testARefusedCard"),
    (SETTINGS, "{ export = model.export() }", "{ export = nil }", WALK + "testSettings"),
    (PAY, "if model.purchases.isPaid { finish() }", "", WALK + "testAParentApprovesWhileTheAppIsOpen"),
    (PAY, "if !plan.isPaid { message", "if plan.isPaid { message", WALK + "testRestoring"),
    (PAY, "model.list.promise", "DriveList([], isPaid: false).promise", WALK + "testRestoring"),
    (PAY, "part(model.list.olderTitle, model.list.olderNames)", "part(model.list.olderTitle, model.list.olderTitle)", WALK + "testFromTheEleventhDriveToEveryDrive"),
    (PAY, "model.didPay()", "model.closeSaved()", WALK + "testFromTheEleventhDriveToEveryDrive"),
    (PAY, "if !price.isEmpty { model.preferences.sawPrice = true }", "", WALK + "testThePriceShowsOnceAfterLookingAtADrive"),
    (POSTERS, "if !model.purchases.isPaid {", "if model.purchases.plan == .none {", WALK + "testWhenThePlanEnds"),
    (HOME, "distance.number(list.meters)", "distance.number(list.open.reduce(0) { $0 + $1.meters })", WALK + "testRestoring"),
    (HOME, "Drive.count(list.drives.count)", "Drive.count(list.open.count)", WALK + "testRestoring"),
    (HOME, "isGray: list.isGray(drive)", "isGray: false", WALK + "testRestoring"),
    (HOME, "case .price: sheet = .paywall", "case .price: show(id)", WALK + "testWhenThePlanEnds"),
    (HOME, "case .managePlan: managePlan()", "case .managePlan: sheet = .paywall", WALK + "testARefusedCard"),
    (HOME, ".planEnded(hasGray: true), .gray: sheet = .paywall", ".planEnded(hasGray: true), .gray: break", WALK + "testRestoring"),
    (HOME, "if let card = model.card {", "if let card = model.list.gray.isEmpty ? nil : model.card {", WALK + "testFromTheEleventhDriveToEveryDrive"),
    (HOME, "if sheet == nil, model.trouble == nil, model.isPriceMoment(after: id) { sheet = .paywall }", "", WALK + "testThePriceShowsOnceAfterLookingAtADrive"),
    ("Roadquilt/Screens/RootView.swift", "{ model.notePlan() }", "{}", WALK + "testWhenThePlanEnds"),
    ("Roadquilt/Screens/SignScreen.swift", "SignPlace.farthest(model.drives)", "SignPlace.farthest(model.list.open)", WALK + "testTheRoadSign"),
    (RECORDER, "        recording.begin(at: now())\n", "", WALK + "testADriveSurvivesADeadBattery", ALONE),
    (RECORDER, "        case .goesOn: listen()", "        case .goesOn: break", WALK + "testADriveSurvivesADeadBattery"),
    (RECORDER, "        case .over(let drive): finish(drive)", "        case .over: break", REC + "testADeadBatteryLosesNothing"),
    (RECORDER, "        manager.startUpdatingLocation()\n", "", WALK + "testARealDrive"),
    (RECORDER, "fixes.forEach(self.take)", "_ = fixes", WALK + "testARealDrive"),
    (RECORDER, "Task { @MainActor in self?.checkParked() }", "_ = self", REC + "testTheClockEndsAParkedDrive"),
    (RECORDER, "live.update(tracker, distance()) }\n        checkParked()\n", "live.update(tracker, distance()) }\n", REC + "testAReadingFromTheParkedCarEndsTheDrive"),
    (RECORDER, "        live.begin(tracker, distance())\n", "", REC + "testTheLockScreenCountsAlong"),
    (RECORDER, "let tracker { live.update(tracker, distance()) }", "tracker != nil {}", REC + "testTheLockScreenCountsAlong"),
    (RECORDER, "        live.end()\n", "", REC + "testTheLockScreenCountsAlong"),
    (RECORDER, "        recording.throwAway()\n", "", REC + "testStoppingWithoutSavingLeavesNothing"),
    (RECORDER, "        if recording.isWaiting { return recover() }\n", "", REC + "testAFullPhoneLosesNothing"),
    (RECORDER, "        finish(recording.interrupt())\n", "", REC + "testSwitchingLocationOffMidDriveSavesWhatThereIs", ALONE),
    (RECORDER, "isRecording, isOff || !isPrecise else", "isRecording, isOff else", REC + "testSwitchingPreciseLocationOffMidDriveSavesWhatThereIs"),
    (RECORDER, "problem = isOff ? .off : .notPrecise", "problem = .off", REC + "testSwitchingPreciseLocationOffMidDriveSavesWhatThereIs"),
    (RECORDER, "finish(recording.end(at: now()))", "_ = recording.end(at: now())", REC + "testEndingSavesTheDrive", ALONE),
    (RECORDER, "        if manager.authorizationStatus == .notDetermined { return isExplaining = true }\n", "", WALK + "testSayingNoToLocation"),
    (RECORDER, "case .denied, .restricted: stopAsking(.off)", "case .denied, .restricted: break", WALK + "testSayingNoToLocation"),
    (HOME, "{ sheet = .example } else { open($0) } }", "{ sheet = .example } else { show($0) } }", WALK + "testATapOnARoad"),
    (HOME, "{ sheet = .example } else { open($0) } }", "{ sheet = .settings } else { open($0) } }", WALK + "testATapOnARoad"),
    (HOME, "distance: distance) { open(drive.id) }", "distance: distance) { show(drive.id) }", WALK + "testWhenThePlanEnds"),
    (HOME, "{ sheet = .settings }", "{ sheet = .sign }", WALK + "testSettings", ALONE),
    (HOME, "{ sheet = .sign }", "{ sheet = .posters }", WALK + "testTheRoadSign"),
    (HOME, "{ sheet = .posters }", "{ sheet = .sign }", WALK + "testRoadPosters"),
    (HOME, "{ deleting = drive.id }", "{}", WALK + "testFromTheEleventhDriveToEveryDrive"),
    (HOME, "{ model.delete(id) }", "{}", WALK + "testFromTheEleventhDriveToEveryDrive"),
    (HOME, "        model.close(card)\n", "", WALK + "testFromTheEleventhDriveToEveryDrive"),
    (HOME, "isGray: false, distance: distance) { sheet = .example }", "isGray: false, distance: distance) {}", WALK + "testLookingAroundWithoutDriving"),
    (HOME, "{ model.recorder.start() }", "{}", WALK + "testADriveSurvivesADeadBattery", ALONE),
    (HOME, "            model.priceIsDue = false\n            sheet = .paywall\n", "", WALK + "testSavedByItself"),
    (HOME, "        opened = id\n", "", WALK + "testThePriceShowsOnceAfterLookingAtADrive", ALONE),
    (HOME, "case .lockScreen: sheet = .lockScreen", "case .lockScreen: break", WALK + "testARealDrive"),
    (HOME, "distance.number(drive.meters)", "distance.number(drive.seconds)", WALK + "testTenDrivesAndSharing"),
    (TILL, "await self?.settle(news)", "_ = news", BUY + "testAParentSaysYes"),
    (TILL, "        await putAway(month)\n", "", BUY + "testAnOldMonthIsNotTakenForANewOne"),
    # The other screens: every value, choice and way on, also without the plan.
    (POSTERS, "[ExampleDrive.drive] : model.drives)", "[ExampleDrive.drive] : model.list.open)", PAGE + "testEveryMonthHasItsPoster"),
    (POSTERS, "months.first { $0.month == month } ?? months.first", "months.first", PAGE + "testEveryMonthHasItsPoster"),
    (POSTERS, "?? months.first\n", "?? months.last\n", PAGE + "testEveryMonthHasItsPoster", "testKilometersOnPicturesAndSigns", "testEveryRowOfSettings"),
    (POSTERS, "if months.count > 1 {", "if months.count > 2 {", PAGE + "testEveryMonthHasItsPoster"),
    (POSTERS, "let isPicked = item.month == picked", "let isPicked = item.month == months.first?.month", PAGE + "testEveryMonthHasItsPoster"),
    (POSTERS, "{ month = item.month }", "{}", PAGE + "testEveryMonthHasItsPoster"),
    (POSTERS, "Text(item.month.tab())", 'Text(item.month.year.plain())', PAGE + "testEveryMonthHasItsPoster"),
    (POSTERS, '.task(id: "\\(roadMonth?.id ?? 0) ', '.task(id: "', PAGE + "testEveryMonthHasItsPoster"),
    (POSTERS, "RoadMonth.all(model.drives.isEmpty ? [ExampleDrive.drive] : model.drives)", "RoadMonth.all(model.drives)", PAGE + "testTheExamples"),
    (POSTERS, "if model.drives.isEmpty { Text(", "if !model.drives.isEmpty { Text(", PAGE + "testTheExamples", "testEveryMonthHasItsPoster"),
    (POSTERS, "{ style ?? .newest }", "{ .newest }", PAGE + "testAPosterFollowsEveryChoice"),
    (POSTERS, "{ style ?? .newest }", "{ style ?? PosterStyle.all.last! }", PAGE + "testAPosterFollowsEveryChoice", "testEveryMonthHasItsPoster"),
    (POSTERS, "{ style = item }", "{}", PAGE + "testAPosterFollowsEveryChoice"),
    (POSTERS, "{ paint(roadMonth, all: false) }", "{}", PAGE + "testAPosterFollowsEveryChoice"),
    (POSTERS, " \\(preferences.hidesEnds) \\(model.drives.count)", " \\(model.drives.count)", PAGE + "testAPosterFollowsEveryChoice", "testADriveTooShortToHide"),
    (POSTERS, "hidesEnds: model.preferences.hidesEnds)", "hidesEnds: true)", PAGE + "testAPosterFollowsEveryChoice", "testADriveTooShortToHide"),
    (POSTERS, "accessibilityAddTraits(item == shown ? ", "accessibilityAddTraits(item == .newest ? ", PAGE + "testAPosterFollowsEveryChoice"),
    (POSTERS, "{ item == .newest ? \"New\"", "{ item != .newest ? \"New\"", PAGE + "testAPosterFollowsEveryChoice"),
    (POSTERS, "small[item.id] = PosterPainter.image(item, content", "small[item.id] = PosterPainter.image(shown, content", PAGE + "testAPosterFollowsEveryChoice"),
    (POSTERS, "drawn = Drawn(picture: PosterPainter.image(shown, content)", "drawn = Drawn(picture: PosterPainter.image(.newest, content)", PAGE + "testAPosterFollowsEveryChoice"),
    (POSTERS, "Toggle(isOn: $preferences.hidesEnds)", "Toggle(isOn: .constant(true))", PAGE + "testHidingTheEndsIsKeptEverywhere", "testAPosterFollowsEveryChoice", "testADriveTooShortToHide"),
    (POSTERS, "drawn?.content.roads.isEmpty == true ?", "drawn?.content.roads.isEmpty == false ?", PAGE + "testADriveTooShortToHide", "testAPosterFollowsEveryChoice", "testKilometersOnPicturesAndSigns"),
    (POSTERS, "preferences.distance.homeCutEveryDrive", "Distance.miles.homeCutEveryDrive", PAGE + "testKilometersOnPicturesAndSigns"),
    (POSTERS, "PosterContent(month, distance: model.preferences.distance", "PosterContent(month, distance: .miles", PAGE + "testKilometersOnPicturesAndSigns"),
    (SHARE, "hidesEnds: model.preferences.hidesEnds)", "hidesEnds: true)", PAGE + "testThePictureOfADrive", "testADriveTooShortToHide"),
    (SHARE, "Toggle(isOn: $preferences.hidesEnds)", "Toggle(isOn: .constant(true))", PAGE + "testHidingTheEndsIsKeptEverywhere", "testThePictureOfADrive", "testADriveTooShortToHide"),
    (SHARE, "preferences.distance.homeCut", "Distance.miles.homeCut", PAGE + "testKilometersOnADrive"),
    (SHARE, "drive.summary(model.preferences.distance)", "drive.summary(.miles)", PAGE + "testKilometersOnADrive"),
    (SHARE, "{ color = index }", "{}", PAGE + "testThePictureOfADrive"),
    (SHARE, "accessibilityAddTraits(color == index ?", "accessibilityAddTraits(color == 0 ?", PAGE + "testThePictureOfADrive"),
    (SHARE, "{ paint() }", "{}", PAGE + "testThePictureOfADrive"),
    (SHARE, 'id: "\\(preferences.hidesEnds) ', 'id: "', PAGE + "testThePictureOfADrive", "testADriveTooShortToHide"),
    (SHARE, "if path == nil {", "if false {", PAGE + "testADriveTooShortToHide"),
    (SHARE, "let ink = UIColor(Self.colors[color].color)", "let ink = UIColor(Self.colors[0].color)", PAGE + "testThePictureOfADrive"),
    (SHARE, "color: Self.colors[color].color))", "color: Self.colors[0].color))", PAGE + "testThePictureOfADrive"),
    (DRIVING, "tracker.timeWords(at: moment.date)", "tracker.timeWords(at: tracker.lastTime)", PAGE + "testTimeGoesOnInATrafficJam"),
    (DRIVING, "Text(distance.number(tracker.meters))", "Text(distance.number(0))", PAGE + "testTimeGoesOnInATrafficJam"),
    (DRIVING, "                if tracker.isTooShort {\n", "                if !tracker.isTooShort {\n", PAGE + "testTimeGoesOnInATrafficJam", "testKilometersWhileDriving"),
    (DRIVING, "path: path)]", "path: [])]", PAGE + "testTimeGoesOnInATrafficJam"),
    (DRIVING, "tracker.isTooShort ? \"You have barely moved\"", "!tracker.isTooShort ? \"You have barely moved\"", PAGE + "testTimeGoesOnInATrafficJam"),
    (DRIVING, "tracker.isTooShort ? say(", "!tracker.isTooShort ? say(", PAGE + "testTimeGoesOnInATrafficJam", "testKilometersWhileDriving"),
    (DRIVING, "tracker.summary(distance, at: .now)", "tracker.summary(distance, at: tracker.started)", PAGE + "testTimeGoesOnInATrafficJam"),
    (DRIVING, 'Button("Keep recording") { dismiss() }', 'Button("Keep recording") { model.recorder.end() }', PAGE + "testTimeGoesOnInATrafficJam"),
    (DRIVING, "Text(distance.word)", "Text(Distance.miles.word)", PAGE + "testKilometersWhileDriving"),
    (DRIVING, "path = tracker.points.map(\\.spot), distance = model.preferences.distance", "path = tracker.points.map(\\.spot), distance = Distance.miles", PAGE + "testKilometersWhileDriving"),
    (DRIVING, "        let distance = model.preferences.distance\n        VStack", "        let distance = Distance.miles\n        VStack", PAGE + "testKilometersWhileDriving"),
    (DRIVING, "{ isEnding = true }", "{}", PAGE + "testRightAfterADrive", "testTimeGoesOn", "testKilometersWhileDriving", "testARealDrive"),
    (DRIVING, "tracker.isTooShort ? \"Stop without saving\"", "!tracker.isTooShort ? \"Stop without saving\"", PAGE + "testRightAfterADrive", "testKilometersWhileDriving", "testARealDrive"),
    (DRIVING, "if tracker.isTooShort { model.recorder.throwAway() }", "if !tracker.isTooShort { model.recorder.throwAway() }", PAGE + "testRightAfterADrive", "testKilometersWhileDriving", "testARealDrive"),
    (SAVED, "let distance = model.preferences.distance", "let distance = Distance.miles", PAGE + "testKilometersWhileDriving"),
    (SAVED, "if by == .you {", "if by != .you {", PAGE + "testRightAfterADrive", "testWhatTheApp", "testKilometersWhileDriving", "testSavedByItself", "testARealDrive"),
    (SAVED, "lines: [drive.mapLine]", "lines: []", PAGE + "testRightAfterADrive"),
    (SAVED, "Button { isRenaming = true } label: { NameSign", "Button {} label: { NameSign", PAGE + "testRightAfterADrive"),
    (SAVED, "NameSign(name: drive.name)", 'NameSign(name: "")', PAGE + "testRightAfterADrive"),
    (SAVED, "NumberSign(rows: drive.rows(distance))", "NumberSign(rows: drive.rows(distance, withSpeed: false))", PAGE + "testRightAfterADrive"),
    (SAVED, "Text(drive.day)", "Text(drive.name)", PAGE + "testRightAfterADrive"),
    (SAVED, "{ isSharing = true }", "{}", PAGE + "testRightAfterADrive"),
    (SAVED, 'Button("Done", action: done)', 'Button("Done") {}', PAGE + "testRightAfterADrive", "testARealDrive"),
    (SAVED, 'Button("Rename") { isRenaming = true }', 'Button("Rename") {}', WALK + "testARealDrive"),
    (SAVED, "drive.savedNote(by)", "drive.savedNote(.interrupted)", WALK + "testSavedByItself"),
    (SAVED, "drive.rows(distance, withSpeed: false)", "drive.rows(distance)", PAGE + "testWhatTheAppSavedByItself"),
    (SAVED, "Text(by == .parked ?", "Text(by != .parked ?", PAGE + "testWhatTheAppSavedByItself"),
    (SAVED, "if model.canKeepGoing {", "if !model.canKeepGoing {", PAGE + "testWhatTheAppSavedByItself"),
    (SAVED, "{ model.keepGoing() }", "{ model.closeSaved() }", PAGE + "testWhatTheAppSavedByItself"),
    (SAVED, "{ model.approveSaved() }", "{ model.closeSaved() }", WALK + "testSavedByItself"),
    (SAVED, "            name = drive.name\n", "", PAGE + "testNamingADrive", "testRightAfterADrive", "testARealDrive"),
    (SAVED, "name.trimmingCharacters(in: .whitespaces).isEmpty", "false", PAGE + "testNamingADrive"),
    (SAVED, 'Button("Cancel") { dismiss() }', 'Button("Cancel") { save() }', PAGE + "testNamingADrive"),
    (SAVED, "drive.hasOwnName != true {", "drive.hasOwnName == true {", PAGE + "testNamingADrive"),
    (SAVED, ".onSubmit(save)", "", PAGE + "testNamingADrive"),
    (SAVED, "        model.rename(drive.id, to: name)\n", "", PAGE + "testNamingADrive", "testRightAfterADrive", "testARealDrive"),
    (SAVED, "{ picked = TextSelection(range: name.startIndex..<name.endIndex) }", "{ picked = nil }", PAGE + "testNamingADrive", "testRightAfterADrive", "testARealDrive"),
    (SETTINGS, 'tapRow("Manage plan") { managePlan() }', 'tapRow("Manage plan") { sheet = .paywall }', WALK + "testARefusedCard"),
    (SETTINGS, "{ sheet = .sign }", "{ sheet = .posters }", PAGE + "testEveryRowOfSettingsOpensItsPage"),
    (SETTINGS, "{ sheet = .posters }", "{ sheet = .sign }", PAGE + "testEveryRowOfSettingsOpensItsPage"),
    (SETTINGS, "{ sheet = .lockScreen }", "{ sheet = .car }", PAGE + "testEveryRowOfSettingsOpensItsPage"),
    (SETTINGS, "{ sheet = .car }", "{ sheet = .lockScreen }", PAGE + "testEveryRowOfSettingsOpensItsPage"),
    (SETTINGS, "{ sheet = .privacy }", "{}", PAGE + "testEveryRowOfSettingsOpensItsPage"),
    (SETTINGS, "Text(steps[index])", "Text(steps[0])", PAGE + "testEveryRowOfSettingsOpensItsPage"),
    (SETTINGS, 'Text("\\(index + 1)")', 'Text("\\(index)")', PAGE + "testEveryRowOfSettingsOpensItsPage"),
    (SETTINGS, "if let note { Text(note)", "if note == nil { Text(intro)", PAGE + "testEveryRowOfSettingsOpensItsPage"),
    (SETTINGS, "else { sheet = .paywall }", "else {}", PAGE + "testEveryRowOfSettingsOpensItsPage"),
    (SETTINGS, "selection: $preferences.distance", "selection: .constant(Distance.miles)", PAGE + "testKilometersOnADrive", "testKilometersOnPicturesAndSigns"),
    (SETTINGS, "preferences.distance == .miles ?", "true ?", PAGE + "testKilometersOnADrive", "testKilometersOnPicturesAndSigns"),
    (SETTINGS, "isOn: $preferences.hidesEnds", "isOn: .constant(true)", PAGE + "testHidingTheEndsIsKeptEverywhere"),
    (SETTINGS, 'tapRow("Help and contact") { openURL(AppInfo.helpURL) }', 'tapRow("Help and contact") {}', PAGE + "testTheWaysOutOfSettings"),
    (SETTINGS, "{ if !$0 { openURL(AppInfo.helpURL) } }", "{ _ in }", PAGE + "testTheWaysOutOfSettings"),
    (SETTINGS, "                model.deleteEverything()\n", "", PAGE + "testDeletingEverythingAsksFirst"),
    (SETTINGS, "{ isDeleting = true }", "{}", PAGE + "testDeletingEverythingAsksFirst"),
    (SETTINGS, "Text(hasPlan ? \"Your drives", "Text(!hasPlan ? \"Your drives", PAGE + "testDeletingEverythingAsksFirst"),
    (SIGN, "{ model.drives.isEmpty }", "{ !model.drives.isEmpty }", PAGE + "testTheExamples", "testTheRoadSignIsTheirs", "testKilometersOnPicturesAndSigns", "testEveryRowOfSettings", "testTheTowns"),
    (SIGN, "Text(isExample ?", "Text(!isExample ?", PAGE + "testTheExamples", "testTheRoadSignIsTheirs", "testEveryRowOfSettings"),
    (SIGN, "if !isExample {", "if isExample {", PAGE + "testTheExamples", "testTheRoadSignIsTheirs"),
    (SIGN, "SignPlace.rows(places, towns: towns)", "SignPlace.rows([], towns: towns)", PAGE + "testTheRoadSignIsTheirs", "testKilometersOnPicturesAndSigns", "testEveryRowOfSettings", "testTheTowns"),
    (SIGN, "{ towns[$0] = $1 }", "{ _, _ in }", PAGE + "testTheTownsOnTheRoadSign"),
    (SIGN, "            isReady = true\n", "", PAGE + "testTheRoadSignIsTheirs"),
    (SIGN, "let distance = model.preferences.distance", "let distance = Distance.miles", PAGE + "testKilometersOnPicturesAndSigns"),
    (SIGN, "let number = distance.onSign(row.meters)", "let number = distance.onSign(0)", PAGE + "testTheRoadSignIsTheirs"),
    (DRIVE, "if let drive = model.drive(id) {\n            MapAndSigns(map: .init(lines: [drive.mapLine]))", "if let drive = model.drive(id) {\n            MapAndSigns(map: .init(lines: []))", PAGE + "testThePageOfADrive"),
    (DRIVE, "if let drive = model.drive(id)", "if let drive = model.drives.first", PAGE + "testThePageOfADrive", "testThePictureOfADrive", "testKilometersOnADrive", "testNamingADrive", "testHiding"),
    (DRIVE, "Text(drive.day)", "Text(drive.name)", PAGE + "testThePageOfADrive"),
    (DRIVE, "{ sheet = .share }", "{ sheet = .rename }", PAGE + "testThePageOfADrive", "testThePictureOfADrive", "testADriveTooShortToHide", "testHiding", "testKilometersOnADrive"),
    (DRIVE, "{ isDeleting = true }", "{}", PAGE + "testThePageOfADrive"),
    (DRIVE, "                    model.delete(id)\n", "", PAGE + "testThePageOfADrive"),
    (DRIVE, 'Button("Keep it", role: .cancel) {}', 'Button("Keep it", role: .cancel) { model.delete(id) }', PAGE + "testThePageOfADrive"),
    (DRIVE, "{ sheet = .rename }", "{ sheet = .share }", PAGE + "testNamingADrive"),
    (DRIVE, "drive.rows(model.preferences.distance)).padding(.top, 8)\n                Text(drive.day)", "drive.rows(.miles)).padding(.top, 8)\n                Text(drive.day)", PAGE + "testKilometersOnADrive"),
    (DRIVE, "drive.rows(model.preferences.distance)).padding(.top, 8)\n            Text(\"This is", "drive.rows(.miles)).padding(.top, 8)\n            Text(\"This is", PAGE + "testKilometersWhileDriving"),
    (DRIVE, "let drive = ExampleDrive.drive\n        MapAndSigns(map: .init(lines: [drive.mapLine]))", "let drive = ExampleDrive.drive\n        MapAndSigns(map: .init(lines: []))", PAGE + "testTheExamples"),
    (DRIVE, "{ isSharing = true }", "{}", PAGE + "testTheExamples"),
    (POSTERS, "Button { isPaying = true }", "Button {}", WALK + "testRoadPosters"),
    ("Roadquilt/Screens/RootView.swift", "model.drives.isEmpty, !model.preferences.lookedAround", "model.drives.isEmpty", PAGE + "testTheExamples"),
    (HOME, "model.trouble == nil, model", "model", PAGE + "testWhatCantBeDoneIsSaid"),
    ("Roadquilt/Screens/RootView.swift", "{ await tell(trouble) }", "{}", PAGE + "testWhatCantBeDoneIsSaid"),
    (DRIVE, "NameSign(name: drive.name)\n                N", "NameSign(name: \"\")\n                N", PAGE + "testThePageOfADrive"),
    (SHARE, "in path.enumerated() {", "in path.prefix(1).enumerated() {", PAGE + "testThePictureOfADrive"),
    (SHARE, "Text(drive.name)", 'Text("")', DRAWN + "testEverythingOnTheSentPicturesIsReal"),
    (SHARE, "Text(drive.summary(distance))", "Text(drive.summary(.miles))", DRAWN + "testEverythingOnTheSentPicturesIsReal"),
    (SIGN, "Text(row.name)", 'Text("")', DRAWN + "testEverythingOnTheSentPicturesIsReal"),
    (SIGN, "Text(number)", 'Text("")', DRAWN + "testEverythingOnTheSentPicturesIsReal"),
    (SIGN, "Text(distance.word)", 'Text("")', DRAWN + "testEverythingOnTheSentPicturesIsReal"),
    # Where one part hands something to the next: the right value, the right action. A wrong one builds just as well.
    (START, "{ model.recorder.end() }", "{ model.recorder.throwAway() }", PAGE + "testTheShortcuts"),
    (ROOT, "            model.recorder.start()\n", "", PAGE + "testTheShortcuts"),
    (ROOT, "            model.closeSaved()\n", "", PAGE + "testTheShortcuts"),
    ("Roadquilt/Shared/StartDriveIntent.swift", "isWaiting = true", "isWaiting = false", PAGE + "testTheShortcuts"),
    ("Roadquilt/App/EndDriveIntent.swift", "        StartRequest.shared.end()\n", "", PAGE + "testTheShortcuts"),
    (SHORTCUTS, 'AppShortcut(intent: EndDriveIntent(), phrases: ["End my drive', 'AppShortcut(intent: StartDriveIntent(), phrases: ["End my drive', REC + "testTheShortcutsHaveTheRightWords"),
    (CARD, "DriveSign(started: context.attributes.started, state", "DriveSign(started: .now, state", PAGE + "testTheLockScreenCard"),
    (CARD, "{ DriveTimer(started: started) }", "{ DriveTimer(started: .now) }", PAGE + "testTheLockScreenCard"),
    (CARD, "{ DriveTimer(started: context.attributes.started)", "{ DriveTimer(started: .now)", PAGE + "testTheLockScreenCard"),
    (CARD, "countsDown: false", "countsDown: true", PAGE + "testTheLockScreenCard"),
    (CARD, "Text(state.words).font(.road(40))", "Text(state.number).font(.road(40))", PAGE + "testTheLockScreenCard"),
    (CARD, "RouteShape(points: state.shape)", "RouteShape(points: [])", PAGE + "testTheLockScreenCard"),
    (CARD, "Text(context.state.words)", "Text(context.state.word)", PAGE + "testTheLockScreenCard"),
    (CARD, "Text(context.state.number)", "Text(context.state.word)", PAGE + "testTheLockScreenCard"),
    ("Roadquilt/Shared/DriveActivity.swift", '"\\(number) \\(word)"', '"\\(number)"', PAGE + "testTheLockScreenCard", "testTheLockScreenCountsAlong"),
    (LIVE, "DriveActivity(started: tracker.started)", "DriveActivity(started: .now)", REC + "testTheLockScreenCountsAlong", "testTheLockScreenCard"),
    (LIVE, "number: distance.number(tracker.meters)", "number: distance.number(0)", REC + "testTheLockScreenCountsAlong", "testTheLockScreenCard"),
    (LIVE, "word: distance.word", "word: distance.short", REC + "testTheLockScreenCountsAlong", "testTheLockScreenCard"),
    (LIVE, "RouteShape.points(tracker.points.map(\\.spot))", "[]", REC + "testTheLockScreenCountsAlong", "testTheLockScreenCard"),
    (LIVE, "await activity.update(.init(state: state, staleDate: nil))", "_ = activity", REC + "testTheLockScreenCountsAlong"),
    (LIVE, "Task { await old.end(nil, dismissalPolicy: .immediate) }", "_ = old", REC + "testTheLockScreenCountsAlong", "testTheLockScreenCard"),
    (LIVE, "Task { await activity.end(nil, dismissalPolicy: .immediate) }", "_ = activity", REC + "testTheLockScreenCountsAlong", "testTheLockScreenCard"),
    (MODEL, "{ [preferences] in preferences.distance }", "{ .miles }", REC + "testTheLockScreenCountsAlong"),
    (MODEL, "finish(tracker, end: end, by: by) }", "finish(tracker, end: .now, by: by) }", REC + "testEndingSavesTheDrive", "testADeadBatteryLoses", "testTheClockEnds"),
    (MODEL, "try book.finish(tracker, end: end)", "try book.finish(tracker, end: .now)", REC + "testADeadBatteryLosesNothing", "testEndingSaves", "testTheClockEnds"),
    (MODEL, "        Task { await nameDrives() }\n", "", PAGE + "testTheShortcuts"),
    (MODEL, "{ await PlaceNames.name(for: $0) }", "{ _ in nil }", PAGE + "testADriveGetsItsTowns", "testTheShortcuts"),
    (MODEL, "await lookUp(drive.path)", "await lookUp([])", PAGE + "testADriveGetsItsTowns", "testTheShortcuts"),
    (ROOT, "                await model.nameDrives()\n", "", PAGE + "testADriveGetsItsTowns"),
    (NAMES, "start = try await town(spots.start, coder)", "start = try await town(spots.end, coder)", PAGE + "testADriveGetsItsTowns", "testTheShortcuts"),
    (NAMES, "end = try await town(spots.end, coder)", "end = try await town(spots.start, coder)", PAGE + "testADriveGetsItsTowns", "testTheShortcuts"),
    (NAMES, "DriveName.from(start: start, far: far, end: end", "DriveName.from(start: end, far: far, end: start", PAGE + "testADriveGetsItsTowns", "testTheShortcuts"),
    (NAMES, "latitude: spot.latitude, longitude: spot.longitude", "latitude: spot.longitude, longitude: spot.latitude", PAGE + "testADriveGetsItsTowns", "testTheShortcuts", "testTheTowns"),
    (NAMES, "found(place.id, town)", "found(UUID(), town)", PAGE + "testTheTownsOnTheRoadSign"),
    (NAMES, "try await town(place.spot, coder)", "try await town(places[0].spot, coder)", PAGE + "testTheTownsOnTheRoadSign"),
    (MODEL, "guard recorder.carryOn(tracker) else", "guard recorder.carryOn(DriveTracker(started: .now)) else", REC + "testForgettingToEndSavesItAndKeepGoingCarriesOn"),
    (MODEL, "URL.applicationSupportDirectory", "URL.temporaryDirectory", REC + "testTheRealAppKeepsDrivesForGood"),
    (MODEL, "return Model(files: files, preferences: Preferences())", "return Model(files: try! DriveFiles(folder: .temporaryDirectory.appending(path: UUID().uuidString)), preferences: Preferences())", WALK + "testADriveSurvivesADeadBattery"),
    (RECORDER, "var now: () -> Date = { Date() }", "var now: () -> Date = { Date() + 7200 }", PAGE + "testRightAfterADrive", "testTimeGoesOn", "testKilometersWhileDriving", "testTheLockScreenCard", "testTheShortcuts", "testEverythingFree"),
    (RECORDER, "tick: TimeInterval = 30", "tick: TimeInterval = 3000", REC + "testHowTheRecorderListens"),
    (RECORDER, "manager.desiredAccuracy = kCLLocationAccuracyBest", "manager.desiredAccuracy = kCLLocationAccuracyKilometer", REC + "testHowTheRecorderListens"),
    (RECORDER, "manager.distanceFilter = kCLDistanceFilterNone", "manager.distanceFilter = 500", REC + "testHowTheRecorderListens"),
    (RECORDER, "manager.activityType = .automotiveNavigation", "manager.activityType = .fitness", REC + "testHowTheRecorderListens"),
    (RECORDER, "allowsBackgroundLocationUpdates = true", "allowsBackgroundLocationUpdates = false", REC + "testHowTheRecorderListens"),
    (RECORDER, "allowsBackgroundLocationUpdates = false", "allowsBackgroundLocationUpdates = true", REC + "testHowTheRecorderListens"),
    (RECORDER, "showsBackgroundLocationIndicator = true", "showsBackgroundLocationIndicator = false", REC + "testHowTheRecorderListens"),
    (RECORDER, "        wantsToStart = false\n        problem = nil\n", "        wantsToStart = false\n", REC + "testHowTheRecorderListens"),
    (RECORDER, "latitude: $0.coordinate.latitude, longitude: $0.coordinate.longitude", "latitude: $0.coordinate.latitude, longitude: $0.coordinate.latitude", REC + "testReadingsFromTheIPhone"),
    (RECORDER, "time: $0.timestamp", "time: .now", REC + "testReadingsFromTheIPhone", "testARealDrive"),
    (RECORDER, "accuracy: $0.horizontalAccuracy", "accuracy: $0.verticalAccuracy", REC + "testReadingsFromTheIPhone"),
    (RECORDER, "speed: $0.speed >= 0 ? $0.speed : nil", "speed: nil", REC + "testReadingsFromTheIPhone"),
    (RECORDER, "speed: $0.speed >= 0 ? $0.speed : nil", "speed: max(0, $0.speed)", REC + "testReadingsFromTheIPhone"),
    (RECORDER, "carryOn(old, now: now())", "carryOn(old, now: old.lastTime)", REC + "testForgettingToEndSavesItAndKeepGoingCarriesOn"),
    (RECORDER, "recording.recover(at: now()", "recording.recover(at: .distantPast", PAGE + "testRightAfterADrive", "testWhatTheApp", "testSavedByItself"),
    (RECORDER, "onFinish(over.tracker, over.end, over.by)", "onFinish(over.tracker, .now, over.by)", REC + "testTheClockEndsAParkedDrive", "testForgetting", "testEndingSaves", "testSwitchingLocation", "testADeadBatteryLoses"),
    (RECORDER, "finish(recording.endIfParked(at: now()))", "finish(recording.endIfParked(at: tracker?.lastTime ?? now()))", REC + "testTheClockEndsAParkedDrive", "testForgetting", "testAReading", "testStartingAndStopping"),
    (ROOT, "SavedScreen(drive: drive, by: saved.by)", "SavedScreen(drive: drive, by: .parked)", PAGE + "testRightAfterADrive", "testKilometersWhileDriving", "testARealDrive", "testWhatTheApp", "testSavedByItself", "testTheShortcuts", "testEverythingFree"),
    (ROOT, "LocationScreen(problem: problem)", "LocationScreen(problem: .off)", PAGE + "testARoughPlaceIsNotEnough"),
    (ROOT, "await model.purchases.refresh()", "_ = model", WALK + "testWhenThePlanEnds"),
    (ROOT, "{ await model.purchases.load() }", "{ await model.purchases.refresh() }", WALK + "testLookingAroundWithoutDriving", ALONE),
    (ROOT, "{ _ in model.trouble = nil }", "{ _ in }", PAGE + "testWhatCantBeDoneIsSaid"),
    (ROOT, "message: trouble,", 'message: "",', PAGE + "testWhatCantBeDoneIsSaid"),
    (WELCOME, 'Button("Start a drive") { model.recorder.start() }', 'Button("Start a drive") { model.preferences.lookedAround = true }', WALK + "testSayingNoToLocation", ALONE),
    (WELCOME, 'Button("Look around first") { model.preferences.lookedAround = true }', 'Button("Look around first") {}', WALK + "testLookingAroundWithoutDriving", "testTheExamples", "testKilometersWhileDriving", "testATapOnARoad"),
    (WELCOME, 'Button("Continue") { model.recorder.ask() }', 'Button("Continue") { model.preferences.lookedAround = true }', WALK + "testSayingNoToLocation", ALONE),
    (WELCOME, "                model.recorder.problem = nil\n", "", PAGE + "testARoughPlaceIsNotEnough", "testSayingNo"),
    (WELCOME, 'problem == .off ? "Location\\nis off"', 'problem != .off ? "Location\\nis off"', PAGE + "testARoughPlaceIsNotEnough"),
    (WELCOME, 'problem == .off ? "Turn it on', 'problem != .off ? "Turn it on', PAGE + "testARoughPlaceIsNotEnough"),
    (HOME, "{ model.recorder.start() }", "{ if list.gray.isEmpty { model.recorder.start() } else { sheet = .paywall } }", PAGE + "testEverythingFreeWithGrayDrives"),
    (HOME, "case .open: show(id)", "case .open: sheet = .paywall", PAGE + "testThePageOfADrive", ALONE),
    (HOME, "sheet = .drive(id)", "sheet = .drive(model.drives.last?.id ?? id)", PAGE + "testThePageOfADrive", ALONE),
    (HOME, "case .sign: SignScreen()", "case .sign: PostersScreen()", WALK + "testTheRoadSign", ALONE),
    (HOME, "case .posters: PostersScreen()", "case .posters: SignScreen()", WALK + "testRoadPosters", ALONE),
    (HOME, "case .settings: SettingsScreen()", "case .settings: SignScreen()", WALK + "testSettings", ALONE),
    (HOME, "case .paywall: PayScreen()", "case .paywall: SettingsScreen()", WALK + "testRestoring", ALONE),
    (HOME, "case .lockScreen: LockScreenTip()", "case .lockScreen: CarTip()", WALK + "testARealDrive"),
    (HOME, "case .example: ExampleScreen()", "case .example: SettingsScreen()", WALK + "testLookingAroundWithoutDriving", "testTheExamples", "testKilometersWhileDriving", "testATapOnARoad"),
    (HOME, "list.drives.isEmpty ? [ExampleDrive.line] : drawn", "drawn", WALK + "testATapOnARoad"),
    (HOME, "case .paymentFailed: managePlan()", "case .paymentFailed: break", WALK + "testARefusedCard"),
    (HOME, "self.card(card.words", "self.card(card.symbol", WALK + "testRestoring", ALONE),
    (HOME, "color: isGray ? .signGray : drive.signColor", "color: drive.signColor", PAGE + "testTheColorsOfTheRows"),
    (HOME, "color: isGray ? .signGray : drive.signColor", "color: isGray ? .signGray : .signGreen", PAGE + "testTheColorsOfTheRows"),
    (HOME, "isGray ? Text(\"Saved.", "!isGray ? Text(\"Saved.", WALK + "testRestoring"),
    (HOME, "Text(drive.name).frame", 'Text("").frame', PAGE + "testThePageOfADrive", ALONE),
    (PAY, "{ Task { await model.purchases.load() } }", "{ Task { await model.purchases.refresh() } }", PAGE + "testThePricePageWithoutTheStore"),
    (PAY, "case .note(let words): message = words", "case .note: break", PAGE + "testThePricePageWithoutTheStore", "testAParentApproves"),
    (PAY, "defer { isBusy = false }", "", PAGE + "testThePricePageWithoutTheStore"),
    (PAY, "Button(action: buy)", "Button(action: restore)", PAGE + "testThePricePageWithoutTheStore", ALONE),
    (PAY, "Button(action: restore)", "Button(action: buy)", WALK + "testRestoring"),
    (PAY, "Button { isReading = true }", "Button {}", PAGE + "testWhereTheLinksLead"),
    (PAY, "destination: AppInfo.termsURL", "destination: AppInfo.helpURL", PAGE + "testWhereTheLinksLead"),
    (SETTINGS, "destination: AppInfo.privacyURL", "destination: AppInfo.termsURL", PAGE + "testWhereTheLinksLead"),
    (SETTINGS, "destination: AppInfo.termsURL", "destination: AppInfo.privacyURL", PAGE + "testWhereTheLinksLead"),
    (PAY, 'Text("\\(price) a month")', 'Text("$0.00 a month")', WALK + "testFromTheEleventhDriveToEveryDrive"),
    (MAP, "mark.coordinate = .init(car)", "mark.coordinate = .init()", PAGE + "testTimeGoesOnInATrafficJam"),
    (MAP, "onTap(best.id)", "onTap(shown.lines[0].id)", WALK + "testATapOnARoad"),
    (MAP, "UIColor(.signGray).withAlphaComponent(0.8)", "UIColor(.signGreen)", WALK + "testTheMapFollowsThePlan", "testATapOnARoad", "testARefusedCard", "testWhenThePlanEnds", "testThePlanEndsWhile"),
    (PIECES, "[abs(color) % 3]", "[0]", PAGE + "testTheColorsOfTheRows"),
    (PIECES, ".init(id: id, path: path)", ".init(id: id, path: [])", PAGE + "testThePageOfADrive"),
    (TILL, "group = receipt.subscriptionGroupID ?? \"\"", 'group = ""', BUY + "testStartingOpensAndARefundCloses"),
    (TILL, "renewal?.willAutoRenew ?? true", "true", BUY + "testCancellingKeepsTheRestOfTheMonth"),
    (TILL, "state: status?.state", "state: nil", BUY + "testARefusedCardClosesThePlan", "testExtraDays"),
    (TILL, "            await settle(receipt)\n", "", BUY + "testStartingOpensAndARefundCloses"),
    (TILL, "{ product.displayPrice }", "{ product.displayName }", BUY + "testWithoutAConnectionPaidStaysOpenAndOthersCanTryAgain", ALONE),
    (WELCOME, "                model.preferences.lookedAround = true\n", "", PAGE + "testARoughPlaceIsNotEnough"),
    (HOME, "distance = model.preferences.distance, drawn", "distance = Distance.miles, drawn", PAGE + "testKilometersOnADrive", "testKilometersOnPicturesAndSigns"),
    (HOME, "                        if list.drives.isEmpty {\n", "                        if !list.drives.isEmpty {\n", WALK + "testLookingAroundWithoutDriving", ALONE),
    (TILL, "if case .pending = answer { return .note", "if case .pending = answer, isPaid { return .note", WALK + "testAParentApprovesWhileTheAppIsOpen"),
    (TILL, "if state == .inGracePeriod { return .paymentFailed(stillOpen: true) }", "if state == .inGracePeriod { return .ended }", BUY + "testExtraDaysKeepEverythingOpen", "testTheRuleBehind"),
    (TILL, ".revoked].contains(state) { return .none }", ".revoked].contains(state) { return .open(until: paidUntil) }", BUY + "testTheRuleBehindThePlan"),
    (TILL, "|| (answer == nil && !hadPlan) { break }", "|| answer == nil { break }", BUY + "testAMomentWithoutAReceiptChangesNothing"),
    (TILL, "if attempt == 3 || (answer == nil && !hadPlan) { break }", "break", BUY + "testAMomentWithoutAReceiptChangesNothing"),
    (HOME, "if planPage.press() { openURL(AppInfo.plansURL) }", "_ = planPage.press()", WALK + "testARefusedCard"),
    (SETTINGS, "if planPage.press() { openURL(AppInfo.plansURL) }", "_ = planPage.press()", WALK + "testARefusedCard"),
    (TILL, "return renews ? .renews(paidUntil) : .open(until: paidUntil)", "return .renews(paidUntil)", BUY + "testCancellingKeepsTheRestOfTheMonth"),
]
# Lines that need no entry: the example before the first drive, the looks of a gray road, and names without a choice in them.
PLAIN = [
    "let content: PosterContent", "var content: PosterContent", "static func image(_ style",
    "var isGray", "a.isGray == b.isGray", "for isGray in", "$0.isGray == isGray", "isGray ? ", "if isGray {",
    "let hadPlan = plan.isRunning", "var hasPlan", "let list = model.list", "private(set) var justPaid", "typealias Plan", "private(set) var plan", "return isPaid ? .opened",
    "\\(model.drives.count)", ".task(id: model.drives)", "case .planRuns, .planEnded(hasGray: false): break", "case .paymentFailed: managePlan()",
    "static func plan(", "plan = Self.plan(", "return plan = .none", "switch model.door(to: id)", "func isPriceMoment", "guard model.isRatingMoment else", "restoreLink", "func restore", "let plan = await",
    "func tapped", "func close(", "case .gray: (brush", "return plan", "func all(_ list",
]
# In these screens every line that shows a value, keeps a choice or decides something has to be in the list, or here with a reason.
SCREENS = [POSTERS, SHARE, DRIVING, SAVED, SETTINGS, SIGN, DRIVE]
DECIDES = re.compile(r"model\.|preferences\.|\bdrive\.|tracker\.|\bsheet = |\bis[A-Z]\w* = |\? |\bif |guard |openURL|\.task\(|onChange|Button|\brows\b|\bmonths\b|\w+ = \$?\w+ \}")
NOT_BROKEN = {
    "every walk uses it: closing, going back, OK": ["{ dismiss() }", 'Button("OK") {}', "Button(action: action)", "Button(\"Delete\", role", "Button(\"Delete everything\", role", "Button(\"Keep them\""],
    "only how it looks": ["Window", "room = $0", "height = $0", "isPicked ? .white", "isPicked ? Color.signGreen", "lineWidth: item == shown", "lineWidth: color == index", "card.isOpaque", ".sensoryFeedback", "isTooShort ? 40 : 0", ".disabled(true)"],
    "nothing in it to choose": ["@State", "@Bindable", "var openURL", "private func", "var rows:", "ForEach(rows)", "ForEach(months)", "let list = model.list"],
    "without it there is no picture or page at all, and the walks need those": ["if let picture", "else if let drawn", "if let drawn", "if let image = small", "guard let month", "guard all else", "guard let path", "guard let shot", "if index == 0", "if let tracker = model", "if let export",
        "DistanceSign(rows: rows", "sheet(item: $sheet) { if $0 == .share", "isPicked ? .isSelected", "NameSign(name: drive.name)"],
    "words that never change": ['Text("', '            "', "StepsScreen(title"],
    "only without internet, so on a real iPhone": ["else if didFail", 'Button("Try again")', "catch { if !Task.isCancelled { didFail", "guard !Task.isCancelled", 'attempt)") {'],
    "only in the file that is sent, where the walks keep a picture to look at": ["ImageRenderer(content: SignPicture", "ShareLink(item: image, preview: SharePreview(drive.name", "if isReady, let picture"],
    "the minutes when no news of the place comes, but the simulator always sends some": ["TimelineView(.everyMinute)"],
    "Apple's own rating question, which answers to nobody": ["{ askForRating() }"],
    "a second try for the keyboard on a busy iPhone": ["isTyping = true", "if isTyping || Task", "Task.sleep(for: .milliseconds(400))"],
    "Apple's page for the plan, seen in testARefusedCard": [".applesPlanPage"],
    "seen in testRestoring": [".alert(message ??"],
    "each iPhone has one of the two, seen in testEveryRowOfSettingsOpensItsPage on both": ["#available(iOS 27"],
}
# Everywhere else, every line that hands a value or an action from one part to the next. Drawing itself is looked at in the pictures.
HANDS = re.compile(r"model\.|preferences\.|tracker\.|state\.|started|\bsheet = |\bis[A-Z]\w* = |openURL|Intent\(|shared\.|await |now\(\)|manager\.|onFinish|Button\(|\w: \w+\.\w|\w: (?:end|by|start|far|path|tracker|drive|problem|files|preferences|poster|steps)\b")
DRAWING = ("Demo.swift", "ExampleDrive.swift", "RoadMap.swift", "Pieces.swift", "Signs.swift", "RouteShape.swift", "PosterPainter.swift", "PosterStyle.swift", "HighwaySign.swift", "NightDrive.swift")
NOT_HANDED = {
    "nothing in it to choose": ["private var ", "private func ", "func ", "@State", "@Environment", "@Bindable", "init(", "self.files = files", "self.preferences = preferences", "var started: Date", "var isWaiting", "var problem: ", "var renewal: ", "var state: ", "var onFinish: ", "private(set) var", "?? Recorder(files: files)", "ActivityConfiguration(for:", "let status = ", "manager.delegate", "switch ", "import "],
    "every walk stops without it": ["if model.recorder.isRecording", "Button(action: action)", "{ dismiss() }", "Subscribe for", "isWaiting = false", "of: StartRequest", "defer { hasLooked", "isBusy = true", "isExplaining = false", "openAppWhenRun", "recording = Recording", "book = DriveBook",
        "Product.products(for", "Transaction.latest(for", "receipt.subscriptionStatus", "product.purchase()", "{ await $0.finish() }", "guard model.priceIsDue", "guard status !="],
    "one of the ways into a page: broken, the walk that opens it stops": ["else if model.recorder.isExplaining", "else if let problem = model.recorder", "else if let saved = model.saved", 'accessibilityHint(isGray'],
    "says words that testWhatCantBeDoneIsSaid reads": ["model.trouble == trouble", "Task.sleep(for: .milliseconds(300))", "UIApplication.shared.connectedScenes"],
    "the alarm at the end of the month, broken as a whole above": ["try? await Task.sleep(for: .seconds(wait))", "if !Task.isCancelled { await self?.refresh() }"],
    "the same as what follows half a minute later by the recorder's own clock": ["model.recorder.checkParked()"],
    "only a real iPhone can switch these while the app runs": ["accuracyAuthorization", "let isOff = ", "self.endIfForbidden(", "self.manager.authorizationStatus"],
    "Settings on the simulator, seen in testAllowingLocationLater": ["openSettingsURLString"],
    "the walk that reads on after it stops: testARealDrive, testSayingNoToLocation": ["manager.requestWhenInUseAuthorization", "manager.requestTemporaryFullAccuracyAuthorization", "Task { @MainActor in"],
    "the order of two quick updates, seen in testTheLockScreenCountsAlong on iOS 26.2": ["sending"],
    "saves the battery and shows nothing": ["manager.stopUpdatingLocation()", "guard state.number != shown", "isUserInteractionEnabled"],
    "only while the phone is locked with a passcode, which no simulator has": ["FileProtectionType"],
    "the simulator answers no whatever it is told, so on a real iPhone": ["pausesLocationUpdatesAutomatically"],
    "a refund, which Apple tells in two ways, and one is enough": ["isRefunded: receipt.revocationDate"],
    "looks after a renewal that Apple tells about in two ways, and one is enough": ["Status.updates", "refresh(new: good)", "await good.finish()", "return await refresh()"],
    "the small card for the car screen and the watch: the same words and the same clock as the large one": ["Text(state.words).font(.road(22))"],
    "the button for the Lock Screen: the widget has only one action it can be given, because the other one isn't among its files": ["ControlWidgetButton(action: StartDriveIntent())", "StartDriveButton()"],
    "Apple's page for the plan, seen in testARefusedCard": ["applesPlanPage", "manageSubscriptionsSheet"],
    "tested with a made-up store in testAnOldMonthIsNotTakenForANewOne": ["await ask()", "Self.askAnew", "Self.isOver(", "about.purchaseDate <"],
    "a moment without a receipt, which the pretend store has only now and then": ["let hadPlan = plan.isRunning", "Task.sleep(for: pause)"],
    "how it looks": ["hasClockOnTop", "isEmpty ? 150 : 222", "UnevenRoundedRectangle", "Image(uiImage: poster)", 'Button("Look around first") {'],
    "a small picture on the page, looked at in the pictures": ["PosterPainter.image(Self.posterStyle"],
    "seen in testRestoring": ["switch await model.purchases.buy()", "try? await AppStore.sync()", ".alert(message ??"],
}
USES = re.compile(r"isPaid|hasPlan|justPaid|\bplan\b|\.gray\b|isGray|\.door\(|model\.(card|export|list|drives|didPay|notePlan|isRatingMoment|isPriceMoment)|PosterContent")


def broken(entry):
    """The file as it was, and with the line broken."""
    good = open(entry[0], encoding="utf-8").read()
    if good.count(entry[1]) != 1: sys.exit(f"{entry[0]}: found {good.count(entry[1])} times: {entry[1]!r}")
    return good, good.replace(entry[1], entry[2])


def write(path, words):
    with open(path, "w", encoding="utf-8") as file: file.write(words)


def broken_together(entries):
    """Several lines of the same file broken at once. All of them are looked up in the file as it was."""
    good = broken(entries[0])[0]
    places = sorted((good.index(entry[1]), entry) for entry in entries)
    if any(place + len(entry[1]) > after for (place, entry), (after, _) in zip(places, places[1:])): sys.exit(f"{entries[0][0]}: lines that overlap in {[entry[1] for _, entry in places]}")
    bad = good
    for place, entry in reversed(places): bad = bad[:place] + entry[2] + bad[place + len(entry[1]):]
    return good, bad


def upsets(entry, other):
    return any(name in other[3] for name in entry[4:] if name != ALONE)


def overlap(entry, other):
    if entry[0] != other[0]: return False
    good = broken(entry)[0]
    a, b = good.index(entry[1]), good.index(other[1])
    return a < b + len(other[1]) and b < a + len(entry[1])


def batches(which):
    """A build takes minutes, so several lines are broken at once, each for another test. Read the reasons: one line can make another line's test fail."""
    left = list(enumerate(APP, 1))
    if which: left = [one for one in left if (one[0] >= int(which) if which.isdigit() else str(one[0]) in which.split(","))]
    while left:
        batch = []
        for number, entry in left:
            if entry[3] in [other[3] for _, other in batch] or any(other[:2] == entry[:2] for _, other in batch): continue
            if batch and ALONE in entry + batch[0][1]: continue
            if any(upsets(entry, other) or upsets(other, entry) or overlap(entry, other) for _, other in batch): continue
            batch.append((number, entry))
        left = [one for one in left if one not in batch]
        yield batch, left


def by_file(batch):
    return {path: broken_together([entry for _, entry in batch if entry[0] == path]) for path in {entry[0] for _, entry in batch}}


def run(command, log=None):
    done = subprocess.run(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace").stdout
    if log: write(log, done)
    return done


def check():
    for entry in CORE + APP: broken(entry)
    for batch, _ in batches(""): by_file(batch) # they can be broken together
    known, missing = [line for entry in APP for line in entry[1].strip("\n").split("\n")], []
    for folder, _, names in [*os.walk("Roadquilt"), *os.walk("Widgets")]:
        for name in names:
            path = os.path.join(folder, name)
            if not name.endswith(".swift") or name == "Demo.swift": continue
            for number, line in enumerate(open(path, encoding="utf-8"), 1):
                code = re.sub(r'"[^"\\]*"|//.*', "", line)
                decides = path in SCREENS and DECIDES.search(line) and not line.strip().startswith("//") and not any(part in line for parts in NOT_BROKEN.values() for part in parts)
                hands = path not in SCREENS and name not in DRAWING and HANDS.search(code) and not any(part in line for parts in NOT_HANDED.values() for part in parts)
                if (USES.search(code) or decides or hands) and not any(part.strip() in line for part in known + PLAIN): missing.append(f"{path}:{number}: {line.strip()[:140]}")
    print("\n".join(missing) or f"{len(CORE)} lines in Core and {len(APP)} in the app, every use of the plan is covered")
    sys.exit(bool(missing))


def core():
    missed = 0
    for entry in CORE:
        good, bad = broken(entry)
        write(entry[0], bad)
        try: log = run(["docker", "run", "--rm", "-v", f"{os.getcwd()}:/w", "-w", "/w", "swift:6.1-noble", "swift", "test"])
        finally: write(entry[0], good)
        if "Executed" not in log: verdict = "DOES NOT BUILD"
        else: verdict = "caught" if re.search(r"error: .*test|with [1-9]\d* failure", log) else "MISSED"
        missed += verdict != "caught"
        print(f"{verdict}: {entry[0]} {entry[1].strip()[:70]!r} -> {entry[2].strip()[:70]!r}", flush=True)
    sys.exit(bool(missed))


def app(which):
    xcode = ["-project", "Roadquilt.xcodeproj", "-scheme", "Roadquilt", "-derivedDataPath", "build", "-destination", f"id={os.environ['ID']}"]
    os.makedirs("out/broken", exist_ok=True)
    began, missed = time.time(), 0

    def test(names, log):
        return run(["xcodebuild", "test-without-building", *xcode, "-parallel-testing-enabled", "NO", "-test-timeouts-enabled", "YES", "-default-test-execution-time-allowance", "300", "-collect-test-diagnostics", "never", *[f"-only-testing:{name}" for name in names]], log)

    def failures(log):
        """The first thing that went wrong in each test."""
        found = {}
        for name, why in re.findall(r"\.swift:\d+: error: -\[[\w.]+ (\w+)\] : (.*)", log): found.setdefault(name, why[:170])
        return found

    test([BUY + "testOnePriceAMonthAndNothingBoughtYet"], "out/broken/warm-up.log")
    if not which:
        whole = test(sorted({entry[3] for entry in APP}), "out/broken/00-whole.log")
        print("Nothing broken:", len(re.findall(r"Test Case .* passed", whole)), "passed, failed:", failures(whole), flush=True)
    for batch, left in batches(which):
        if time.time() - began > 50 * 60: print(f"NO TIME LEFT, go on with broken-{','.join(str(number) for number, _ in sorted(batch + left))},", flush=True); missed += 1; break
        start, name, files = time.time(), f"out/broken/{batch[0][0]:02}", by_file(batch)
        for path, (_, bad) in files.items(): write(path, bad)
        try:
            built = run(["xcodebuild", "build-for-testing", *xcode, "CODE_SIGNING_ALLOWED=NO"], name + "-build.log")
            log = test([entry[3] for _, entry in batch], name + ".log") if "TEST BUILD SUCCEEDED" in built else ""
        finally:
            for path, (good, _) in files.items(): write(path, good)
        print(f"{len(batch)} lines at once in {time.time() - start:.0f} s", "" if log else "DOES NOT BUILD", flush=True)
        for number, entry in batch:
            why = failures(log).get(entry[3].split("/")[-1])
            ran = f" {entry[3].split('/')[-1]}]' started" in log # now and then the simulator starts nothing
            missed += why is None
            print(f"{number:02} {'caught' if why else 'MISSED' if ran else 'DID NOT RUN'}: {entry[0].split('/')[-1]} {entry[1].strip()[:60]!r} -> {entry[2].strip()[:60]!r} by {entry[3].split('/')[-1]}: {why}", flush=True)
    sys.exit(bool(missed))


if __name__ == "__main__":
    what = sys.argv[1] if len(sys.argv) > 1 else "check"
    if what == "app": app(sys.argv[2] if len(sys.argv) > 2 else "")
    {"check": check, "core": core}[what]()
