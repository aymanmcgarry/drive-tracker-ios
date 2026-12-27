#!/usr/bin/env python3
"""Breaks one line at a time and sees that a test notices.

  broken_lines.py check       every line of the app that uses the plan is in the list below, on Linux
  broken_lines.py core        breaks the rules in Core, on Linux with Docker
  broken_lines.py app [N]     breaks the app's own lines from number N on, or only 27,28 and so on. On a Mac after a build (ID is the simulator)

Each entry: file, the line's own words, what they are broken into, and the test that has to fail.
ALONE: without this line the tests of other lines fail too, so nothing else is broken at the same time.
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
    (MODEL, "{ book.isRatingMoment }", "{ false }", REC + "testTheRatingQuestionComesAfterFiveDrives"),
    ("Roadquilt/Look/RoadMap.swift", "isGray: list.isGray($0)", "isGray: false", BUY + "testDrivesTurnGrayAgainButStayAndCanBeExported"),
    (TILL, "var isPaid: Bool { plan.isPaid }", "var isPaid: Bool { plan != .none }", BUY + "testWhenThePlanEndsItCanBeStartedAgain"),
    (TILL, "        await refresh()\n        return plan\n", "        await refresh()\n        return plan == .none ? .none : .renews(.now)\n", BUY + "testWhenThePlanEndsItCanBeStartedAgain"),
    (TILL, "        if state == .inBillingRetryPeriod { return .paymentFailed(stillOpen: false) }\n", "", BUY + "testARefusedCardClosesThePlan"),
    (TILL, "{ $0 <= now }", "{ $0 >= now }", BUY + "testAnOldMonthIsNotTakenForANewOne"),
    (TILL, "        lookAgain(at: plan.nextLook(extraDaysEnd: renewal?.gracePeriodExpirationDate))\n", "", WALK + "testThePlanEndsWhileTheAppIsOpen"),
    (SETTINGS, "await model.purchases.restore().restoreNote", "await model.purchases.restore() != .none ? PlanState.none.restoreNote : PlanState.none.restoreNote", WALK + "testRestoring"),
    (SETTINGS, "if hasPlan { isManaging = true } else { sheet = .paywall }", "isManaging = true", WALK + "testRestoring"),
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
    (HOME, "case .managePlan: isManaging = true", "case .managePlan: sheet = .paywall", WALK + "testARefusedCard"),
    (HOME, ".planEnded(hasGray: true), .gray: sheet = .paywall", ".planEnded(hasGray: true), .gray: break", WALK + "testRestoring"),
    (HOME, "if let card = model.card {", "if let card = model.list.gray.isEmpty ? nil : model.card {", WALK + "testFromTheEleventhDriveToEveryDrive"),
    (HOME, "if model.isPriceMoment(after: id) { sheet = .paywall }", "", WALK + "testThePriceShowsOnceAfterLookingAtADrive"),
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
    (TILL, "await self?.settle(news)", "_ = news", WALK + "testAParentApprovesWhileTheAppIsOpen"),
    (TILL, "        await putAway(month)\n", "", BUY + "testAnOldMonthIsNotTakenForANewOne"),
]
# Lines that need no entry: the example before the first drive, the looks of a gray road, and names without a choice in them.
PLAIN = [
    "ExampleDrive", "model.drives.isEmpty", "var isGray", "a.isGray == b.isGray", "for isGray in", "$0.isGray == isGray", "isGray ? ", "if isGray {",
    "var hasPlan", "let list = model.list", "private(set) var justPaid", "typealias Plan", "private(set) var plan", "return isPaid ? .opened",
    "\\(model.drives.count)", ".task(id: model.drives)", "case .planRuns, .planEnded(hasGray: false): break", "case .paymentFailed: isManaging = true",
    "PosterContent", "static func plan(", "plan = Self.plan(", "return plan = .none", "switch model.door(to: id)", "func isPriceMoment", "guard model.isRatingMoment else", "restoreLink", "func restore", "let plan = await",
    "func tapped", "func close(", "case .gray: (brush", "return plan", "func all(_ list",
]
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


def batches(which):
    """A build takes minutes, so several lines are broken at once, each for another test. Read the reasons: one line can make another line's test fail."""
    left = list(enumerate(APP, 1))
    if which: left = [one for one in left if (one[0] >= int(which) if which.isdigit() else str(one[0]) in which.split(","))]
    while left:
        batch = []
        for number, entry in left:
            if entry[3] in [other[3] for _, other in batch] or any(other[:2] == entry[:2] for _, other in batch): continue
            if batch and ALONE in entry + batch[0][1]: continue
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
    for folder, _, names in os.walk("Roadquilt"):
        for name in names:
            path = os.path.join(folder, name)
            if not name.endswith(".swift") or name == "Demo.swift": continue
            for number, line in enumerate(open(path, encoding="utf-8"), 1):
                code = re.sub(r'"[^"\\]*"|//.*', "", line)
                if USES.search(code) and not any(part.strip() in line for part in known + PLAIN): missing.append(f"{path}:{number}: {line.strip()[:140]}")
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
        if time.time() - began > 58 * 60: print(f"NO TIME LEFT, go on with broken-{','.join(str(number) for number, _ in sorted(batch + left))},", flush=True); missed += 1; break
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
            missed += why is None
            print(f"{number:02} {'caught' if why else 'MISSED'}: {entry[0].split('/')[-1]} {entry[1].strip()[:60]!r} -> {entry[2].strip()[:60]!r} by {entry[3].split('/')[-1]}: {why}", flush=True)
    sys.exit(bool(missed))


if __name__ == "__main__":
    what = sys.argv[1] if len(sys.argv) > 1 else "check"
    if what == "app": app(sys.argv[2] if len(sys.argv) > 2 else "")
    {"check": check, "core": core}[what]()
