import SwiftUI
import StoreKit

enum PosePack:String,CaseIterable,Identifiable {
    case men = "app.shotguide.camera.poses.men01"
    case women = "app.shotguide.camera.poses.women01"
    var id:String { rawValue }
    var title:String { tr(self == .men ? "Men’s pose set" : "Women’s pose set") }
    var poses:[Guide] { Guide.portraits.filter { $0.pack == self } }
}
extension Guide {
    var pack:PosePack? {
        guard pose,index % 20 >= 15 else { return nil }
        return index < 20 ? .men : .women
    }
}

@MainActor final class PoseStore:ObservableObject {
    @Published private(set) var owned = Set<String>()
    @Published private(set) var products:[Product] = []
    @Published private(set) var busy = false
    @Published var message = ""
    func allows(_ g:Guide)->Bool { g.pack.map { owned.contains($0.id) } ?? true }
    func product(_ pack:PosePack)->Product? { products.first { $0.id == pack.id } }
    func refresh() async {
        var ids = Set<String>()
        for await item in Transaction.currentEntitlements {
            if case .verified(let tx) = item,tx.revocationDate == nil,!tx.isUpgraded,PosePack(rawValue:tx.productID) != nil {
                ids.insert(tx.productID)
            }
        }
        owned = ids
    }
    func observe() async {
        for await item in Transaction.updates {
            guard case .verified(let tx) = item,PosePack(rawValue:tx.productID) != nil else { continue }
            await refresh()
            await tx.finish()
        }
    }
    func load() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        products = (try? await Product.products(for:PosePack.allCases.map(\.id))) ?? []
    }
    func buy(_ product:Product) async {
        guard !busy,!owned.contains(product.id) else { return }
        busy = true; message = ""
        defer { busy = false }
        do {
            switch try await product.purchase() {
            case .success(.verified(let tx)) where tx.productID == product.id && tx.revocationDate == nil:
                owned.insert(tx.productID)
                await tx.finish()
                message = tr("Unlocked")
            case .pending: message = tr("Waiting for approval")
            case .userCancelled: break
            default: message = tr("Purchase failed. Please retry.")
            }
        } catch { message = tr("Purchase failed. Please retry.") }
    }
    func restore() async {
        guard !busy else { return }
        busy = true; message = tr("Checking purchases…")
        defer { busy = false }
        do {
            try await AppStore.sync()
            await refresh()
            message = tr(owned.isEmpty ? "No purchases found" : "Purchases restored")
        } catch { message = tr("Could not restore. Try again.") }
    }
}

extension MainView {
    func packPage(_ pack:PosePack)->some View {
        NavigationStack {
            ScrollView {
                VStack(spacing:16) {
                    LazyVGrid(columns:[GridItem(.adaptive(minimum:100))]) {
                        ForEach(pack.poses,id:\.self) { pose in
                            VStack {
                                GuidePhoto(guide:pose,flipped:false).aspectRatio(0.72,contentMode:.fit).clipShape(RoundedRectangle(cornerRadius:12))
                                Text(tr(pose.rawValue)).font(.caption).lineLimit(2)
                            }
                        }
                    }
                    Text(tr("One-time purchase for all poses shown here.")).foregroundStyle(.secondary)
                    if store.busy { ProgressView() }
                    else if store.owned.contains(pack.id) {
                        Button(tr("Unlocked")) { packSelection = nil }
                    } else if let product = store.product(pack) {
                        Button { Task { await store.buy(product) } } label:{
                            Text(tr("Unlock")+" · "+product.displayPrice).bold().frame(maxWidth:.infinity).padding(8)
                        }.buttonStyle(.borderedProminent).tint(accent).foregroundStyle(.black).accessibilityIdentifier("buyPack")
                    } else {
                        Button(tr("Store unavailable. Tap to retry.")) { Task { await store.load() } }
                    }
                    if !store.message.isEmpty { Text(store.message).font(.footnote) }
                    restoreButton
                }.padding()
            }.navigationTitle(pack.title).navigationBarTitleDisplayMode(.inline)
            .toolbar { Button(tr("Close")) { packSelection = nil } }
        }.task { store.message = ""; await store.load() }
    }
    var restoreButton:some View {
        Button(tr("Restore purchases")) { Task { await store.restore() } }
            .disabled(store.busy).accessibilityIdentifier("restorePurchases")
    }
}
