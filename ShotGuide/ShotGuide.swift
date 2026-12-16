import SwiftUI
import PhotosUI
import Combine
@main struct ShotGuideApp:App {
    init() {
        let defaults = UserDefaults.standard
        if let key = defaults.string(forKey:"guide"), Guide.migrated(key) != key {
            if key == "Golden ratio" { defaults.set(true,forKey:"spiralSquares") }
            defaults.set(Guide.migrated(key),forKey:"guide")
        }
        if let ids = defaults.string(forKey:"favoriteGuides") {
            var seen = Set<String>()
            let updated = ids.split(separator:"|").map { Guide.migrated(String($0)) }.filter { seen.insert($0).inserted }
            defaults.set(updated.joined(separator:"|"),forKey:"favoriteGuides")
        }
        #if DEBUG && targetEnvironment(simulator)
        if let initial = ProcessInfo.processInfo.environment["SG_INITIAL_GUIDE"] {
            UserDefaults.standard.set(initial,forKey:"guide")
        }
        if ProcessInfo.processInfo.environment["SG_FIRST_RUN"] == "1" {
            for key in ["introComplete","tourDone","language"] { UserDefaults.standard.removeObject(forKey:key) }
        }
        #endif
    }
    @StateObject private var store = ProStore()
    var body:some Scene {
        WindowGroup {
            StartView().preferredColorScheme(.dark)
                .environmentObject(store)
                .task { await store.observe() }
                .task { await store.recover() }
        }
    }
}
enum Tab:String,CaseIterable {
    case library = "Guide Item", camera = "Camera", settings = "Settings"
    var icon:String { self == .camera ? "camera.fill" : self == .library ? "square.grid.2x2" : "gearshape" }
}
enum Panel:Int,Identifiable {
    case controls,photo,guide,filters,review
    var id:Int { rawValue }
}
enum Ratio:String,CaseIterable {
    case standard = "4:3", square = "1:1", wide = "16:9"
    var value:CGFloat { self == .standard ? 0.75 : self == .square ? 1 : 9/16 }
}
let ink = Color(red:0.055,green:0.057,blue:0.064)
struct AutoCaptureGate {
    static let minimumScore = 95
    static let interval:TimeInterval = 2
    private(set) var lastShot:TimeInterval?
    func ready(score:Int?,now:TimeInterval)->Bool {
        guard let score,score >= Self.minimumScore else { return false }
        return lastShot.map { now - $0 >= Self.interval } ?? true
    }
    mutating func record(_ time:TimeInterval) { lastShot = time }
}

struct MainView:View {
    @StateObject var camera = Camera()
    @StateObject var ads = AdPrivacy()
    var freeAdsEligible:Bool { store.checked && !store.isPro && tourDone }
    var canPrepareAds:Bool {
        freeAdsEligible && phase == .active && panel == nil && !showingPro &&
        !choosingPhoto && camera.status != .starting && !shooting && !autoCapture
    }
    @EnvironmentObject var store:ProStore
    @AppStorage("language") var language = "th"
    @AppStorage("tourDone") var tourDone = false
    @AppStorage("showLevel") var showLevel = true
    @AppStorage("lowLight") var lowLight = true
    @State var showingPro = false
    @State var advice:SceneAdvice?
    @State var reviewFailed = false
    @State var standaloneReviewBox:CGRect?
    @State var assistedEV:Float = 0
    @State var manualEV = false
    @State var exposureExpanded = false
    @State var darkCount = 0
    @Environment(\.verticalSizeClass) var verticalClass
    @Environment(\.scenePhase) var phase
    @AppStorage("theme") var theme = Theme.amber
    @AppStorage("guide") private var savedGuide = Guide.thirds
    @State var pendingGuide:Guide?
    var guide:Guide {
        get { savedGuide.accessible(pro:store.isPro) }
        nonmutating set {
            guard !newValue.requiresPro || store.isPro else {
                pendingGuide = newValue
                showingPro = true
                return
            }
            savedGuide = newValue
        }
    }
    @AppStorage("opacity") var opacity = 0.7
    @AppStorage("spiralSquares") var spiralSquares = true
    @AppStorage("flip") var flip = false
    @AppStorage("mirror") var mirror = true
    @AppStorage("haptics") var haptics = true
    @AppStorage("ratio") var ratio = Ratio.standard
    @AppStorage("tips") var tips = false
    @AppStorage("favoriteGuides") var favoriteIDs = ""
    @State var guideGroup:GuideGroup = .all
    @State var guideQuery = ""
    @State var favoritesOnly = false
    @AppStorage("smart") var smart = true
    var availableGuides:[Guide] {
        Guide.available(pro:store.isPro)
    }
    @AppStorage("manualLook") var manualLook = Look.original
    @AppStorage("automaticLook") var automaticLook = false
    @State var automaticChoice = Look.original
    @State var candidate = Look.original
    @State var repetitions = 0
    @State var reading = Reading()
    @State var editingBox:SubjectBox?
    @State var completedSuggestion:CompletedSuggestion?
    var currentSuggestion:CompletedSuggestion? {
        guard let id = analysisID, completedSuggestion?.version == id else { return nil }
        return completedSuggestion
    }
    var namedReading:Reading {
        var value = reading
        if let detectedSubject = currentSuggestion?.name, !value.items.isEmpty {
            value.objectName = detectedSubject
            value.items[0] = SelectedPoint(point:value.items[0].point,name:detectedSubject,bounds:value.items[0].bounds)
        }
        return value
    }
    var analysisID:Int? {
        guard tourDone, store.isPro, !showingPro, phase == .active,tab == .camera,smart,guide != .off,
              !waitingForSelection,!reading.lost,reading.subject != nil,!reading.items.isEmpty else { return nil }
        return reading.selectionVersion
    }
    var analyzingSubject:Bool {
        guard store.isPro, smart, guide != .off, panel != .review else { return false }
        return waitingForSelection || (analysisID != nil && currentSuggestion == nil)
    }
    @State var adding = false
    @State var detailIndex = 0
    @State var waitingForSelection = false
    var activeLook:Look { store.isPro ? (automaticLook ? automaticChoice : manualLook) : .original }
    @State var tab = Tab.camera
    @State var panel:Panel?
    @State var flash = 0
    @State var timer = 0
    @State var autoCapture = false
    @State private var captureTicks = Timer.publish(every:0.1,on:.main,in:.common).autoconnect()
    @State var gate = AutoCaptureGate()
    @State var readingTime:TimeInterval = 0
    @State var autoCount = 0
    @State var choosingPhoto = false
    @State var countdown = 0
    @State var clock:Task<Void,Never>?
    @State var zoom:CGFloat = 1
    @State var pinch:CGFloat?
    @State var ev:Float = 0
    @State var marker:CGPoint?
    @State var blink = false
    @State var imported:PhotosPickerItem?
    @State var picked:UIImage?
    @State var loading = false
    @State var orientation = CameraOrientation.portrait
    var wide:Bool { verticalClass == .compact || (verticalClass == nil && orientation.wide) }
    var frameRatio:CGFloat { wide ? 1/ratio.value : ratio.value }
    var switchLayout:AnyLayout { wide ? AnyLayout(HStackLayout(spacing:0)) : AnyLayout(VStackLayout(spacing:0)) }
    var controlLayout:AnyLayout { wide ? AnyLayout(VStackLayout(spacing:2)) : AnyLayout(HStackLayout(spacing:2)) }
    var accent:Color { theme.color }
    var shooting:Bool { countdown > 0 || camera.busy }
    var shell:some View {
        switchLayout {
            switch tab {
            case .camera: cameraPage
            case .library: library
            case .settings: settings
            }
            Divider().overlay(.white.opacity(0.07))
            controlLayout {
                ForEach(Tab.allCases,id:\.self) { item in
                    Button {
                        tab = item
                    } label:{
                        VStack(spacing:3) {
                            Image(systemName:item.icon).font(.system(size:20,weight:.medium)).frame(height:25)
                            Text(tr(item.rawValue)).lineLimit(1).minimumScaleFactor(0.68).font(.system(size:11,weight:.medium))
                        }.frame(maxWidth:.infinity,maxHeight:wide ? .infinity : 57).frame(minHeight:52).contentShape(Rectangle())
                    }.accessibilityIdentifier("tab-"+item.rawValue).foregroundStyle(tab == item ? accent : .white.opacity(0.6))
                    .accessibilityAddTraits(tab == item ? .isSelected : [])
                }
            }.padding(.horizontal,wide ? 0 : 16).frame(width:wide ? 64 : nil,height:wide ? nil : 57)
        }
        .safeAreaInset(edge:.bottom,spacing:0) {
            if freeAdsEligible && ads.allowed {
                AdFooter(compact:wide).id(wide)
            }
        }
        .onChange(of:canPrepareAds,initial:true) {
            if canPrepareAds { ads.prepare() }
        }
        .onChange(of:store.isPro) {
            if store.isPro { ads.stop() }
        }
        .onChange(of:ads.presenting) {
            if ads.presenting { cancel(); autoCapture = false }
        }
        .background(OrientationReader(orientation:$orientation).allowsHitTesting(false))
        .onChange(of:orientation) {
            cancel(); marker = nil; camera.rotate(orientation)
            camera.focus(CGPoint(x:0.5,y:0.5))
            refreshCoach(ratio:orientation.wide ? 1/ratio.value : ratio.value)
            if camera.status == .demo { refreshPreview() }
        }
        .background(ink.ignoresSafeArea()).tint(accent).buttonStyle(.plain)
        .onAppear {
            #if DEBUG
            if let t = Tab(rawValue:ProcessInfo.processInfo.environment["SG_TAB"] ?? "") { tab = t }
            #endif
            sync()
        }
    }
    var observing:some View {
        shell.onReceive(camera.coach.$reading) { next in
            if next.selectionVersion != reading.selectionVersion { waitingForSelection = false }
            if next.items.isEmpty || next.lost || next.items.count >= 3 { adding = false }
            if !next.items.indices.contains(detailIndex) { detailIndex = 0 }
            reading = next
            meter(next.light)
            readingTime = CACurrentMediaTime()
            if store.isPro && automaticLook { selectLook(next) }
        }
        .background {
            if autoCapture { Color.clear.onReceive(captureTicks) { _ in checkAutoCapture() } }
        }
        .onChange(of:analysisID) {
            if analysisID == nil { completedSuggestion = nil }
        }
        .onChange(of:waitingForSelection || analysisID != nil) {
            if panel == .review, standaloneReviewBox == nil, advice == nil, !waitingForSelection, analysisID == nil {
                reviewFailed = true
            }
        }
        .task(id:analysisID) {
            guard let id = analysisID, currentSuggestion == nil else { return }
            let result = await camera.coach.temporaryAdvice(flip:flip,language:language,selection:id)
            guard !Task.isCancelled, analysisID == id else { return }
            let completed = CompletedSuggestion(version:id,advice:result)
            completedSuggestion = completed
            if panel == .review, standaloneReviewBox == nil, advice == nil {
                advice = completed.advice
                reviewFailed = advice == nil
            }
        }
        .onChange(of:smart) { if !smart { autoCapture = false }; refreshCoach() }
        .onChange(of:automaticLook) { automaticChoice = automaticLook ? Look.choose(reading,guide:guide) : .original; if !smart { refreshCoach() } }
        .onChange(of:activeLook) { refreshPreview() }
         .onChange(of:guide) {
            if guide == .off { autoCapture = false; camera.coach.select(nil) }
            if store.isPro && automaticLook { automaticChoice = Look.choose(reading,guide:guide) }
        }
        .onChange(of:camera.sceneIndex) { refreshCoach(); refreshPreview() }
    }
    var monitored:some View {
        observing.onChange(of:phase) { sync() }
        .onChange(of:tab) { sync() }
        .onChange(of:tourDone) { sync() }
        .onChange(of:camera.status) { if camera.status != .ready && camera.status != .demo { editingBox = nil; cancel(); camera.coach.select(nil) } }
        .onChange(of:zoom) { camera.adjust(zoom,effectiveEV); if camera.status == .demo { refreshCoach(); refreshPreview() } }
        .onChange(of:effectiveEV) { camera.adjust(zoom,effectiveEV); if camera.status == .demo { refreshPreview() } }
        .onChange(of:camera.maxZoom) { zoom = min(camera.maxZoom,zoom) }
        .onChange(of:camera.flashAvailable) { if !camera.flashAvailable { flash = 0 } }
        .onChange(of:ratio) { refreshCoach(); refreshPreview(); marker = nil; camera.focus(CGPoint(x:0.5,y:0.5)) }
    }
    var body:some View {
        monitored.sheet(item:$panel) { p in
            Group {
                switch p {
                case .review: reviewPage
                case .filters: filters.presentationDetents([.height(265),.large]).presentationBackgroundInteraction(.enabled)
                case .controls: controls.presentationDetents([.medium,.large])
                case .photo: photo
                case .guide: instructions.presentationDetents([.medium,.large])
                }
            }.presentationDragIndicator(.visible).tint(accent)
        }
        .sheet(isPresented:$showingPro,onDismiss:{
            if store.isPro, let pendingGuide { guide = pendingGuide; tab = .camera }
            pendingGuide = nil
        }) { ProOffer { showingPro = false } }
        .disabled(!tourDone)
        .allowsHitTesting(tourDone)
        .accessibilityHidden(!tourDone)
        .overlay { if !tourDone { CameraTour(finished:$tourDone) } }
        .onChange(of:showingPro) {
            if showingPro { cancel(); autoCapture = false }
        }
        .task(id:phase) {
            if phase == .active { await store.refresh() }
        }
        .onChange(of:store.isPro) {
            if !store.isPro {
                if panel == .review || panel == .filters { panel = nil }
                if editingBox?.opensReview == true { editingBox = nil }
                automaticLook = false; manualLook = .original; advice = nil
            }
            refreshPreview()
        }
        .onChange(of:lowLight) { assistedEV = 0; darkCount = 0; meter(reading.light) }
        .onChange(of:camera.error) { if camera.error != nil { autoCapture = false } }
        .alert("ShotGuide",isPresented:Binding(get:{camera.error != nil},set:{ if !$0 { camera.error = nil } })) {
            if let data = camera.unsaved {
                Button(tr("ลองบันทึกอีกครั้ง")) { camera.save(data) }
                Button(tr("เปิดการตั้งค่า")) { openSettings() }
            }
            Button(tr("ปิด"),role:.cancel) {}
        } message:{ Text(tr(camera.error ?? "")) }
        .task(id:imported) {
            guard let imported else { return }
            loading = true
            defer { loading = false }
            if let data = try? await imported.loadTransferable(type:Data.self),let image = UIImage(data:data) {
                picked = image; panel = .photo
            } else { camera.error = tr("เปิดรูปภาพไม่ได้") }
            self.imported = nil
        }
    }
    func sync() {
        let on = tourDone && phase == .active && tab == .camera
        if !on { exposureExpanded = false; autoCapture = false; cancel(); marker = nil; camera.focus(CGPoint(x:0.5,y:0.5)) }
        camera.run(on)
        refreshCoach()
        if on { refreshPreview() }
    }
    func selectLook(_ next:Reading) {
        let look = Look.choose(next,guide:guide)
        repetitions = look == candidate ? repetitions+1 : 1
        candidate = look
        if repetitions >= 3 || camera.status == .demo || automaticChoice == .original { automaticChoice = look }
    }
    func refreshCoach(ratio:CGFloat? = nil) {
        editingBox = nil; adding = false; waitingForSelection = false; detailIndex = 0
        reading = Reading()
        camera.coach.update(enabled:tourDone && tab == .camera && phase == .active,ratio:ratio ?? frameRatio,scene:camera.sceneIndex,zoom:zoom)
    }
    func refreshPreview() {
        guard tourDone else { return }
        camera.coach.preview.set(activeLook,demo:camera.status == .demo ? demoFrame(camera.sceneIndex,ratio:frameRatio) : nil,ev:effectiveEV)
    }
    func openSettings() { if let url = URL(string:UIApplication.openSettingsURLString) { UIApplication.shared.open(url) } }
    func cancel() { clock?.cancel(); countdown = 0 }
    func shutter() {
        if countdown > 0 { cancel(); return }
        if camera.unsaved != nil { picked = nil; panel = .photo; return }
        clock = Task { @MainActor in
            countdown = timer
            while countdown > 0 {
                do { try await Task.sleep(for:.seconds(1)) } catch { return }
                countdown -= 1
            }
            guard !Task.isCancelled else { return }
            takePhoto()
        }
    }
    func takePhoto() {
        guard !shooting, camera.unsaved == nil, camera.status == .ready || camera.status == .demo else { return }
        if haptics { UIImpactFeedbackGenerator(style:.medium).impactOccurred() }
        camera.shoot(ratio:frameRatio,flash:flash,zoom:zoom,ev:effectiveEV,mirror:mirror,look:activeLook,orientation:orientation)
        gate.record(CACurrentMediaTime())
        blink = true
        withAnimation(.easeOut(duration:0.22)) { blink = false }
    }
    func checkAutoCapture() {
        let now = CACurrentMediaTime()
        guard !ads.presenting, !exposureExpanded, tourDone, autoCapture, smart, guide != .off, phase == .active, tab == .camera,
              panel == nil, !showingPro, !store.busy, !choosingPhoto, !loading, imported == nil, pinch == nil,
              !shooting, camera.unsaved == nil, camera.error == nil,
              camera.status == .demo || (camera.status == .ready && now-readingTime < 0.5),
              editingBox == nil, !adding, !waitingForSelection, !reading.lost, gate.ready(score:composition.total.map { Int($0) },now:now)
        else { return }
        takePhoto()
        autoCount += 1
    }
    // Keep one preview layer connected while the controls move around it.
    var cameraPage:some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let small = h < 650
            let top:CGFloat = small ? 44 : 54
            let strip:CGFloat = small ? 64 : 74
            let bar:CGFloat = small ? 76 : 90
            let imageH = wide ? max(1,min((w-220)/frameRatio,h)) : max(1,min(w/frameRatio,h-top-strip-bar-4))
            let gap = max(0,(h-top-strip-bar-imageH)/2)
            let finderSize = CGSize(width:imageH*frameRatio,height:imageH)
            ZStack(alignment:.topLeading) {
                // Keep the tour independent of the permission dialog and live camera gestures.
                Group {
                    if tourDone { finder }
                    else {
                        Image(uiImage:sample(0)).resizable().scaledToFill()
                            .frame(width:imageH*frameRatio,height:imageH)
                            .overlay { Overlay(guide:guide,flip:flip).opacity(opacity) }
                    }
                }.frame(width:imageH*frameRatio,height:imageH)
                    .clipShape(RoundedRectangle(cornerRadius:15))
                    .position(x:wide ? w/2+20 : w/2,y:wide ? h/2 : top+imageH/2)
                if let draft = editingBox {
                    BoxEditor(box:Binding(get:{ editingBox ?? draft },set:{ if editingBox != nil { editingBox = $0 } }),accent:accent)
                        .frame(width:imageH*frameRatio,height:imageH)
                        .clipShape(RoundedRectangle(cornerRadius:15))
                        .position(x:wide ? w/2+20 : w/2,y:wide ? h/2 : top+imageH/2)
                    boxActions.frame(width:wide ? 90 : w,height:wide ? h : bar)
                        .position(x:wide ? w-45 : w/2,y:wide ? h/2 : top+imageH+gap+strip)
                    Text(tr(wide ? "Move the box or drag its corners" : (draft.opensReview ? "Frame your subject for analysis" : "Frame the subject")))
                        .multilineTextAlignment(.center).font(.subheadline.bold()).minimumScaleFactor(0.7)
                        .frame(width:wide ? 103 : w-32,height:wide ? h-12 : top)
                        .position(x:wide ? 56 : w/2,y:wide ? h/2 : top/2)
                } else {
                Group {
                    if wide {
                        ScrollView(.vertical,showsIndicators:false) { toolbar(finderSize) }
                            .frame(width:48,height:min(h,camera.flashAvailable ? 276 : 230))
                    } else { toolbar(finderSize).frame(width:w,height:top) }
                }.position(x:wide ? 24 : w/2,y:wide ? h/2 : top/2).disabled(shooting)
                guideStrip.frame(width:wide ? 82 : w,height:wide ? h : strip)
                    .position(x:wide ? 89 : w/2,y:wide ? h/2 : top+imageH+gap+strip/2)
                    .disabled(shooting)
                captureBar.frame(width:wide ? 90 : w,height:wide ? h : bar)
                    .position(x:wide ? w-45 : w/2,y:wide ? h/2 : h-gap-bar/2)
                }
            }.frame(width:w,height:h)
        }
    }
    func toolbar(_ finderSize:CGSize)->some View {
        controlLayout {
            if !wide {
            Group {
                if store.isPro {
                    Text("Shot Guide \(Text(verbatim: "Pro").foregroundStyle(accent))")
                } else {
                    Text(verbatim: "ShotGuide")
                }
            }
            .lineLimit(1).minimumScaleFactor(0.55)
            .font(.system(size:20,weight:.bold,design:.rounded)).tracking(-0.6).padding(.leading,4)
            Spacer(minLength:0)
            }
            reviewButton(finderSize)
            Button { if store.isPro { panel = .filters } else { showingPro = true } } label:{
                Image(systemName:"camera.filters").frame(width:38,height:44).foregroundStyle(store.isPro && (automaticLook || activeLook != .original) ? accent : Color.white).proLock(!store.isPro)
            }.accessibilityIdentifier("Filters").accessibilityLabel(tr("Filters"))
            if camera.flashAvailable {
                Button { flash = (flash+1)%3 } label:{
                    Image(systemName:["bolt.slash","bolt.fill","bolt.badge.automatic"][flash])
                        .frame(width:42,height:44).foregroundStyle(flash == 0 ? Color.white : accent)
                }.accessibilityLabel([tr("Flash off"),tr("Flash on"),tr("Auto flash")][flash])
            }
            Menu {
                ForEach(Ratio.allCases,id:\.self) { r in Button(r.rawValue) { ratio = r } }
            } label:{ Text(ratio.rawValue).font(.system(size:14,weight:.bold)).padding(.horizontal,5).overlay(RoundedRectangle(cornerRadius:4).stroke(lineWidth:1.5)).frame(width:46,height:44) }
            Menu {
                ForEach([0,3,5,10],id:\.self) { n in Button(n == 0 ? tr("Off") : "\(n)s") { timer = n } }
            } label:{ Group { if timer == 0 { Image(systemName:"timer") } else { Text("\(timer)s").foregroundStyle(accent) } }.frame(width:44,height:44) }.accessibilityLabel(tr("Timer"))
            Button { panel = .controls } label:{ Image(systemName:"slider.horizontal.3").frame(width:42,height:44) }.accessibilityIdentifier("Camera controls").accessibilityLabel(tr("Camera controls"))
        }.font(.system(size:19,weight:.medium)).padding(.leading,wide ? 0 : 17).padding(.trailing,wide ? 0 : 8)
    }
    @ViewBuilder var finder:some View {
        GeometryReader { size in
            ZStack {
                switch camera.status {
                case .ready: Live(session:camera.session,orientation:orientation,front:camera.frontFacing) { p,devicePoint,hold in
                    focus(p,devicePoint,hold,size:size.size)
                }
                case .demo:
                    Image(uiImage:demoFrame(camera.sceneIndex,ratio:frameRatio)).resizable().scaledToFill()
                        .frame(width:size.size.width,height:size.size.height).scaleEffect(zoom)
                        .brightness(Double(effectiveEV)*0.15).contentShape(Rectangle())
                        .allowsHitTesting(false)
                    Live(session:nil,orientation:orientation,front:false) { p,_,hold in
                        focus(p,.zero,hold,size:size.size)
                    }.accessibilityElement().accessibilityLabel(tr("Viewfinder")).accessibilityIdentifier("viewfinder")
                case .starting: ProgressView()
                case .blocked: notice(tr("อนุญาตให้ใช้กล้องเพื่อเริ่มถ่ายภาพ"),tr("เปิดการตั้งค่า"),openSettings)
                case .unavailable,.interrupted: notice(tr("กล้องไม่พร้อมใช้งาน"),tr("ลองอีกครั้ง"),sync)
                }
                if camera.status == .demo || camera.status == .ready {
                    if activeLook != .original || camera.status == .demo {
                        ProcessedFrame(preview:camera.coach.preview,zoom:camera.status == .demo ? zoom : 1)
                    }
                    if editingBox == nil {
                    if !(smart && guide == .triangle && reading.items.count == 3 && !reading.lost) {
                        Overlay(guide:guide,flip:flip).opacity(opacity)
                    }
                    if smart && guide != .off {
                        if reading.items.count > 1 {
                            MultipleMarks(reading:reading,layout:composition,guide:guide,opacity:opacity,remove:remove,promote:promote)
                        } else if let hint = reading.match(guide,flip:flip,ratio:frameRatio) {
                            TargetMark(hint:hint,color:accent)
                        }
                    }
                    if showLevel && phase == .active && tab == .camera && panel == nil && !showingPro && tourDone {
                        HorizonLevel(wide: orientation.wide, front: camera.frontFacing)
                    }
                    if store.isPro,smart,guide != .off,reading.items.isEmpty,!waitingForSelection,
                       let candidate = reading.candidates.first {
                        Circle().strokeBorder(accent.opacity(0.9),style:StrokeStyle(lineWidth:1.6,dash:[5,4]))
                            .frame(width:36,height:36).shadow(radius:2)
                            .position(x:candidate.point.x*size.size.width,y:candidate.point.y*size.size.height)
                            .allowsHitTesting(false).accessibilityHidden(true)
                    }
                    if let marker {
                        Rectangle().stroke(accent,lineWidth:1.5).frame(width:68,height:68)
                            .accessibilityElement().accessibilityIdentifier("focusMarker")
                            .position(marker).allowsHitTesting(false)
                    }
                    VStack(spacing:wide ? 3 : 8) {
                        HStack(spacing:5) {
                            if smart && guide != .off {
                                ScorePill(score:composition.total,color:accent)
                                if autoCapture {
                                    Label("2s",systemImage:"camera.fill").font(.caption.bold())
                                        .padding(8).background(accent,in:Capsule()).foregroundStyle(.black)
                                        .accessibilityElement(children:.ignore).accessibilityIdentifier("autoStatus")
                                        .accessibilityLabel(tr("ถ่ายอัตโนมัติเมื่อได้ 95 คะแนนขึ้นไป ทุก 2 วินาที"))
                                        .accessibilityValue(tr("เปิด · %@",String(autoCount)))
                                        .allowsHitTesting(false)
                                }
                            }
                            Spacer(minLength:0)
                            if camera.minEV < camera.maxEV { exposureControl }
                        }
                        if autoCapture && reading.items.isEmpty && size.size.height > 280 {
                            Text(tr("ถ่ายทุก 2 วิ เมื่อได้ 95 คะแนนขึ้นไป")).font(.caption.bold()).padding(7).background(.black.opacity(0.65),in:Capsule()).allowsHitTesting(false)
                        }
                        if analyzingSubject {
                            SubjectProgress().allowsHitTesting(false)
                        } else if let best = currentSuggestion?.guide {
                            Button { guide = best } label:{
                                HStack(spacing:5) {
                                    Image(systemName:best == guide ? "checkmark" : "sparkles").foregroundStyle(accent)
                                    Text(suggestionTitle + " · " + (guide == best ? tr("เหมาะกับ ") : tr("แนะนำ ")) + tr(best.rawValue))
                                    if guide != best { Image(systemName:"chevron.right").font(.caption2) }
                                }.font(.caption.bold()).lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal,11).frame(height:30).background(.black.opacity(0.78),in:Capsule()).overlay { PrismBorder() }
                            }.accessibilityIdentifier("suggestion")
                        } else if currentSuggestion != nil {
                            Text(tr("Unable to analyze. Press and hold to try again."))
                                .font(.caption.bold()).padding(8).background(.black.opacity(0.8),in:Capsule())
                                .allowsHitTesting(false)
                        }
                        if tips && (!wide || (size.size.height > 300 && reading.items.isEmpty)) && guide != .off { Text(tr(guide.tip)).lineLimit(2).minimumScaleFactor(0.8).font(.footnote).padding(8).background(.black.opacity(0.6),in:RoundedRectangle(cornerRadius:10)) }
                        Spacer()
                        if smart && guide != .off { selectionControls.lineLimit(2).minimumScaleFactor(0.75) }
                        HStack(spacing:3) {
                            ForEach([1,2,3,5].filter { CGFloat($0) <= camera.maxZoom },id:\.self) { n in
                                let selected = Int(zoom.rounded(.down)) == n || n == 3 && zoom >= 4 && zoom < 5 || n == 5 && zoom > 5
                                Button { zoom = CGFloat(n) } label:{
                                    Text(selected ? String(format:"%g×",(zoom*10).rounded()/10) : "\(n)")
                                        .font(.system(size:14,weight:.semibold)).foregroundStyle(selected ? accent : .white)
                                        .frame(width:40,height:38).background(.white.opacity(selected ? 0.2 : 0),in:Capsule())
                                }
                            }
                        }.padding(3).background(.black.opacity(0.62),in:Capsule())
                    }.padding(wide ? 6 : 12).disabled(shooting && !autoCapture)
                    if (camera.status == .demo || activeLook != .original) && (!wide || size.size.width > 355) {
                        Text([camera.status == .demo ? "DEMO" : "",activeLook == .original ? "" : (automaticLook ? tr("Auto")+" · " : "")+activeLook.rawValue].filter { !$0.isEmpty }.joined(separator:"  "))
                            .font(.system(size:10,weight:.bold)).shadow(radius:2).padding(5).background(.black.opacity(0.46),in:Capsule())
                            .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.bottomLeading).padding(5).allowsHitTesting(false)
                    }
                    if countdown > 0 { Text("\(countdown)").font(.system(size:96,weight:.light)).shadow(radius:8) }
                    }
                    Color.black.opacity(blink ? 0.95 : 0).allowsHitTesting(false)
                }
            }.frame(width:size.size.width,height:size.size.height)
            .simultaneousGesture(MagnifyGesture().onChanged { v in
                guard !shooting, editingBox == nil else { return }
                if pinch == nil { pinch = zoom }
                zoom = min(camera.maxZoom,max(1,(pinch ?? 1)*v.magnification))
            }.onEnded { _ in pinch = nil })
        }
    }
    func notice(_ text:String,_ title:String,_ action:@escaping ()->Void)->some View {
        VStack(spacing:18) {
            Image(systemName:"camera").font(.largeTitle)
            Text(tr(text))
            Button(tr(title),action:action).foregroundStyle(accent)
        }
    }
    var suggestionTitle:String {
        if reading.items.count > 1 { return tr("%@ วัตถุ",String(reading.items.count)) }
        return currentSuggestion?.name ?? tr("Unidentified subject")
    }
    func focus(_ p:CGPoint,_ normalized:CGPoint,_ hold:Bool,size:CGSize) {
        guard !shooting, editingBox == nil else { return }
        exposureExpanded = false
        guard hold else {
            marker = p
            camera.focus(normalized)
            DispatchQueue.main.asyncAfter(deadline:.now()+1.6) { if marker == p { marker = nil } }
            return
        }
        guard smart,guide != .off,size.width > 0,size.height > 0 else { return }
        if let i = reading.items.firstIndex(where:{ item in
            guard let point = item.point else { return false }
            return hypot(point.x*size.width-p.x,point.y*size.height-p.y) <= 19
        }) {
            if i > 0 { promote(i) }
            else if let point = reading.items[i].point {
                editingBox = SubjectBox(point:point,index:0,size:size,existing:reading.items[0].bounds)
            }
            return
        }
        let index = missingIndex ?? (adding ? reading.items.count : 0)
        guard index < 3 else { return }
        editingBox = SubjectBox(point:CGPoint(x:p.x/size.width,y:p.y/size.height),index:index,size:size)
    }
    var guideStrip:some View {
        CameraGuideStrip(guide:guide,isPro:store.isPro,wide:wide,flipped:flip,accent:accent,language:language) { next in
            guide = next
            if haptics { UISelectionFeedbackGenerator().selectionChanged() }
        }.equatable().id(wide)
    }
    var captureBar:some View {
        controlLayout {
            if let last = camera.last {
                Button { picked = nil; panel = .photo } label:{
                    Image(uiImage:last).resizable().scaledToFill().frame(width:48,height:48).clipShape(RoundedRectangle(cornerRadius:12))
                }.accessibilityIdentifier("lastPhoto").accessibilityLabel(tr("Last photo")).disabled(shooting)
            } else {
                Button { choosingPhoto = true } label:{
                    Image(systemName:loading ? "hourglass" : "photo.on.rectangle").frame(width:48,height:48).background(.white.opacity(0.1),in:RoundedRectangle(cornerRadius:13))
                }.disabled(shooting).accessibilityLabel(tr("Photos")).photosPicker(isPresented:$choosingPhoto,selection:$imported,matching:.images)
            }
            Spacer()
            Button(action:shutter) {
                ZStack {
                    Circle().strokeBorder(.white,lineWidth:3.5).frame(width:74,height:74)
                    if camera.busy { ProgressView() }
                    else if countdown > 0 { RoundedRectangle(cornerRadius:5).fill(accent).frame(width:25,height:25) }
                    else if camera.unsaved != nil { Image(systemName:"exclamationmark.triangle").foregroundStyle(accent) }
                    else { Circle().fill(.white).frame(width:61,height:61) }
                }
            }.accessibilityIdentifier("shutter").accessibilityLabel(countdown > 0 ? tr("Cancel timer") : tr("Take photo"))
                .disabled(camera.busy || (camera.status != .ready && camera.status != .demo))
            Spacer()
            Button {
                exposureExpanded = false; zoom = 1; ev = 0; assistedEV = 0; manualEV = false; marker = nil; reading = Reading(); camera.flip()
            } label:{ Image(systemName:"arrow.triangle.2.circlepath.camera").frame(width:48,height:48).background(.white.opacity(0.1),in:Circle()) }
            .accessibilityLabel(camera.status == .demo ? tr("Next sample") : tr("Switch camera")).disabled(!camera.canFlip || shooting)
        }.font(.system(size:23,weight:.medium)).padding(wide ? .vertical : .horizontal,wide ? 16 : 38)
    }
}

// Live scoring must not rebuild the thumbnail list on every camera frame.
struct CameraGuideStrip:View,Equatable {
    let guide:Guide
    let isPro:Bool
    let wide:Bool
    let flipped:Bool
    let accent:Color
    let language:String
    let select:(Guide)->Void
    var guides:[Guide] { Guide.available(pro:isPro) }
    static func ==(a:Self,b:Self)->Bool {
        a.isPro == b.isPro && a.guide == b.guide && a.wide == b.wide && a.flipped == b.flipped &&
        a.accent == b.accent && a.language == b.language
    }
    var body:some View {
        ScrollViewReader { reader in
            let rail = wide ? AnyLayout(VStackLayout(spacing:3)) : AnyLayout(HStackLayout(spacing:3))
            rail {
                Menu {
                    Button(tr(Guide.off.rawValue)) { select(.off) }
                    ForEach(GuideGroup.allCases.dropFirst().filter { group in guides.contains { $0 != .off && $0.group == group } },id:\.self) { group in
                        Menu(tr(group.rawValue)) {
                            ForEach(guides.filter { $0 != .off && $0.group == group },id:\.self) { item in
                                Button(tr(item.rawValue)) { select(item) }
                            }
                        }
                    }
                } label:{
                    Image(systemName:"square.grid.2x2").frame(width:44,height:44)
                }.accessibilityLabel(tr("All guides")).accessibilityIdentifier("guideGroups")
                ScrollView(wide ? .vertical : .horizontal,showsIndicators:false) {
                    if wide { LazyVStack(spacing:10) { cards }.padding(.vertical,4) }
                    else { LazyHStack(spacing:7) { cards }.padding(.horizontal,3) }
                }
                .task {
                    await Task.yield()
                    guard !Task.isCancelled else { return }
                    if guides.contains(guide) { reader.scrollTo(guide,anchor:.center) }
                }
                .onChange(of:guide) {
                    reader.scrollTo(guide,anchor:.center)
                }
            }
        }
    }
    var cards:some View {
        ForEach(guides,id:\.self) { g in
            let selected = g == guide
            Button { select(g) } label:{
                VStack(spacing:4) {
                    GuidePhoto(guide:g,flipped:flipped).frame(width:40*g.photoRatio,height:40)
                        .clipShape(RoundedRectangle(cornerRadius:8))
                        .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(selected ? accent : .white.opacity(0.22),lineWidth:selected ? 2 : 1))
                    Text(tr(g.rawValue)).font(.system(size:11,weight:.semibold)).lineLimit(1).minimumScaleFactor(0.6)
                }.frame(width:wide ? 75 : 76,height:60)
                    .foregroundStyle(selected ? accent : .white.opacity(0.79))
                    .contentShape(Rectangle())
            }.id(g).accessibilityIdentifier("guide-"+g.rawValue).accessibilityAddTraits(selected ? .isSelected : [])
        }
    }
}
