import AVFoundation
import Photos
import SwiftUI

// The data output, preview and photo connection must use the same interface orientation.
// AVFoundation handles the front sensor mount before applying selfie mirroring.
enum CameraOrientation:Equatable {
    case portrait, left, right
    var wide:Bool { self != .portrait }
    static func current(_ scene:UIWindowScene?)->Self {
        let value:UIInterfaceOrientation?
        if #available(iOS 26.0,*) { value = scene?.effectiveGeometry.interfaceOrientation }
        else { value = scene?.interfaceOrientation }
        switch value {
        case .landscapeLeft: return .left
        case .landscapeRight: return .right
        default: return .portrait
        }
    }
    func apply(_ connection:AVCaptureConnection?,mirror:Bool) {
        guard let connection else { return }
        if connection.isVideoOrientationSupported {
            switch self {
            case .portrait: connection.videoOrientation = .portrait
            case .left: connection.videoOrientation = .landscapeLeft
            case .right: connection.videoOrientation = .landscapeRight
            }
        }
        if connection.isVideoMirroringSupported {
            connection.automaticallyAdjustsVideoMirroring = false
            connection.isVideoMirrored = mirror
        }
    }
}

struct OrientationReader:UIViewControllerRepresentable {
    @Binding var orientation:CameraOrientation
    func makeUIViewController(context:Context)->Observer {
        let controller = Observer()
        controller.changed = { next in if orientation != next { orientation = next } }
        return controller
    }
    func updateUIViewController(_ vc:Observer,context:Context) {}
    final class Observer:UIViewController {
        var changed:((CameraOrientation)->Void)?
        private var lastReported:CameraOrientation?
        func report() {
            guard let scene = view.window?.windowScene else { return }
            let value = CameraOrientation.current(scene)
            guard lastReported != value else { return }
            lastReported = value
            DispatchQueue.main.async { [weak self] in
                guard let self, self.lastReported == value else { return }
                self.changed?(value)
            }
        }
        override func viewDidLayoutSubviews() { super.viewDidLayoutSubviews(); report() }
        override func viewWillTransition(to size:CGSize,with coordinator:UIViewControllerTransitionCoordinator) {
            super.viewWillTransition(to:size,with:coordinator)
            coordinator.animate(alongsideTransition:{ [weak self] _ in
                self?.report()
            }, completion:{ [weak self] _ in self?.report() })
        }
    }
}

final class Camera:NSObject,ObservableObject,AVCapturePhotoCaptureDelegate {
    enum Status { case starting,ready,blocked,unavailable,interrupted,demo }
    @Published var status = Status.starting
    @Published var busy = false
    @Published var last:UIImage?
    @Published var error:String?
    @Published var flashAvailable = false
    @Published var maxZoom:CGFloat = 1
    @Published var minEV:Float = -2
    @Published var maxEV:Float = 2
    @Published var canFlip = false
    @Published var sceneIndex = 0
    @Published var unsaved:Data?
    let coach = Coach()
    let session = AVCaptureSession()
    private let queue = DispatchQueue(label:"ShotGuide.camera")
    private let output = AVCapturePhotoOutput()
    private var device:AVCaptureDevice? { (session.inputs.first as? AVCaptureDeviceInput)?.device }
    private var active = false
    private var captureLook = Look.original
    private var cropRatio:CGFloat = 0.75
    private var orientation = CameraOrientation.portrait
    @Published var frontFacing = false
    func rotate(_ next:CameraOrientation) {
        queue.async {
            guard self.orientation != next else { return }
            self.orientation = next
            next.apply(self.coach.stream.connection(with:.video),mirror:self.position == .front)
            self.coach.preview.clear()
        }
    }
    private var position:AVCaptureDevice.Position = .back
    private var requestedZoom:CGFloat = 1
    private var bias:Float = 0
    override init() {
        super.init()
        for event in [AVCaptureSession.wasInterruptedNotification,AVCaptureSession.interruptionEndedNotification,AVCaptureSession.runtimeErrorNotification] {
            NotificationCenter.default.addObserver(self,selector:#selector(eventReceived),name:event,object:session)
        }
    }
    @objc private func eventReceived(_ note:Notification) {
        queue.async {
            guard self.active else { return }
            if note.name == AVCaptureSession.wasInterruptedNotification { self.show(.interrupted) }
            else { self.start() }
        }
    }
    private func show(_ value:Status) { DispatchQueue.main.async { self.status = value } }
    func run(_ on:Bool) {
        #if targetEnvironment(simulator)
        status = .demo; maxZoom = 5; canFlip = true
        #else
        queue.async {
            self.active = on
            guard on else { self.session.stopRunning(); return }
            switch AVCaptureDevice.authorizationStatus(for:.video) {
            case .authorized: self.start()
            case .notDetermined:
                AVCaptureDevice.requestAccess(for:.video) { allowed in
                    self.queue.async {
                        guard self.active else { return }
                        if allowed { self.start() } else { self.show(.blocked) }
                    }
                }
            default: self.show(.blocked)
            }
        }
        #endif
    }
    private func start() {
        if device == nil && !configure(position) && !configure(.front) { show(.unavailable); return }
        if !session.isRunning { session.startRunning() }
        show(session.isRunning ? .ready : .unavailable)
    }
    private func configure(_ side:AVCaptureDevice.Position)->Bool {
        guard let next = AVCaptureDevice.default(.builtInWideAngleCamera,for:.video,position:side),
              let input = try? AVCaptureDeviceInput(device:next) else { return false }
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        session.sessionPreset = .photo
        let old = session.inputs.first
        if let old { session.removeInput(old) }
        guard session.canAddInput(input) else {
            if let old { session.addInput(old) }
            return false
        }
        session.addInput(input)
        if session.outputs.isEmpty {
            guard session.canAddOutput(output) else { session.removeInput(input); return false }
            session.addOutput(output)
        }
        if !session.outputs.contains(coach.stream), session.canAddOutput(coach.stream) {
            session.addOutput(coach.stream)
        }
        orientation.apply(coach.stream.connection(with:.video),mirror:side == .front)
        coach.reset()
        DispatchQueue.main.async { self.frontFacing = side == .front }
        position = side
        let limit = min(8,next.maxAvailableVideoZoomFactor)
        let other = AVCaptureDevice.default(.builtInWideAngleCamera,for:.video,position:side == .back ? .front : .back)
        let flash = next.hasFlash && output.supportedFlashModes.contains(.on)
        DispatchQueue.main.async {
            self.maxZoom = limit; self.flashAvailable = flash; self.canFlip = other != nil
            self.minEV = max(-3,next.minExposureTargetBias); self.maxEV = min(3,next.maxExposureTargetBias)
        }
        applyControls()
        return true
    }
    func flip() {
        if status == .demo { sceneIndex = (sceneIndex+1)%samples.count; return }
        queue.async {
            if !self.configure(self.position == .back ? .front : .back) {
                DispatchQueue.main.async { self.error = "สลับกล้องไม่ได้" }
            }
        }
    }
    func adjust(_ zoom:CGFloat,_ ev:Float) {
        queue.async { self.requestedZoom = zoom; self.bias = ev; self.applyControls() }
    }
    private func applyControls() {
        guard let d = device, (try? d.lockForConfiguration()) != nil else { return }
        defer { d.unlockForConfiguration() }
        d.videoZoomFactor = min(d.maxAvailableVideoZoomFactor,max(d.minAvailableVideoZoomFactor,requestedZoom))
        d.setExposureTargetBias(min(d.maxExposureTargetBias,max(d.minExposureTargetBias,bias)),completionHandler:nil)
    }
    func focus(_ point:CGPoint) {
        queue.async {
            guard let d = self.device,(try? d.lockForConfiguration()) != nil else { return }
            defer { d.unlockForConfiguration() }
            let focus:AVCaptureDevice.FocusMode = d.isFocusModeSupported(.continuousAutoFocus) ? .continuousAutoFocus : .autoFocus
            let exposure:AVCaptureDevice.ExposureMode = d.isExposureModeSupported(.continuousAutoExposure) ? .continuousAutoExposure : .autoExpose
            if d.isFocusPointOfInterestSupported && d.isFocusModeSupported(focus) {
                d.focusPointOfInterest = point; d.focusMode = focus
            }
            if d.isExposurePointOfInterestSupported && d.isExposureModeSupported(exposure) {
                d.exposurePointOfInterest = point; d.exposureMode = exposure
            }
        }
    }
    func shoot(ratio:CGFloat,flash:Int,zoom:CGFloat,ev:Float,mirror:Bool,look:Look,orientation:CameraOrientation) {
        guard !busy, status == .ready || status == .demo else { return }
        busy = true
        let demo = status == .demo ? demoFrame(sceneIndex,ratio:ratio) : nil
        queue.async {
            self.captureLook = look
            self.cropRatio = ratio
            if let demo, let ci = CIImage(image:demo) {
                let adjusted = ci.applyingFilter("CIExposureAdjust",parameters:["inputEV":ev])
                self.render(adjusted,zoom:zoom); return
            }
            guard self.session.isRunning,let connection = self.output.connection(with:.video),connection.isActive else { self.fail(); return }
            orientation.apply(connection,mirror:mirror && self.position == .front)
            let settings = AVCapturePhotoSettings(format:[AVVideoCodecKey:AVVideoCodecType.jpeg])
            let mode:AVCaptureDevice.FlashMode = flash == 1 ? .on : flash == 2 ? .auto : .off
            if self.output.supportedFlashModes.contains(mode) { settings.flashMode = mode }
            self.output.capturePhoto(with:settings,delegate:self)
        }
    }
    func photoOutput(_ output:AVCapturePhotoOutput,didFinishProcessingPhoto photo:AVCapturePhoto,error:Error?) {
        queue.async {
            guard error == nil, let data = photo.fileDataRepresentation(),
                  let image = CIImage(data:data,options:[.applyOrientationProperty:true]) else { self.fail(); return }
            self.render(image,zoom:1)
        }
    }
    func photoOutput(_ output:AVCapturePhotoOutput,didFinishCaptureFor resolvedSettings:AVCaptureResolvedPhotoSettings,error:Error?) {
        if error != nil { fail() }
    }
    private func fail() { DispatchQueue.main.async { self.busy = false; self.error = "ถ่ายภาพไม่ได้ ลองอีกครั้ง" } }
    private let context = CIContext()
    private func render(_ image:CIImage,zoom:CGFloat) {
        let e = image.extent
        // Round in complete aspect-ratio units to avoid adding a row or column at half-pixel origins.
        let unit:CGFloat = cropRatio == 1 ? 1 : (max(cropRatio,1/cropRatio) > 1.5 ? 9 : 3)
        let xUnit = cropRatio > 1 ? (unit*cropRatio).rounded() : unit
        let yUnit = cropRatio < 1 ? (unit/cropRatio).rounded() : unit
        let count = floor(min(e.width/xUnit,e.height/yUnit)/zoom)
        let w = count*xUnit, h = count*yUnit
        let rect = CGRect(x:floor(e.midX-w/2),y:floor(e.midY-h/2),width:w,height:h)
        guard let data = context.jpegRepresentation(of:captureLook.apply(image.cropped(to:rect)),colorSpace:CGColorSpaceCreateDeviceRGB()),
              let photo = UIImage(data:data) else { fail(); return }
        DispatchQueue.main.async { self.last = photo; self.save(data) }
    }
    func save(_ data:Data) {
        busy = true
        PHPhotoLibrary.requestAuthorization(for:.addOnly) { status in
            guard status == .authorized || status == .limited else { self.finish(data); return }
            PHPhotoLibrary.shared().performChanges {
                PHAssetCreationRequest.forAsset().addResource(with:.photo,data:data,options:nil)
            } completionHandler: { ok,_ in self.finish(ok ? nil : data) }
        }
    }
    private func finish(_ pending:Data?) {
        DispatchQueue.main.async {
            self.unsaved = pending; self.busy = false
            if pending != nil { self.error = "ยังไม่ได้บันทึกภาพ ตรวจสิทธิ์รูปภาพและพื้นที่ว่าง แล้วลองบันทึกอีกครั้ง" }
        }
    }
}

final class Finder:UIView {
    override class var layerClass:AnyClass { AVCaptureVideoPreviewLayer.self }
    var preview:AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    var lastOrientation:CameraOrientation?
    var lastFront = false
    var onPoint:((CGPoint,CGPoint,Bool)->Void)?
    @objc func tapped(_ sender:UIGestureRecognizer) {
        guard sender.state == .ended && sender is UITapGestureRecognizer || sender.state == .began else { return }
        let p = sender.location(in:self)
        let devicePoint = preview.session == nil ? CGPoint.zero : preview.captureDevicePointConverted(fromLayerPoint:p)
        onPoint?(p,devicePoint,sender is UILongPressGestureRecognizer)
    }
}
struct Live: UIViewRepresentable {
    let session:AVCaptureSession?
    let orientation:CameraOrientation
    let front:Bool
    let action:(CGPoint,CGPoint,Bool)->Void
    func makeUIView(context:Context)->Finder {
        let view = Finder()
        view.preview.videoGravity = .resizeAspectFill
        view.preview.session = session
        let tap = UITapGestureRecognizer(target:view,action:#selector(Finder.tapped))
        let hold = UILongPressGestureRecognizer(target:view,action:#selector(Finder.tapped))
        hold.minimumPressDuration = 0.45
        hold.allowableMovement = 12
        tap.require(toFail:hold)
        view.addGestureRecognizer(tap)
        view.addGestureRecognizer(hold)
        return view
    }
    func updateUIView(_ view:Finder,context:Context) {
        view.onPoint = action
        if view.lastOrientation != orientation || view.lastFront != front {
            orientation.apply(view.preview.connection,mirror:front)
            view.lastOrientation = orientation
            view.lastFront = front
        }
    }
}

import CoreMotion

struct HorizonReading: Equatable {
    let radians: Double
    let pitch: Double
    var rollAligned: Bool { radians == 0 }
    var pitchAligned: Bool { pitch == 0 }
    var aligned: Bool { rollAligned && pitchAligned }

    static func measure(x: Double, y: Double, z: Double, wide: Bool, previous: Self? = nil) -> Self? {
        // The projection of gravity vanishes when pointing straight up or down.
        guard hypot(x, y) >= 0.22 else { return nil }
        let tilt = (wide ? atan2(y, x) : atan2(x, -y)).remainder(dividingBy: .pi)
        let pitch = atan2(z, hypot(x,y))
        // Keep the two dead bands independent so adjusting pitch never unlocks roll.
        func snap(_ angle: Double, locked: Bool) -> Double {
            let tolerance = (locked ? 1.4 : 0.85) * .pi / 180
            return abs(angle) <= tolerance ? 0 : angle
        }
        return Self(radians: snap(-tilt, locked: previous?.rollAligned == true),
                    pitch: snap(pitch, locked: previous?.pitchAligned == true))
    }
}

@MainActor private final class HorizonSensor: ObservableObject {
    @Published var reading: HorizonReading?
    private let motion = CMMotionManager()
    private var generation = 0

    func start(wide: Bool) {
        stop()
        guard motion.isDeviceMotionAvailable else { return }
        let run = generation
        motion.deviceMotionUpdateInterval = 1.0 / 30
        motion.startDeviceMotionUpdates(using: .xArbitraryZVertical, to: .main) { [weak self] data, _ in
            guard let self, self.generation == run else { return }
            let next = data.flatMap {
                HorizonReading.measure(x: $0.gravity.x, y: $0.gravity.y, z: $0.gravity.z, wide: wide,
                                       previous: self.reading)
            }
            if self.reading != next { self.reading = next }
        }
    }

    func stop() {
        generation += 1
        motion.stopDeviceMotionUpdates()
        reading = nil
    }
    deinit { motion.stopDeviceMotionUpdates() }
}

struct LevelBars: View {
    let value: HorizonReading
    let front: Bool
    private let center: CGFloat = 108
    private let wing: CGFloat = 26

    private func bar(_ length: CGFloat, _ color: Color) -> some View {
        Capsule().fill(color).frame(width: length, height: 1.5)
    }

    var body: some View {
        ZStack {
            if value.rollAligned {
                // One stroke prevents seams where the side segments meet the center.
                bar(center + 2 * wing, .green)
            } else {
                bar(center, .white)
                HStack(spacing: center + 8) {
                    bar(wing, .yellow)
                    bar(wing, .yellow)
                }
                .rotationEffect(.radians(value.radians))
            }
            if !value.pitchAligned {
                // Pitch shares the reference line but moves only along the vertical axis.
                let offset = CGFloat(38 * tanh(value.pitch * 4.8)) * (front ? -1 : 1)
                bar(center, .yellow).offset(y: offset)
            }
        }
        .frame(width: 168, height: 168)
        .shadow(color: .black.opacity(0.85), radius: 1, y: 0.5)
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

struct HorizonLevel: View {
    let wide: Bool
    let front: Bool
    @StateObject private var sensor = HorizonSensor()
    var body: some View {
        ZStack {
            if let value = sensor.reading {
                LevelBars(value: value, front: front)
            }
        }
        .onAppear { sensor.start(wide: wide) }
        .onChange(of: wide) { sensor.start(wide: wide) }
        .onDisappear { sensor.stop() }
    }
}
