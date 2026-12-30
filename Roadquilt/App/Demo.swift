#if DEBUG
import AppIntents
import Foundation

/// Made-up drives on real Bay Area roads, for tests and screenshots. Not part of the finished app.
/// Road data © OpenStreetMap contributors.
///
/// `-demo 21` opens the app with 21 drives. `-freshStart` opens it empty. `-parked` shows a drive the app saved by itself,
/// and `-cutOff` one that was still going when the phone turned off. `-underWay` is in the middle of a drive that has stood still for a while,
/// `-short` adds a drive that is too short to hide its ends, and `-again` opens what the launch before this one left. With `-stuck` nothing can be saved or deleted, like on a full iPhone.
/// `-notExact` is a phone that gives only a rough place, and `-unnamed` adds a drive that waits for its name.
/// With `-noPlanPage` Apple's page for the plan never comes.
/// `-startShortcut` and `-endShortcut` press the buttons of the Shortcuts app a few seconds after the start.
/// `-inKilometers` is for the Australian and Canadian store pictures.
enum Demo {
    private struct Sample {
        var name: String, day: Int, minutes: Double, line: String
    }

    static var hasNoPlanPage: Bool { ProcessInfo.processInfo.arguments.contains("-noPlanPage") }

    @MainActor
    static func model() -> Model? {
        let arguments = ProcessInfo.processInfo.arguments
        guard arguments.contains("-freshStart") || arguments.contains("-demo") else { return nil }
        let store = UserDefaults(suiteName: "demo")!
        let folder = URL.temporaryDirectory.appending(path: "demo")
        if arguments.contains("-again"), let files = try? DriveFiles(folder: folder) { return Model(files: files, preferences: Preferences(store)) }
        let drives = folder.appending(path: "drives").path
        try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: drives)
        store.removePersistentDomain(forName: "demo")
        try? FileManager.default.removeItem(at: folder)
        let files = try! DriveFiles(folder: folder)
        if let index = arguments.firstIndex(of: "-demo"), let count = Int(arguments[index + 1]) { Self.drives(count).forEach { try? files.save($0) } }
        if arguments.contains("-short") { try? files.save(short) }
        if arguments.contains("-unnamed") { try? files.save(unnamed) }
        if arguments.contains("-underWay") { try? files.beginCurrent(underWay()) }
        if arguments.contains("-cutOff") { try? files.beginCurrent(unfinished()) }
        if arguments.contains("-stuck") { try? FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: drives) }
        let preferences = Preferences(store)
        preferences.distance = arguments.contains("-inKilometers") ? .kilometers : .miles
        let model = Model(files: files, preferences: preferences)
        if arguments.contains("-parked") { model.recorder.onFinish(unfinished(), unfinished().lastTime, .parked) }
        if arguments.contains("-notExact") { model.recorder.problem = .notPrecise }
        Task {
            try? await Task.sleep(for: .seconds(6))
            if arguments.contains("-startShortcut") { _ = try? await StartDriveIntent().perform() }
            if arguments.contains("-endShortcut") { _ = try? await EndDriveIntent().perform() }
        }
        return model
    }

    static func drives(_ count: Int) -> [Drive] {
        let calendar = Month.calendar(), december = calendar.date(from: .init(year: 2026, month: 12, day: 1, hour: 14))!
        return samples.prefix(count).enumerated().map { index, sample in
            let path = Path.decode(sample.line)
            let start = calendar.date(byAdding: .day, value: sample.day - 1, to: december)!.addingTimeInterval(Double(-index * 60))
            var drive = Drive(name: sample.name, start: start, end: start + sample.minutes * 60, meters: Path.length(path), path: path, color: index)
            // Road names came with the drive, so the road sign looks up the town. The others the person typed.
            drive.hasOwnName = !["Highway 1 loop", "Lighthouse road", "Muir Woods Road", "To work", "To the airport", "Work, the long way"].contains(sample.name)
            return drive
        }
    }

    /// A drive that was left running yesterday.
    static func unfinished() -> DriveTracker {
        let path = Path.decode(samples[0].line), start = Date().addingTimeInterval(-86_400), step = samples[0].minutes * 60 / Double(path.count)
        return DriveTracker(started: start, points: path.enumerated().map { .init(spot: $1, time: start + Double($0) * step) })
    }

    /// Began twelve and a half minutes ago and hasn't moved for the last three.
    static func underWay() -> DriveTracker {
        let path = Path.decode(samples[6].line), start = Date().addingTimeInterval(-750), step = 570 / Double(path.count)
        return DriveTracker(started: start, points: path.enumerated().map { .init(spot: $1, time: start + Double($0 + 1) * step) })
    }

    /// To the corner store.
    private static var short: Drive {
        let path = Array(Path.decode(samples[6].line).prefix(8)), end = Date().addingTimeInterval(-3600)
        return Drive(name: "Corner store", start: end - 180, end: end, meters: Path.length(path), path: path, color: 0)
    }

    /// Driven without internet, so it has only the plain name.
    private static var unnamed: Drive { Drive(underWay(), end: Date().addingTimeInterval(-3600), color: 0) }

    private static let samples: [Sample] = [
        .init(name: "Highway 1 loop", day: 19, minutes: 134, line: #"kqteFt_ijVj@~Icb@`Ff@lI[dCkPjXkE`FuAvCc@fCMrDz@rPn@|GhExTd@zE?bFy@|IcEp[oApFoB~F}E~IaHpHu@MeAsBoAtAI|A?mAx@aAr@Nf@hBSl@wGnIiC|A_Cb@mdCzNwChAcCxBsF`LeDzDuY`PcCZaCOaBi@eF}CsDk@_WhEcChBcFbIoArAuBfA{FhAuB`AgBbByDrGcBhB{A~@uI`DuCbCuBtEeBxLwAhEmBlC}FhFqBdCaClEwE|LgBrCmCpCoEjC{FpAoe@ZkEj@iDhAsD~BiCnCyL~OuQ~Wy@~Ce@vI_B|GItAn@`DvC`Cv@pAZhBGxA_@hAw@v@wI`FeAXhArCtBfD~CfCfBtCnBpAf@lANvUuBlPs@dKa@`Bs@lAaAz@sARkKIqCe@kGQy@SgCeBm@PCl@p@hEObA}@jBgApAkCz@WrAwAlBP\hBGpAd@XG`@w@`@ExAvBLp@[rAuEfEo@lCcB|ABZ~@v@Hb@Aj@o@dBX~AKlBjBnAhAtCCnAg@hBCrCo@bCPbCRb@~Al@rBQbA`@tA`DlA~@|A`CdAp@v@jA|AEvAj@fA{Ah@WfE\vD~@jDeBf@B`@~@i@|AFb@dCNXVn@pBlD~@hBvCJ~Ed@JdBm@d@Bn@v@xAvEdA|@v@rEWlCi@jBFj@ZDvCcAh@Af@`@b@vApA^j@jAfBTrAvAb@zAX?hBqApAQtCvBvBf@x@vAIrBTf@lAGlAeAzB\dE~Ar@pBlAbBTdEfC^f@d@h@bCe@jCDp@nBzA?zBl@vBvBvBn@lC?rBm@bB}F|EbGzCjCg@zARbCrB~@nBd@hDe@iD_AoBcCsB{ASkCf@cG{CcI|HoBlDQ`ArBvDp@d@j@MvCoDtBs@dA{AzAg@t@y@|AFp@zA?`A]~@eC~BgAdCeB~AEr@l@lCApBsDjHBdA|@|C~B`D`@bB?jAi@pAQ`C]fA}@|@mQnDyAvD_IpF_HnCqErEmExCgA~AsChBsB|Bs@hCb@zC\`Hn@lCk@zFq@l@aB\}BvBy@rCa@pE]`@y@JeAs@_D}Gk@VUlCeB^Br@`DhDt@jD?l@cArC?h@lDtAp@dBkBtCWlBeAxAo@fJoCzCc@~@IlA`ApI_@Xq@Gy@PmAUaCDiI}D{@{@]NrAxChAbA\tC~@NpAv@rD`CxA`Bd@nCOfChBtARf@S`A}FtJgAb@gAnA?pCQh@aBbAaBtCs@TuACyAdCcB?m@|AmAGs@\}Db@kBtAe@fAYjBVrLYvBPxA_CnHCjCUZg@FsCkAy@@m@\oAnCe@nDwB~Eg@lB}BtCwAf@oGUq@p@a@dAHdCSj@wHfCkAnAgCj@iCzBaE\sDxAShAGnK_ClOmBrBgCvF}GfFwChFwA|A{BxA_AhBu@vCsBfDyEtAmBnCaBvA[hAo@fJm@v@iE~BqApAw@fEeCpEmFfR_IxJSpA@~Ck@bBwFvGoKrG{DpFaBlA{CxKqKpEqBrAm@`Au@xDqCvCy@pBmA`AeH`DuAlAq@xAYfBVlJM|BsCxGwBt@eGdHgH@qBxAeBvE[jBf@pJg@lKi@~@s@d@gEC_Az@_AhEFbFeBdBoA|CZbIG`BoCrGeBxHs@g@aAyALkGmAoF{@w@iCB[YbCaC?uAi@gBL_@f@KR[FqDjBX`@^fAGRvARPp@a@DqAZkAcBsE\aCg@{A}AoB_FQcBs@i@iAGr@r@nDY`@u@Y{@aBy@kEg@g@eAHu@gAGW^mAc@gAuA}@kAHs@yBBoAa@oByA{Bk@K}A`BSCt@eFUs@uEgFsA@{@_Aq@QDgBg@{@}B}@aBZKUN}AS}@eIqCEqA}CaB]eCXOfBb@f@mANAfBlAtAb@dAeArAx@n@BbAeAA}DhBQx@`ArBFbAe@l@aB]iBd@cCaBaCKyBwBcCn@iBYuEa@o@kBOi@_@n@gB@c@y@aCByAo@oB^S~Bf@fE|Bb@[TiDqA}BwBqGYGgA`@AqAyAk@Eg@v@cAp@IXs@|@ZlB]X}Cc@mAAk@t@w@z@WlAgB^Dn@lAh@XrB@f@[BmAsAiClA_A|@\ZKBgASkBkAkA\aAz@[l@gAAW_@[{ACsAy@eC`@aBlA][dGoEhAl@XA\yBxBXb@qFn@q@lBIC_Ch@oAl@e@CUW@yCjDmAAeA`@]fC]HTaDnAoBCiFNUvA_@LYaAgCD]r@[Y}BeCgBs@eD\qC~BaAQ_B`BaCOqBl@aA]aCwBmA@mA^kAxBORsCt@w@g@yAq@k@wB{DDe@r@y@gA{BM_D^wBIcCPy@xBAlAc@hAj@nAmDh@QlA^HYmBa@sB`B_FF_Bc@]TIx@sBa@eCj@YqBm@_Bi@a@}AKc@c@Dg@jAuAP{@MiB{AqBf@iBUaDqAaBaBZg@MFeCWk@}@UsAPeAnAqBr@aBjBiAd@kAGQyC]Yy@C}A~AeAn@mBZkEbD[YIu@BuDvBgDAmAi@o@o@O}DhAaCyBe@l@DzBQz@sAVs@`BkAe@c@TUjBw@z@IzAQToA?kAbA]nAOtBqAfB{AhAaC]{CjA?w@pB{Cx@{CMyANoBaCqDdBcEDgAk@{AgBaB[yB_@q@kEcBsD}@iCr@wA}@m@cAu@QqB|AiD~AkBzAiAbByAx@uCzCs@VWk@lAyEJcBOmAi@_AaBmAeCGsA^uBfBgBz@{CpCyA|C_@K@aBxAmFtCiDdCmFhAw@~BWxAiA`Cm@bDeCLkAuAoCw@IkCn@uDs@sAL_Bc@wAZqAm@{A\}A|Cw@Tq@MeAaAmB\s@cAg@I_@Z[~C_AXWtA_@b@c@[mAuDiCyA]No@nAcAp@k@|A]Tk@CIkAlAcCPoAiA{EnDoCd@s@p@oD?wB_@q@yAw@iDqEs@[uBMs@aBiBcASo@N}@lAwALk@gA_DAaBr@sB[iDVk@tAe@^c@\{EQeBTsARwGRg@lA}@^oAWkCPaD[aCRaAv@qAg@qBIgEX{C?eDj@uDQwIu@qAiBmFwFyFuAWiB_BqCSkCeAuAgBm@[eEIi@{AsFeHuA}EN}Aa@g@qBa@iFEsBsCsDuAmDeCg@i@cAqD_@a@sHmD`@uI{@EnBaV?{Wk@aIzC{MnEsKjKmT`R{]hCwBjFyBzBoBrCkHn@Q`Qb@vBMb[yHbC}A~AoBvJsExFgFfSwMdYsa@xCyFtKsNl@wAVuBa@qHJuE`DiUr@cCjGmKzIeYdAiIr@iDhUay@~CiJPgCm@iEAsA`@cB~@eA~@W`ABfSvEP\lFz@x@k@GWk@OmA?aJiBa@c@[sAa@YyDe@lEl@h@dB`@b@~M~B?Xu@b@lJzA|H?pl@oGhF}@|IoC|^aPxGqAdGSxHl@tUhFjKrCvXdJvJ~Ar~AjF~m@OjD[dCw@~BqAxBsB|L{U`LsO~FuE`EwAjEk@ne@[zFqAnEkClCqCfBsCvE}L`CmEpBeC|FiFlBmCvAiEdByLtBuEtCcCtIaDzA_AbBiBxDsGfBcBtBaAzFiAtBgAnAsAbFcIbCiB~ViErDj@dF|C`Bh@`CNbC[tYaPdD{DrFaLbCyBvCiAldC{N~Bc@hC}AbFwGhLsL|E_JnB_GnAqFbEq[x@}I?cFe@{EiEyTo@}G{@sPLsDb@gCtAwCjEaFjPkXZeCg@mIbb@aFk@_J"#),
        .init(name: "Mount Tamalpais", day: 17, minutes: 38, line: #"gnjfFh|}jVZbCh@x@qCvBvD~G`@jDxCGPwB|@_Ay@}AjAf@nBqAnAt@fBSNrAd@mCtCWzClAi@zBC|BiBdEFzH\bBO`A_ApDaCxCgBdExApKvAs@hBIhCPnAx@nAiAvBvAzCMvA\hAw@rCDzBk@pGyElGZe@dBsCfCuE`AaBz@qBtCwBdFgCrCw@xC{@TgCa@aBf@aArAUdDy@fB~@vCG~@mAlFaB`Bq@pE_@v@sFxEkGXeAzAmAh@iAdDgAtHe@jAiAh@qC`EwJ`JyFrDgD^mCjJqB|@oEnK}AdAcBlCiAl@{ELsBzAn@rAfCbApAzBzF|BbDGj@lB[`CJl@xDjAvCJJp@g@pBDb@rCfAtD~FM`EkAnESfDuClDaAnCLf@hAJExAkCt@aFrF}B`Bg@jB`AZfHeBtAJD`A_BxBlB`AzCxQvBTjFrC`B@fD~ClCAzCjAlFzD_@M`BdCIjAsBhCsAp@MtCcBb@?hCsDd@a@f@M|@bArACpAg@|@m@|CsBlAe@bCpAzDzAvAs@xBFp@rIRdBWZt@MdAgCf@sBjAwGHkBoCwAXm@SkAyC{@e@aAgB}C?q@UOxANyAc@}AqCkAsAyBcATuBfBk@GeAeCoDyAwDiOgBLmCyAiCQ_FyAaDsB}D_HMaANeBi@{AiCcBuBIaCwC]gBgC_F~AgLi@cCsAm@Om@DoBdAiCEqCgGcAuHTq@wCaA]Wi@_@yCqBeAc@_AGeD`C_I~A{@d@uD`ByAbB_EqCaAWcDqGEuBq@ScD]_AqD{CFiAzFwHn@aI"#),
        .init(name: "To work", day: 16, minutes: 14, line: #"kqteFt_ijViMooBkAuWqHkdApMiTl[wDcAaQhKoNLR"#),
        .init(name: "Marin Headlands", day: 13, minutes: 34, line: #"kqteFt_ijVj@~Icb@`Ff@lI[dCkPjXkE`FuAvCq@zHz@rPn@|GhExTb@hE@tFs@~HcE~[wDdNkFzJmMzMqCdE}CxByCp@mdCzNwChAcCxBsF`LcCbCkClAcD]e@Z`BdDlBf@~Aq@rCaFf@TjAu@zBSpEnBxD^r@UlAeBh@Cl@x@BlGxBnDGbAmAnB_IVoEbCyDtEI~@x@rCs@vClA`BHdAg@jAkCbBm@pHTbA|AzBbF~AZhA?fEf@hCpCnA`BnCv@HdDm@jBgAfAMpBpEfCpA`BAv@dAqAvKwB|BmAtFzBdFtA|@h@`Af@jCi@pDdAhE}ApBeApHaFdIY|ApDjMDjHm@dExAbCpAbJqA`Ey@nHoChEg@jCd@pBAjAqApDVh@lBHnAt@lFj@tCrEFhCZ\lEgB~@FrCbDIhCHiCsCcD_AGqDbBi@AUaDeD}EaAxAeF{@cAHqDxEq@lBqALe@s@_CqKFqJYqAuAq@kAj@iAiA_E}@aAmAm@oDb@gNtAsHvC{Gr@mQu@sGqIu[o@kKeAmBwFaCeCaCw@yAaAqFs@aBsH_LuDcCcE{EmImRFkBzQqo@v@eGdDeGFo@hCGvBv@~@~@`CfFxAp@xBk@vCgFf@TbAq@"#),
        .init(name: "Tiburon", day: 12, minutes: 17, line: #"{lefFpzwjV|DgGz@k@VH{@nDaB~AwCdB_EdAkn@^icA}CuGeA{EcF_B[fA}QdDaL`HoMxBcIt@sFvA}Sj@{CbCiElLeJlAaCp@yCFaFm@{DgG}OaHsLQqANcAvAgAbE`@bCk@jDoCzFoGjDoG|BwJ~@eAfD_BnAgB^yAViEp@sBtKaJxJ_OhNkPzBsE|GmU|BcG|EiFfLgHnBmB~Tef@"#),
        .init(name: "Muir Woods Road", day: 12, minutes: 26, line: #"}vafFlzckVe@iD_AoBcCsB{ASkCf@cG{CkIhIyBzEeJtMeEfJsEFsDz@aFjDwHvAeCOaCwB{BFkEmDwH}NoHcGiGoAqA_AmBoC]uAC}FqByHgBmD}C_Ey@mGgGqJ_Aw@_Bi@wFR{@aCq@e@iFFwErGgC~LOLKUPaC_@SgB|Ck@vDmAxAYCp@mBEaB}CiCxBkBNaA_C_FOaAPYnBOE{Bv@a@x@uDkAcA?kCg@w@w@QgBRaEaA?eAn@cBKoAqA}Ae@gBcC[_Aw@j@qAr@GlA_A`D_@vBqB~@yBIeBtAOd@w@ReDg@uAe@dBsCfCuE`AaBz@qBtCwBdFgCrCw@xC{@TgCa@aBf@aArAUdDy@fB~@vCG~@mAlFaB`Bq@pE_@v@sFxEkGXeAzAmAh@iAdDgAtHe@jAiAh@qC`EwJ`JyFrDgD^mCjJqB|@oEnK}AdAcBlCiAl@{ELsBzAn@rAfCbApAzBzF|BbDGj@lB[`CJl@xDjAvCJJp@g@pBDb@rCfAxDfGQxDkAnESfDuClDaAnCLf@hAJExA_Cj@sCjCyApB}B`Bc@dA?n@|@PfHeBtAJD`A_BxBlB`AzCxQvBTjFrC`B@fD~ClCAzCjAlFzD"#),
        .init(name: "Sausalito", day: 10, minutes: 11, line: #"id|eF~`qjVqEpJcDbEqYhPaCb@{CMgIgEyCi@mUfD{DrBwFxIeBbBwB~@wG`@eDjCyAmFqA}BeCTW]]gEe@cB_@}Mf@eCxAkBh@eCgBn@WoA}BWoChAmAhB]zCcA|@}J{@cA}@uAmCoCvJ\T]U{Mr^}@zG_@xPmHtPsCzD}Yb[eDpBkIvCkDpCqJzQye@|q@"#),
        .init(name: "Golden Gate Park", day: 9, minutes: 22, line: #"kqteFt_ijVj@~Iz}@oKhDjg@RpK|D|n@tCpfBVA@\rn@oB~@Zn@dBg@lMr@tVh@nBtAfAnB?dJ{DfIy@tFmC`A?Zf@g@dDkDlCiCfAuAjBWpCIpLHqLVqCtAkBhCgAjDmCZiAF}CvBItGdlEq@VeMM_Ln@"#),
        .init(name: "Twin Peaks", day: 6, minutes: 31, line: #"kqteFt_ijVj@~I`pCo\x@}AnDkBtf@{BrBjFlApKbC~IPpN|FpK~Aj@dBc@`BwDLJdCaDpCqB`AqEpAy@~MzGxXpEnEdCnEChAfB`AnLzBdOh@fGUJ_@Ia@wCeBaDqOoHFoAfC{EA_Aa@o@aAV}BrEiA`FRv@nEvDA|@u@h@gABeCy@aBiCcEiAeBmCwD`Bo@EmBcElBbEn@DvDaBdBlCbEhA`BhCdCx@fACt@i@@}@oEwDSw@lAiFxBkEfAU\t@A~@eCrEGnAdPbIpAlC`@vCt@AzBxHdGhJ~DgGxCjDhEpBnBtD"#),
        .init(name: "Bay Bridge", day: 5, minutes: 16, line: #"kqteFt_ijViMooBkAuWqHkdApMiTrUqCcB}WtB_@bSqXj@H|FxHfAN`AYfFwH`@sCKaD_AeEmE}GivCaaDwFuD}@r@LnAx@l@b@aCl@y@lAR~BlBj@Q^mA{@i@}Br@ThAvAtBkM{NiFwIaT{c@yDuLiBsLgOwnByCes@qAcP"#),
        .init(name: "Point Reyes", day: -2, minutes: 96, line: #"mizfF||ekVa@xIw@Ia@`Cs@pAaDdBkKfDkDdDcSxMcCxD_IvPeBdBgHfDiCdDsAxEsArRNjM_CdHgAtG_DlGy@nEaAdCsDjCaIVqAl@wE`FyC`BsAbDgApAuAT}DYcEdAgB~Ag@~BNfLeAtGC~B\tBvCxGXhDM`Di@pBwWhh@sBxGiApHW`F@tGfEtp@pBrsBo@hLsE`Y{Epj@hEn^xAdQb@~h@p@|DlP~j@hAlAlATzBGlCcA~@Hh@j@^hDxChD`CtGrHMnCz@dBjBb@|A[nDbBrDRzBaBvJi@lAkAx@wOAsBTsLvFgB`Cw@hD{HxFcChEw@~CmHzRg@fOyG|E_Eo@mBVw@v@_AdCgBrIKbHNzAlCjHbAhGFjD[hA}CnBiD\yKpD{FdGwEvBsBB_HoBaCKcEh@yCfBkCvFa@pFNpBjBjH|BnFNlDUh@aDOaEoDmAc@}IYsCv@{GbL{JrHqZwE}EF_CzCwBxEkChKk@lFk@vAgCtCoLrIu@fAyBhIq@fHoCfMSfFp@~F`Kx\XpMbA~E^~@rCrBd@pAkDhSkA~CArA|IrOpE~DpD~SXfGtBxHjAxBlLjMWl@qGxCoBXuDKwA^aE~E}HhGmCzCwJnAaLzFaFfBy@|@{FjLoCpDiCxA{KhCoAtAsApEeA|AsJbEaSdRoCl@wHK{FmDiBbFmF|GaUe[iEgDfAgESqBgE}E_EeC_AsAsBmEgDuNCwAZkB|HiX_@wNc@kEmAgAgOkCuC?cKfAaBQyA_AuBoEo@yBMsBJyBd@{ApJ_NnCuBfH{CjCgKxQqXhC{AdMoBzEuBr@oCYaELeBlFaNnAwHqJiIeAaDuAwJuCmF_GwCyFu@iEcBuHaH{Au@ol@gK}DFaRpDqEg@aFcDkCcFeA_IfAsaAo@uHoAqDiCgDiPkHsEsE|b@qNzDeCdCkCpD{GzFqRpDwGlFoFhNmIrDyEtVcz@~BiFrCqDdEqCfn@uW|OiFx]}UTm@a@sBR{@dPsHtL_InGcGxBiHzCwFtAoEf@aOlEmEhHwLw@{OfAsCpB}Bl@{D_BsLV{GQaB_FkJw@}CcD{DsEoIuCoKuM}T}AaLv@uHq@_Kd@qMz@gHvDsO~@_CjCmCj@gE~@aD|BkErB}AtHoNnAwAtJeC|Dv@sBl@y@bAWpAwCpFAfAh@XhBaC`A^~@aAbAbBrEt@hC{@dCRvBc@fAYtAuAxAdApAqBrD?dDlCv@dDJ|BU~Bx@nBUxD^dAsAtEb@Pn@FfC}Fx@]`AwAxBS|AeCpB}AlBb@TOk@gBEgByA}D`DO`B^lAQbBn@Pa@_@y@BiAvDkFbBrBdAzD~CnD`B\pAWp@vAfAj@GrCf@tDg@uDFsCgAk@q@wAqAVaB]_DoDeA{DcBsBwDjFChA^x@Q`@cBo@mAPaB_@aDNxA|DDfBj@fBUNmBc@qB|A}AdCyBRaAvAy@\gC|Fo@Gc@QpA_E]{ATyDy@oBT_CK}Bk@sCe@o@aD_C}@A_BPmAnB}AcAuAtAgAXwBb@eCSiCz@sEu@cAcB_A`AaA_@cAbB}@TOyAvCqFr@}BpCeAiDw@oIbBmAr@qJtPsB|AoBpDeAzCs@fFwDxEiFxTcAfSr@rIu@lKrBpLzL`StCnKrEnIbDzDv@|C~EjJP`BWzG~ArLm@zDqB|BgArCv@zOiHvLmElEg@`OuAnE{CvFeCxItb@_JnW{JpKsGjBaDtAgMfBkGpEeCdGeApBkAjEiGnE{JdHcHpAwBjDkH~AcQbAkCzKoIfTiU`GcDpEwGpA]bGFpEgBf@sA@iAiCsLNqAp@aArAUlAh@fPfPzBzA`E|@rQ_@eBafBwD{k@QoLl@uI`CiK|Xwj@h@qBLaDYiDwCyG]uBB_CjAeIU_IPiCxAwBfF{A|DXtAUfAqArAcDxCaBvEaFpAm@`IWrDkC`AeCx@oE~CmGfAuG~BeHOkMrAsRrAyEhCeDfHgDdBeB~HwPbCyDbSyMjDeDjKgD`DeBr@qA`@aCv@H`@yI"#),
        .init(name: "Lighthouse road", day: -2, minutes: 38, line: #"u{dgFbbmlVcFhByF?wA^aE~E}HhGmCzCwJnAaLzFaFfBy@|@{FjLoCpDiCxA{KhCoAtAsApEeA|AyIpDaSdRiD~@}@lTFpC|@rCxDxHpIhc@KnAgC`EmCnI}@l@kFjAiJbGsJdD{H|I_OrIgPdRcJrHiCxCaJrEuG~IuKvGqCfF}HdBoC|CyGrLkHhHsE`HuB|A{CrF{G`EsE~EwBrGkEtHsDhD}FxCh@fDmBnCg@u@a@CuAlCjA~Bh@pEi@qEkA_CtAmC`@Bf@t@lBoCi@gDkJfIoCfF_DpCkAlD}IhEgHfM{AfBi@fEq@rAyDfB{BfC_HbFoDhEs@rB[zIh@tMx@nG`AzCHbDp@lEJ`Gu@jFzAxCb@|CbArCNxCwB|N_FzHqBrHmC`Qb@xEzAdD|B|KDvCiAbDGlAtA`Gn@nO`@`B|GzGvF`DzAxDjBzBhTzNtF`IhHfE~BpEtAxF|@hBdCzClCxB|DfBbCpC|BnGhEzGz@lCL~B_@zFl@zBj@pFnArEn@lJ~AtHu@dKz@bIgB~FT~J[zBsBlEoCdKoKlQQ~Cj@bBfBvAx@rAlSzo@|MnNvJnMz@~D~@pP|AfFvJxI~XnPdBf@vGX`C`AvQhTrWzTtEdLbCzBfBVjIWbG}CzAUbAn@p@vEb@t@rAd@jFD~HxA`A~@|BtF~At@pHmBxK~BrDZxd@kInCGpAd@fAdBlArHE~@eApBJlBl@ZnLj@lBv@jCrBkDzG}StPaJbPq@`BIzBb@nBpAtA"#),
        .init(name: "Tomales Point", day: -3, minutes: 19, line: #"}hjgFluplVaUe[sD{Cw@KuY`RmEpFgE|@g@dCv@hGi@`Bi_@lSs`@~JgEfCy@|A}@lFkAvAIlAlDtLn@vJrDxFP|@aEjMoAz@}@zAsAf@Gr@h@fCq@pBwC`C_CtDcGbDkBHgCeCqADi@^k@tBs@nI{@jDoBdBqC|EaGhDg@|EmAlBwDlCiEg@}@Pk@fA@tBS~@qD`CeBnE_ADqB{AuISyD_AsA`@}@dBGdAvAvE^nEeAfSk@vAac@nc@{D|EiGnBme@fUgBJaD[aCh@kAhB}C`MwHnQcKvRcKhMiFbJkBlAmLlAwG|C{Ly@mC~@{@nAwBzHsJjSmAtK"#),
        .init(name: "Ocean Beach", day: -5, minutes: 33, line: #"kqteFt_ijVj@~Iz}@oKhDjg@RpK|D|n@nKzqGI~LaBha@p@nSxBhG\dGn@x@xCu@tGwHjCy@dIg@bJBrc@wDlNFd@]?{AppD}UBmD\C?~@?eQ\iF~@cEdDsI`AyGl@y@jDfCdP|PlEbD|DbBnMlDhETzG_BhNsK~Bk@lIU~Ba@pJeGrCgAn\gAbV`AfEOlPiF`Z{LMwDcAsFeCeKmNos@w@h@{JA{EdAqEZsA[cA|CGlC}AH"#),
        .init(name: "San Rafael", day: -6, minutes: 41, line: #"ytqfFvqwjVlEl@jAhCnLhBr@f@y@j@mF{@Q]aWmGuR}FqNwG{McOoFiCkFKyj@lGeDfBqBdC}Xhl@sHhLaCvBsBz@sFy@wAnR{IwA_AtM{@hEiCqEpC{Z{R}CeGTsHpAyUzJiFvCuGxFkFpGuAjB?`AsCeBeAPiEzHwL`LedApq@eKdFwFCO_@}Ap@|Aq@N^vFBdKeFddAqq@vLaLhE{HdAQrCdBC{@dA{A~FgHfFuEfF_DrRuI`J_ClJi@|b@pHoBlY}B~h@nArH]tHsMxg@eHnf@_BhRS`Gt@bKS`a@QxAeDpK{BnBkFxBiCvBaRz]oP|]oAxDwBbLiCb@_De@}NsEkCcB_B?gC~@eNTkR_C_DcAkJmFeDIkFr@mEbB{MbJw@lA}A`FqIjKaBrEoBfJyCjEwEzCcFz@uDg@mCcCqCEoCzCoGbPcAd@yCCkEf@{@z@[dHnAxGzB`B{BaBoAyGl@kI`Fy@lD?bAe@nGcPnC{CpCDlCbCtDf@bF{@vE{CxCkEnBgJ`BsEpIkK|AaFv@mAzMcJlEcBjFs@dDHjJlF~CbAjR~BdNUfC_A~A?jCbB|NrE~Cd@hCc@j@bH?zW_BrQ}@rRs@tCmBdB_NrEkDdDcSxMcCxD_IvPeBdB}FfCsCtC}AtDe@~CiAtQ\pHGjB_CdHgAtG_DlGy@nEaAdCsDjCaIVqAl@wE`FyC`BsAbDgApAuAT}DYgFzAyAvBQhCT~HkAdIC~B\tBvCxGXhDM`Di@pB}Xvj@aChKm@tIPnLvDzk@dB`fBsQ^aE}@{B{AgPgPmAi@sATq@`AOpAhCrLAhAg@rAqEfBcGGqA\qEvGaGbDgThU{KnIcAjC_BbQkDjHqAvBeHbHoEzJkEhGqBjAeGdAqEdCgBjGuAfMkB`DqKrGoWzJub@~IyTrOePrHUl@`@tBIn@gEhC"#),
        .init(name: "Novato", day: -8, minutes: 18, line: #"uxwfFv`zjViCqEpC{Z{R}CyH^cJpB_ZhNil@bj@qtAb~@eInD}IfAoW@gEY_k@{Oae@iGoi@wC_QgBaQtAiEMqFaBs_@iUgOwFiKmBmSuAsG@gH~@iGpBuF~Caf@`a@{WxHy\bO{EzCcaBnfBgHpF}FhCwG`BkIj@}Ro@eJNcLrE{Ch`@B~DsD]"#),
        .init(name: "Richmond Bridge", day: -9, minutes: 17, line: #"ytqfFvqwjVlEl@jAhCnLhBr@f@y@j@mF{@Q]}WyGq@cAiAyFsGeOKsCz@gDrGaIjAkCf@{FJcLT_Bn@mAbD{Az@cAt@kC`@_EYoC_AqBmAeA{D}AiB}BkB{HwFeKc@sDAmDj@eE~DuIt@uD`@{HOoLf@eGxAoFdFqKlAwEdJ_{@n[a{AnD{Xj@_LlPibGQgV}@i@mBzA`GcHh@yBOqIcB_NVmKfAoFjNka@nGgZzDuMlA_IP}Hn`@OvBi@lCeC~Ne^lCuCnJ}G"#),
        .init(name: "To the airport", day: -11, minutes: 22, line: #"}~neFp|djVOeGjiBcI]_p@eBoJNkEt@qBj@_@pJz@nHbB~DpBpJdH|EjBxH~@bIWfI_Ch`@cRhYqJj^kKn`@eIvE}BhLqIfHmC`qBoXfKY`An@XjB"#),
        .init(name: "Mission", day: -12, minutes: 24, line: #"}~neFp|djViDswA`Oo@RhBhC~@xDnCtCz@`CD|B_@tBeAnHoJvD_CzCg@pNo@fGBfl@~LxCxAtMhJlFzAjF`@rGo@nF}BrADt@dAL|@dDcClLyFBPCQmLxFyCnEr@pEpD~GMT|JnVhBbI^fGAjMjBfTX`I]fI}B|SHnLxDnVlCjMvErQjF|NvC~EfEvEnF`EdGtCxJzBf\zBdHfCtCbChGvHzFtJbBdFxDnFtNkRuC_MfImD"#),
        .init(name: "Work, the long way", day: -14, minutes: 27, line: #"kqteFt_ijVj@~Ix}@_LiAyGwAaTuAcTVEa@cIuBs\NuC|A{B`@cBg@}Id~@{KrUgF|BeArH\zUkANdGgJ{wDbg@mBHdDpAG"#),
        .init(name: "Bolinas", day: -15, minutes: 6, line: #"qbpfFni{kVoCfLp@VrFkAfEyBjEsAlFiE|GaEzHoBdJsA`H_E|I_HvHwDfBQp@RjDdHrCkB~QiD~Q_FjLqIhBmDfB}FJyA"#),
    ]
}
#endif
