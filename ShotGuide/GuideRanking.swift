import SwiftUI
import Vision

struct GuideOption {
    let guide:Guide
    let score:Int
    let window:CGRect
    let reason:String
    let placement:String?
    let look:Look
}

// An alternate can illustrate more than one compositional feature. Keep its
// influence below the primary example so shared photos never create exact ties.
extension Guide {
    var supportingPhotos:[CGImage] {
        let other:[Guide]
        let asset:String?
        switch self {
        case .thirds: (other,asset) = ([.foreground,.scale],"LakeBoat")
        case .center: (other,asset) = ([.headroom,.pyramid],"Retriever")
        case .diagonal: (other,asset) = ([.rhythm,.contrast],"Staircase")
        case .horizon: (other,asset) = ([.thirds,.silhouette],"SeaHorizon")
        case .symmetry: (other,asset) = ([.tunnelFrame,.arch],"Cloister")
        case .spiral: (other,asset) = ([.cCurve],"Nautilus")
        case .triangle: (other,asset) = ([.armature,.diagonalMethod],nil)
        case .phi: (other,asset) = ([.asymmetric,.colorPair],"Dahlia")
        case .tunnel: (other,asset) = ([.tunnelFrame,.symmetry],"TreeTunnel")
        case .negative,.copySpace,.minimal,.edge: (other,asset) = ([.minimal,.copySpace,.negative,.edge],"Cypress")
        case .lead,.readingOrder: (other,asset) = ([.readingOrder,.lead,.decisive],nil)
        case .frame,.tunnelFrame,.arch,.peek,.stage: (other,asset) = ([.frame,.tunnelFrame,.arch,.stage],"Cloister")
        case .fill,.texture: (other,asset) = ([.fill,.texture,.radial],"Dahlia")
        case .layers,.foreground,.wander: (other,asset) = ([.foreground,.wander,.layers],"MistyHills")
        case .odds,.birdsEye,.overlap: (other,asset) = ([.birdsEye,.overlap,.odds,.readingOrder],nil)
        case .goldenRect,.rebate: (other,asset) = ([.frame,.rebate,.goldenRect],nil)
        case .armature,.diagonalMethod,.xShape: (other,asset) = ([.xShape,.armature,.diagonalMethod],nil)
        case .sCurve,.cCurve,.zigzag: (other,asset) = ([.sCurve,.cCurve,.zigzag],"ForestFalls")
        case .radial,.circle,.oval: (other,asset) = ([.radial,.circle,.oval],"Dahlia")
        case .parallel,.triptych: (other,asset) = ([.parallel,.triptych,.pattern],nil)
        case .twoPoint,.upward,.lowAngle: (other,asset) = ([.upward,.twoPoint,.lowAngle],nil)
        case .implied,.dialogue,.pair: (other,asset) = ([.implied,.dialogue,.pair],nil)
        case .flowZ,.lShape: (other,asset) = ([.zigzag,.flowZ,.lShape],nil)
        case .pyramid,.echo: (other,asset) = ([.pyramid,.echo],"AlpinePeak")
        case .vShape,.inverted: (other,asset) = ([.vShape,.inverted,.diagonalMethod],nil)
        case .diamond,.cross: (other,asset) = ([.xShape,.armature],nil)
        case .reflection: (other,asset) = ([.decisive],"LakeBoat")
        case .asymmetric,.split: (other,asset) = ([.colorPair,.split,.asymmetric],nil)
        case .pattern,.breakPattern,.rhythm: (other,asset) = ([.pattern,.breakPattern,.rhythm,.triptych],nil)
        case .scale,.context: (other,asset) = ([.arch,.stage,.scale],"Lighthouse")
        case .isolate,.headroom: (other,asset) = ([.center,.peek,.isolate],"Retriever")
        case .contrast,.mono,.shadowPlay: (other,asset) = ([.shadowPlay,.mono,.contrast],nil)
        case .silhouette,.lightPool: (other,asset) = ([.contrast,.stage,.silhouette],nil)
        case .colorPair: (other,asset) = ([.split,.breakPattern],nil)
        case .decisive: (other,asset) = ([.lead,.readingOrder],nil)
        case .off: return []
        }
        var photos = other.filter { $0 != self }.compactMap(\.example)
        if let asset, let image = UIImage(named:asset+".jpg")?.cgImage { photos.append(image) }
        if Self.widePhotos.contains(self), let slot = Self.slots[self],
           let atlas = UIImage(named:"GuidePage\(slot/9+1).jpg")?.cgImage {
            let w = atlas.width/3, h = atlas.height/3
            let r = CGRect(x:slot%3*w,y:slot%9/3*h,width:w,height:h).insetBy(dx:4,dy:4)
            if let original = atlas.cropping(to:r) { photos.append(original) }
        }
        return photos
    }
}

struct SubjectEvidence {
    let coverage:Double
    let separation:Double
    let saturation:Double
    let luminance:Double
    let contrast:Double

    // Only instances inside the user box are eligible. For a landscape, a flat
    // surface or an unsupported device the explicit rectangle remains authoritative.
    static func mask(_ frame:CGImage,box:CGRect) -> [Bool]? {
        #if targetEnvironment(simulator)
        return nil
        #else
        guard let crop = SubjectBox.pixels(box,in:frame), min(crop.width,crop.height) >= 40 else { return nil }
        let handler = VNImageRequestHandler(cgImage:crop)
        let request = VNGenerateForegroundInstanceMaskRequest()
        guard (try? handler.perform([request])) != nil, let result = request.results?.first,
              !result.allInstances.isEmpty,
              let mask = try? result.generateScaledMaskForImage(forInstances:result.allInstances,from:handler),
              CVPixelBufferGetPixelFormatType(mask) == kCVPixelFormatType_OneComponent32Float,
              CVPixelBufferLockBaseAddress(mask,.readOnly) == kCVReturnSuccess else { return nil }
        defer { CVPixelBufferUnlockBaseAddress(mask,.readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(mask) else { return nil }
        let w = CVPixelBufferGetWidth(mask), h = CVPixelBufferGetHeight(mask)
        let stride = CVPixelBufferGetBytesPerRow(mask)
        var map = [Bool]()
        for y in 0..<48 {
            let row = base.advanced(by:((2*y+1)*h/96)*stride).assumingMemoryBound(to:Float.self)
            for x in 0..<48 { map.append(row[(2*x+1)*w/96] > 0.5) }
        }
        return map.filter { $0 }.count > 20 ? map : nil
        #endif
    }

    init(_ frame:CGImage,box:CGRect) {
        let mask = Self.mask(frame,box:box)
        let n = 64
        var rgb = [UInt8](repeating:0,count:n*n*4)
        rgb.withUnsafeMutableBytes { data in
            let ctx = CGContext(data:data.baseAddress,width:n,height:n,bitsPerComponent:8,bytesPerRow:n*4,
                space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.noneSkipLast.rawValue)
            ctx?.draw(frame,in:CGRect(x:0,y:0,width:n,height:n))
        }
        var inside = SIMD3<Double>.zero, outside = inside
        var count = 0.0, chroma = 0.0, sum = 0.0, squares = 0.0
        for i in 0..<(n*n) {
            let x = (CGFloat(i%n)+0.5)/CGFloat(n), y = (CGFloat(i/n)+0.5)/CGFloat(n)
            let c = SIMD3(Double(rgb[i*4]),Double(rgb[i*4+1]),Double(rgb[i*4+2]))/255
            let l = c.x*0.2126+c.y*0.7152+c.z*0.0722
            sum += l; squares += l*l
            chroma += c.max()-c.min()
            if box.contains(CGPoint(x:x,y:y)) {
                let u = min(47,Int((x-box.minX)/box.width*48))
                let v = min(47,Int((y-box.minY)/box.height*48))
                if mask?[v*48+u] != false { inside += c; count += 1; continue }
            }
            outside += c
        }
        let total = Double(n*n)
        coverage = count/total
        let delta = inside/max(1,count) - outside/max(1,total-count)
        separation = count == 0 || count == total ? 0 : min(1,sqrt((delta*delta).sum())*1.6)
        saturation = chroma/total
        luminance = sum/total
        contrast = min(1,sqrt(max(0,squares/total-luminance*luminance))*4)
    }
}

struct GuideRanking {
    let scene:Reading
    let flip:Bool
    let frame:CGImage
    let evidence:SubjectEvidence
    let protectedArea:CGRect
    let ratio:CGFloat
    let signature:FrameSignature
    init?(_ frame:CGImage,_ scene:Reading,flip:Bool) {
        guard let signature = FrameSignature(frame),let point = scene.subject else { return nil }
        self.frame = frame; self.scene = scene; self.flip = flip; self.signature = signature
        ratio = CGFloat(frame.width)/CGFloat(frame.height)
        let automatic = scene.candidates.filter { $0.rect.contains(point) }.min { $0.area < $1.area }?.rect
        let primary = scene.items.first?.bounds ?? automatic ?? CGRect(x:point.x-0.09,y:point.y-0.09,width:0.18,height:0.18)
        let region = primary.intersection(SubjectBox.unit)
        protectedArea = scene.items.dropFirst().reduce(region) { r,item in
            guard let p = item.point else { return r }
            return r.union(item.bounds ?? CGRect(x:p.x-0.05,y:p.y-0.05,width:0.1,height:0.1))
        }.intersection(SubjectBox.unit)
        evidence = SubjectEvidence(frame,box:region)
    }

    static func window(scale:CGFloat,point:CGPoint,target:CGPoint,protect:CGRect) -> CGRect {
        let side = min(1,max(scale,protect.width,protect.height))
        func offset(_ ideal:CGFloat,_ lo:CGFloat,_ hi:CGFloat)->CGFloat {
            min(max(0,min(lo,1-side)),max(ideal,hi-side,0))
        }
        return CGRect(x:offset(point.x-target.x*side,protect.minX,protect.maxX),
                      y:offset(point.y-target.y*side,protect.minY,protect.maxY),width:side,height:side)
    }

    // Rasterize the actual guide path in the capture aspect ratio, including
    // curved guides. Index samples in the same top-left system as Vision.
    func samples(_ guide:Guide)->[Int] {
        let n = FrameSignature.side
        var bytes = [UInt8](repeating:0,count:n*n)
        bytes.withUnsafeMutableBytes { data in
            guard let c = CGContext(data:data.baseAddress,width:n,height:n,bitsPerComponent:8,bytesPerRow:n,
                                    space:CGColorSpaceCreateDeviceGray(),bitmapInfo:CGImageAlphaInfo.none.rawValue) else { return }
            let width = CGFloat(n)*ratio
            if flip { c.translateBy(x:CGFloat(n),y:0) }
            c.scaleBy(x:(flip ? -1 : 1)/ratio,y:1)
            c.addPath(Lines(guide:guide,showSquares:false).path(in:CGRect(x:0,y:0,width:width,height:CGFloat(n))).cgPath)
            c.setStrokeColor(gray:1,alpha:1); c.setLineWidth(1.7); c.strokePath()
        }
        return bytes.indices.filter { bytes[$0]>60 }
    }

    func context(_ guide:Guide,area:Double,quiet:Double)->Double {
        let kind = scene.kind
        let small = max(0,1-area*3)
        switch guide {
        case .fill,.texture: return min(1,area*1.7)
        case .negative,.copySpace,.minimal,.edge: return small*quiet
        case .isolate,.lightPool: return (evidence.separation+quiet)/2
        case .scale,.context,.headroom: return kind == .portrait || kind == .group ? (guide == .headroom ? min(1,area*3) : small) : 0.12
        case .lead,.decisive: return [.portrait,.animal,.group].contains(kind) ? 0.78 : 0.16
        case .odds,.triptych: return scene.items.count == 3 ? 1 : 0.17
        case .pair,.dialogue,.implied: return scene.items.count == 2 ? 1 : 0.18
        case .tunnel,.tunnelFrame,.upward,.twoPoint: return scene.vanishing == nil ? 0.18 : 0.94
        case .symmetry: return scene.axis == nil ? 0.18 : 0.95
        case .horizon,.reflection: return scene.horizon == nil ? 0.12 : 0.93
        case .layers,.foreground,.wander: return scene.sceneKind == .scenery ? 0.9 : 0.42
        case .colorPair: return min(1,evidence.saturation*2.3)
        case .mono: return max(0,1-evidence.saturation*4)
        case .contrast,.silhouette,.shadowPlay: return evidence.contrast
        case .center,.phi,.thirds: return 0.45+0.4*evidence.separation
        default: return guide == scene.suggestion ? 0.91 : 0.34+0.3*evidence.separation
        }
    }

    static func weighted(art:Double?,context:Double,geometry:Double,reference:Double,balance:Double,light:Double,position:Double)->Double {
        let local = 0.20*context + 0.15*geometry + 0.15*reference + 0.10*balance + 0.05*light + 0.05*position
        return min(1,max(0,art.map { 0.30*$0+local } ?? (local/0.70)))
    }

    func options(votes:[Guide],ranking:[ScenePlanner.Match])->[GuideOption] {
        guard let main = scene.subject else { return [] }
        let n = FrameSignature.side
        let weights = Composition.shares(scene.items.count)
        let references = Dictionary(uniqueKeysWithValues:ranking.map { ($0.guide,Double($0.similarity)) })
        var results:[GuideOption] = []
        let average = max(0.001,signature.gradient.reduce(0,+)/Float(n*n))
        for guide in ScenePlanner.choices {
            if Task.isCancelled { return [] }
            let hints = Composition(scene,guide:guide,flip:flip,ratio:ratio).hints.compactMap { $0 }
            guard let first = hints.first else { continue }
            let samples = samples(guide)
            var position = 0.0
            for (hint,w) in zip(hints,weights) { position += max(0,1-Double(hint.distance)*1.6)*Double(w)/100 }
            let ref = max(0,references[guide] ?? 0)
            let art:Double? = votes.isEmpty ? nil : [1.0,0.8,0.65,0.0][min(3,votes.firstIndex(of:guide) ?? 3)]
            let light:Double
            switch guide {
            case .mono: light = max(0,1-evidence.saturation*3)
            case .colorPair: light = min(1,evidence.saturation*2.5)
            case .contrast,.shadowPlay,.silhouette,.lightPool: light = evidence.contrast
            default: light = (evidence.separation+1-abs(evidence.luminance-0.5)*2)/2
            }
            var winner = -1.0, bestRect = SubjectBox.unit, reason = ""
            for scale:CGFloat in [1,0.88,0.73] {
                let crop = Self.window(scale:scale,point:main,target:first.target,protect:protectedArea)
                func source(_ i:Int)->Int {
                    let x = Int(crop.minX*CGFloat(n)+(CGFloat(i%n)+0.5)*crop.width)
                    let y = Int(crop.minY*CGFloat(n)+(CGFloat(i/n)+0.5)*crop.height)
                    return min(n-1,y)*n+min(n-1,x)
                }
                var edge:Float = 0
                for i in samples { edge += signature.gradient[source(i)] }
                let alignment = min(1,Double(edge/(average*Float(max(1,samples.count))))*0.52)
                var geometry = alignment
                if guide == .horizon, let y = scene.horizon {
                    let h = Double((y-crop.minY)/crop.height)
                    geometry = 0.5*alignment + 0.5*max(0,1-4*min(abs(h-1/3),abs(h-2/3)))
                } else if guide == .symmetry, let x = scene.axis {
                    geometry = 0.5*alignment + 0.5*max(0,1-3*abs(Double((x-crop.minX)/crop.width)-0.5))
                }
                var quiet = 0, background = 0, mass = 0.0, mx = 0.0, my = 0.0
                for y in stride(from:1,to:n,by:3) {
                    for x in stride(from:1,to:n,by:3) {
                        let i = source(y*n+x)
                        let strength = Double(signature.gradient[i]/average)
                        let px = (Double(x)+0.5)/Double(n), py = (Double(y)+0.5)/Double(n)
                        let q = CGPoint(x:crop.minX+px*crop.width,y:crop.minY+py*crop.height)
                        if !protectedArea.contains(q) {
                            background += 1
                            if strength < 0.7 { quiet += 1 }
                        }
                        let weight = min(4,strength)
                        mass += weight; mx += px*weight; my += py*weight
                    }
                }
                let calm = Double(quiet)/Double(max(1,background))
                let centered = max(0,1-2*hypot(mx/max(1,mass)-0.5,my/max(1,mass)-0.5))
                let area = min(1,evidence.coverage/Double(crop.width*crop.height))
                let support = context(guide,area:area,quiet:calm)
                let space = [.negative,.minimal,.copySpace,.edge,.isolate].contains(guide)
                let balance = space ? calm : centered
                let score = Self.weighted(art:art,context:support,geometry:geometry,reference:ref,balance:balance,light:light,position:position)
                if score > winner {
                    winner = score; bestRect = crop
                    if space && calm > 0.50 { reason = tr("A quiet background leaves space around the subject.") }
                    else if guide == .horizon && scene.horizon != nil { reason = tr("A horizontal edge separates the scene into layers.") }
                    else if guide == .symmetry && scene.axis != nil { reason = tr("Both sides share a visible axis.") }
                    else if geometry > 0.62 { reason = tr("Visible edges follow this guide.") }
                    else if ref > 0.55 { reason = tr("Light and edges resemble the guide examples.") }
                    else if evidence.separation > 0.6 { reason = tr("The subject stands out from the background.") }
                    else { reason = tr(guide.tip) }
                }
            }
            results.append(GuideOption(guide:guide,score:Int((winner*100).rounded()),window:bestRect,reason:reason,
                placement:hints.count == 1 ? first.placement : nil,look:Look.choose(scene,guide:guide)))
        }
        return Array(results.sorted {
            if $0.score != $1.score { return $0.score > $1.score }
            return (references[$0.guide] ?? 0) > (references[$1.guide] ?? 0)
        }.prefix(3))
    }
}

struct RankedAdvice:View {
    let advice:SceneAdvice
    let selected:Bool
    let accent:Color
    let flip:Bool
    let apply:(Guide,Look)->Void
    @State private var index = 0

    private var choice:GuideOption? {
        advice.options.indices.contains(index) ? advice.options[index] : nil
    }

    var body:some View {
        let guide = choice?.guide ?? advice.guide
        let look = choice?.look ?? advice.look
        let window = choice?.window ?? SubjectBox.unit
        let picture = SubjectBox.pixels(window,in:advice.frame) ?? advice.frame
        let aspect = CGFloat(picture.width)/CGFloat(picture.height)
        VStack(alignment:.leading,spacing:13) {
            Label(tr(selected ? "Selected subject" : "Suggested subject")+" · "+advice.name,systemImage:"scope")
                .font(.headline).accessibilityIdentifier("reviewSubject")
            Image(decorative:picture,scale:1).resizable().aspectRatio(aspect,contentMode:.fit)
                .overlay { Overlay(guide:guide,flip:flip).opacity(0.75) }
                .overlay { GeometryReader { geo in
                    if let point = advice.point {
                        Circle().fill(accent).frame(width:10,height:10).overlay(Circle().stroke(.white,lineWidth:1.5)).shadow(radius:2)
                            .position(x:(point.x-window.minX)/window.width*geo.size.width,
                                      y:(point.y-window.minY)/window.height*geo.size.height)
                    }
                } }.clipShape(RoundedRectangle(cornerRadius:16))
                .frame(maxWidth:.infinity,maxHeight:310)
            if !advice.options.isEmpty {
                HStack(alignment:.top,spacing:8) {
                    ForEach(advice.options.indices,id:\.self) { i in
                        let item = advice.options[i]
                        Button { index = i } label:{
                            VStack(spacing:5) {
                                HStack {
                                    Text("#\(i+1)").foregroundStyle(.secondary)
                                    Spacer()
                                    Text("\(item.score)/100").monospacedDigit().foregroundStyle(index == i ? accent : .white)
                                }.font(.caption.bold())
                                Text(tr(item.guide.rawValue)).font(.subheadline.bold()).lineLimit(2,reservesSpace:true)
                                    .minimumScaleFactor(0.72).multilineTextAlignment(.leading).frame(maxWidth:.infinity,alignment:.leading)
                            }.padding(9).background(index == i ? accent.opacity(0.13) : .white.opacity(0.06),in:RoundedRectangle(cornerRadius:13))
                                .overlay(RoundedRectangle(cornerRadius:13).stroke(index == i ? accent : .clear,lineWidth:1.5))
                        }.buttonStyle(.plain).accessibilityIdentifier("rank-\(i+1)").accessibilityAddTraits(index == i ? .isSelected : [])
                    }
                }
                Text(tr("Composition fit · Preview only. Your photo stays uncropped."))
                    .font(.caption).foregroundStyle(.secondary)
            }
            Text(tr(guide.rawValue)).font(.title2.bold()).foregroundStyle(accent).accessibilityIdentifier("reviewGuide")
            let reason = index == 0 ? (advice.reason ?? choice?.reason) : choice?.reason
            if let reason, reason != tr(guide.tip) { Text(reason) }
            Text(tr(guide.tip))
            if advice.detectedName != nil, let placement = choice?.placement ?? advice.placement { Text(placement).font(.headline) }
            Label(tr(advice.usedModel ? "Vision + Apple Intelligence" : "Vision analysis"),systemImage:"sparkles").font(.caption).foregroundStyle(.secondary)
            Label(tr("Suggested filter")+" · "+tr(look.rawValue),systemImage:"camera.filters")
            if advice.dim { Label(tr("Dim scene · Hold steady"),systemImage:"moon") }
            Button { apply(guide,look) } label:{
                Text(tr("Use guide and filter")).bold().frame(maxWidth:.infinity).padding(9)
            }.buttonStyle(.borderedProminent).tint(accent).foregroundStyle(.black).accessibilityIdentifier("useAdvice")
        }
    }
}
