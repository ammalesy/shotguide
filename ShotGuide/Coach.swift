import SwiftUI
import AVFoundation
import Vision

enum Subject:String {
    case portrait = "บุคคล", group = "กลุ่มคน", animal = "สัตว์", meal = "อาหาร", scenery = "วิว", building = "อาคาร", road = "ทางเดิน", flower = "ดอกไม้", object = "จุดเด่น"
    static func classify(_ labels:[VNClassificationObservation]) -> Subject {
        for item in labels.prefix(12) where item.confidence >= 0.32 {
            let name = item.identifier.lowercased()
            if ["cat","pet","horse","fish","rabbit"].contains(name) { return .animal }
            if ["person","people","human","portrait","selfie"].contains(name) { continue }
            if ["sky","water","nature","outdoor","outdoors"].contains(name) && item.confidence > 0.65 { return .scenery }
            for (category,words) in vocabulary where words.contains(where:{ name.contains($0) }) { return category }
        }
        return .object
    }
    static let translations:[String:String] = [
        "dog":"สุนัข","puppy":"ลูกสุนัข","cat":"แมว","kitten":"ลูกแมว","bird":"นก","horse":"ม้า",
        "flower":"ดอกไม้","rose":"ดอกกุหลาบ","tree":"ต้นไม้","mountain":"ภูเขา","mountain_peak":"ยอดเขา",
        "waterfall":"น้ำตก","boat":"เรือ","sailboat":"เรือใบ","ship":"เรือ","car":"รถยนต์",
        "bicycle":"จักรยาน","motorcycle":"มอเตอร์ไซค์","building":"อาคาร","tower":"หอคอย",
        "cake":"เค้ก","pizza":"พิซซ่า","salad":"สลัด","cup":"แก้ว","coffee_cup":"แก้วกาแฟ",
        "bottle":"ขวด","book":"หนังสือ","clock":"นาฬิกา","person":"ตัวแบบ"
    ]
    // Translations help older systems. Recognition accepts any specific Vision identifier.
    static func labelName(_ raw:String) -> String? {
        let key = raw.lowercased().replacingOccurrences(of:" ",with:"_")
        guard !key.isEmpty,!["indoor","outdoor","structure","material","conveyance","vehicle","machine","plant","animal","mammal","liquid","food","nature","object","physical_object","canine","feline"].contains(key) else { return nil }
        return translations[key] ?? key.replacingOccurrences(of:"_",with:" ").capitalized
    }

    // Keep scene classification separate from the name of a tapped subject.
    static func confidentName(_ labels:[(String,Float)]) -> String? {
        let matches = labels.compactMap { key, confidence -> (String,Float)? in
            guard let noun = labelName(key) else { return nil }
            return (noun,confidence)
        }.sorted { $0.1 > $1.1 }
        guard let best = matches.first, best.1 >= 0.70 else { return nil }
        if let other = matches.first(where:{ $0.0 != best.0 }), best.1-other.1 < 0.12 { return nil }
        return best.0
    }

    static func identify(box:CGRect,in image:CGImage) -> (kind:Subject,name:String?) {
        guard let crop = SubjectBox.pixels(box,in:image), ScenePlanner.hasDetail(crop) else { return (.object,nil) }
        let request = VNClassifyImageRequest()
        #if targetEnvironment(simulator)
        if let devices = try? request.supportedComputeStageDevices[.main] {
            for case .cpu(let cpu) in devices { request.setComputeDevice(.cpu(cpu),for:.main) }
        }
        #endif
        try? VNImageRequestHandler(cgImage:crop).perform([request])
        let labels = request.results ?? []
        return (classify(labels),confidentName(labels.prefix(8).map { ($0.identifier,$0.confidence) }))
    }

    static func identify(in image:CGImage,at point:CGPoint) -> (kind:Subject,name:String?) {
        // Use top-left image coordinates and keep the crop centered at the tap.
        func classifyCrop(_ fraction:CGFloat) -> [VNClassificationObservation] {
            let w = CGFloat(image.width), h = CGFloat(image.height)
            let size = min(w,h)*fraction
            let rect = CGRect(x:w*point.x-size/2,y:h*point.y-size/2,width:size,height:size)
                .intersection(CGRect(x:0,y:0,width:w,height:h)).integral
            guard let crop = image.cropping(to:rect) else { return [] }
            let request = VNClassifyImageRequest()
            #if targetEnvironment(simulator)
            if let devices = try? request.supportedComputeStageDevices[.main] {
                for case .cpu(let cpu) in devices { request.setComputeDevice(.cpu(cpu),for:.main) }
            }
            #endif
            try? VNImageRequestHandler(cgImage:crop).perform([request])
            return request.results ?? []
        }
        let local = classifyCrop(0.34)
        let kind = classify(local)
        guard let name = confidentName(local.prefix(8).map { ($0.identifier,$0.confidence) }) else { return (kind,nil) }
        let wider = classifyCrop(0.52)
        let corroborated = wider.prefix(8).contains { label in
            label.confidence >= 0.50 && labelName(label.identifier) == name
        }
        return (kind,corroborated ? name : nil)
    }

    static let vocabulary:[(Subject,[String])] = [
        (.animal,["animal","dog","cat_","kitten","puppy","bird","wildlife","pet_","mammal"]),
        (.meal,["food","dish","meal","dessert","salad","cuisine","fruit","pizza","cake"]),
        (.flower,["flower","blossom","bouquet"]),
        (.road,["highway","road","street","railroad","corridor","walkway","tunnel","pathway"]),
        (.building,["architecture","building","facade","skyscraper","tower","church","temple"]),
        (.scenery,["landscape","mountain","lake","beach","ocean","sunset","horizon","forest","waterfall","seascape","coast","valley","scenery","river"])
    ]
}

// All coordinates use the visible, upright, aspect-filled preview with a top-left origin.
struct Reading {
    var kind:Subject = .object
    var subject:CGPoint?
    var items:[SelectedPoint] = []
    var lost:Bool { items.contains { $0.point == nil } }
    var selectionVersion = 0
    var horizon:CGFloat?
    var axis:CGFloat?
    var vanishing:CGPoint?
    var objectName:String?
    var light = 0.5
    var warmth = 0.0
    var sceneKind:Subject = .object
    var candidates:[FocusCandidate] = []
    var hasText = false
    var subjectName:String { objectName ?? "วัตถุที่เลือก" }
    var suggestion:Guide? {
        guard subject != nil, !lost else { return nil }
        if items.count > 1 {
            let points = items.compactMap(\.point)
            let dx = abs(points[0].x-points[1].x), dy = abs(points[0].y-points[1].y)
            if points.count == 3 {
                let third = points[2]
                let area = abs((points[1].x-points[0].x)*(third.y-points[0].y)-(points[1].y-points[0].y)*(third.x-points[0].x))
                return area > 0.045 ? (kind == .meal || kind == .flower ? .odds : .triangle) : .thirds
            }
            if dy < 0.12 && abs(points[0].x+points[1].x-1) < 0.19 { return .symmetry }
            return min(dx,dy) > 0.16 ? .diagonal : .thirds
        }
        guard let point = subject else { return nil }
        let region = candidates.filter { $0.rect.contains(point) }.min { $0.area < $1.area }
        let area = items.first?.bounds.map { $0.width*$0.height } ?? region?.area ?? 0
        let centered = hypot(point.x-0.5,point.y-0.5) < 0.14
        let context = kind == .object ? sceneKind : kind
        if area > 0.48 || (context == .flower && area > 0.12) { return .fill }
        if context == .group || context == .meal { return .center }
        if context == .portrait || context == .animal {
            if centered { return .center }
            if point.x < 0.39 || point.x > 0.61 { return .lead }
            return .phi
        }
        if context == .road && vanishing != nil { return .tunnel }
        if context == .building && axis != nil { return .symmetry }
        if context == .scenery && horizon != nil { return .horizon }
        if let axis, abs(point.x-axis) < 0.1 { return .symmetry }
        if let v = vanishing, hypot(point.x-v.x,point.y-v.y) < 0.15 { return .tunnel }
        if context == .scenery { return .layers }
        if context == .flower { return .spiral }
        if hasText || centered { return .center }
        if area > 0 && area < 0.1 && point.y > 0.6 && abs(point.x-0.5) > 0.15 { return .negative }
        if abs(point.x+point.y-1) < 0.07 && abs(point.x-0.5) > 0.2 { return .diagonal }
        if abs(point.x-0.5) < 0.16 { return .phi }
        return .thirds
    }
    func match(_ guide:Guide,flip:Bool,ratio:CGFloat)->AlignmentHint? {
        guard guide != .off else { return nil }
        guard let raw = subject else { return nil }
        func reflect(_ p:CGPoint)->CGPoint { CGPoint(x:flip ? 1-p.x : p.x,y:p.y) }
        let p = reflect(raw)
        let a:CGFloat = guide == .phi ? GoldenGeometry.inset : 1/3
        let x:CGFloat = p.x < 0.5 ? a : 1-a
        let y:CGFloat = p.y < 0.5 ? a : 1-a
        let target:CGPoint
        switch guide {
        case .off: return nil
        case .negative: target = CGPoint(x:0.24,y:0.77)
        case .lead: target = CGPoint(x:0.28,y:0.42)
        case .frame,.fill: target = CGPoint(x:0.5,y:0.5)
        case .layers: target = CGPoint(x:p.x,y:0.49)
        case .odds: target = Guide.oddPoints.min { hypot($0.x-p.x,$0.y-p.y) < hypot($1.x-p.x,$1.y-p.y) }!
        case .center: target = CGPoint(x:0.5,y:0.5)
        case .symmetry: target = CGPoint(x:0.5,y:p.y)
        case .thirds,.phi: target = CGPoint(x:x,y:y)
        case .horizon: target = CGPoint(x:p.x,y:y)
        case .tunnel: target = CGPoint(x:0.5,y:0.42)
        case .triangle:
            let t = max(1,ratio*ratio)/(1+ratio*ratio)
            let q = (p.x*ratio*ratio+p.y)/(1+ratio*ratio) < 0.5 ? 1-t : t
            target = CGPoint(x:q,y:q)
        case .diagonal:
            let sum = [CGFloat(0.5),1,1.5].min { abs(p.x+p.y-$0) < abs(p.x+p.y-$1) }!
            let q = min(min(1,sum),max(max(0,sum-1),(ratio*ratio*p.x+sum-p.y)/(1+ratio*ratio)))
            target = CGPoint(x:q,y:sum-q)
        default:
            guard let anchor = guide.layout(ratio,1).targets.first else { return nil }
            target = anchor
        }
        return AlignmentHint(point:raw,target:reflect(target),guide:guide,subject:subjectName)
    }
}

struct AlignmentHint {
    let point:CGPoint
    let target:CGPoint
    let guide:Guide
    let subject:String
    var distance:CGFloat { hypot(point.x-target.x,point.y-target.y) }
    var good:Bool { score >= AutoCaptureGate.minimumScore }
    var score:Int { max(0,Int((100-175*distance).rounded())) }
    var placement:String {
        let row = target.y < 0.5 ? tr("บน") : tr("ล่าง")
        let side = target.x < 0.5 ? tr("ซ้าย") : tr("ขวา")
        let name:String
        let location:String
        switch guide {
        case .off: return ""
        case .thirds,.phi,.triangle:
            name = tr(subject)
            location = tr("ที่จุดตัด")+row+side
        case .center:
            name = tr(subject)
            location = tr("ตรงกลางภาพ")
        case .horizon:
            name = tr(subject)
            location = tr("บนเส้นแนวนอนเส้น")+row
        case .symmetry:
            name = tr(subject)
            location = tr("ตรงเส้นกลางแนวตั้ง")
        case .tunnel:
            name = tr(subject)
            location = tr("ในวงกลมเหนือกลางภาพ")
        case .spiral:
            name = tr(subject)
            location = tr("ที่ปลายขดด้าน")+row+side
        case .diagonal:
            name = tr(subject)
            location = tr("ที่วงกลมบนเส้นทแยง")
        case .negative: name = tr(subject); location = tr("ในกรอบเล็กด้านล่าง")+side
        case .lead: name = tr(subject); location = tr("ที่เส้นตั้งด้าน")+side
        case .frame,.fill: name = tr(subject); location = tr("ที่กลางกรอบ")
        case .layers: name = tr(subject); location = tr("ในระยะกลาง")
        case .odds: name = tr(subject); location = tr("กลางวง")+(target.y < 0.5 ? tr("บน") : tr("ล่าง")+side)
        default: name = tr(subject); location = tr("At the marked circle")
        }
        if good { return name+tr("อยู่")+location+tr("แล้ว") }
        return tr("วาง")+name+location
    }
}

// Estimate structure on a small luminance image. Reject weak or single-sided evidence.
struct Structure {
    var horizon:CGFloat?
    var axis:CGFloat?
    var vanishing:CGPoint?
    var contrastPoint:CGPoint?
    init(_ image:CGImage) {
        let w = 96, h = 112
        var pixels = [UInt8](repeating:0,count:w*h)
        pixels.withUnsafeMutableBytes { ptr in
            let context = CGContext(data:ptr.baseAddress,width:w,height:h,bitsPerComponent:8,bytesPerRow:w,space:CGColorSpaceCreateDeviceGray(),bitmapInfo:CGImageAlphaInfo.none.rawValue)
            context?.interpolationQuality = .medium
            context?.draw(image,in:CGRect(x:0,y:0,width:w,height:h))
        }
        func value(_ x:Int,_ y:Int)->Int { Int(pixels[y*w+x]) }
        var best = 0, convergence = 0, line = 0
        var left = [Int](repeating:0,count:w*h), right = left
        var weights = [Int](repeating:0,count:12*14)
        for y in 2..<h-2 {
            var strength = 0, count = 0
            for x in 2..<w-2 {
                let dx = value(x+1,y)-value(x-1,y), dy = value(x,y+1)-value(x,y-1)
                let magnitude = abs(dx)+abs(dy)
                weights[(y/8)*12+x/8] += min(magnitude,100)
                if abs(dy) > max(12,2*abs(dx)) { strength += min(60,abs(dy)); count += 1 }
                guard y > h/2, magnitude > 48,abs(dx) > 8 else { continue }
                let slope = -Double(dy)/Double(dx)
                guard abs(slope) > 0.22, abs(slope) < 2.2 else { continue }
                for row in stride(from:18,to:min(y-10,85),by:2) {
                    let col = x + Int((Double(row-y)*slope).rounded())
                    guard (8..<w-8).contains(col) else { continue }
                    let i = row*w+col
                    if slope > 0 { right[i] += 1 } else { left[i] += 1 }
                }
            }
            if count > w/3 && y > 10 && y < h-10 && strength > best {
                best = strength; line = y
            }
        }
        if best > 1050 { horizon = CGFloat(line)/CGFloat(h) }
        var center = 0, symmetry = 0.0, peak = 0
        for mid in 23...73 {
            var difference = 0, variation = 0
            let span = min(mid,w-1-mid)
            for y in stride(from:4,to:h-4,by:3) {
                for d in stride(from:3,to:span,by:2) {
                    let a = value(mid-d,y), b = value(mid+d,y)
                    difference += abs(a-b)
                    variation += abs(a-value(mid,y))+abs(b-value(mid,y))
                }
            }
            let quality = 1-Double(difference)/Double(max(1,variation))
            if variation > span*380 && quality > symmetry { symmetry = quality; center = mid }
        }
        if symmetry > 0.66 { axis = CGFloat(center)/CGFloat(w) }
        for y in stride(from:20,to:84,by:2) {
            for x in 10..<w-10 {
                let i = y*w+x
                let vote = min(left[i-1]+left[i]+left[i+1],right[i-1]+right[i]+right[i+1])
                if vote > convergence { convergence = vote; peak = i }
            }
        }
        if convergence >= 19 { vanishing = CGPoint(x:CGFloat(peak%w)/CGFloat(w),y:CGFloat(peak/w)/CGFloat(h)) }
        let mean = weights.reduce(0,+)/weights.count
        if let maxWeight = weights.max(), maxWeight > max(1250,mean*2),let index = weights.firstIndex(of:maxWeight) {
            contrastPoint = CGPoint(x:(CGFloat(index%12)+0.5)/12,y:(CGFloat(index/12)+0.5)/14)
        }
    }
}

final class Coach:NSObject,ObservableObject,AVCaptureVideoDataOutputSampleBufferDelegate {
    @Published private(set) var reading = Reading()
    let preview = LookPreview()
    let delivery = DispatchQueue(label:"ShotGuide.video")
    private let available = DispatchSemaphore(value:1)
    let stream = AVCaptureVideoDataOutput()
    let worker = DispatchQueue(label:"ShotGuide.vision",qos:.userInitiated)
    private let context = CIContext(options:[.cacheIntermediates:false])
    private var aspect:CGFloat = 0.75
    private var enabled = false
    private var lastTime = 0.0
    // Written and read on delivery. Idle scene metering stays at its lower rate.
    private var frameInterval = 0.10
    private var trackingActive = false {
        didSet {
            guard oldValue != trackingActive else { return }
            let interval = trackingActive ? 0.05 : 0.10
            delivery.async { self.frameInterval = interval }
        }
    }
    private var classified = 0.0
    private var category = Subject.object
    private var lastFrame:CGImage?
    private var confirmedFrame:(CGImage,Reading)?
    private var candidates:[FocusCandidate] = []
    private var tracks:[SubjectTrack?] = []
    private var pendingTap:CGPoint?
    private var version = 0

    enum SelectionAction {
        case clear, remove(Int), promote(Int), place(CGPoint,Int), box(CGRect,Int)
    }
    func select(_ point:CGPoint?) {
        change(point.map { .place($0,0) } ?? .clear)
    }
    func change(_ action:SelectionAction) {
        worker.async {
            self.pendingTap = nil
            switch action {
            case .clear: self.tracks.removeAll()
            case .remove(let index):
                if self.tracks.indices.contains(index) { self.tracks.remove(at:index) }
            case .promote(let index):
                if self.tracks.indices.contains(index), self.tracks[index] != nil {
                    let primary = self.tracks.remove(at:index)
                    self.tracks.insert(primary,at:0)
                }
            case .place, .box:
                let tap:CGPoint, index:Int, bounds:CGRect?
                switch action {
                case let .place(p,i): (tap,index,bounds) = (p,i,nil)
                case let .box(r,i): (tap,index,bounds) = (CGPoint(x:r.midX,y:r.midY),i,r)
                default: return
                }
                if let image = self.lastFrame, (0..<3).contains(index),index <= self.tracks.count {
                    let next = SubjectTrack(tap:tap,image:image,bounds:bounds)
                    let duplicate = self.tracks.enumerated().contains { i,current in
                        guard i != index,let other = current?.point else { return false }
                        return hypot(next.point.x-other.x,next.point.y-other.y) < 0.045
                    }
                    if !duplicate {
                        if index == self.tracks.count { self.tracks.append(next) }
                        else { self.tracks[index] = next }
                    }
                } else if self.tracks.isEmpty, bounds == nil { self.pendingTap = tap }
            }
            self.version += 1
            var result = self.previous
            self.snapshot(&result)
            self.previous = result
            self.confirmedFrame = result.subject == nil ? nil : self.lastFrame.map { ($0,result) }
            self.publish(result)
        }
    }
    private func snapshot(_ result:inout Reading) {
        trackingActive = tracks.contains { $0 != nil }
        result.items = tracks.map { track in
            guard let track,track.visible else { return SelectedPoint(point:nil,name:nil) }
            return SelectedPoint(point:track.point,name:track.name,bounds:track.bounds)
        }
        result.subject = result.items.first?.point
        result.objectName = result.items.first?.name
        let local = tracks.first.flatMap { $0?.kind } ?? .object
        result.kind = local == .object ? category : local
        result.selectionVersion = version
    }
    private func locate(in image:CGImage,result:inout Reading) {
        if let tap = pendingTap {
            pendingTap = nil
            tracks = [SubjectTrack(tap:tap,image:image)]
        } else {
            let gray = tracks.isEmpty ? nil : TrackingReference.Luma(image)
            for index in tracks.indices {
                guard let current = tracks[index] else { continue }
                current.advance(image,gray:gray)
                if current.expired { tracks[index] = nil }
            }
        }
        snapshot(&result)
    }
    private var previous = Reading()
    func frameSnapshot(selection:Int? = nil) async -> (CGImage,Reading)? {
        await withCheckedContinuation { reply in
            worker.async {
                if let selection, let snapshot = self.confirmedFrame, snapshot.1.selectionVersion == selection {
                    reply.resume(returning:snapshot)
                } else {
                    reply.resume(returning:self.lastFrame.map { ($0,self.previous) })
                }
            }
        }
    }
    private var pending:Subject?
    private var expiry:DispatchWorkItem?
    override init() {
        super.init()
        stream.alwaysDiscardsLateVideoFrames = true
        stream.setSampleBufferDelegate(self,queue:delivery)
    }
    func reset() {
        preview.clear()
        worker.async {
            self.clear()
        }
    }
    private func clear() {
        trackingActive = false
        previous = Reading(); candidates = []; category = .object; classified = 0; pending = nil
        pendingTap = nil; tracks.removeAll(); lastFrame = nil; confirmedFrame = nil; version += 1
        publish(Reading())
    }
    func update(enabled:Bool,ratio:CGFloat,scene:Int,zoom:CGFloat) {
        worker.async {
            self.enabled = enabled; self.aspect = ratio
            self.clear()
            #if targetEnvironment(simulator)
            if enabled,let image = CIImage(image:demoFrame(scene,ratio:ratio)) {
                self.analyze(image,zoom:zoom)
            }
            #endif
        }
    }
    private func publish(_ result:Reading) {
        DispatchQueue.main.async {
            self.expiry?.cancel()
            self.reading = result
            #if !targetEnvironment(simulator)
            let task = DispatchWorkItem { [weak self] in self?.reading = Reading() }
            self.expiry = task
            DispatchQueue.main.asyncAfter(deadline:.now()+1.4,execute:task)
            #endif
        }
    }
    func captureOutput(_ output:AVCaptureOutput,didOutput sampleBuffer:CMSampleBuffer,from connection:AVCaptureConnection) {
        guard let frame = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        preview.frame(frame)
        guard CACurrentMediaTime()-lastTime > frameInterval,available.wait(timeout:.now()) == .success else { return }
        lastTime = CACurrentMediaTime()
        worker.async {
            defer { self.available.signal() }
            guard self.enabled else { return }
            autoreleasepool {
                let image = CIImage(cvPixelBuffer:frame)
                self.analyze(image,zoom:1)
            }
        }
    }
    private func analyze(_ image:CIImage,zoom:CGFloat) {
        let e = image.extent
        let width = min(e.width,e.height*aspect)/zoom, height = width/aspect
        let rect = CGRect(x:e.midX-width/2,y:e.midY-height/2,width:width,height:height)
        let factor = 400/height
        let reduced = image.cropped(to:rect).transformed(by:CGAffineTransform(scaleX:factor,y:factor))
        guard let cg = context.createCGImage(reduced,from:reduced.extent) else { publish(Reading()); return }
        lastFrame = cg
        let structure = Structure(cg)
        let handler = VNImageRequestHandler(cgImage:cg)
        let classification = VNClassifyImageRequest()
        #if targetEnvironment(simulator)
        for request in [classification as VNRequest] {
            if let devices = try? request.supportedComputeStageDevices[.main] {
                for device in devices {
                    if case .cpu = device { request.setComputeDevice(device,for:.main) }
                }
            }
        }
        #endif
        let now = CACurrentMediaTime()
        if now-classified > 1.2 {
            classified = now
            try? handler.perform([classification])
            candidates = FocusCandidate.detect(cg)
            let next = Subject.classify(classification.results ?? [])
            if category == .object || pending == next { category = next }
            pending = next
        }
        var result = Reading(kind:category,horizon:structure.horizon,axis:structure.axis,vanishing:structure.vanishing)
        result.sceneKind = category
        result.candidates = candidates
        let avg = reduced.applyingFilter("CIAreaAverage",parameters:[kCIInputExtentKey:CIVector(cgRect:reduced.extent)])
        var rgb = [UInt8](repeating:0,count:4)
        context.render(avg,toBitmap:&rgb,rowBytes:4,bounds:CGRect(x:0,y:0,width:1,height:1),format:.RGBA8,colorSpace:CGColorSpaceCreateDeviceRGB())
        result.light = (Double(rgb[0])*0.2126+Double(rgb[1])*0.7152+Double(rgb[2])*0.0722)/255
        result.warmth = (Double(rgb[0])-Double(rgb[2]))/255
        locate(in:cg,result:&result)
        if result.lost { confirmedFrame = nil }
        func blend(_ old:CGFloat?,_ value:CGFloat?)->CGFloat? {
            guard let old,let value,abs(old-value)<0.14 else { return value }
            return old*0.45+value*0.55
        }
        func smooth(_ old:CGPoint?,_ point:CGPoint?)->CGPoint? {
            guard let x = blend(old?.x,point?.x),let y = blend(old?.y,point?.y) else { return nil }
            return CGPoint(x:x,y:y)
        }
        if result.kind == previous.kind {
            if previous.selectionVersion == result.selectionVersion {
                for i in result.items.indices where previous.items.indices.contains(i) && result.items[i].bounds == nil {
                    result.items[i].point = smooth(previous.items[i].point,result.items[i].point)
                }
                result.subject = result.items.first?.point
            }
            result.horizon = blend(previous.horizon,result.horizon)
            result.axis = blend(previous.axis,result.axis)
            result.vanishing = smooth(previous.vanishing,result.vanishing)
        }
        previous = result
        publish(result)
    }
}

struct TargetMark:View {
    let hint:AlignmentHint
    let color:Color
    var body:some View {
        GeometryReader { g in
            Circle().stroke(hint.good ? Color.green : color,lineWidth:2).frame(width:28,height:28)
                .position(x:g.size.width*hint.target.x,y:g.size.height*hint.target.y)
            Circle().fill(hint.good ? Color.green : color).frame(width:9,height:9).overlay(Circle().stroke(.white))
                .position(x:g.size.width*hint.point.x,y:g.size.height*hint.point.y)
        }.shadow(radius:2).allowsHitTesting(false)
            .accessibilityElement(children:.ignore)
            .accessibilityLabel(tr(hint.guide.rawValue))
            .accessibilityValue(String(hint.score))
            .accessibilityIdentifier(hint.good ? "targetAligned" : "targetPending")
    }
}
struct ScorePill:View {
    let score:Double?
    let color:Color
    var body:some View {
        HStack(spacing:4) {
            Text(score.map { String(Int($0.rounded(.down))) } ?? "–").font(.headline.monospacedDigit()).foregroundStyle((score ?? 0) >= 95 ? Color.green : color)
            Text("/100").font(.caption2)
        }.padding(.horizontal,10).frame(height:33).background(.black.opacity(0.66),in:Capsule())
            .accessibilityElement(children:.combine).accessibilityIdentifier("alignmentScore")
    }
}
struct PlacementPill:View {
    let lost:Bool
    let guide:Guide
    let hint:AlignmentHint?
    let color:Color
    var waiting:String {
        if lost { return tr("Subject lost. Press and hold to select again.") }
        return tr("Press and hold the subject you want to photograph")
    }
    var body:some View {
        HStack(spacing:6) {
            Image(systemName:hint == nil ? "hand.tap" : (hint?.good == true ? "checkmark.circle.fill" : "scope")).foregroundStyle(hint?.good == true ? Color.green : color)
            Text(hint?.placement ?? waiting).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.72)
        }.font(.subheadline.bold()).padding(.horizontal,13).padding(.vertical,7).frame(minHeight:34)
            .background(.black.opacity(0.7),in:RoundedRectangle(cornerRadius:17))
            .accessibilityElement(children:.combine).accessibilityIdentifier("placementHint").allowsHitTesting(false)
    }
}

// A single user-selected patch in Vision coordinates. Never switch to another salient region.
final class SubjectTrack {
    private var sequence = VNSequenceRequestHandler()
    private let reference:TrackingReference?
    private var misses = 0
    var visible:Bool { misses == 0 }
    var expired:Bool { misses > 5 }
    private var request:VNTrackObjectRequest
    private let offset:CGPoint
    private(set) var point:CGPoint
    private(set) var name:String?
    private(set) var kind = Subject.object

    private(set) var bounds:CGRect?
    init(tap:CGPoint,image:CGImage,bounds:CGRect? = nil) {
        reference = bounds.flatMap { TrackingReference(image,area:$0) }
        if let bounds {
            self.bounds = bounds
            point = CGPoint(x:bounds.midX,y:bounds.midY)
            // Offsets are measured from the center of the Vision box.
            offset = .zero
            let local = Subject.identify(box:bounds,in:image)
            kind = local.kind
            name = local.name
            let box = CGRect(x:bounds.minX,y:1-bounds.maxY,width:bounds.width,height:bounds.height)
            request = VNTrackObjectRequest(detectedObjectObservation:VNDetectedObjectObservation(boundingBox:box))
            request.trackingLevel = .accurate
            #if !targetEnvironment(simulator)
            try? sequence.perform([request],on:image)
            #endif
            return
        }
        let visionPoint = CGPoint(x:tap.x,y:1-tap.y)
        let faceRequest = VNDetectFaceRectanglesRequest()
        #if targetEnvironment(simulator)
        for request in [faceRequest as VNRequest] {
            if let devices = try? request.supportedComputeStageDevices[.main] {
                for device in devices {
                    if case .cpu = device { request.setComputeDevice(device,for:.main) }
                }
            }
        }
        #endif
        let handler = VNImageRequestHandler(cgImage:image)
        try? handler.perform([faceRequest])
        let face = faceRequest.results?.filter { $0.confidence > 0.6 && $0.boundingBox.contains(visionPoint) }
            .min { $0.boundingBox.width < $1.boundingBox.width }?.boundingBox
        let width:CGFloat = 0.18
        let height = width*CGFloat(image.width)/CGFloat(image.height)
        let patch = CGRect(x:min(1-width,max(0,tap.x-width/2)),y:min(1-height,max(0,visionPoint.y-height/2)),width:width,height:height)
        let box = face ?? patch
        if let face {
            point = CGPoint(x:face.midX,y:1-face.midY)
            name = "ใบหน้า"
            kind = .portrait
        } else {
            point = tap
            let result = Subject.identify(in:image,at:tap)
            kind = result.kind
            name = result.name
        }
        offset = CGPoint(x:(point.x-box.midX)/box.width,y:(1-point.y-box.midY)/box.height)
        request = VNTrackObjectRequest(detectedObjectObservation:VNDetectedObjectObservation(boundingBox:box))
        request.trackingLevel = .accurate
        #if !targetEnvironment(simulator)
        try? sequence.perform([request],on:image)
        #endif
    }
    func trackedPoint(in visionBox:CGRect) -> CGPoint {
        CGPoint(x:visionBox.midX+offset.x*visionBox.width,y:1-visionBox.midY-offset.y*visionBox.height)
    }

    func advance(_ image:CGImage,gray:TrackingReference.Luma?) {
        var observed:VNDetectedObjectObservation?
        if visible, (try? sequence.perform([request],on:image)) != nil,
           let result = request.results?.first as? VNDetectedObjectObservation, result.confidence >= 0.45 {
            let next = trackedPoint(in:result.boundingBox)
            if (0...1).contains(next.x),(0...1).contains(next.y),hypot(next.x-point.x,next.y-point.y)<0.35 {
                observed = result
            }
        }
        guard let previous = bounds else {
            guard let observed else { misses = 6; return }
            point = trackedPoint(in:observed.boundingBox)
            request.inputObservation = observed
            return
        }
        var region = previous
        if let box = observed?.boundingBox {
            region = CGRect(x:box.minX,y:1-box.maxY,width:box.width,height:box.height)
        }
        let match = gray.flatMap { reference?.locate($0,near:region,recovering:observed == nil) }
        guard observed != nil || match != nil else {
            // Hide the marker and pause scoring during short occlusions.
            misses += 1
            return
        }
        if let match {
            region.origin = CGPoint(x:match.x-region.width/2,y:match.y-region.height/2)
        }
        if let observed {
            request.inputObservation = observed
        } else {
            // Reinitialize Vision only after finding the original patch again.
            let box = CGRect(x:region.minX,y:1-region.maxY,width:region.width,height:region.height)
                .intersection(SubjectBox.unit)
            sequence = VNSequenceRequestHandler()
            request = VNTrackObjectRequest(detectedObjectObservation:VNDetectedObjectObservation(boundingBox:box))
            request.trackingLevel = .accurate
            try? sequence.perform([request],on:image)
        }
        misses = 0
        bounds = region
        point = CGPoint(x:region.midX,y:region.midY)
    }
}

// A fixed appearance reference prevents errors from accumulating as the camera
// pans. Compare the interior of the selected area so a still background along
// its border cannot easily pull the marker away from the subject.
struct TrackingReference {
    struct Luma {
        let width:Int
        let height:Int
        let pixels:[UInt8]
        init?(_ image:CGImage) {
            let w = image.width, h = image.height
            var buffer = [UInt8](repeating:0,count:w*h)
            let success = buffer.withUnsafeMutableBytes { bytes -> Bool in
                guard let context = CGContext(data:bytes.baseAddress,width:w,height:h,bitsPerComponent:8,bytesPerRow:w,
                      space:CGColorSpaceCreateDeviceGray(),bitmapInfo:CGImageAlphaInfo.none.rawValue) else { return false }
                context.draw(image,in:CGRect(x:0,y:0,width:w,height:h))
                return true
            }
            guard success else { return nil }
            width = w; height = h; pixels = buffer
        }
    }
    private let pattern:[Float]
    private let original:CGSize
    private static let radius = 5

    private static func offsets(_ side:CGFloat)->[Int] {
        (-radius...radius).map { Int((CGFloat($0)*side*0.072).rounded()) }
    }

    init?(_ image:CGImage,area:CGRect) {
        guard let gray = Luma(image) else { return nil }
        let w = area.width*CGFloat(image.width), h = area.height*CGFloat(image.height)
        let x = Int((area.midX*CGFloat(image.width)).rounded()), y = Int((area.midY*CGFloat(image.height)).rounded())
        guard w >= 16,h >= 16 else { return nil }
        var values:[Float] = []
        for dy in Self.offsets(h) {
            for dx in Self.offsets(w) {
                guard (0..<image.width).contains(x+dx),(0..<image.height).contains(y+dy) else { return nil }
                values.append(Float(gray.pixels[(y+dy)*image.width+x+dx]))
            }
        }
        let mean = values.reduce(0,+)/Float(values.count)
        let centered = values.map { $0-mean }
        let norm = sqrt(centered.reduce(0) { $0+$1*$1 })
        guard norm > 9*sqrt(Float(values.count)) else { return nil }
        pattern = centered.map { $0/norm }
        original = area.size
    }

    func locate(_ gray:Luma,near area:CGRect,recovering:Bool)->CGPoint? {
        let w = gray.width, h = gray.height
        let x = Int((area.midX*CGFloat(w)).rounded()), y = Int((area.midY*CGFloat(h)).rounded())
        let range = recovering ? 44 : 24
        var best:Float = -1
        var found = (x,y)
        var sizes = [area.size]
        if abs(original.width-area.width)*CGFloat(w)>3 || abs(original.height-area.height)*CGFloat(h)>3 {
            sizes.append(original)
        }
        for size in sizes {
            let xs = Self.offsets(size.width*CGFloat(w)), ys = Self.offsets(size.height*CGFloat(h))
            let rx = xs.last!, ry = ys.last!
            let offsets = ys.flatMap { row in xs.map { row*w+$0 } }
            gray.pixels.withUnsafeBufferPointer { pixels in
                pattern.withUnsafeBufferPointer { template in
                    offsets.withUnsafeBufferPointer { indices in
                        func compare(_ cx:Int,_ cy:Int) {
                            guard cx >= rx,cy >= ry,cx < w-rx,cy < h-ry else { return }
                            let base = cy*w+cx
                            var sum:Float = 0, squares:Float = 0, dot:Float = 0
                            for j in 0..<indices.count {
                                let v = Float(pixels[base+indices[j]])
                                sum += v; squares += v*v; dot += v*template[j]
                            }
                            let energy = squares-sum*sum/Float(indices.count)
                            guard energy > 36*Float(indices.count) else { return }
                            let score = dot/sqrt(energy)
                            if score > best { best = score; found = (cx,cy) }
                        }
                        compare(x,y)
                        if best < 0.985 {
                            for dy in stride(from:-range,through:range,by:4) {
                                for dx in stride(from:-range,through:range,by:4) { compare(x+dx,y+dy) }
                            }
                            let (mx,my) = found
                            for dy in -3...3 { for dx in -3...3 { compare(mx+dx,my+dy) } }
                        }
                    }
                }
            }
        }
        guard best >= (recovering ? 0.90 : 0.79) else { return nil }
        return CGPoint(x:CGFloat(found.0)/CGFloat(w),y:CGFloat(found.1)/CGFloat(h))
    }
}
