import SwiftUI
import StoreKit

@MainActor final class ProStore:ObservableObject {
    @Published private(set) var owned = Set<String>()
    @Published private(set) var products:[Product] = []
    @Published private(set) var busy = false
    @Published private(set) var loading = false
    private var revision = 0
    @Published var message = ""
    static let productID = "com.ammalesy.shotguide.pro"
    @Published private(set) var checked = false
    #if DEBUG
    // Session-only override. StoreKit continues updating the actual entitlement.
    @Published var debugPro:Bool?
    #endif
    var isPro:Bool {
        #if DEBUG
        if let debugPro { return debugPro }
        #endif
        return owned.contains(Self.productID)
    }
    var product:Product? { products.first { $0.id == Self.productID } }
    private func isProTransaction(_ tx:StoreKit.Transaction) -> Bool {
        tx.productType == .nonConsumable && tx.productID == Self.productID
    }

    func refresh() async {
        let snapshot = revision
        var ids = Set<String>()
        for await item in Transaction.currentEntitlements {
            if case .verified(let tx) = item, isProTransaction(tx), tx.revocationDate == nil, !tx.isUpgraded {
                ids.insert(tx.productID)
            }
        }
        // Don't overwrite a purchase delivered while StoreKit enumerated the snapshot.
        guard !Task.isCancelled, revision == snapshot else { return }
        owned = ids
        checked = true
    }

    private func deliver(_ tx:StoreKit.Transaction) async {
        guard isProTransaction(tx) else { return }
        revision += 1
        if tx.revocationDate == nil && !tx.isUpgraded {
            owned.insert(tx.productID)
        } else {
            owned.remove(tx.productID)
        }
        await tx.finish()
    }

    func recover() async {
        for await item in Transaction.unfinished {
            if case .verified(let tx) = item { await deliver(tx) }
        }
        await refresh()
    }

    func observe() async {
        for await item in Transaction.updates {
            guard case .verified(let tx) = item, isProTransaction(tx) else { continue }
            await deliver(tx)
            await refresh()
            if !busy { message = "" }
        }
    }

    func load() async {
        guard !loading else { return }
        loading = true
        defer { loading = false }
        do {
            let result = try await Product.products(for:[Self.productID])
            products = result.filter { $0.type == .nonConsumable }
        } catch {
            if !Task.isCancelled { products = [] }
        }
    }
    func buy(_ product:Product) async {
        guard !busy, !owned.contains(product.id), product.type == .nonConsumable,
              product.id == Self.productID else { return }
        guard AppStore.canMakePayments else {
            message = tr("Purchases are disabled on this device.")
            return
        }
        busy = true; message = ""
        defer { busy = false }
        do {
            switch try await product.purchase() {
            case .success(.verified(let tx)) where tx.productID == product.id && tx.revocationDate == nil:
                await deliver(tx)
                message = ""
            case .pending: message = tr("Waiting for approval")
            case .userCancelled: break
            default: message = tr("Purchase failed. Please retry.")
            }
        } catch StoreKitError.userCancelled { message = "" }
        catch { message = tr("Purchase failed. Please retry.") }
    }
    func restore() async {
        guard !busy else { return }
        busy = true; message = tr("Checking purchases…")
        defer { busy = false }
        do {
            try await AppStore.sync()
            await refresh()
            message = tr(owned.isEmpty ? "No purchases found" : "Purchases restored")
        } catch StoreKitError.userCancelled { message = "" }
        catch { message = tr("Could not restore. Try again.") }
    }
}

extension View {
    func proLock(_ locked:Bool) -> some View {
        overlay(alignment:.bottomTrailing) {
            if locked {
                Image(systemName:"lock.fill").font(.system(size:10)).foregroundStyle(.yellow)
                    .padding(3).background(.black,in:Circle()).accessibilityLabel("ShotGuide Pro")
            }
        }
    }
}

extension MainView {
    var purchaseSection:some View {
        Section(tr("Purchases")) {
            #if DEBUG
            Toggle(tr("Pro mode (DEBUG)"),isOn:Binding(get:{ store.isPro },set:{ store.debugPro = $0 }))
                .accessibilityIdentifier("debugPro")
            if store.debugPro != nil {
                Button(tr("Use App Store status")) { store.debugPro = nil }
                    .accessibilityIdentifier("resetDebugPro")
            }
            #endif
            if store.isPro {
                LabeledContent("ShotGuide Pro",value:tr("Unlocked"))
            } else {
                Button { showingPro = true } label: {
                    Label("ShotGuide Pro",systemImage:"sparkles").foregroundStyle(accent)
                }.accessibilityIdentifier("showPro")
            }
            Button(tr("Restore purchases")) { Task { await store.restore() } }
                .disabled(store.busy).accessibilityIdentifier("restorePurchases")
            if !store.message.isEmpty { Text(store.message).font(.footnote) }
        }
    }
}

struct ProOffer:View {
    @EnvironmentObject private var store:ProStore
    let close:()->Void
    private let gold = Color(red:1,green:0.82,blue:0.32)
    private let benefits = [
        ("viewfinder","Press and hold a subject for a guide suggestion"),
        ("sparkles","Analyze a scene for framing and lighting tips"),
        ("camera.filters","Use all filters and Auto Filter"),
        ("rectangle.slash","Remove banner ads")
    ]
    private var guidePreview:some View {
        VStack(alignment:.leading,spacing:9) {
            Text(tr("Unlock %@ more guides",String(Guide.proGuides.count)))
                .font(.headline).foregroundStyle(gold).accessibilityIdentifier("proGuideCount")
            HStack(spacing:6) {
                ForEach(Guide.showcase,id:\.self) { g in
                    GuidePhoto(guide:g).clipShape(RoundedRectangle(cornerRadius:9))
                }
            }.accessibilityHidden(true)
            Text(tr("Featured guides and more",Guide.showcase.map { tr($0.rawValue) }.joined(separator:" · ")))
                .font(.footnote).fixedSize(horizontal:false,vertical:true)
            DisclosureGroup(tr("See all Pro guides")) {
                VStack(alignment:.leading,spacing:10) {
                    ForEach(GuideGroup.allCases.dropFirst(),id:\.self) { group in
                        let items = Guide.proGuides.filter { $0.group == group }
                        if !items.isEmpty {
                            Text(tr(group.rawValue)).bold().foregroundStyle(gold)
                            Text(items.map { tr($0.rawValue) }.joined(separator:" · "))
                                .fixedSize(horizontal:false,vertical:true)
                        }
                    }
                }.font(.footnote).frame(maxWidth:.infinity,alignment:.leading).padding(.vertical,8)
            }.font(.subheadline).accessibilityIdentifier("allProGuides")
        }.frame(maxWidth:.infinity,alignment:.leading)
    }
    var body:some View {
        ScrollView {
            VStack(spacing:14) {
                Image("ShotGuideMark").resizable().frame(width:58,height:58)
                    .clipShape(RoundedRectangle(cornerRadius:14,style:.continuous))
                    .shadow(color:gold.opacity(0.18),radius:26).accessibilityHidden(true)
                HStack(spacing:8) {
                    Text("ShotGuide")
                    Text("Pro").foregroundStyle(gold)
                }.font(.largeTitle.bold()).accessibilityElement(children:.combine)
                guidePreview
                VStack(alignment:.leading,spacing:12) {
                    ForEach(benefits,id:\.0) { icon,key in
                        HStack(spacing:14) {
                            Image(systemName:icon).font(.title3).foregroundStyle(gold)
                                .frame(width:30).accessibilityHidden(true)
                            Text(tr(key)).fixedSize(horizontal:false,vertical:true)
                        }
                    }
                }.frame(maxWidth:.infinity,alignment:.leading).padding(14)
                    .background(.white.opacity(0.065),in:RoundedRectangle(cornerRadius:23))
                    .overlay(RoundedRectangle(cornerRadius:23).strokeBorder(.white.opacity(0.1)))
                VStack(spacing:8) {
                    Text(tr("One-time purchase · No subscription")).font(.subheadline.weight(.medium))
                    if let product = store.product {
                        Button { Task { await store.buy(product) } } label: {
                            Text(tr("Unlock Pro · %@",product.displayPrice)).frame(maxWidth:.infinity,minHeight:36)
                        }.buttonStyle(.borderedProminent).tint(gold).foregroundStyle(.black)
                            .disabled(!store.checked || store.busy || store.isPro).accessibilityIdentifier("buyPro")
                    } else if store.loading {
                        ProgressView().frame(minHeight:50)
                    } else {
                        Text(tr("US price $9.99 · Local price unavailable")).font(.footnote).foregroundStyle(.secondary)
                        Button(tr("Retry loading price")) { Task { await store.load() } }.frame(minHeight:44)
                    }
                    if store.busy { ProgressView() }
                    if !store.message.isEmpty { Text(store.message).font(.footnote) }
                    Button(tr("Continue for free"),action:close)
                        .frame(maxWidth:.infinity,minHeight:44).foregroundStyle(.white).accessibilityIdentifier("continueFree")
                    Text(tr("Free includes %@ guides and ads. Press and hold to select a subject.",String(Guide.freeGuides.count)))
                        .font(.footnote).foregroundStyle(.secondary)
                    Button(tr("Restore purchases")) { Task { await store.restore() } }
                        .disabled(store.busy).font(.subheadline).frame(minHeight:44).accessibilityIdentifier("restorePro")
                }.multilineTextAlignment(.center)
            }.padding(.horizontal,22).padding(.vertical,18).frame(maxWidth:470).frame(maxWidth:.infinity)
        }.background(LinearGradient(colors:[gold.opacity(0.10),.clear],startPoint:.top,endPoint:.center).background(ink).ignoresSafeArea())
            .font(.body).tint(gold).preferredColorScheme(.dark)
            .task {
                if store.isPro { close(); return }
                store.message = ""
                await store.load()
            }
            .onChange(of:store.isPro) { if store.isPro { close() } }
    }
}
