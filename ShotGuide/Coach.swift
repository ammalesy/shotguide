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
    static let nouns:[String:String] = [
        "dog":"สุนัข","puppy":"ลูกสุนัข","cat":"แมว","kitten":"ลูกแมว","bird":"นก","horse":"ม้า",
        "flower":"ดอกไม้","rose":"ดอกกุหลาบ","tree":"ต้นไม้","mountain":"ภูเขา","mountain_peak":"ยอดเขา",
        "waterfall":"น้ำตก","boat":"เรือ","sailboat":"เรือใบ","ship":"เรือ","car":"รถยนต์",
        "bicycle":"จักรยาน","motorcycle":"มอเตอร์ไซค์","building":"อาคาร","tower":"หอคอย",
        "cake":"เค้ก","pizza":"พิซซ่า","salad":"สลัด","cup":"แก้ว","coffee_cup":"แก้วกาแฟ",
        "bottle":"ขวด","book":"หนังสือ","clock":"นาฬิกา","person":"ตัวแบบ"
    ]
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
        switch kind {
        case .portrait: return .thirds
        case .animal: return .lead
        case .group,.meal: return .center
        case .flower: return .fill
        case .scenery: return horizon != nil ? .horizon : .layers
        case .building: if axis != nil { return .symmetry }
        case .road: if vanishing != nil { return .tunnel }
        case .object: break
        }
        if kind == .object && axis != nil { return .symmetry }
        return .thirds
    }
    func match(_ guide:Guide,flip:Bool,ratio:CGFloat)->AlignmentHint? {
        guard guide != .off else { return nil }
        guard let raw = subject else { return nil }
        func reflect(_ p:CGPoint)->CGPoint { CGPoint(x:flip ? 1-p.x : p.x,y:p.y) }
        let p = reflect(raw)
        let a:CGFloat = guide == .phi ? 0.381966 : 1/3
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
        case .spiral: target = CGPoint(x:0.61,y:0.39)
        case .tunnel: target = CGPoint(x:0.5,y:0.42)
        case .triangle:
            let t = max(1,ratio*ratio)/(1+ratio*ratio)
            let q = (p.x*ratio*ratio+p.y)/(1+ratio*ratio) < 0.5 ? 1-t : t
            target = CGPoint(x:q,y:q)
        case .diagonal:
            let sum = [CGFloat(0.5),1,1.5].min { abs(p.x+p.y-$0) < abs(p.x+p.y-$1) }!
            let q = min(min(1,sum),max(max(0,sum-1),(ratio*ratio*p.x+sum-p.y)/(1+ratio*ratio)))
            target = CGPoint(x:q,y:sum-q)
        default: target = guide.faceAnchor(ratio)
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
        default: name = tr(subject); location = tr("ตรงใบหน้าของเงา")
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
    private var classified = 0.0
    private var category = Subject.object
    private var lastFrame:CGImage?
    private var tracks:[SubjectTrack?] = []
    private var pendingTap:CGPoint?
    private var version = 0

    enum SelectionAction {
        case clear, remove(Int), promote(Int), place(CGPoint,Int)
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
            case .place(let tap,let index):
                if let image = self.lastFrame, (0..<3).contains(index),index <= self.tracks.count {
                    let next = SubjectTrack(tap:tap,image:image)
                    let duplicate = self.tracks.enumerated().contains { i,current in
                        guard i != index,let other = current?.point else { return false }
                        return hypot(next.point.x-other.x,next.point.y-other.y) < 0.045
                    }
                    if !duplicate {
                        if index == self.tracks.count { self.tracks.append(next) }
                        else { self.tracks[index] = next }
                    }
                } else if self.tracks.isEmpty { self.pendingTap = tap }
            }
            self.version += 1
            var result = self.previous
            self.snapshot(&result)
            self.previous = result
            self.publish(result)
        }
    }
    private func snapshot(_ result:inout Reading) {
        result.items = tracks.map { SelectedPoint(point:$0?.point,name:$0?.name) }
        result.subject = result.items.first?.point
        result.objectName = result.items.first?.name
        result.kind = tracks.first.flatMap { $0?.kind } ?? category
        result.selectionVersion = version
    }
    private func locate(in image:CGImage,result:inout Reading) {
        if let tap = pendingTap {
            pendingTap = nil
            tracks = [SubjectTrack(tap:tap,image:image)]
        } else {
            for index in tracks.indices {
                if let current = tracks[index], !current.advance(image) { tracks[index] = nil }
            }
        }
        snapshot(&result)
    }
    private var previous = Reading()
    func temporaryAdvice() async -> SceneAdvice? {
        await withCheckedContinuation { reply in
            worker.async {
                guard let image = self.lastFrame else { reply.resume(returning:nil); return }
                reply.resume(returning:self.inspect(image,self.previous))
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
        previous = Reading(); category = .object; classified = 0; pending = nil
        pendingTap = nil; tracks.removeAll(); lastFrame = nil; version += 1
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
        guard CACurrentMediaTime()-lastTime > 0.10,available.wait(timeout:.now()) == .success else { return }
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
            let next = Subject.classify(classification.results ?? [])
            if category == .object || pending == next { category = next }
            pending = next
        }
        var result = Reading(kind:category,horizon:structure.horizon,axis:structure.axis,vanishing:structure.vanishing)
        let avg = reduced.applyingFilter("CIAreaAverage",parameters:[kCIInputExtentKey:CIVector(cgRect:reduced.extent)])
        var rgb = [UInt8](repeating:0,count:4)
        context.render(avg,toBitmap:&rgb,rowBytes:4,bounds:CGRect(x:0,y:0,width:1,height:1),format:.RGBA8,colorSpace:CGColorSpaceCreateDeviceRGB())
        result.light = (Double(rgb[0])*0.2126+Double(rgb[1])*0.7152+Double(rgb[2])*0.0722)/255
        result.warmth = (Double(rgb[0])-Double(rgb[2]))/255
        locate(in:cg,result:&result)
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
                for i in result.items.indices where previous.items.indices.contains(i) {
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
        }.shadow(radius:2).allowsHitTesting(false).accessibilityHidden(true)
    }
}
struct ScorePill:View {
    let score:Double?
    let color:Color
    var body:some View {
        HStack(spacing:4) {
            Image(systemName:"scope").foregroundStyle((score ?? 0) >= 95 ? Color.green : color)
            Text(score.map { $0.formatted(.number.precision(.fractionLength(0...2))) } ?? "–").font(.headline.monospacedDigit())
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
        if lost { return tr("วัตถุหลุดจากกรอบ แตะเลือกใหม่") }
        return guide.pose ? tr("แตะใบหน้าที่ต้องการถ่าย") : tr("แตะเลือกวัตถุในภาพ")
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
    private let sequence = VNSequenceRequestHandler()
    private let request:VNTrackObjectRequest
    private var offset:CGPoint
    private(set) var point:CGPoint
    private(set) var name:String?
    private(set) var kind = Subject.object

    init(tap:CGPoint,image:CGImage) {
        let visionPoint = CGPoint(x:tap.x,y:1-tap.y)
        let faceRequest = VNDetectFaceRectanglesRequest()
        let classify = VNClassifyImageRequest()
        #if targetEnvironment(simulator)
        for request in [faceRequest as VNRequest,classify] {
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
            classify.regionOfInterest = patch.insetBy(dx:-0.05,dy:-0.05).intersection(CGRect(x:0,y:0,width:1,height:1))
            try? handler.perform([classify])
            let labels = classify.results ?? []
            kind = Subject.classify(labels)
            for label in labels.prefix(8) where label.confidence > 0.58 {
                let key = label.identifier.lowercased().replacingOccurrences(of:" ",with:"_")
                if let noun = Subject.nouns[key] { name = noun; break }
            }
        }
        offset = CGPoint(x:(point.x-box.midX)/box.width,y:(1-point.y-box.midY)/box.height)
        request = VNTrackObjectRequest(detectedObjectObservation:VNDetectedObjectObservation(boundingBox:box))
        request.trackingLevel = .accurate
        #if !targetEnvironment(simulator)
        _ = advance(image)
        #endif
    }
    func advance(_ image:CGImage)->Bool {
        do { try sequence.perform([request],on:image) } catch { return false }
        guard let observation = request.results?.first as? VNDetectedObjectObservation,observation.confidence >= 0.45 else { return false }
        let box = observation.boundingBox
        let next = CGPoint(x:box.midX+offset.x*box.width,y:1-box.midY-offset.y*box.height)
        guard (0...1).contains(next.x),(0...1).contains(next.y),hypot(next.x-point.x,next.y-point.y) < 0.35 else { return false }
        request.inputObservation = observation
        point = next
        return true
    }
}
