import XCTest
import StoreKitTest
@testable import ShotGuide

final class StoreTests:XCTestCase {
    @MainActor func testPoseEntitlements() async throws {
        let session = try SKTestSession(configurationFileNamed:"PosePacks")
        session.disableDialogs = true
        session.clearTransactions()
        defer { session.clearTransactions(); session.resetToDefaultState() }
        let store = PoseStore()
        let updates = Task { await store.observe() }
        defer { updates.cancel() }
        await store.load()
        XCTAssertEqual(store.products.count,2)
        XCTAssertEqual(Guide.portraits.filter(store.allows).count,30)
        for pack in PosePack.allCases {
            XCTAssertEqual(pack.poses.count,5)
            XCTAssertTrue(pack.poses.allSatisfy { !store.allows($0) })
            let product = try XCTUnwrap(store.product(pack))
            XCTAssertEqual(product.price,Decimal(string:"0.99"))
            XCTAssertEqual(product.type,.nonConsumable)
            await store.buy(product)
            XCTAssertTrue(pack.poses.allSatisfy(store.allows))
            let installed = PoseStore()
            await installed.refresh()
            XCTAssertTrue(pack.poses.allSatisfy(installed.allows))
            let restored = PoseStore()
            await restored.restore()
            XCTAssertEqual(restored.message,tr("Purchases restored"))
            XCTAssertTrue(pack.poses.allSatisfy(restored.allows))
        }
        XCTAssertEqual(Guide.portraits.filter(store.allows).count,40)
        session.clearTransactions()
        await store.refresh()
        XCTAssertEqual(Guide.portraits.filter(store.allows).count,30)
    }
}
