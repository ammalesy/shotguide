import SwiftUI
import CoreImage

enum Look:String,CaseIterable {
    case original = "Original", silk = "Silk", honey = "Honey", rose = "Rose", digi = "Digicam", faded = "Film 98", teal = "Cinema", aqua = "Coast", forest = "Matcha", dusk = "Dusk", vivid = "Pop", mono = "Noir", silver = "Silver"
    func apply(_ image:CIImage)->CIImage {
        func tune(_ sat:Double,_ contrast:Double,_ light:Double,_ red:Double,_ green:Double,_ blue:Double)->CIImage {
            image.applyingFilter("CIColorControls",parameters:[kCIInputSaturationKey:sat,kCIInputContrastKey:contrast,kCIInputBrightnessKey:light])
                .applyingFilter("CIColorMatrix",parameters:["inputRVector":CIVector(x:red,y:0,z:0,w:0),"inputGVector":CIVector(x:0,y:green,z:0,w:0),"inputBVector":CIVector(x:0,y:0,z:blue,w:0)])
        }
        switch self {
        case .original: return image
        case .silk: return tune(0.89,0.94,0.035,1.05,1,0.98)
        case .honey: return tune(1.02,1,0.018,1.18,1.02,0.8)
        case .rose: return tune(0.9,0.96,0.025,1.13,0.95,1.06)
        case .digi: return tune(1.28,1.12,0.043,1.04,1,1.1)
        case .faded: return tune(0.78,0.9,0.012,1.12,1.04,0.92)
        case .teal: return tune(0.88,1.1,0.008,0.88,1.07,1.12).applyingFilter("CIVignette",parameters:["inputIntensity":0.46,"inputRadius":1.6])
        case .aqua: return tune(1.12,1,0.015,0.9,1.06,1.18)
        case .forest: return tune(0.83,0.98,0.008,1.01,1.1,0.83)
        case .dusk: return tune(0.9,1.03,-0.01,1.12,0.91,1.17)
        case .vivid: return tune(1.4,1.05,0.012,1,1,1)
        case .mono: return image.applyingFilter("CIPhotoEffectNoir")
        case .silver: return image.applyingFilter("CIPhotoEffectTonal")
        }
    }
    static func choose(_ reading:Reading,guide:Guide)->Look {
        if reading.light < 0.24 { return .silk }
        if reading.kind == .portrait || reading.kind == .group { return reading.warmth > 0.12 ? .silk : .rose }
        if reading.warmth > 0.16 { return .faded }
        if reading.warmth < -0.14 { return .honey }
        if reading.kind == .meal || reading.kind == .flower { return .vivid }
        switch guide {
        case .symmetry,.triangle: return .silver
        case .tunnel,.diagonal: return .teal
        case .horizon: return .aqua
        case .mono: return .silver
        case .spiral,.phi,.goldenRect: return .faded
        default: return reading.light > 0.7 ? .forest : .honey
        }
    }
}

final class LookPreview:ObservableObject {
    @Published var image:CGImage?
    private let queue = DispatchQueue(label:"ShotGuide.preview",qos:.userInitiated)
    private let context = CIContext(options:[.cacheIntermediates:false])
    private let gate = DispatchSemaphore(value:1)
    private var look = Look.original
    private var last = 0.0
    func set(_ value:Look,demo:UIImage?,ev:Float) {
        queue.async {
            self.look = value
            if let demo,let source = CIImage(image:demo) {
                self.draw(source.applyingFilter("CIExposureAdjust",parameters:["inputEV":ev]))
            } else { DispatchQueue.main.async { self.image = nil } }
        }
    }
    func clear() {
        queue.async { DispatchQueue.main.async { self.image = nil } }
    }
    func frame(_ buffer:CVPixelBuffer) {
        guard gate.wait(timeout:.now()) == .success else { return }
        queue.async {
            defer { self.gate.signal() }
            guard self.look != .original,CACurrentMediaTime()-self.last > 0.032 else { return }
            self.last = CACurrentMediaTime()
            let ci = CIImage(cvPixelBuffer:buffer)
            let scale = min(1,1320/max(ci.extent.width,ci.extent.height))
            self.draw(ci.transformed(by:CGAffineTransform(scaleX:scale,y:scale)))
        }
    }
    private func draw(_ ci:CIImage) {
        let result = context.createCGImage(look.apply(ci),from:ci.extent)
        DispatchQueue.main.async { self.image = result }
    }
}

struct ProcessedFrame:View {
    @ObservedObject var preview:LookPreview
    var zoom:CGFloat
    var body:some View {
        GeometryReader { geo in
            if let image = preview.image {
                Image(decorative:image,scale:1).resizable().scaledToFill()
                    .frame(width:geo.size.width,height:geo.size.height).scaleEffect(zoom).clipped()
            }
        }.allowsHitTesting(false)
    }
}

struct FilterExample:View {
    let look:Look
    let scene:Int
    @State private var example:CGImage?
    static let context = CIContext()
    var body:some View {
        Color.clear.frame(width:74,height:85).overlay {
            if let example { Image(decorative:example,scale:1).resizable().scaledToFill() }
        }.clipped().task(id:scene) {
            guard let image = CIImage(image:sample(scene)) else { return }
            let factor = 230/image.extent.height
            let small = image.transformed(by:CGAffineTransform(scaleX:factor,y:factor))
            example = Self.context.createCGImage(look.apply(small),from:small.extent)
        }
    }
}
