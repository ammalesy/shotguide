import SwiftUI
import PhotosUI
import Combine
@main struct ShotGuideApp:App {
    #if DEBUG && targetEnvironment(simulator)
    init() {
        if ProcessInfo.processInfo.environment["SG_FIRST_RUN"] == "1" {
            for key in ["introComplete","tourDone","language"] { UserDefaults.standard.removeObject(forKey:key) }
        }
    }
    #endif
    var body:some Scene { WindowGroup { StartView().preferredColorScheme(.dark) } }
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
    @StateObject var store = PoseStore()
    @AppStorage("language") var language = "th"
    @AppStorage("tourDone") var tourDone = false
    @AppStorage("lowLight") var lowLight = true
    @AppStorage("poseDimming") var poseDimming = 0.78
    @State var packSelection:PosePack?
    @State var advice:SceneAdvice?
    @State var reviewFailed = false
    @State var assistedEV:Float = 0
    @State var manualEV = false
    @State var exposureOrigin:Float?
    @State var darkCount = 0
    @Environment(\.verticalSizeClass) var verticalClass
    @Environment(\.scenePhase) var phase
    @AppStorage("theme") var theme = Theme.amber
    @AppStorage("guide") var guide = Guide.thirds
    @AppStorage("opacity") var opacity = 0.7
    @AppStorage("flip") var flip = false
    @AppStorage("mirror") var mirror = true
    @AppStorage("haptics") var haptics = true
    @AppStorage("ratio") var ratio = Ratio.standard
    @AppStorage("tips") var tips = false
    @AppStorage("favoriteGuides") var favoriteIDs = ""
    @State var female = false
    @State var favoritesOnly = false
    @State var showPoseExample = true
    @AppStorage("smart") var smart = true
    var availableGuides:[Guide] {
        Guide.grids + Guide.portraits.filter { store.allows($0) && ($0 == guide || isFavorite($0)) }
    }
    @AppStorage("manualLook") var manualLook = Look.original
    @AppStorage("automaticLook") var automaticLook = false
    @State var automaticChoice = Look.original
    @State var candidate = Look.original
    @State var repetitions = 0
    @State var reading = Reading()
    @State var adding = false
    @State var detailIndex = 0
    @State var waitingForSelection = false
    var activeLook:Look { automaticLook ? automaticChoice : manualLook }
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
    @State var locked = false
    @State var blink = false
    @State var imported:PhotosPickerItem?
    @State var picked:UIImage?
    @State var loading = false
    @State var orientation = CameraOrientation.portrait
    var wide:Bool { verticalClass == .compact || (verticalClass == nil && orientation.wide) }
    var frameRatio:CGFloat { wide ? 1/ratio.value : ratio.value }
    var switchLayout:AnyLayout { wide ? AnyLayout(HStackLayout(spacing:0)) : AnyLayout(VStackLayout(spacing:0)) }
    var controlLayout:AnyLayout { wide ? AnyLayout(VStackLayout(spacing:2)) : AnyLayout(HStackLayout(spacing:2)) }
    @State var libraryPage = 0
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
        .background(OrientationReader(orientation:$orientation).allowsHitTesting(false))
        .onChange(of:orientation) {
            cancel(); marker = nil; locked = false; camera.rotate(orientation)
            camera.focus(CGPoint(x:0.5,y:0.5),lock:false)
            refreshCoach(ratio:orientation.wide ? 1/ratio.value : ratio.value)
            if camera.status == .demo { refreshPreview() }
        }
        .background(ink.ignoresSafeArea()).tint(accent).buttonStyle(.plain)
        .onAppear {
            #if DEBUG
            if ProcessInfo.processInfo.environment["SG_PORTRAIT"] == "1" { guide = .pose12 }
            if ProcessInfo.processInfo.environment["SG_FILTERS"] == "1" { panel = .filters }
            if ProcessInfo.processInfo.environment["SG_POSES"] == "1" { libraryPage = 1 }
            if ProcessInfo.processInfo.environment["SG_WOMEN"] == "1" { libraryPage = 1; female = true }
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
            if automaticLook { selectLook(next) }
        }
        .onChange(of:smart) { if !smart { autoCapture = false }; refreshCoach() }
        .onChange(of:automaticLook) { automaticChoice = automaticLook ? Look.choose(reading,guide:guide) : .original; if !smart { refreshCoach() } }
        .onChange(of:activeLook) { refreshPreview() }
         .onChange(of:guide) {
            #if targetEnvironment(simulator)
            if guide.pose { camera.sceneIndex = 6+guide.index } else if camera.sceneIndex >= 6 { camera.sceneIndex = 0 }
            #endif
            if guide.pose { female = guide.index >= 20; showPoseExample = true }
            if guide == .off { autoCapture = false; camera.coach.select(nil) }
            if automaticLook { automaticChoice = Look.choose(reading,guide:guide) }
        }
        .onChange(of:camera.sceneIndex) { refreshCoach(); refreshPreview() }
    }
    var monitored:some View {
        observing.onChange(of:phase) { sync() }
        .onChange(of:tab) { sync() }
        .onChange(of:camera.status) { if camera.status != .ready && camera.status != .demo { cancel(); camera.coach.select(nil) } }
        .onChange(of:zoom) { camera.adjust(zoom,effectiveEV); if camera.status == .demo { refreshCoach(); refreshPreview() } }
        .onChange(of:effectiveEV) { camera.adjust(zoom,effectiveEV); if camera.status == .demo { refreshPreview() } }
        .onChange(of:camera.maxZoom) { zoom = min(camera.maxZoom,zoom) }
        .onChange(of:camera.flashAvailable) { if !camera.flashAvailable { flash = 0 } }
        .onChange(of:ratio) { refreshCoach(); refreshPreview(); marker = nil; locked = false; camera.focus(CGPoint(x:0.5,y:0.5),lock:false) }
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
        .sheet(item:$packSelection) { packPage($0) }
        .overlay { if !tourDone { CameraTour(finished:$tourDone) } }
        .task { await store.observe() }
        .task(id:phase) {
            if phase == .active { await store.refresh(); if !store.allows(guide) { guide = .thirds } }
        }
        .onChange(of:store.owned) { if !store.allows(guide) { guide = .thirds } }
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
        let on = phase == .active && tab == .camera
        if !on { autoCapture = false; cancel(); marker = nil; locked = false; camera.focus(CGPoint(x:0.5,y:0.5),lock:false) }
        #if targetEnvironment(simulator)
        if guide.pose { camera.sceneIndex = 6+guide.index } else if camera.sceneIndex >= 6 { camera.sceneIndex = 0 }
        #endif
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
        adding = false; waitingForSelection = false; detailIndex = 0
        reading = Reading()
        camera.coach.update(enabled:tab == .camera && phase == .active,ratio:ratio ?? frameRatio,scene:camera.sceneIndex,zoom:zoom)
    }
    func refreshPreview() {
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
        guard exposureOrigin == nil, tourDone, autoCapture, smart, guide != .off, phase == .active, tab == .camera,
              panel == nil, !choosingPhoto, !loading, imported == nil, pinch == nil,
              !shooting, camera.unsaved == nil, camera.error == nil,
              camera.status == .demo || (camera.status == .ready && now-readingTime < 0.5),
              !adding, !waitingForSelection, !reading.lost, gate.ready(score:composition.total.map { Int($0) },now:now)
        else { return }
        takePhoto()
        autoCount += 1
    }
    var autoButton:some View {
        Button {
            autoCapture.toggle()
            if autoCapture { autoCount = 0 }
        } label: {
            HStack(spacing:4) {
                Image(systemName:autoCapture ? "camera.fill" : "camera")
                Text(autoCapture ? "2s" : tr("Auto"))
            }.font(.system(size:12,weight:.bold)).fixedSize()
                .padding(.horizontal,9).frame(height:33)
                .foregroundStyle(autoCapture ? Color.black : .white)
                .background(autoCapture ? accent : .black.opacity(0.65),in:Capsule())
                .frame(minHeight:42).contentShape(Rectangle())
        }
        .accessibilityIdentifier("autoCapture")
        .accessibilityLabel(tr("ถ่ายอัตโนมัติเมื่อได้ 95 คะแนนขึ้นไป ทุก 2 วินาที"))
        .accessibilityValue(autoCapture ? tr("เปิด · %@",String(autoCount)) : tr("ปิด"))
        .accessibilityAddTraits(autoCapture ? .isSelected : [])
        .background {
            if autoCapture {
                Color.clear.onReceive(captureTicks) { _ in checkAutoCapture() }
            }
        }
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
            ZStack(alignment:.topLeading) {
                finder.frame(width:imageH*frameRatio,height:imageH)
                    .clipShape(RoundedRectangle(cornerRadius:15))
                    .position(x:wide ? w/2+20 : w/2,y:wide ? h/2 : top+imageH/2)
                Group {
                    if wide {
                        ScrollView(.vertical,showsIndicators:false) { toolbar }
                            .frame(width:48,height:min(h,camera.flashAvailable ? 276 : 230))
                    } else { toolbar.frame(width:w,height:top) }
                }.position(x:wide ? 24 : w/2,y:wide ? h/2 : top/2).disabled(shooting)
                guideStrip.frame(width:wide ? 82 : w,height:wide ? h : strip)
                    .position(x:wide ? 89 : w/2,y:wide ? h/2 : top+imageH+gap+strip/2)
                    .disabled(shooting)
                captureBar.frame(width:wide ? 90 : w,height:wide ? h : bar)
                    .position(x:wide ? w-45 : w/2,y:wide ? h/2 : h-gap-bar/2)
            }.frame(width:w,height:h)
        }
    }
    var toolbar:some View {
        controlLayout {
            if !wide {
            Text("ShotGuide").lineLimit(1).minimumScaleFactor(0.65).font(.system(size:20,weight:.bold,design:.rounded)).tracking(-0.6).padding(.leading,4)
            Spacer()
            }
            reviewButton
            Button { panel = .filters } label:{
                Image(systemName:"camera.filters").frame(width:38,height:44).foregroundStyle(automaticLook || activeLook != .original ? accent : Color.white)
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
                        .onTapGesture { p in focus(p,.zero,false,size:size.size) }
                        .accessibilityLabel(tr("Viewfinder")).accessibilityIdentifier("viewfinder")
                case .starting: ProgressView()
                case .blocked: notice(tr("อนุญาตให้ใช้กล้องเพื่อเริ่มถ่ายภาพ"),tr("เปิดการตั้งค่า"),openSettings)
                case .unavailable,.interrupted: notice(tr("กล้องไม่พร้อมใช้งาน"),tr("ลองอีกครั้ง"),sync)
                }
                if camera.status == .demo || camera.status == .ready {
                    if activeLook != .original || camera.status == .demo {
                        ProcessedFrame(preview:camera.coach.preview,zoom:camera.status == .demo ? zoom : 1)
                    }
                    if !(smart && guide == .triangle && reading.items.count == 3 && !reading.lost) {
                        Overlay(guide:guide,flip:flip).opacity(guide.pose ? poseDimming : opacity)
                    }
                    if smart && guide != .off {
                        if reading.items.count > 1 {
                            MultipleMarks(reading:reading,layout:composition,guide:guide,opacity:opacity,remove:remove,promote:promote)
                        } else if let hint = reading.match(guide,flip:flip,ratio:frameRatio) {
                            TargetMark(hint:hint,color:accent)
                        }
                    }
                    if guide.pose {
                        Button { showPoseExample.toggle() } label:{
                            if showPoseExample {
                                GuidePhoto(guide:guide,flipped:flip).frame(width:wide ? 54 : 68,height:wide ? 72 : 91)
                                    .clipShape(RoundedRectangle(cornerRadius:10))
                                    .overlay(RoundedRectangle(cornerRadius:10).stroke(.white.opacity(0.7)))
                            } else {
                                Image(systemName:"person.crop.square").frame(width:34,height:34).background(.black.opacity(0.6),in:Circle())
                            }
                        }.accessibilityLabel(tr("แสดงหรือซ่อนภาพท่าโพส")).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading).padding(.top,wide ? 54 : 66).padding(.leading,10)
                    }
                    if let marker {
                        Rectangle().stroke(accent,lineWidth:1.5).frame(width:68,height:68)
                            .overlay(alignment:.top) { if locked { Text("AE/AF").font(.caption.bold()).foregroundStyle(accent).offset(y:-22) } }
                            .position(marker).allowsHitTesting(false)
                    }
                    VStack(spacing:wide ? 3 : 8) {
                        HStack(spacing:5) {
                            Button { panel = .guide } label:{
                                HStack(spacing:6) {
                                    Image(systemName:"viewfinder").foregroundStyle(accent)
                                    Text(tr(guide.rawValue)).lineLimit(1).minimumScaleFactor(0.65)
                                    Image(systemName:"chevron.down").font(.system(size:10,weight:.bold))
                                }.font(.system(size:13,weight:.semibold)).padding(.horizontal,12).frame(height:33).background(.black.opacity(0.56),in:Capsule())
                            }
                            Spacer(minLength:0)
                            if smart && guide != .off {
                                autoButton
                                ScorePill(score:composition.total,color:accent)
                            } else if camera.status == .demo { Text("DEMO").font(.system(size:10,weight:.bold)).tracking(1).padding(7).background(.black.opacity(0.45),in:Capsule()) }
                        }
                        if autoCapture && reading.items.isEmpty && size.size.height > 280 {
                            Text(tr("ถ่ายทุก 2 วิ เมื่อได้ 95 คะแนนขึ้นไป")).font(.caption.bold()).padding(7).background(.black.opacity(0.65),in:Capsule()).allowsHitTesting(false)
                        }
                        if smart,guide != .off,(!guide.pose || reading.items.count > 1),let best = reading.suggestion {
                            Button { guide = best } label:{
                                HStack(spacing:5) {
                                    Image(systemName:best == guide ? "checkmark" : "sparkles").foregroundStyle(accent)
                                    Text(suggestionTitle + " · " + (guide == best ? tr("เหมาะกับ ") : tr("แนะนำ ")) + tr(best.rawValue))
                                    if guide != best { Image(systemName:"chevron.right").font(.caption2) }
                                }.font(.caption.bold()).lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal,11).frame(height:30).background(.black.opacity(0.78),in:Capsule()).overlay { PrismBorder() }
                            }.accessibilityIdentifier("suggestion")
                        }
                        if tips && (!wide || (size.size.height > 300 && reading.items.isEmpty)) && !guide.pose && guide != .off { Text(tr(guide.tip)).lineLimit(2).minimumScaleFactor(0.8).font(.footnote).padding(8).background(.black.opacity(0.6),in:RoundedRectangle(cornerRadius:10)) }
                        Spacer()
                        if guide.pose && reading.items.count <= 1 && (!wide || (size.size.height > 290 && reading.items.isEmpty)) {
                            Text(tr(guide.tip)).lineLimit(2).minimumScaleFactor(0.8).font(.caption).multilineTextAlignment(.center).padding(7).background(.black.opacity(0.62),in:RoundedRectangle(cornerRadius:10))
                        }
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
                    if exposureOrigin != nil || assistedEV > 0 && !manualEV && lowLight {
                        Label(String(format:"%+.1f EV",effectiveEV),systemImage:manualEV ? "sun.max.fill" : "moon.stars.fill")
                            .font(.caption.bold().monospacedDigit()).padding(7).foregroundStyle(.yellow)
                            .background(.black.opacity(0.68),in:Capsule()).allowsHitTesting(false)
                            .frame(maxWidth:.infinity,alignment:.trailing).padding(.trailing,10)
                    }
                    if countdown > 0 { Text("\(countdown)").font(.system(size:96,weight:.light)).shadow(radius:8) }
                    Color.black.opacity(blink ? 0.95 : 0).allowsHitTesting(false)
                }
            }.frame(width:size.size.width,height:size.size.height)
            .simultaneousGesture(exposureDrag)
            .simultaneousGesture(MagnifyGesture().onChanged { v in
                guard !shooting else { return }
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
        return tr(reading.objectName ?? (reading.kind == .object ? tr("วัตถุที่เลือก") : reading.kind.rawValue))
    }
    func focus(_ p:CGPoint,_ normalized:CGPoint,_ hold:Bool,size:CGSize) {
        guard !shooting else { return }
        if smart && guide != .off && size.width > 0 && size.height > 0 {
            let location = CGPoint(x:p.x/size.width,y:p.y/size.height)
            if let i = reading.items.firstIndex(where:{ item in
                guard let point = item.point else { return false }
                return hypot(point.x*size.width-p.x,point.y*size.height-p.y) <= 18
            }) {
                if hold { promote(i) } else { remove(i) }
                return
            }
            if !hold {
                let index = missingIndex ?? (adding ? reading.items.count : 0)
                modify(.place(location,index))
                detailIndex = index
            }
        }
        marker = p; locked = hold
        camera.focus(normalized,lock:hold)
        DispatchQueue.main.asyncAfter(deadline:.now()+1.6) { if marker == p && !locked { marker = nil } }
    }
    var guideStrip:some View {
        CameraGuideStrip(guide:guide,wide:wide,flipped:flip,accent:accent,language:language,owned:store.owned) { next in
            if !store.allows(next) { packSelection = next.pack; return }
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
                zoom = 1; ev = 0; assistedEV = 0; manualEV = false; marker = nil; locked = false; reading = Reading(); camera.flip()
            } label:{ Image(systemName:"arrow.triangle.2.circlepath.camera").frame(width:48,height:48).background(.white.opacity(0.1),in:Circle()) }
            .accessibilityLabel(camera.status == .demo ? tr("Next sample") : tr("Switch camera")).disabled(!camera.canFlip || shooting)
        }.font(.system(size:23,weight:.medium)).padding(wide ? .vertical : .horizontal,wide ? 16 : 38)
    }
}

// Live scoring must not rebuild the thumbnail list on every camera frame.
struct CameraGuideStrip:View,Equatable {
    let guide:Guide
    let wide:Bool
    let flipped:Bool
    let accent:Color
    let language:String
    let owned:Set<String>
    let select:(Guide)->Void
    var group:Guide { category(for:guide) }
    func category(for item:Guide)->Guide {
        item.pose ? (item.index < 20 ? .pose00 : .pose20) : .off
    }
    var guides:[Guide] {
        switch group {
        case .pose00: return Array(Guide.portraits.prefix(20))
        case .pose20: return Array(Guide.portraits.suffix(20))
        default: return Guide.grids
        }
    }
    static func ==(a:Self,b:Self)->Bool {
        a.guide == b.guide && a.wide == b.wide && a.flipped == b.flipped &&
        a.accent == b.accent && a.language == b.language && a.owned == b.owned
    }
    var body:some View {
        ScrollViewReader { reader in
            let rail = wide ? AnyLayout(VStackLayout(spacing:3)) : AnyLayout(HStackLayout(spacing:3))
            rail {
                Menu {
                    jump("เส้นองค์ประกอบ","square.grid.3x3",.off,reader)
                    jump("ชาย","figure.stand",.pose00,reader)
                    jump("หญิง","figure.stand.dress",.pose20,reader)
                } label:{
                    Image(systemName:group == .off ? "rectangle.stack.fill" : (group == .pose00 ? "figure.stand" : "figure.stand.dress")).font(.system(size:17))
                        .foregroundStyle(accent).frame(width:40,height:40)
                        .background(.white.opacity(0.09),in:RoundedRectangle(cornerRadius:12))
                        .frame(width:46,height:46)
                }.accessibilityIdentifier("guideCategories").accessibilityLabel(tr("หมวดไกด์"))
                ScrollView(wide ? .vertical : .horizontal,showsIndicators:false) {
                    if wide { LazyVStack(spacing:10) { cards }.padding(.vertical,4) }
                    else { LazyHStack(spacing:7) { cards }.padding(.horizontal,3) }
                }
                .id(group)
                .task(id:group) {
                    await Task.yield()
                    guard !Task.isCancelled else { return }
                    if guides.contains(guide) { reader.scrollTo(guide,anchor:.center) }
                }
                .onChange(of:guide) {
                    withAnimation(.easeOut(duration:0.18)) { reader.scrollTo(guide,anchor:.center) }
                }
            }
        }
    }
    func jump(_ name:String,_ icon:String,_ first:Guide,_ reader:ScrollViewProxy)->some View {
        Button {
            if group == first { reader.scrollTo(first,anchor:wide ? .top : .leading) }
            else { select(first == .off ? .thirds : first) }
        } label:{ Label(tr(name),systemImage:icon) }.accessibilityIdentifier("jump-"+first.rawValue)
    }
    var cards:some View {
        ForEach(guides,id:\.self) { g in
            let selected = g == guide
            let locked = g.pack.map { !owned.contains($0.id) } ?? false
            Button { select(g) } label:{
                VStack(spacing:4) {
                    GuidePhoto(guide:g,flipped:flipped).frame(width:62,height:40)
                        .clipShape(RoundedRectangle(cornerRadius:8))
                        .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(selected ? accent : .white.opacity(0.22),lineWidth:selected ? 2 : 1))
                        .overlay(alignment:.bottomTrailing) {
                            if locked { Image(systemName:"lock.fill").font(.caption2).padding(4).background(.black.opacity(0.76),in:Circle()).padding(2) }
                        }
                    Text(tr(g.rawValue)).font(.system(size:11,weight:.semibold)).lineLimit(1).minimumScaleFactor(0.6)
                }.frame(width:wide ? 75 : 76,height:60)
                    .foregroundStyle(selected ? accent : .white.opacity(0.79))
                    .contentShape(Rectangle())
            }.id(g).accessibilityIdentifier("guide-"+g.rawValue).accessibilityAddTraits(selected ? .isSelected : [])
        }
    }
}
