import XCTest
import StoreKitTest

final class ShotGuideUITests:XCTestCase {
    private func confirmArea(_ app:XCUIApplication) {
        let confirm = app.buttons["confirmBox"]
        XCTAssertTrue(confirm.waitForExistence(timeout:4))
        confirm.tap()
    }

    func testBoxEditing() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launchArguments = ["-introComplete","YES","-tourDone","YES","-language","th","-guide","Thirds","-smart","YES"]
        app.launch()
        let finder = app.descendants(matching:.any)["viewfinder"].firstMatch
        XCTAssertTrue(finder.waitForExistence(timeout:6))
        let point = finder.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.5))
        point.press(forDuration:0.65)
        XCTAssertTrue(app.buttons["cancelBox"].waitForExistence(timeout:3))
        XCTAssertFalse(app.buttons["clearSubject"].exists)
        app.buttons["cancelBox"].tap()
        XCTAssertFalse(app.buttons["clearSubject"].exists)
        point.press(forDuration:0.65)
        let corner = app.descendants(matching:.any)["boxCorner-3"].firstMatch
        let box = app.descendants(matching:.any)["boxBody"].firstMatch
        XCTAssertTrue(corner.waitForExistence(timeout:3))
        let before = box.frame
        let start = corner.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.5))
        start.press(forDuration:0.1,thenDragTo:start.withOffset(CGVector(dx:41,dy:33)))
        XCTAssertGreaterThan(box.frame.width,before.width+15)
        let mid = box.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.5))
        mid.press(forDuration:0.1,thenDragTo:mid.withOffset(CGVector(dx:-40,dy:-46)))
        XCTAssertLessThan(box.frame.minX,before.minX-15)
        let capture = XCTAttachment(screenshot:app.screenshot())
        capture.name = "SubjectBox"; capture.lifetime = .keepAlways; add(capture)
        confirmArea(app)
        XCTAssertTrue(app.buttons["clearSubject"].waitForExistence(timeout:4))
        XCTAssertFalse(box.exists)
        XCTAssertFalse(corner.exists)
        XCTAssertFalse(app.buttons["confirmBox"].exists)
    }

    private func toggleAuto(_ app:XCUIApplication) {
        app.buttons["Camera controls"].tap()
        let control = app.switches["autoCapture"].firstMatch
        XCTAssertTrue(control.waitForExistence(timeout:4))
        control.coordinate(withNormalizedOffset:CGVector(dx:0.92,dy:0.5)).tap()
        app.buttons["Done"].tap()
    }
    func testWeightedCapture() {
        XCUIDevice.shared.orientation = .portrait
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-guide","Thirds","-smart","YES","-tips","NO"]
        app.launchArguments += ["-introComplete","YES","-tourDone","YES","-language","th"]
        app.launch()
        let plus = app.buttons["addSubject"]
        let auto = app.descendants(matching:.any)["autoStatus"].firstMatch
        let last = app.buttons["lastPhoto"]
        func place(_ x:CGFloat,_ y:CGFloat) {
            app.descendants(matching:.any)["viewfinder"].firstMatch.coordinate(withNormalizedOffset:CGVector(dx:x,dy:y)).press(forDuration:0.65)
            confirmArea(app)
        }
        XCTAssertTrue(app.buttons["Camera controls"].waitForExistence(timeout:6))
        place(1.0/3,1.0/3)
        XCTAssertTrue(plus.waitForExistence(timeout:4))
        plus.tap()
        place(0.83,0.45)
        XCTAssertTrue(app.buttons["subjectScore-2"].waitForExistence(timeout:5))
        toggleAuto(app)
        sleep(2)
        XCTAssertFalse(last.exists)
        toggleAuto(app)
        app.buttons["subjectScore-2"].press(forDuration:0.8)
        app.buttons["removeSubject"].tap()
        XCTAssertTrue(plus.waitForExistence(timeout:3))
        plus.tap()
        place(2.0/3,2.0/3)
        XCTAssertTrue(app.buttons["subjectScore-2"].waitForExistence(timeout:4))
        plus.tap()
        place(2.0/3,1.0/3)
        XCTAssertTrue(app.buttons["subjectScore-3"].waitForExistence(timeout:4))
        toggleAuto(app)
        XCTAssertTrue(last.waitForExistence(timeout:5))
        toggleAuto(app)
        XCTAssertFalse(auto.exists)
    }

    func testMultipleSubjects() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-guide","Thirds","-smart","YES","-tips","NO"]
        app.launchArguments += ["-introComplete","YES","-tourDone","YES","-language","th"]
        app.launch()
        let plus = app.buttons["addSubject"]
        let second = app.buttons["subjectScore-2"]
        let third = app.buttons["subjectScore-3"]
        func place(_ x:CGFloat,_ y:CGFloat) {
            app.coordinate(withNormalizedOffset:CGVector(dx:x,dy:y)).press(forDuration:0.65)
            confirmArea(app)
        }
        XCTAssertTrue(app.buttons["guide-Thirds"].waitForExistence(timeout:6))
        place(0.26,0.54)
        XCTAssertTrue(plus.waitForExistence(timeout:4))
        plus.tap()
        place(0.73,0.30)
        XCTAssertTrue(second.waitForExistence(timeout:5))
        plus.tap()
        place(0.72,0.51)
        XCTAssertTrue(third.waitForExistence(timeout:5))
        XCTAssertFalse(plus.exists)
        let before = second.value as? String
        third.tap()
        sleep(2)
        let image = XCTAttachment(screenshot:XCUIScreen.main.screenshot())
        image.name = "Three subjects"
        image.lifetime = .keepAlways
        add(image)
        let point = app.descendants(matching:.any)["subject-2"].firstMatch
        XCTAssertTrue(point.exists)
        point.press(forDuration:0.8)
        sleep(1)
        XCTAssertEqual(app.buttons["subjectScore-1"].value as? String,before)
        XCTAssertTrue(third.exists)
        app.buttons["subjectScore-3"].press(forDuration:0.8)
        app.buttons["removeSubject"].tap()
        XCTAssertTrue(plus.waitForExistence(timeout:3))
        XCTAssertFalse(third.exists)
        app.buttons["clearSubject"].tap()
        XCTAssertTrue(second.waitForNonExistence(timeout:3))
    }

    func testAutoCapture() {
        XCUIDevice.shared.orientation = .portrait
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-guide","Center","-smart","YES","-tips","NO"]
        app.launchArguments += ["-introComplete","YES","-tourDone","YES","-language","th"]
        app.launch()
        let button = app.descendants(matching:.any)["autoStatus"].firstMatch
        XCTAssertTrue(app.buttons["Camera controls"].waitForExistence(timeout:6))
        XCTAssertFalse(button.exists)
        XCTAssertFalse(app.switches["autoCapture"].exists)
        toggleAuto(app)
        XCTAssertTrue(button.waitForExistence(timeout:3))
        func select(_ x:CGFloat,_ y:CGFloat) {
            app.descendants(matching:.any)["viewfinder"].firstMatch.coordinate(withNormalizedOffset:CGVector(dx:x,dy:y)).press(forDuration:0.65)
            confirmArea(app)
        }
        select(0.22,0.32)
        sleep(1)
        XCTAssertFalse(app.buttons["lastPhoto"].exists)
        select(0.5,0.5)
        XCTAssertTrue(app.buttons["lastPhoto"].waitForExistence(timeout:4))
        let twoShots = XCTNSPredicateExpectation(predicate:NSPredicate(format:"value == %@", "เปิด · 2"),object:button)
        XCTAssertEqual(XCTWaiter.wait(for:[twoShots],timeout:4),.completed)
        select(0.23,0.35)
        sleep(3)
        XCTAssertEqual(button.value as? String,"เปิด · 2")
        toggleAuto(app)
        XCTAssertFalse(button.exists)
        select(0.5,0.5)
        sleep(2)
        XCTAssertFalse(button.exists)
    }

    func testIndependentFreeTargets() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-introComplete","YES","-tourDone","YES","-language","en","-smart","YES","-ratio","4:3"]
        app.launchEnvironment["SG_INITIAL_GUIDE"] = "Thirds"
        app.launch()
        let finder = app.descendants(matching:.any)["viewfinder"].firstMatch
        XCTAssertTrue(finder.waitForExistence(timeout:6))
        finder.coordinate(withNormalizedOffset:CGVector(dx:1.0/3,dy:1.0/3)).press(forDuration:0.65)
        confirmArea(app)
        XCTAssertTrue(app.buttons["addSubject"].waitForExistence(timeout:5))
        app.buttons["addSubject"].tap()
        finder.coordinate(withNormalizedOffset:CGVector(dx:0.81,dy:0.55)).press(forDuration:0.65)
        confirmArea(app)
        XCTAssertTrue(app.buttons["subjectScore-2"].waitForExistence(timeout:5))
        XCTAssertGreaterThanOrEqual(Int(app.buttons["subjectScore-1"].value as? String ?? "") ?? -1,95)
        XCTAssertLessThan(Int(app.buttons["subjectScore-2"].value as? String ?? "") ?? 100,95)
        XCTAssertFalse(app.buttons["suggestion"].exists)
        XCTAssertFalse(app.buttons["proSuggestion"].exists)
        let shot = XCTAttachment(screenshot:XCUIScreen.main.screenshot())
        shot.name = "TwoTargets"; shot.lifetime = .keepAlways; add(shot)
    }

    func testManualSubject() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-smart","YES","-tips","NO"]
        app.launchEnvironment["SG_INITIAL_GUIDE"] = "Thirds"
        app.launchArguments += ["-introComplete","YES","-tourDone","YES","-language","th"]
        app.launch()
        let hint = app.staticTexts["placementHint"]
        XCTAssertTrue(hint.waitForExistence(timeout:6))
        XCTAssertEqual(hint.label,"กดค้างที่วัตถุเพื่อปรับกรอบ")
        XCTAssertFalse(app.buttons["proSuggestion"].exists)
        let spot = app.coordinate(withNormalizedOffset:CGVector(dx:0.25,dy:0.48))
        spot.tap()
        XCTAssertTrue(app.descendants(matching:.any)["focusMarker"].firstMatch.waitForExistence(timeout:1))
        XCTAssertTrue(hint.exists)
        XCTAssertFalse(app.buttons["clearSubject"].exists)
        spot.press(forDuration:0.65)
        confirmArea(app)
        XCTAssertTrue(app.buttons["clearSubject"].waitForExistence(timeout:5))
        XCTAssertFalse(app.buttons["suggestion"].exists)
        XCTAssertFalse(app.buttons["proSuggestion"].exists)
        XCTAssertFalse(hint.exists)
        spot.tap()
        XCTAssertTrue(app.buttons["clearSubject"].exists)
        app.buttons["guide-Center"].tap()
        XCTAssertTrue(app.buttons["guide-Center"].isSelected)
        let pending = app.descendants(matching:.any)["targetPending"].firstMatch
        let aligned = app.descendants(matching:.any)["targetAligned"].firstMatch
        XCTAssertTrue(pending.waitForExistence(timeout:4))
        let finder = app.descendants(matching:.any)["viewfinder"].firstMatch
        finder.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.5)).press(forDuration:0.65)
        confirmArea(app)
        XCTAssertTrue(aligned.waitForExistence(timeout:4))
        XCTAssertFalse(app.buttons["suggestion"].exists)
        XCTAssertFalse(app.buttons["proSuggestion"].exists)
        let shot = XCTAttachment(screenshot:XCUIScreen.main.screenshot())
        shot.name = "FreeAligned"; shot.lifetime = .keepAlways; add(shot)
        app.buttons["clearSubject"].tap()
        XCTAssertTrue(aligned.waitForNonExistence(timeout:4))
        XCTAssertFalse(app.buttons["clearSubject"].exists)
    }
    func testLandscape() {
        continueAfterFailure = false
        let device = XCUIDevice.shared
        device.orientation = .portrait
        defer { device.orientation = .portrait }
        let app = XCUIApplication()
        app.launchArguments = ["-guide","Thirds","-ratio","4:3","-smart","YES","-tips","NO"]
        app.launchArguments += ["-introComplete","YES","-tourDone","YES","-language","th"]
        app.launch()
        XCTAssertTrue(app.buttons["shutter"].waitForExistence(timeout:6))
        for orientation in [UIDeviceOrientation.landscapeLeft,.landscapeRight] {
            device.orientation = orientation
            sleep(2)
            let shutter = app.buttons["shutter"]
            XCTAssertGreaterThan(app.frame.width,app.frame.height)
            let pic = XCTAttachment(screenshot:XCUIScreen.main.screenshot())
            pic.name = orientation == .landscapeLeft ? "Left" : "Right"
            pic.lifetime = .keepAlways
            add(pic)
            XCTAssertGreaterThan(shutter.frame.midX,app.frame.width*0.75)
            app.coordinate(withNormalizedOffset:CGVector(dx:0.48,dy:0.48)).press(forDuration:0.65)
            confirmArea(app)
            XCTAssertTrue(app.buttons["clearSubject"].waitForExistence(timeout:5))
            shutter.tap()
            XCTAssertTrue(app.buttons["lastPhoto"].waitForExistence(timeout:5))
            sleep(1)
        }
        device.orientation = .portrait
        sleep(2)
        XCTAssertLessThan(app.frame.width,app.frame.height)
        XCTAssertTrue(app.buttons["shutter"].isHittable)
    }

    #if DEBUG
    func testDebugProSwitch() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-introComplete","YES","-tourDone","YES","-language","en"]
        app.launch()
        app.buttons["tab-Settings"].tap()
        let toggle = app.switches["debugPro"].firstMatch
        XCTAssertTrue(toggle.waitForExistence(timeout:5))
        let knob = toggle.coordinate(withNormalizedOffset:CGVector(dx:0.93,dy:0.5))
        knob.tap()
        XCTAssertTrue(app.buttons["resetDebugPro"].waitForExistence(timeout:4))
        XCTAssertFalse(app.buttons["showPro"].exists)
        app.buttons["tab-Camera"].tap()
        XCTAssertTrue(app.staticTexts["Shot Guide Pro"].waitForExistence(timeout:4))
        app.buttons["tab-Settings"].tap()
        knob.tap()
        XCTAssertTrue(app.buttons["showPro"].waitForExistence(timeout:4))
        app.buttons["resetDebugPro"].tap()
        XCTAssertFalse(app.buttons["resetDebugPro"].exists)
        app.buttons["tab-Camera"].tap()
        XCTAssertTrue(app.staticTexts["ShotGuide"].waitForExistence(timeout:4))
    }
    #endif

    func testKeywordSearch() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-introComplete","YES","-tourDone","YES","-language","th"]
        app.launch()
        app.buttons["tab-Guide Item"].tap()
        let search = app.textFields["guideSearch"]
        search.tap()
        search.typeText("PUPPY retriever")
        XCTAssertTrue(app.buttons["item-Center"].waitForExistence(timeout:4))
        XCTAssertFalse(app.buttons["item-Thirds"].exists)
        XCTAssertFalse(app.staticTexts["puppy"].exists)
    }

    func testGoldenSearch() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-introComplete","YES","-tourDone","YES","-language","en","-guide","Thirds"]
        app.launch()
        app.buttons["tab-Guide Item"].tap()
        let search = app.textFields["guideSearch"]
        search.tap()
        search.typeText("Golden ratio")
        let heart = app.buttons["favorite-Spiral"]
        XCTAssertTrue(app.buttons["item-Spiral"].waitForExistence(timeout:4))
        XCTAssertFalse(heart.exists)
        let locked = XCTAttachment(screenshot:app.screenshot())
        locked.name = "LockedGuide"
        locked.lifetime = .keepAlways
        add(locked)
        app.buttons["item-Spiral"].tap()
        XCTAssertTrue(app.staticTexts["proGuideCount"].waitForExistence(timeout:5))
        app.buttons["continueFree"].tap()
        app.buttons["tab-Camera"].tap()
        XCTAssertTrue(app.buttons["guide-Thirds"].isSelected)
        XCTAssertFalse(app.buttons["guide-Spiral"].exists)
        app.buttons["tab-Settings"].tap()
        let toggle = app.switches["debugPro"].firstMatch
        toggle.coordinate(withNormalizedOffset:CGVector(dx:0.93,dy:0.5)).tap()
        app.buttons["tab-Guide Item"].tap()
        XCTAssertTrue(heart.waitForExistence(timeout:4))
        if !heart.isSelected { heart.tap() }
        XCTAssertTrue(heart.isSelected)
        let unlocked = XCTAttachment(screenshot:app.screenshot())
        unlocked.name = "UnlockedGuide"
        unlocked.lifetime = .keepAlways
        add(unlocked)
        app.buttons["item-Spiral"].tap()
        let selected = app.buttons["guide-Spiral"]
        XCTAssertTrue(selected.waitForExistence(timeout:5))
        XCTAssertTrue(selected.isSelected)
        let shot = XCTAttachment(screenshot:app.screenshot())
        shot.name = "GoldenOverlay"
        shot.lifetime = .keepAlways
        add(shot)
        app.buttons["tab-Settings"].tap()
        toggle.coordinate(withNormalizedOffset:CGVector(dx:0.93,dy:0.5)).tap()
        app.buttons["tab-Camera"].tap()
        XCTAssertTrue(app.buttons["guide-Thirds"].isSelected)
        XCTAssertFalse(app.buttons["guide-Spiral"].exists)
        app.buttons["tab-Guide Item"].tap()
        XCTAssertFalse(heart.exists)
        app.buttons["favorites"].tap()
        XCTAssertFalse(app.buttons["item-Spiral"].exists)
        app.buttons["tab-Settings"].tap()
        toggle.coordinate(withNormalizedOffset:CGVector(dx:0.93,dy:0.5)).tap()
        app.buttons["tab-Guide Item"].tap()
        XCTAssertTrue(heart.waitForExistence(timeout:4))
        XCTAssertTrue(heart.isSelected)
        heart.tap()
    }

    func testProGates() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-introComplete","YES","-tourDone","YES","-language","th","-smart","YES","-guide","Thirds"]
        app.launch()
        for id in ["Filters","sceneReview"] {
            XCTAssertTrue(app.buttons[id].waitForExistence(timeout:6))
            app.buttons[id].tap()
            XCTAssertTrue(app.buttons["restorePro"].waitForExistence(timeout:6))
            XCTAssertFalse(app.buttons["useAdvice"].exists)
            XCTAssertFalse(app.switches["autoFilter"].exists)
            app.buttons["continueFree"].tap()
        }
        app.buttons["tab-Settings"].tap()
        app.buttons["showPro"].tap()
        XCTAssertTrue(app.buttons["continueFree"].waitForExistence(timeout:5))
    }

    func testCameraWorkflow() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments += ["-introComplete","YES","-tourDone","YES","-language","th"]
        app.launch()
        func tap(_ id:String) {
            let element = app.buttons[id]
            XCTAssertTrue(element.waitForExistence(timeout:5),id)
            element.tap()
        }
        tap("tab-Guide Item")
        if !app.buttons["favorite-Diagonal"].isSelected { tap("favorite-Diagonal") }
        tap("favorites")
        tap("item-Diagonal")
        XCTAssertTrue(app.buttons["guide-Diagonal"].isSelected)
        tap("Camera controls")
        tap("Reset controls")
        tap("Done")
        tap("shutter")
        XCTAssertTrue(app.buttons["lastPhoto"].waitForExistence(timeout:8))
        tap("lastPhoto")
        tap("Done")
        tap("tab-Settings")
        XCTAssertTrue(app.navigationBars["ตั้งค่า"].waitForExistence(timeout:4))
        app.swipeUp()
        app.swipeUp()
        let themes = XCTAttachment(screenshot:XCUIScreen.main.screenshot())
        themes.name = "Themes"
        themes.lifetime = .keepAlways
        add(themes)
        tap("theme-Lagoon")
        tap("theme-Amber")
        tap("tab-Guide Item")
        tap("favorite-Diagonal")
        tap("favorites")
        tap("item-Thirds")
        XCTAssertTrue(app.buttons["guide-Thirds"].isSelected)
    }
    func testExposureButtons() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-introComplete","YES","-tourDone","YES","-language","en","-smart","YES","-guide","Thirds"]
        app.launch()
        let ev = app.buttons["exposureToggle"]
        XCTAssertTrue(ev.waitForExistence(timeout:6))
        XCTAssertFalse(app.buttons["portraitMode"].exists)
        XCTAssertFalse(app.buttons["evPlus"].exists)
        let score = app.descendants(matching:.any)["alignmentScore"].firstMatch
        XCTAssertLessThan(score.frame.midX,ev.frame.midX)
        ev.tap()
        app.buttons["evPlus"].tap()
        XCTAssertEqual(ev.value as? String,"+0.3")
        app.buttons["evMinus"].tap()
        XCTAssertEqual(ev.value as? String,"+0.0")
        defer { XCUIDevice.shared.orientation = .portrait }
        XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssertTrue(app.buttons["evPlus"].isHittable)
        ev.tap()
        XCTAssertFalse(app.buttons["evMinus"].exists)
    }

    func testThaiCameraTour() {
        continueAfterFailure = false
        let app = XCUIApplication()
        let device = XCUIDevice.shared
        defer { device.orientation = .portrait }
        app.launchEnvironment["SG_FIRST_RUN"] = "1"
        app.launch()
        app.buttons["intro-th"].tap()
        app.buttons["introOpen"].tap()
        app.buttons["continueFree"].tap()
        let next = app.buttons["tourNext"]
        for step in 0..<4 {
            if step == 1 { device.orientation = .landscapeLeft }
            if step == 3 { device.orientation = .portrait }
            if step == 1 || step == 3 { sleep(1) }
            XCTAssertTrue(app.staticTexts["tourStep-\(step)"].waitForExistence(timeout:4))
            let shutter = app.buttons["shutter"]
            XCTAssertFalse(shutter.exists && shutter.isEnabled && shutter.isHittable)
            XCTAssertEqual(next.label,step == 3 ? "เริ่มถ่ายภาพ" : "ถัดไป")
            XCTAssertGreaterThanOrEqual(next.frame.height,44)
            XCTAssertTrue(next.isHittable)
            let shot = XCTAttachment(screenshot:XCUIScreen.main.screenshot())
            shot.name = "ThaiTour-\(step)"
            shot.lifetime = .keepAlways
            add(shot)
            next.tap()
        }
        XCTAssertTrue(next.waitForNonExistence(timeout:3))
        XCTAssertTrue(app.buttons["shutter"].waitForExistence(timeout:5))
        app.buttons["tab-Settings"].tap()
        app.buttons["repeatTour"].tap()
        XCTAssertTrue(app.staticTexts["tourStep-0"].waitForExistence(timeout:4))
        app.buttons["skipTour"].tap()
        XCTAssertTrue(app.buttons["shutter"].waitForExistence(timeout:4))
        app.terminate()
        app.launchEnvironment = [:]
        app.launch()
        XCTAssertTrue(app.buttons["shutter"].waitForExistence(timeout:5))
        XCTAssertFalse(next.exists)
    }

    func testWelcomeAndAdvice() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["SG_FIRST_RUN"] = "1"
        app.launchArguments = ["-guide","Thirds","-smart","YES","-automaticLook","NO","-ratio","4:3"]
        app.launch()
        func shot(_ name:String) {
            let a = XCTAttachment(screenshot:XCUIScreen.main.screenshot())
            a.name = name; a.lifetime = .keepAlways; add(a)
        }
        func press(_ id:String) {
            let b = app.buttons[id]
            XCTAssertTrue(b.waitForExistence(timeout:8),id)
            b.tap()
        }
        press("intro-en")
        sleep(1)
        shot("Welcome")
        press("introOpen")
        XCTAssertTrue(app.buttons["continueFree"].waitForExistence(timeout:6))
        _ = app.buttons["buyPro"].waitForExistence(timeout:5)
        shot("ProOffer")
        press("continueFree")
        shot("Tour")
        for step in 0..<4 {
            XCTAssertTrue(app.staticTexts["tourStep-\(step)"].waitForExistence(timeout:3))
            XCTAssertTrue(app.buttons["tourNext"].isHittable)
            press("tourNext")
        }
        XCTAssertTrue(app.buttons["tourNext"].waitForNonExistence(timeout:3))
        let pt = app.coordinate(withNormalizedOffset:CGVector(dx:0.46,dy:0.47))
        pt.press(forDuration:0.65)
        confirmArea(app)
        XCTAssertTrue(app.buttons["clearSubject"].waitForExistence(timeout:6))
        XCTAssertFalse(app.buttons["suggestion"].exists)
        XCTAssertFalse(app.buttons["proSuggestion"].exists)
        sleep(3)
        shot("FreeCamera")
        press("tab-Settings")
        XCTAssertTrue(app.buttons["restorePurchases"].waitForExistence(timeout:4))
        app.terminate()
        app.launchEnvironment = [:]
        app.launch()
        XCTAssertTrue(app.buttons["shutter"].waitForExistence(timeout:6))
        XCTAssertFalse(app.buttons["continueFree"].exists)
    }
    func testWideFormats() {
        continueAfterFailure = false
        let device = XCUIDevice.shared
        defer { device.orientation = .portrait }
        for ratio in ["16:9","1:1"] {
            let app = XCUIApplication()
            app.launchArguments = ["-introComplete","YES","-tourDone","YES","-language","en","-ratio",ratio,"-guide","Thirds","-tips","YES","-smart","YES"]
            app.launch()
            device.orientation = .landscapeRight
            sleep(2)
            let shutter = app.buttons["shutter"]
            XCTAssertTrue(shutter.isHittable)
            XCTAssertTrue(app.buttons["sceneReview"].isHittable)
            app.coordinate(withNormalizedOffset:CGVector(dx:0.46,dy:0.46)).press(forDuration:0.65)
            confirmArea(app)
            XCTAssertTrue(app.buttons["clearSubject"].waitForExistence(timeout:5))
            let a = XCTAttachment(screenshot:XCUIScreen.main.screenshot())
            a.name = "Wide"+ratio; a.lifetime = .keepAlways; add(a)
            shutter.tap()
            XCTAssertTrue(app.buttons["lastPhoto"].waitForExistence(timeout:6))
            sleep(1)
            app.terminate()
        }
    }

    #if targetEnvironment(simulator)
    func testNoFillCollapsesBanner() {
        let app = XCUIApplication()
        app.launchArguments = ["-introComplete","YES","-tourDone","YES","-language","en"]
        app.launchEnvironment["SG_NO_FILL"] = "1"
        app.launch()
        let camera = app.buttons["tab-Camera"]
        XCTAssertTrue(camera.waitForExistence(timeout:6))
        sleep(3)
        XCTAssertLessThan(app.frame.maxY - camera.frame.maxY,55)
        XCTAssertFalse(app.descendants(matching:.any)["loadedAdBanner"].firstMatch.exists)
        let shot = XCTAttachment(screenshot:XCUIScreen.main.screenshot())
        shot.name = "NoFill"; shot.lifetime = .keepAlways; add(shot)
    }

    func testLocalPro() throws {
        continueAfterFailure = false
        let session = try SKTestSession(configurationFileNamed:"ShotGuidePro")
        session.disableDialogs = true
        session.clearTransactions()
        defer { session.clearTransactions(); session.resetToDefaultState() }
        let app = XCUIApplication()
        app.launchEnvironment["SG_FIRST_RUN"] = "1"
        app.launchArguments = ["-smart","YES","-guide","Thirds"]
        app.launch()
        app.buttons["intro-en"].tap()
        app.buttons["introOpen"].tap()
        let buy = app.buttons["buyPro"]
        XCTAssertTrue(buy.waitForExistence(timeout:8))
        XCTAssertTrue(buy.label.contains("9.99"))
        sleep(1)
        let a = XCTAttachment(screenshot:XCUIScreen.main.screenshot())
        a.name = "ProPrice"; a.lifetime = .keepAlways; add(a)
        buy.tap()
        XCTAssertTrue(buy.waitForNonExistence(timeout:10))
        app.buttons["skipTour"].tap()
        XCTAssertTrue(app.buttons["skipTour"].waitForNonExistence(timeout:4))
        XCTAssertFalse(app.buttons["proSuggestion"].exists)
        XCTAssertLessThan(app.frame.maxY - app.buttons["tab-Camera"].frame.maxY,55)
        app.buttons["Filters"].tap()
        XCTAssertTrue(app.switches["autoFilter"].firstMatch.waitForExistence(timeout:5))
        app.buttons["Done"].tap()
        app.coordinate(withNormalizedOffset:CGVector(dx:0.44,dy:0.43)).press(forDuration:0.65)
        confirmArea(app)
        let suggestion = app.buttons["suggestion"]
        XCTAssertTrue(suggestion.waitForExistence(timeout:12))
        XCTAssertFalse(suggestion.label.contains("Selected subject"))
        XCTAssertFalse(app.descendants(matching:.any)["subjectProgress"].exists)
        let liveText = suggestion.label
        let review = app.buttons["sceneReview"]
        let title = app.descendants(matching:.any)["reviewSubject"].firstMatch
        let guide = app.staticTexts["reviewGuide"]
        review.tap()
        XCTAssertTrue(app.buttons["cancelBox"].waitForExistence(timeout:3))
        XCTAssertFalse(app.buttons["useAdvice"].exists)
        app.buttons["cancelBox"].tap()
        XCTAssertTrue(suggestion.waitForExistence(timeout:3))
        XCTAssertEqual(suggestion.label,liveText)
        review.tap()
        confirmArea(app)
        XCTAssertTrue(app.buttons["useAdvice"].waitForExistence(timeout:12))
        XCTAssertFalse(app.descendants(matching:.any)["subjectProgress"].exists)
        XCTAssertTrue(liveText.contains(guide.label),liveText)
        let best = guide.label
        let alternatives = ["rank-1","rank-2","rank-3"].map { app.buttons[$0] }
        for option in alternatives { XCTAssertTrue(option.exists) }
        let shot = XCTAttachment(screenshot:app.screenshot())
        shot.name = "RankedAdvice"; shot.lifetime = .keepAlways; add(shot)
        alternatives[1].tap()
        XCTAssertNotEqual(guide.label,best)
        alternatives[0].tap()
        XCTAssertEqual(guide.label,best)
        XCTAssertTrue(title.label.contains("Selected subject"))
        XCTAssertTrue(title.label.contains(liveText.components(separatedBy:" · ")[0]),title.label)
        app.buttons["closeReview"].tap()
        XCTAssertTrue(suggestion.waitForExistence(timeout:3))
        XCTAssertEqual(suggestion.label,liveText)
        app.descendants(matching:.any)["viewfinder"].firstMatch.coordinate(withNormalizedOffset:CGVector(dx:0.73,dy:0.6)).press(forDuration:0.51)
        confirmArea(app)
        review.tap()
        confirmArea(app)
        XCTAssertTrue(app.buttons["useAdvice"].waitForExistence(timeout:12))
        let nextGuide = guide.label
        let nextName = title.label
        app.buttons["closeReview"].tap()
        XCTAssertTrue(suggestion.waitForExistence(timeout:3))
        XCTAssertTrue(suggestion.label.contains(nextGuide))
        XCTAssertTrue(nextName.contains(suggestion.label.components(separatedBy:" · ")[0]))
        app.buttons["clearSubject"].tap()
        review.tap()
        confirmArea(app)
        XCTAssertTrue(app.buttons["useAdvice"].waitForExistence(timeout:12))
        XCTAssertTrue(title.label.contains("Selected subject"),title.label)
        app.terminate()
    }
    #endif
}
