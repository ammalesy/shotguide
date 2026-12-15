import SwiftUI
import Vision

struct SceneAdvice {
    let frame:CGImage
    let point:CGPoint?
    let name:String
    let guide:Guide
    let look:Look
    let dim:Bool
}
extension Coach {
    func inspect(_ frame:CGImage,_ reading:Reading)->SceneAdvice {
        let faces = VNDetectFaceRectanglesRequest()
        let focus = VNGenerateAttentionBasedSaliencyImageRequest()
        let handler = VNImageRequestHandler(cgImage:frame)
        for request in [faces as VNRequest,focus] {
            #if targetEnvironment(simulator)
            if let devices = try? request.supportedComputeStageDevices[.main] {
                for case .cpu(let cpu) in devices { request.setComputeDevice(.cpu(cpu),for:.main) }
            }
            #endif
            try? handler.perform([request])
        }
        var scene = reading
        let face = faces.results?.filter { $0.confidence > 0.6 }.max { $0.boundingBox.width < $1.boundingBox.width }
        let box = face?.boundingBox ?? focus.results?.first?.salientObjects?.first?.boundingBox
        let suggested = box.map { CGPoint(x:$0.midX,y:1-$0.midY) }
        if scene.lost { scene.subject = nil; scene.items = [] }
        let selected = scene.subject != nil
        let point = scene.subject ?? suggested
        if !selected,face != nil { scene.kind = (faces.results?.count ?? 0)>1 ? .group : .portrait }
        scene.subject = point ?? CGPoint(x:0.5,y:0.5)
        let guide = scene.suggestion ?? .thirds
        let name = selected ? scene.subjectName : (point == nil ? "Look for the strongest contrast" : scene.kind.rawValue)
        return SceneAdvice(frame:frame,point:point,name:tr(name),guide:guide,look:Look.choose(scene,guide:guide),dim:scene.light < 0.24)
    }
}
struct PrismBorder:View {
    @Environment(\.accessibilityReduceMotion) var reduce
    @Environment(\.scenePhase) var phase
    var body:some View {
        TimelineView(.animation(minimumInterval:1/30,paused:reduce || phase != .active)) { context in
            let angle = reduce ? 0 : context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy:4)*90
            let paint = AngularGradient(colors:[.cyan,.blue,.purple,.pink,.orange,.yellow,.mint,.cyan],center:.center,angle:.degrees(angle))
            Capsule().strokeBorder(paint,lineWidth:1.8)
                .background(Capsule().stroke(paint,lineWidth:3).blur(radius:4).opacity(0.7))
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}
extension MainView {
    var reviewButton:some View {
        Button {
            autoCapture = false
            advice = nil; reviewFailed = false
            panel = .review
        } label:{
            Image(systemName:"sparkles").font(.system(size:18,weight:.semibold)).foregroundStyle(accent)
                .frame(width:40,height:42)
        }.accessibilityLabel(tr("Scene advice")).accessibilityIdentifier("sceneReview")
        .disabled(camera.status != .ready && camera.status != .demo)
    }
    var reviewPage:some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:15) {
                    if let a = advice {
                        let aspect = CGFloat(a.frame.width)/CGFloat(a.frame.height)
                        Image(decorative:a.frame,scale:1).resizable().aspectRatio(aspect,contentMode:.fit)
                            .overlay { GeometryReader { g in
                                if let point = a.point {
                                    Circle().strokeBorder(accent,lineWidth:3).frame(width:38,height:38).shadow(radius:3)
                                        .position(x:point.x*g.size.width,y:point.y*g.size.height)
                                }
                            } }.clipShape(RoundedRectangle(cornerRadius:18))
                        Label(tr("Suggested subject")+" · "+a.name,systemImage:"scope").font(.headline)
                        Text(tr(a.guide.rawValue)).font(.title2.bold()).foregroundStyle(accent)
                        Text(tr(a.guide.tip))
                        Label(tr("Suggested filter")+" · "+tr(a.look.rawValue),systemImage:"camera.filters")
                        if a.dim { Label(tr("Dim scene · Hold steady"),systemImage:"moon") }
                        Button { guide = a.guide; automaticLook = false; manualLook = a.look; panel = nil } label:{
                            Text(tr("Use guide and filter")).bold().frame(maxWidth:.infinity).padding(9)
                        }.buttonStyle(.borderedProminent).tint(accent).foregroundStyle(.black).accessibilityIdentifier("useAdvice")
                    } else if reviewFailed { Text(tr("No frame available. Try again.")) }
                    else { ProgressView(tr("Analyzing on this iPhone…")).frame(maxWidth:.infinity) }
                    Text(tr("Analyzed on this iPhone. Closing this view discards the temporary image.")).font(.footnote).foregroundStyle(.secondary)
                }.padding(20)
            }.navigationTitle(tr("Scene advice")).navigationBarTitleDisplayMode(.inline)
                .toolbar { Button(tr("Close")) { panel = nil }.accessibilityIdentifier("closeReview") }
        }.task {
            let value = await camera.coach.temporaryAdvice()
            guard !Task.isCancelled else { return }
            advice = value; reviewFailed = value == nil
        }.onDisappear { advice = nil }
    }
    var exposureDrag:some Gesture {
        DragGesture(minimumDistance:14).onChanged { v in
            guard !shooting,pinch == nil,!locked,camera.maxEV > camera.minEV,
                  abs(v.translation.height) > abs(v.translation.width)*1.4 else { return }
            if exposureOrigin == nil { exposureOrigin = effectiveEV; assistedEV = 0; manualEV = true }
            ev = min(camera.maxEV,max(camera.minEV,(exposureOrigin ?? 0)-Float(v.translation.height)/100))
        }.onEnded { _ in exposureOrigin = nil }
    }
    var effectiveEV:Float { min(camera.maxEV,max(camera.minEV,ev + (lowLight && !manualEV ? assistedEV : 0))) }
    func meter(_ value:Double) {
        guard lowLight,!manualEV,!locked,!shooting,phase == .active,tab == .camera else { return }
        if value < 0.24 { darkCount = min(darkCount+1,4) }
        else if value > 0.40 { darkCount = max(darkCount-1,-4) }
        else { darkCount = 0 }
        if darkCount >= 3 || (camera.status == .demo && value < 0.24) { assistedEV = min(camera.maxEV,0.75) }
        if darkCount <= -3 || (camera.status == .demo && value > 0.40) { assistedEV = 0 }
    }
}
