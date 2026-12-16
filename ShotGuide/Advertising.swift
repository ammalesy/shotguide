import SwiftUI
import GoogleMobileAds
import UserMessagingPlatform

@MainActor final class AdPrivacy: ObservableObject {
    @Published private(set) var allowed = false
    @Published private(set) var optionsRequired = false
    @Published private(set) var presenting = false
    @Published private(set) var failed = false
    private var completed = false
    private var work: Task<Void, Never>?
    private var retryAfter = Date.distantPast

    private static let startup = Task { @MainActor in
        let configuration = MobileAds.shared.requestConfiguration
        configuration.publisherPrivacyPersonalizationState = .disabled
        configuration.setPublisherFirstPartyIDEnabled(false)
        configuration.coarseLocationCollectionEnabled = false
        _ = await MobileAds.shared.start()
    }

    func prepare(manual: Bool = false) {
        guard !completed, !presenting, manual || Date() >= retryAfter else { return }
        request(options: false)
    }

    func showOptions() {
        guard optionsRequired, !presenting else { return }
        request(options: true)
    }

    private func request(options: Bool) {
        allowed = false
        presenting = true
        failed = false
        work = Task { [weak self] in
            let consent = ConsentInformation.shared
            do {
                if options {
                    try await ConsentForm.presentPrivacyOptionsForm(from: nil)
                } else {
                    try await consent.requestConsentInfoUpdate(with: RequestParameters())
                    guard !Task.isCancelled else { return }
                    try await ConsentForm.loadAndPresentIfRequired(from: nil)
                }
                guard !Task.isCancelled else { return }
                if consent.canRequestAds { await Self.startup.value }
                guard !Task.isCancelled else { return }
                self?.completed = true
                self?.allowed = consent.canRequestAds
            } catch {
                guard !Task.isCancelled else { return }
                // An unavailable privacy service must never leave an empty ad slot.
                self?.failed = true
                self?.completed = false
                self?.retryAfter = Date().addingTimeInterval(60)
            }
            self?.optionsRequired = consent.privacyOptionsRequirementStatus == .required
            self?.presenting = false
            self?.work = nil
        }
    }

    func stop() {
        work?.cancel()
        work = nil
        allowed = false
        presenting = false
        completed = false
        failed = false
        optionsRequired = false
    }
}

struct AdFooter: View {
    let compact: Bool
    @State private var loaded = false

    static func height(compact: Bool, loaded: Bool) -> CGFloat {
        loaded ? (compact ? 32 : 50) + 8 : 0
    }

    var body: some View {
        AdContainer(compact: compact, loaded: $loaded)
            .frame(width: 320, height: loaded ? (compact ? 32 : 50) : 0)
            .clipped().allowsHitTesting(loaded).accessibilityHidden(!loaded)
            .frame(maxWidth: .infinity, minHeight: Self.height(compact: compact, loaded: loaded),
                   maxHeight: Self.height(compact: compact, loaded: loaded), alignment: .bottom)
            .background(Color.black)
    }
}

struct AdContainer: UIViewControllerRepresentable {
    let compact: Bool
    @Binding var loaded: Bool
    func makeUIViewController(context: Context) -> Host {
        Host(compact: compact, visible: $loaded)
    }
    func updateUIViewController(_ controller: Host, context: Context) {}
    static func dismantleUIViewController(_ controller: Host, coordinator: ()) { controller.stop() }

    final class Host: UIViewController, BannerViewDelegate {
        private let compact: Bool
        private let visible: Binding<Bool>
        private var banner: BannerView?
        private var retry: Task<Void, Never>?
        private var delay = 60
        private var stopped = false

        init(compact: Bool, visible: Binding<Bool>) {
            self.compact = compact
            self.visible = visible
            super.init(nibName: nil, bundle: nil)
        }
        required init?(coder: NSCoder) { nil }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            loadIfNeeded()
        }

        private func loadIfNeeded() {
            guard !stopped, banner == nil, retry == nil, view.window != nil,
                  ConsentInformation.shared.canRequestAds,
                  let id = Bundle.main.object(forInfoDictionaryKey:"ShotGuideBannerID") as? String,
                  id.hasPrefix("ca-app-pub-") else { return }
            guard view.window?.windowScene?.activationState == .foregroundActive else {
                scheduleRetry()
                return
            }
            let size = compact ? adSizeFor(cgSize: CGSize(width:320,height:32)) : AdSizeBanner
            let ad = BannerView(adSize:size)
            ad.rootViewController = self
            ad.delegate = self
            ad.adUnitID = id
            banner = ad
            #if DEBUG && targetEnvironment(simulator)
            if ProcessInfo.processInfo.environment["SG_NO_FILL"] == "1" {
                bannerView(ad, didFailToReceiveAdWithError: NSError(domain:"ShotGuideTest", code:1))
                return
            }
            #endif
            // Attach only a filled banner. A pending or failed request takes no space.
            ad.load(Request())
        }

        func bannerViewDidReceiveAd(_ ad: BannerView) {
            guard !stopped, ad === banner else { return }
            guard ConsentInformation.shared.canRequestAds else { removeBanner(); return }
            delay = 60
            if ad.superview == nil { view.addSubview(ad) }
            view.accessibilityIdentifier = "loadedAdBanner"
            visible.wrappedValue = true
        }

        func bannerView(_ ad: BannerView, didFailToReceiveAdWithError error: Error) {
            guard !stopped, ad === banner else { return }
            removeBanner()
            scheduleRetry()
        }

        private func removeBanner() {
            banner?.delegate = nil
            banner?.removeFromSuperview()
            banner = nil
            viewIfLoaded?.accessibilityIdentifier = nil
            if !stopped && visible.wrappedValue { visible.wrappedValue = false }
        }

        private func scheduleRetry() {
            let seconds = delay
            delay = min(900, delay * 2)
            retry = Task { [weak self] in
                do { try await Task.sleep(for: .seconds(seconds)) } catch { return }
                self?.retry = nil
                self?.loadIfNeeded()
            }
        }

        func stop() {
            stopped = true
            retry?.cancel()
            retry = nil
            removeBanner()
        }
    }
}
