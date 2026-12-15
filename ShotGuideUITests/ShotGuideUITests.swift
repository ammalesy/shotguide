import XCTest

final class ShotGuideUITests:XCTestCase {
    func testWeightedCapture() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-guide","Thirds","-smart","YES","-tips","NO"]
        app.launchArguments += ["-introComplete","YES","-tourDone","YES","-language","th"]
        app.launch()
        let plus = app.buttons["addSubject"]
        let auto = app.buttons["autoCapture"]
        let last = app.buttons["lastPhoto"]
        func place(_ x:CGFloat,_ y:CGFloat) {
            app.coordinate(withNormalizedOffset:CGVector(dx:x,dy:y)).tap()
        }
        XCTAssertTrue(auto.waitForExistence(timeout:6))
        place(0.345,0.323)
        XCTAssertTrue(plus.waitForExistence(timeout:4))
        plus.tap()
        place(0.83,0.45)
        XCTAssertTrue(app.buttons["subjectScore-2"].waitForExistence(timeout:5))
        auto.tap()
        sleep(2)
        XCTAssertFalse(last.exists)
        auto.tap()
        app.descendants(matching:.any)["subject-2"].firstMatch.tap()
        XCTAssertTrue(plus.waitForExistence(timeout:3))
        plus.tap()
        place(0.655,0.513)
        XCTAssertTrue(app.buttons["subjectScore-2"].waitForExistence(timeout:4))
        plus.tap()
        place(0.655,0.323)
        XCTAssertTrue(app.buttons["subjectScore-3"].waitForExistence(timeout:4))
        auto.tap()
        XCTAssertTrue(last.waitForExistence(timeout:5))
        auto.tap()
        XCTAssertFalse(auto.isSelected)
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
            app.coordinate(withNormalizedOffset:CGVector(dx:x,dy:y)).tap()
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
        app.descendants(matching:.any)["subject-3"].firstMatch.tap()
        XCTAssertTrue(plus.waitForExistence(timeout:3))
        XCTAssertFalse(third.exists)
        app.buttons["clearSubject"].tap()
        XCTAssertTrue(second.waitForNonExistence(timeout:3))
    }

    func testAutoCapture() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-guide","Center","-smart","YES","-tips","NO"]
        app.launchArguments += ["-introComplete","YES","-tourDone","YES","-language","th"]
        app.launch()
        let button = app.buttons["autoCapture"]
        XCTAssertTrue(button.waitForExistence(timeout:6))
        XCTAssertFalse(button.isSelected)
        button.tap()
        XCTAssertTrue(button.isSelected)
        func tap(_ x:CGFloat,_ y:CGFloat) {
            app.coordinate(withNormalizedOffset:CGVector(dx:x,dy:y)).tap()
        }
        tap(0.22,0.32)
        sleep(1)
        XCTAssertFalse(app.buttons["lastPhoto"].exists)
        tap(0.5,0.419)
        XCTAssertTrue(app.buttons["lastPhoto"].waitForExistence(timeout:4))
        let twoShots = XCTNSPredicateExpectation(predicate:NSPredicate(format:"value == %@", "เปิด · 2"),object:button)
        XCTAssertEqual(XCTWaiter.wait(for:[twoShots],timeout:4),.completed)
        tap(0.23,0.35)
        sleep(3)
        XCTAssertEqual(button.value as? String,"เปิด · 2")
        button.tap()
        XCTAssertFalse(button.isSelected)
        tap(0.5,0.419)
        sleep(2)
        XCTAssertFalse(button.isSelected)
    }

    func testManualSubject() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-guide","Thirds","-smart","YES","-tips","NO"]
        app.launchArguments += ["-introComplete","YES","-tourDone","YES","-language","th"]
        app.launch()
        let hint = app.descendants(matching:.any)["placementHint"].firstMatch
        let clear = app.buttons["clearSubject"]
        func expect(_ part:String) {
            let condition = NSPredicate(format:"label CONTAINS %@",part)
            let wait = XCTNSPredicateExpectation(predicate:condition,object:hint)
            XCTAssertEqual(XCTWaiter.wait(for:[wait],timeout:6),.completed, hint.label)
        }
        expect("แตะเลือก")
        XCTAssertFalse(clear.exists)
        app.coordinate(withNormalizedOffset:CGVector(dx:0.25,dy:0.54)).tap()
        XCTAssertTrue(clear.waitForExistence(timeout:5))
        expect("ล่างซ้าย")
        app.coordinate(withNormalizedOffset:CGVector(dx:0.77,dy:0.32)).tap()
        expect("บนขวา")
        app.buttons["guide-Center"].tap()
        expect("กลางภาพ")
        clear.tap()
        expect("แตะเลือก")
        XCTAssertFalse(clear.exists)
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
            app.coordinate(withNormalizedOffset:CGVector(dx:0.48,dy:0.48)).tap()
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

    func testPortraitAndFilters() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments += ["-introComplete","YES","-tourDone","YES","-language","th"]
        app.launch()
        func tap(_ id:String) {
            let item = app.buttons[id]
            XCTAssertTrue(item.waitForExistence(timeout:4),id)
            item.tap()
        }
        tap("tab-Guide Item")
        app.segmentedControls.buttons["ท่าโพส"].tap()
        tap("women")
        tap("item-ทัดผม")
        XCTAssertTrue(app.buttons["guide-ทัดผม"].waitForExistence(timeout:4))
        XCTAssertTrue(app.buttons["guide-ทัดผม"].isSelected)
        tap("Filters")
        tap("look-Rose")
        let auto = app.switches["autoFilter"].firstMatch
        XCTAssertTrue(auto.waitForExistence(timeout:3))
        auto.coordinate(withNormalizedOffset:CGVector(dx:0.8,dy:0.5)).tap()
        XCTAssertEqual(auto.value as? String,"1")
        auto.coordinate(withNormalizedOffset:CGVector(dx:0.8,dy:0.5)).tap()
        XCTAssertEqual(auto.value as? String,"0")
        tap("Done")
        tap("shutter")
        XCTAssertTrue(app.buttons["lastPhoto"].waitForExistence(timeout:6))
        tap("Filters")
        tap("look-Original")
        tap("Done")
        tap("tab-Guide Item")
        app.segmentedControls.buttons["เส้นองค์ประกอบ"].tap()
        tap("item-Thirds")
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
        shot("Tour")
        for _ in 0..<4 { press("tourNext") }
        let pt = app.coordinate(withNormalizedOffset:CGVector(dx:0.46,dy:0.47))
        pt.tap()
        XCTAssertTrue(app.buttons["suggestion"].waitForExistence(timeout:6))
        shot("English")
        pt.press(forDuration:0.05,thenDragTo:pt.withOffset(CGVector(dx:0,dy:-90)))
        press("Camera controls")
        shot("Exposure")
        press("Done")
        press("sceneReview")
        XCTAssertTrue(app.buttons["useAdvice"].waitForExistence(timeout:12))
        shot("Advice")
        press("closeReview")
        XCTAssertFalse(app.buttons["lastPhoto"].exists)
        press("tab-Settings")
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout:4))
        shot("Language")
        app.segmentedControls.buttons["ไทย"].tap()
        XCTAssertTrue(app.navigationBars["ตั้งค่า"].waitForExistence(timeout:5))
        XCTAssertTrue(app.buttons["restorePurchases"].exists)
    }
    func testPosePack() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-introComplete","YES","-tourDone","YES","-language","en"]
        app.launch()
        app.buttons["tab-Guide Item"].tap()
        app.segmentedControls.buttons["Poses"].tap()
        app.buttons["men"].tap()
        for name in ["จิบกาแฟ","เดินมองข้าง"] {
            let item = app.buttons["item-"+name]
            for _ in 0..<8 {
                if item.exists && item.isHittable { break }
                app.swipeUp()
            }
            XCTAssertTrue(item.isHittable)
            item.tap()
            XCTAssertTrue(app.buttons["restorePurchases"].waitForExistence(timeout:5))
            let a = XCTAttachment(screenshot:XCUIScreen.main.screenshot())
            a.name = "Pack"+name; a.lifetime = .keepAlways; add(a)
            app.buttons["Close"].tap()
            if name == "จิบกาแฟ" { app.buttons["women"].tap() }
        }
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
            app.coordinate(withNormalizedOffset:CGVector(dx:0.46,dy:0.46)).tap()
            XCTAssertTrue(app.buttons["suggestion"].waitForExistence(timeout:5))
            let a = XCTAttachment(screenshot:XCUIScreen.main.screenshot())
            a.name = "Wide"+ratio; a.lifetime = .keepAlways; add(a)
            shutter.tap()
            XCTAssertTrue(app.buttons["lastPhoto"].waitForExistence(timeout:6))
            sleep(1)
            app.terminate()
        }
    }

    func testCameraPoseSelector() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-introComplete","YES","-tourDone","YES","-language","en","-ratio","4:3"]
        app.launch()
        func tap(_ name:String) {
            let element = app.buttons[name]
            XCTAssertTrue(element.waitForExistence(timeout:5),name)
            element.tap()
        }
        func selected(_ name:String) {
            let button = app.buttons[name]
            let wait = XCTNSPredicateExpectation(predicate:NSPredicate(format:"selected == true"),object:button)
            XCTAssertEqual(XCTWaiter.wait(for:[wait],timeout:4),.completed,name)
        }
        tap("guideCategories")
        tap("jump-ล้วงกระเป๋า")
        tap("guide-กอดอกสบาย ๆ")
        selected("guide-กอดอกสบาย ๆ")
        tap("guideCategories")
        tap("jump-ทัดผม")
        tap("guide-ทัดผม")
        selected("guide-ทัดผม")
        let device = XCUIDevice.shared
        defer { device.orientation = .portrait }
        device.orientation = .landscapeLeft
        sleep(1)
        XCTAssertTrue(app.buttons["guide-ทัดผม"].isHittable)
        tap("guide-เท้าเอว")
        selected("guide-เท้าเอว")
        tap("guideCategories")
        tap("jump-Off")
        tap("guide-Thirds")
        selected("guide-Thirds")
    }
}
