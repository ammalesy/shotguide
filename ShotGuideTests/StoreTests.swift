import XCTest
import SwiftUI
import UIKit
import StoreKitTest
import StoreKit
@testable import ShotGuide

final class StoreTests:XCTestCase {
    func testGuideKeywordSearch() {
        let guides = Guide.grids.filter { $0 != .off }
        XCTAssertEqual(guides.filter(GuideSearch.predicate("  ")),guides)
        for guide in guides {
            let tags = guide.searchKeywords.split(separator:" ")
            XCTAssertGreaterThan(tags.count,9,guide.rawValue)
            XCTAssertTrue(GuideSearch.predicate(guide.rawValue)(guide))
            XCTAssertTrue(GuideSearch.predicate(guide.searchKeywords)(guide))
            XCTAssertTrue(tags.contains { $0.first?.isASCII == false })
            XCTAssertTrue(tags.contains { $0.first?.isASCII == true })
        }
        XCTAssertTrue(GuideSearch.predicate("  STAIRCASE, เกลียว ")(.spiral))
        XCTAssertTrue(GuideSearch.predicate("เกลียว staircase")(.spiral))
        XCTAssertTrue(GuideSearch.predicate("S-curve แม่น้ำ")(.sCurve))
        XCTAssertTrue(GuideSearch.predicate("จุดตัดเก้าช่อง sailboat")(.thirds))
        XCTAssertTrue(GuideSearch.predicate("portrait แสงเงา")(.lightPool))
        XCTAssertTrue(GuideSearch.predicate("ทะเล ประภาคาร")(.foreground))
        XCTAssertFalse(GuideSearch.predicate("ทะเล ประภาคาร")(.horizon))
        XCTAssertFalse(GuideSearch.predicate("xyzzy")(.center))
        XCTAssertFalse(GuideSearch.predicate("")(.off))
    }

    @MainActor func testProPurchaseRestoreAndRefund() async throws {
        let session = try SKTestSession(configurationFileNamed:"ShotGuidePro")
        session.disableDialogs = true
        session.clearTransactions()
        defer { session.clearTransactions(); session.resetToDefaultState() }
        let store = ProStore()
        XCTAssertFalse(store.checked)
        await store.recover()
        XCTAssertTrue(store.checked)
        XCTAssertFalse(store.isPro)
        XCTAssertEqual(Guide.grids.count,73)
        await store.load()
        XCTAssertEqual(store.products.count,1)
        let product = try XCTUnwrap(store.product)
        XCTAssertEqual(product.price,Decimal(string:"9.99"))
        XCTAssertEqual(product.type,.nonConsumable)
        await store.buy(product)
        XCTAssertTrue(store.isPro)
        #if DEBUG
        store.debugPro = false
        await store.refresh()
        XCTAssertFalse(store.isPro)
        XCTAssertTrue(store.owned.contains(ProStore.productID))
        store.debugPro = nil
        XCTAssertTrue(store.isPro)
        #endif
        let reopened = ProStore()
        await reopened.recover()
        XCTAssertTrue(reopened.isPro)
        let restored = ProStore()
        await restored.restore()
        XCTAssertTrue(restored.isPro)
        XCTAssertEqual(restored.message,tr("Purchases restored"))
        let tx = try XCTUnwrap(session.allTransactions().first)
        try session.refundTransaction(identifier:tx.identifier)
        for _ in 0..<50 where restored.isPro {
            try await Task.sleep(for:.milliseconds(100))
            await restored.refresh()
        }
        XCTAssertFalse(restored.isPro)
    }
    @MainActor func testPendingProApproval() async throws {
        let session = try SKTestSession(configurationFileNamed:"ShotGuidePro")
        session.disableDialogs = true
        session.clearTransactions()
        session.askToBuyEnabled = true
        defer { session.clearTransactions(); session.resetToDefaultState() }
        let store = ProStore()
        let updates = Task { await store.observe() }
        defer { updates.cancel() }
        await store.load()
        let product = try XCTUnwrap(store.product)
        await store.buy(product)
        XCTAssertTrue(store.owned.isEmpty)
        XCTAssertEqual(store.message,tr("Waiting for approval"))
        let request = try XCTUnwrap(session.allTransactions().first)
        try session.approveAskToBuyTransaction(identifier:request.identifier)
        for _ in 0..<50 where store.owned.isEmpty {
            try await Task.sleep(for:.milliseconds(100))
        }
        XCTAssertEqual(store.owned,[ProStore.productID])
    }
}

final class HorizonTests: XCTestCase {
    func testPortraitAndLandscape() {
        for (x,y,wide) in [(0.0,-1.0,false),(1.0,0.0,true),(-1.0,0.0,true)] {
            XCTAssertEqual(HorizonReading.measure(x:x,y:y,z:0,wide:wide)?.aligned,true)
        }
        XCTAssertNil(HorizonReading.measure(x:0,y:0.1,z:0,wide:false,previous:HorizonReading(radians:0,pitch:0)))
        XCTAssertLessThan(HorizonReading.measure(x:0.2,y:-0.98,z:0,wide:false)!.radians,0)
        XCTAssertGreaterThan(HorizonReading.measure(x:-0.2,y:-0.98,z:0,wide:false)!.radians,0)
        XCTAssertEqual(HorizonReading.measure(x:0.02,y:-1,z:0,wide:false,previous:HorizonReading(radians:0,pitch:0))?.aligned,true)
        XCTAssertEqual(HorizonReading.measure(x:0.02,y:-1,z:0,wide:false)?.aligned,false)
    }

    func testRollAndPitchLockIndependently() throws {
        for wide in [false,true] {
            func read(_ roll:Double,_ pitch:Double,_ last:HorizonReading? = nil) throws -> HorizonReading {
                try XCTUnwrap(HorizonReading.measure(x:wide ? 1 : roll, y:wide ? roll : -1,
                                                     z:pitch, wide:wide, previous:last))
            }
            let rollOnly = try read(0,0.15)
            XCTAssertTrue(rollOnly.rollAligned)
            XCTAssertFalse(rollOnly.pitchAligned)
            let pitchOnly = try read(-0.15,0)
            XCTAssertFalse(pitchOnly.rollAligned)
            XCTAssertTrue(pitchOnly.pitchAligned)
            let fromRoll = try read(0.02,0.02,rollOnly)
            XCTAssertTrue(fromRoll.rollAligned)
            XCTAssertFalse(fromRoll.pitchAligned)
            let fromPitch = try read(0.02,0.02,pitchOnly)
            XCTAssertFalse(fromPitch.rollAligned)
            XCTAssertTrue(fromPitch.pitchAligned)
            XCTAssertTrue(try read(0,0,fromPitch).aligned)
            XCTAssertFalse(try read(0.03,0,rollOnly).rollAligned)
        }
    }

    @MainActor func testLevelBarStates() throws {
        let states = [HorizonReading(radians:-0.18,pitch:0.15),
                      HorizonReading(radians:0.18,pitch:0),
                      HorizonReading(radians:0,pitch:-0.12),
                      HorizonReading(radians:0,pitch:0)]
        let preview = VStack(spacing:0) {
            ForEach(states.indices,id: \.self) { i in
                LevelBars(value:states[i],front:false).frame(width:220,height:110)
            }
        }.background(Color(white:0.2))
        let renderer = ImageRenderer(content:preview)
        renderer.scale = 3
        let image = try XCTUnwrap(renderer.uiImage)
        let shot = XCTAttachment(image:image)
        shot.name = "LevelBars"; shot.lifetime = .keepAlways; add(shot)
    }

    func testPitchInBothDirectionsAndCombinedTilt() {
        for (x,y,wide) in [(0.0,-1.0,false),(1.0,0.0,true),(-1.0,0.0,true)] {
            for z in [-0.2,0.2] {
                let value = HorizonReading.measure(x:x,y:y,z:z,wide:wide,previous:HorizonReading(radians:0,pitch:0))!
                XCTAssertFalse(value.aligned)
                XCTAssertEqual(value.pitch.sign,z.sign)
                XCTAssertEqual(value.radians,0,accuracy:0.0001)
            }
        }
        let tilted = HorizonReading.measure(x:0.14,y:-0.96,z:0.2,wide:false)!
        XCTAssertNotEqual(tilted.pitch,0)
        XCTAssertNotEqual(tilted.radians,0)
        let level = HorizonReading.measure(x:0.005,y:-1,z:0.006,wide:false)!
        XCTAssertTrue(level.aligned)
        XCTAssertEqual(level.radians,0)
        XCTAssertEqual(level.pitch,0)
    }
}

final class SceneGuideTests:XCTestCase {
    func testSubjectNameNeedsLocalEvidence() {
        XCTAssertNil(Subject.confidentName([]))
        XCTAssertNil(Subject.confidentName([("bicycle",0.32)]))
        XCTAssertNil(Subject.confidentName([("bicycle",0.85),("motorcycle",0.81)]))
        XCTAssertEqual(Subject.confidentName([("bicycle",0.95)]),"จักรยาน")
        XCTAssertEqual(Subject.confidentName([("bicycle",0.4),("dog",0.92)]),"สุนัข")
        var scene = Reading(kind:.scenery,subject:CGPoint(x:0.3,y:0.4))
        scene.objectName = "จักรยาน"
        scene.objectName = nil
        XCTAssertEqual(scene.subjectName,"วัตถุที่เลือก")
    }

    func testNonBicycleSampleCrops() throws {
        for name in ["LakeBoat","Retriever","Dahlia"] {
            let image = try XCTUnwrap(UIImage(named:name+".jpg")?.cgImage)
            let point = name == "LakeBoat" ? CGPoint(x:0.32,y:0.63) : CGPoint(x:0.5,y:0.5)
            XCTAssertNotEqual(Subject.identify(in:image,at:point).name,"จักรยาน")
        }
    }

    func testSubjectsOutsideOriginalTranslations() {
        XCTAssertEqual(Subject.confidentName([("keyboard",0.93)]),"Keyboard")
        XCTAssertEqual(Subject.confidentName([("wine_glass",0.91)]),"Wine Glass")
        XCTAssertEqual(Subject.confidentName([("structure",0.95),("lighthouse",0.93)]),"Lighthouse")
        XCTAssertNil(Subject.confidentName([("structure",0.95)]))
        XCTAssertEqual(ScenePlanner.cleanText(" ประภาคาร ",language:"th",limit:36),"ประภาคาร")
        XCTAssertEqual(ScenePlanner.cleanText("electric piano",language:"en",limit:36),"electric piano")
        XCTAssertNil(ScenePlanner.cleanText("UNKNOWN",language:"en",limit:36))
        XCTAssertNil(ScenePlanner.cleanText("laptop",language:"th",limit:36))
        XCTAssertNil(ScenePlanner.cleanText("test\nlabel",language:"en",limit:36))
    }

    func testFocusCropAndBlankEvidence() throws {
        let image = try XCTUnwrap(UIImage(named:"LakeBoat.jpg")?.cgImage)
        let crop = try XCTUnwrap(ScenePlanner.detailCrop(image,point:CGPoint(x:0.32,y:0.63)))
        XCTAssertTrue(ScenePlanner.hasDetail(crop))
        let corner = try XCTUnwrap(ScenePlanner.detailCrop(image,point:CGPoint(x:0,y:0)))
        XCTAssertLessThan(corner.width,crop.width)
        let blank = UIGraphicsImageRenderer(size:CGSize(width:100,height:100)).image { context in
            UIColor.gray.setFill()
            context.fill(CGRect(x:0,y:0,width:100,height:100))
        }
        XCTAssertFalse(ScenePlanner.hasDetail(try XCTUnwrap(blank.cgImage)))
    }

    func testOnlyCompletedMatchingAdviceIsPresented() throws {
        let frame = try XCTUnwrap(UIImage(named:"LakeBoat.jpg")?.cgImage)
        let reply = SceneAdvice(frame:frame,point:CGPoint(x:0.5,y:0.5),name:"Chair",detectedName:"Chair",
                                reason:nil,guide:.center,look:.original,dim:false,usedModel:true,placement:nil,version:7)
        let result = CompletedSuggestion(version:7,advice:reply)
        XCTAssertTrue(result.advice?.frame === frame)
        XCTAssertEqual(result.advice?.point,reply.point)
        XCTAssertEqual(result.name,"Chair")
        XCTAssertEqual(result.guide,.center)
        for stale in [CompletedSuggestion(version:8,advice:reply),CompletedSuggestion(version:7,advice:nil)] {
            XCTAssertNil(stale.advice)
            XCTAssertNil(stale.name)
            XCTAssertNil(stale.guide)
        }
    }

    func testLocalAndGlobalEvidence() {
        var r = Reading(subject:CGPoint(x:0.5,y:0.5))
        XCTAssertEqual(r.suggestion,.center)
        r.sceneKind = .scenery
        XCTAssertEqual(r.suggestion,.layers)
        r.horizon = 0.31
        XCTAssertEqual(r.suggestion,.horizon)
        r.kind = .portrait
        XCTAssertEqual(r.suggestion,.center)
        r.subject = CGPoint(x:0.24,y:0.4)
        XCTAssertEqual(r.suggestion,.lead)
        r.kind = .road
        r.vanishing = CGPoint(x:0.45,y:0.41)
        XCTAssertEqual(r.suggestion,.tunnel)
        r.kind = .building
        r.axis = 0.5
        XCTAssertEqual(r.suggestion,.symmetry)
    }
    func testSaliencyDoesNotChooseForUser() {
        var r = Reading()
        r.candidates = [FocusCandidate(rect:CGRect(x:0.1,y:0.1,width:0.8,height:0.8),face:false)]
        XCTAssertNil(r.suggestion)
        XCTAssertNil(Composition(r,guide:.center,flip:false,ratio:0.75).total)
        r.subject = CGPoint(x:0.5,y:0.5)
        XCTAssertEqual(r.suggestion,.fill)
        r.items = [SelectedPoint(point:r.subject,name:nil),SelectedPoint(point:nil,name:nil)]
        XCTAssertNil(r.suggestion)
    }
    func testGroupGeometry() {
        var r = Reading()
        r.items = [CGPoint(x:0.2,y:0.6),CGPoint(x:0.8,y:0.6)].map { SelectedPoint(point:$0,name:nil) }
        r.subject = r.items.first?.point
        XCTAssertEqual(r.suggestion,.symmetry)
        r.items.append(SelectedPoint(point:CGPoint(x:0.5,y:0.2),name:nil))
        XCTAssertEqual(r.suggestion,.triangle)
        XCTAssertEqual(ScenePlanner.choices.count,72)
        XCTAssertFalse(ScenePlanner.choices.contains { $0 == .off })
    }
}

final class AdvertisingTests: XCTestCase {
    @MainActor func testUnfilledBannerReservesNoSpace() {
        XCTAssertEqual(AdFooter.height(compact:false, loaded:false),0)
        XCTAssertEqual(AdFooter.height(compact:true, loaded:false),0)
        XCTAssertEqual(AdFooter.height(compact:false, loaded:true),58)
        XCTAssertEqual(AdFooter.height(compact:true, loaded:true),40)
    }

    @MainActor func testDebugUsesDemoInventory() throws {
        #if DEBUG
        XCTAssertEqual(Bundle.main.object(forInfoDictionaryKey:"ShotGuideBannerID") as? String,
                       "ca-app-pub-3940256099942544/2934735716")
        XCTAssertEqual(Bundle.main.object(forInfoDictionaryKey:"GADApplicationIdentifier") as? String,
                       "ca-app-pub-3940256099942544~1458002511")
        #endif
        let privacy = AdPrivacy()
        XCTAssertFalse(privacy.allowed)
        privacy.stop()
        XCTAssertFalse(privacy.allowed)
    }
}

final class LayoutTests:XCTestCase {
    func testAllGuides() throws {
        let points = [CGPoint(x:0.22,y:0.65),CGPoint(x:0.44,y:0.52),CGPoint(x:0.7,y:0.4)]
        let reading = Reading(subject:points[0])
        for guide in Guide.allCases where guide != .off {
            XCTAssertNotNil(guide.example,guide.rawValue)
            for lang in ["th","en"] {
                let bundle = try XCTUnwrap(Bundle(path:try XCTUnwrap(Bundle.main.path(forResource:lang,ofType:"lproj"))))
                for key in [guide.rawValue,guide.tip] {
                    XCTAssertNotEqual(bundle.localizedString(forKey:key,value:"MISSING",table:nil),"MISSING",key)
                }
            }
            for ratio:CGFloat in [1,0.75,4/3,9/16,16/9] {
                let rect = CGRect(x:0,y:0,width:360*ratio,height:360)
                let path = Lines(guide:guide).path(in:rect)
                XCTAssertFalse(path.isEmpty,guide.rawValue)
                XCTAssertTrue(rect.insetBy(dx:-0.01,dy:-0.01).contains(path.boundingRect),guide.rawValue)
                for flip in [false,true] {
                    let hint = try XCTUnwrap(reading.match(guide,flip:flip,ratio:ratio))
                    for count in 1...3 {
                        let targets = count == 1 ? [hint.target] : Composition.targets(Array(points.prefix(count)),guide:guide,flip:flip,ratio:ratio)
                        XCTAssertEqual(targets.count,count)
                        for (i,target) in targets.enumerated() {
                            XCTAssertTrue((0...1).contains(target.x) && (0...1).contains(target.y),guide.rawValue)
                            XCTAssertFalse(targets.prefix(i).contains(target),guide.rawValue)
                        }
                    }
                }
            }
        }
    }

    func testGoldenGeometry() {
        let eye = GoldenGeometry.eye
        func radius(_ angle:CGFloat) -> CGFloat {
            let p = GoldenGeometry.spiralPoint(angle)
            return hypot(p.x-eye.x,p.y-eye.y)
        }
        XCTAssertEqual(radius(0)/radius(.pi/2),1.61803398875,accuracy:1e-9)
        for ratio:CGFloat in [0.75,1,1.5,9/16,16/9] {
            let layout = Guide.goldenRect.layout(ratio,1)
            let box = layout.path.boundingRect
            XCTAssertEqual(max(box.width,box.height)/min(box.width,box.height),GoldenGeometry.phi,accuracy:0.00001)
            let q = layout.targets[0]
            XCTAssertEqual((q.x*ratio-box.minX)/box.width,1/GoldenGeometry.phi,accuracy:0.00001)
            XCTAssertEqual((q.y-box.minY)/box.height,GoldenGeometry.inset,accuracy:0.00001)
        }
    }
}

final class GuideCoverageTests:XCTestCase {
    func testMigrationAndCatalog() {
        XCTAssertEqual(Guide.migrated("Golden ratio"),Guide.spiral.rawValue)
        XCTAssertEqual(Guide.migrated("Motion space"),Guide.lead.rawValue)
        XCTAssertEqual(Guide.migrated("Gaze room"),Guide.lead.rawValue)
        XCTAssertEqual(Set(Guide.slots.keys),Set(ScenePlanner.choices))
        XCTAssertEqual(ScenePlanner.references.count,72)
        XCTAssertEqual(Set(ScenePlanner.choices),Set(Guide.allCases).subtracting([.off]))
        for ratio:CGFloat in [0.75,1,1.5] {
            let plain = GoldenGeometry.fit(.spiral,ratio,1)
            let squares = GoldenGeometry.fit(.spiral,ratio,1,squares:true)
            XCTAssertEqual(plain.targets,squares.targets)
            XCTAssertNotEqual(plain.path,squares.path)
        }
    }

    func testLocalRecommendationsFromResizedMirroredPhotos() throws {
        let scene = Reading(subject:CGPoint(x:0.5,y:0.5))
        for guide in ScenePlanner.choices {
            let image = try XCTUnwrap(guide.example)
            let context = try XCTUnwrap(CGContext(data:nil,width:192,height:192,bitsPerComponent:8,bytesPerRow:0,
                space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.noneSkipLast.rawValue))
            context.translateBy(x:192,y:0)
            context.scaleBy(x:-1,y:1)
            context.draw(image,in:CGRect(x:0,y:0,width:192,height:192))
            let frame = try XCTUnwrap(context.makeImage())
            let ranked = ScenePlanner.ranked(frame,scene:scene,flip:true)
            XCTAssertEqual(ranked.count,72)
            XCTAssertEqual(ScenePlanner.localChoice(ranked,scene:scene),guide,"\(guide) \(ranked.prefix(2))")
        }
    }
}

extension GuideCoverageTests {
    @MainActor func testPhotoContactSheets() throws {
        for index in 0..<2 {
            let guides = Array(Guide.pages.flatMap { $0 }.dropFirst(index*36).prefix(36))
            let sheet = VStack(spacing:3) {
                ForEach(0..<6,id:\.self) { row in
                    HStack(spacing:3) {
                        ForEach(0..<6,id:\.self) { col in
                            let guide = guides[row*6+col]
                            VStack(spacing:1) {
                                GuidePhoto(guide:guide).frame(width:160,height:160)
                                Text(guide.rawValue).font(.system(size:12)).foregroundStyle(.white)
                            }
                        }
                    }
                }
            }.background(.black)
            let image = try XCTUnwrap(ImageRenderer(content:sheet).uiImage)
            let attachment = XCTAttachment(image:image)
            attachment.name = "Catalog-\(index)"
            attachment.lifetime = .keepAlways
            add(attachment)
        }
    }
}

final class ProAccessTests:XCTestCase {
    func testGuideAccess() {
        let free:Set<Guide> = [.thirds,.center,.diagonal,.horizon,.symmetry,.tunnel,.triangle,.negative]
        XCTAssertEqual(Set(Guide.available(pro:false)),free.union([.off]))
        XCTAssertEqual(Guide.proGuides.count,64)
        XCTAssertEqual(Set(Guide.showcase).count,5)
        XCTAssertTrue(Set(Guide.showcase).isSubset(of:Set(Guide.proGuides)))
        for guide in Guide.allCases {
            XCTAssertEqual(guide.accessible(pro:true),guide)
            XCTAssertEqual(guide.accessible(pro:false),free.contains(guide) || guide == .off ? guide : .thirds)
        }
    }
}

extension GuideCoverageTests {
    func testPhotoWeightAndModelVote() throws {
        let point = CGPoint(x:0.5,y:0.5)
        let scene = Reading(subject:point,items:[SelectedPoint(point:point,name:nil)])
        let frame = try XCTUnwrap(Guide.thirds.example)
        let ranker = try XCTUnwrap(GuideRanking(frame,scene,flip:false))
        let ranking = ScenePlanner.ranked(frame,scene:scene,flip:false)
        XCTAssertEqual(ranking.first?.guide,.thirds)
        let regular = ranker.options(votes:[],ranking:ranking)
        let alternative = try XCTUnwrap(ScenePlanner.choices.first { g in !regular.contains { $0.guide == g } })
        let revised = ranker.options(votes:[alternative],ranking:ranking)
        XCTAssertTrue(revised.contains { $0.guide == alternative })
        XCTAssertEqual(GuideRanking.weighted(art:0,context:0,geometry:0,reference:1,balance:0,light:0,position:0),0.15,accuracy:0.0001)
        XCTAssertEqual(GuideRanking.weighted(art:0,context:0,geometry:0,reference:0,balance:0,light:0,position:1),0.05,accuracy:0.0001)
    }
}

final class FramingTests:XCTestCase {
    func testManualBoundsAndCenter() throws {
        let frame = try XCTUnwrap(UIImage(named:"LakeBoat.jpg")?.cgImage)
        let r = CGRect(x:0.125,y:0.375,width:0.25,height:0.5)
        let point = CGPoint(x:r.midX,y:r.midY)
        let track = SubjectTrack(tap:CGPoint(x:0.9,y:0.1),image:frame,bounds:r)
        XCTAssertEqual(track.point,point)
        let scene = Reading(subject:track.point,items:[SelectedPoint(point:track.point,name:nil,bounds:r)])
        let crop = try XCTUnwrap(ScenePlanner.subjectCrop(frame,scene:scene))
        XCTAssertEqual(Double(crop.width),Double(frame.width)*0.25,accuracy:2)
        XCTAssertEqual(Double(crop.height),Double(frame.height)*0.5,accuracy:2)
        for guide in ScenePlanner.choices {
            XCTAssertEqual(scene.match(guide,flip:false,ratio:0.75)?.point,point)
        }
    }

    func testBoundsAndProtection() {
        for size in [CGSize(width:320,height:440),CGSize(width:760,height:315)] {
            var box = SubjectBox(point:CGPoint(x:0.98,y:0.02),index:0,size:size)
            for corner in [nil,0,1,2,3] as [Int?] {
                for delta:CGFloat in [-1.4,0.18,1.9] {
                    box.adjust(from:box.rect,corner:corner,dx:delta,dy:-delta)
                    XCTAssertTrue(SubjectBox.unit.insetBy(dx:-0.0001,dy:-0.0001).contains(box.rect))
                    XCTAssertGreaterThanOrEqual(box.rect.width+0.0001,box.minimum.width)
                    XCTAssertGreaterThanOrEqual(box.rect.height+0.0001,box.minimum.height)
                    let window = GuideRanking.window(scale:0.73,point:CGPoint(x:box.rect.midX,y:box.rect.midY),target:CGPoint(x:0.15,y:0.88),protect:box.rect)
                    XCTAssertTrue(window.insetBy(dx:-0.0001,dy:-0.0001).contains(box.rect))
                }
            }
        }
    }

    func testAllGuidesAndWeights() throws {
        for guide in ScenePlanner.choices {
            XCTAssertGreaterThanOrEqual(ScenePlanner.supporting[guide]?.count ?? 0,1,guide.rawValue)
        }
        XCTAssertEqual(GuideRanking.weighted(art:1,context:0,geometry:0,reference:0,balance:0,light:0,position:0),0.30,accuracy:0.0001)
        XCTAssertEqual(GuideRanking.weighted(art:nil,context:1,geometry:1,reference:1,balance:1,light:1,position:1),1,accuracy:0.0001)
        let frame = try XCTUnwrap(Guide.thirds.example)
        let point = CGPoint(x:0.32,y:0.64)
        let box = CGRect(x:0.22,y:0.57,width:0.20,height:0.14)
        let scene = Reading(subject:point,items:[SelectedPoint(point:point,name:nil,bounds:box)])
        let ranker = try XCTUnwrap(GuideRanking(frame,scene,flip:false))
        let suggestions = ranker.options(votes:[],ranking:ScenePlanner.ranked(frame,scene:scene,flip:false))
        XCTAssertEqual(Set(suggestions.map(\.guide)).count,3)
        XCTAssertEqual(suggestions.map(\.score),suggestions.map(\.score).sorted(by:>))
        for option in suggestions {
            XCTAssertTrue((0...100).contains(option.score))
            XCTAssertTrue(option.window.insetBy(dx:-0.0001,dy:-0.0001).contains(box))
        }
    }
}

extension FramingTests {
    func testMovingBoxUsesCenterInsteadOfUpperRightCorner() throws {
        let image = try XCTUnwrap(UIImage(named:"LakeBoat.jpg")?.cgImage)
        let original = CGRect(x:0.14,y:0.49,width:0.36,height:0.28)
        let track = SubjectTrack(tap:.zero,image:image,bounds:original)
        for rect in [original, CGRect(x:0.26,y:0.42,width:0.36,height:0.28),
                     CGRect(x:0.26,y:0.35,width:0.48,height:0.3),
                     CGRect(x:0.11,y:0.22,width:0.70,height:0.56)] {
            let vision = CGRect(x:rect.minX,y:1-rect.maxY,width:rect.width,height:rect.height)
            let center = track.trackedPoint(in:vision)
            XCTAssertEqual(center.x,rect.midX,accuracy:0.00001)
            XCTAssertEqual(center.y,rect.midY,accuracy:0.00001)
            let scene = Reading(subject:center,items:[SelectedPoint(point:center,name:nil,bounds:rect)])
            XCTAssertEqual(scene.match(.thirds,flip:true,ratio:0.75)?.point,center)
        }
    }
}

enum MotionFixture {
    static let area = CGRect(x:0.18,y:0.44,width:0.32,height:0.24)
    static let moves = [(0,0),(5,-3),(10,-6),(16,-9),(23,-14),(33,-19),(45,-27),(60,-34),(74,-38),(90,-42),(100,-44),(100,-44),(90,-30),(77,-19),(64,-10),(46,3),(29,12),(11,23),(0,33)]
    static func image(_ step:Int,pan:Bool,blank:Bool = false) -> CGImage {
        let (x,y) = moves[step]
        let ctx = CGContext(data:nil,width:300,height:400,bitsPerComponent:8,bytesPerRow:0,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.noneSkipLast.rawValue)!
        ctx.setFillColor(gray:0.45,alpha:1)
        ctx.fill(CGRect(x:0,y:0,width:300,height:400))
        if !blank {
            if pan {
                ctx.draw(UIImage(named:"LakeBoat.jpg")!.cgImage!,in:CGRect(x:x-5,y:-y-32,width:310,height:470))
            } else {
                ctx.draw(UIImage(named:"TreeTunnel.jpg")!.cgImage!,in:CGRect(x:0,y:0,width:300,height:400))
                ctx.draw(UIImage(named:"Retriever.jpg")!.cgImage!,in:CGRect(x:65+x,y:400-224-37-y,width:74,height:74))
            }
        }
        return ctx.makeImage()!
    }
}

extension FramingTests {
    func testPatchTracksIndependentSubjectAndRejectsOcclusion() throws {
        let rect = MotionFixture.area
        let reference = try XCTUnwrap(TrackingReference(MotionFixture.image(0,pan:false),area:rect))
        var region = rect
        for i in MotionFixture.moves.indices {
            if i == 4 {
                let blank = try XCTUnwrap(TrackingReference.Luma(MotionFixture.image(i,pan:false,blank:true)))
                XCTAssertNil(reference.locate(blank,near:region,recovering:true))
            }
            let image = try XCTUnwrap(TrackingReference.Luma(MotionFixture.image(i,pan:false)))
            let p = try XCTUnwrap(reference.locate(image,near:region,recovering:i == 4))
            let (x,y) = MotionFixture.moves[i]
            XCTAssertEqual((p.x-rect.midX)*300,CGFloat(x),accuracy:1.1)
            XCTAssertEqual((p.y-rect.midY)*400,CGFloat(y),accuracy:1.1)
            region.origin = CGPoint(x:p.x-region.width/2,y:p.y-region.height/2)
        }
    }
}
