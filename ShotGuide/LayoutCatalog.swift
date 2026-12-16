import SwiftUI

struct GuideDrawing {
    var path = Path()
    let w: CGFloat
    let h: CGFloat
    func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x:x*w/100,y:y*h/100) }
    mutating func move(_ x:CGFloat,_ y:CGFloat) { path.move(to:point(x,y)) }
    mutating func line(_ x:CGFloat,_ y:CGFloat) { path.addLine(to:point(x,y)) }
    mutating func quad(_ a:CGFloat,_ b:CGFloat,_ x:CGFloat,_ y:CGFloat) {
        path.addQuadCurve(to:point(x,y),control:point(a,b))
    }
    mutating func cubic(_ a:CGFloat,_ b:CGFloat,_ c:CGFloat,_ d:CGFloat,_ x:CGFloat,_ y:CGFloat) {
        path.addCurve(to:point(x,y),control1:point(a,b),control2:point(c,d))
    }
    mutating func ring(_ x:CGFloat,_ y:CGFloat,_ size:CGFloat) {
        let p = point(x,y), r = min(w,h)*size/100
        path.addEllipse(in:CGRect(x:p.x-r,y:p.y-r,width:2*r,height:2*r))
    }
    mutating func oval(_ x:CGFloat,_ y:CGFloat,_ a:CGFloat,_ b:CGFloat) {
        path.addEllipse(in:CGRect(x:(x-a)*w/100,y:(y-b)*h/100,width:2*a*w/100,height:2*b*h/100))
    }
    mutating func rect(_ x:CGFloat,_ y:CGFloat,_ a:CGFloat,_ b:CGFloat) {
        path.addRect(CGRect(x:x*w/100,y:y*h/100,width:a*w/100,height:b*h/100))
    }
}

struct GuideLayout {
    let targets:[CGPoint]
    let path:Path
}

// Work in a single phi-by-one coordinate space. Both the scoring points
// and the drawing use the same similarity transform, including in portrait.
enum GoldenGeometry {
    static let phi:CGFloat = (1 + sqrt(5.0 as CGFloat))/2
    static let inset = 1/(phi*phi)
    static let eye = CGPoint(x:phi*phi/(1+phi*phi)*phi,y:phi*phi/(1+phi*phi))
    static func spiralPoint(_ angle:CGFloat) -> CGPoint {
        let scale = exp(-2*log(phi)*angle / .pi)
        let x = -eye.x, y = 1-eye.y
        return CGPoint(x:eye.x+scale*(x*cos(angle)-y*sin(angle)),
                       y:eye.y+scale*(x*sin(angle)+y*cos(angle)))
    }
    static let spiral:Path = {
        var p = Path()
        p.move(to:spiralPoint(0))
        for i in 1...540 { p.addLine(to:spiralPoint(CGFloat(i) * .pi/90)) }
        return p
    }()
    static let tiled:Path = {
        var p = Path()
        var box = CGRect(x:0,y:0,width:phi,height:1)
        p.addRect(box)
        for i in 0..<9 {
            let side = min(box.width,box.height)
            let edge:[CGRectEdge] = [.minXEdge,.minYEdge,.maxXEdge,.maxYEdge]
            let (square,rest) = box.divided(atDistance:side,from:edge[i%4])
            p.addRect(square)
            box = rest
        }
        return p
    }()
    static func fit(_ guide:Guide,_ w:CGFloat,_ h:CGFloat,squares:Bool = false) -> GuideLayout {
        var p = Path()
        var points = [eye,CGPoint(x:1,y:0),CGPoint(x:phi,y:1/phi)]
        if guide == .goldenRect {
            p.addRect(CGRect(x:0,y:0,width:phi,height:1))
            p.addRect(CGRect(x:0,y:0,width:1,height:1))
            p.move(to:CGPoint(x:1,y:1/phi)); p.addLine(to:CGPoint(x:phi,y:1/phi))
            points = [CGPoint(x:1,y:1/phi),CGPoint(x:0.5,y:0.5),CGPoint(x:(1+phi)/2,y:0.2)]
        } else {
            p = spiral
            points = [eye,spiralPoint(1.1),spiralPoint(2.5)]
        }
        let b = p.boundingRect
        if guide == .spiral && squares { p.addPath(tiled) }
        let s = min(max(w,h)/b.width,min(w,h)/b.height)
        let t = w >= h
            ? CGAffineTransform(a:s,b:0,c:0,d:-s,tx:w/2-s*b.midX,ty:h/2+s*b.midY)
            : CGAffineTransform(a:0,b:-s,c:s,d:0,tx:w/2-s*b.midY,ty:h/2+s*b.midX)
        return GuideLayout(targets:points.map {
            let q = $0.applying(t)
            return CGPoint(x:q.x/w,y:q.y/h)
        },path:p.applying(t))
    }
}

extension Guide {
    func layout(_ w:CGFloat,_ h:CGFloat) -> GuideLayout {
        guard w > 0, h > 0 else { return GuideLayout(targets:[],path:Path()) }
        var g = GuideDrawing(w:w,h:h)
        var targets:[CGPoint]
        func pt(_ x:CGFloat,_ y:CGFloat) -> CGPoint { CGPoint(x:x/100,y:y/100) }
        switch self {
        case .spiral,.goldenRect: return GoldenGeometry.fit(self,w,h)
        case .armature:
            let a = 100*h*h/(w*w+h*h), b = 100-a
            g.move(0,0); g.line(100,100); g.move(100,0); g.line(0,100)
            g.move(0,100); g.line(a,a); g.move(100,0); g.line(b,b)
            g.move(0,0); g.line(a,b); g.move(100,100); g.line(b,a)
            targets = abs(a-b) < 5 ? [pt(50,50),pt(25,25),pt(75,75)] : [pt(a,a),pt(b,b),pt(a,b)]
        case .diagonalMethod:
            let a = 100*min(w,h)/w, b = 100*min(w,h)/h
            for x:CGFloat in [0,100] { for y:CGFloat in [0,100] {
                g.move(x,y); g.line(x == 0 ? a : 100-a,y == 0 ? b : 100-b)
            }}
            targets = [pt(a/3,b/3),pt(100-a/3,b/3),pt(a/3,100-b/3)]
        case .rebate:
            let a = 100*min(w,h)/w, b = 100*min(w,h)/h
            if abs(w-h) < 0.001 {
                g.rect(0,0,100,100); g.move(0,0); g.line(100,100); g.move(100,0); g.line(0,100)
                targets = [pt(50,50),pt(25,25),pt(75,25)]
            } else {
                g.rect(0,0,a,b); g.rect(100-a,100-b,a,b)
                targets = w > h ? [pt(a,35),pt(100-a,65),pt(a,80)] : [pt(35,b),pt(65,100-b),pt(80,b)]
            }
        case .sCurve:
            targets = [pt(81,6), pt(56,43), pt(14,95)]
            g.move(14,95)
            g.cubic(31,69,103,66,56,43)
            g.cubic(12,18,75,16,81,6)
        case .cCurve:
            targets = [pt(78,6), pt(22,50), pt(78,94)]
            g.move(78,6)
            g.cubic(44,6,22,29,22,50)
            g.cubic(22,71,44,94,78,94)
        case .zigzag:
            targets = [pt(72,16), pt(24,30), pt(79,44)]
            g.move(35,100)
            g.line(83,80)
            g.line(23,61)
            g.line(79,44)
            g.line(24,30)
            g.line(72,16)
            g.line(37,4)
        case .radial:
            targets = [pt(50,47), pt(25,47), pt(75,47)]
            g.move(0,47)
            g.line(100,47)
            g.move(50,0)
            g.line(50,100)
            g.move(3,0)
            g.line(100,97)
            g.move(97,0)
            g.line(0,97)
            g.move(25,0)
            g.line(50,47)
            g.line(75,0)
            g.move(22,100)
            g.line(50,47)
            g.line(78,100)
        case .parallel:
            targets = [pt(50,42), pt(22,42), pt(78,42)]
            g.move(22,3)
            g.line(22,97)
            g.move(50,3)
            g.line(50,97)
            g.move(78,3)
            g.line(78,97)
        case .twoPoint:
            targets = [pt(50,54), pt(25,31), pt(75,31)]
            g.move(0,54)
            g.line(50,8)
            g.line(100,54)
            g.line(50,81)
            g.line(0,54)
            g.move(50,8)
            g.line(50,81)
            g.move(0,54)
            g.line(100,54)
        case .upward:
            targets = [pt(50,15), pt(30,57), pt(70,57)]
            g.move(10,99)
            g.line(50,15)
            g.line(90,99)
            g.move(0,62)
            g.line(50,15)
            g.line(100,62)
            g.move(50,15)
            g.line(50,98)
        case .implied:
            targets = [pt(23,16), pt(77,39), pt(50,27)]
            g.ring(23,16,7)
            g.ring(77,39,6)
            g.move(32,20)
            g.line(38,22)
            g.move(41,23)
            g.line(47,26)
            g.move(50,27)
            g.line(56,30)
            g.move(59,31)
            g.line(65,34)
        case .flowZ:
            targets = [pt(12,14), pt(84,14), pt(12,84)]
            g.move(12,14)
            g.line(84,14)
            g.line(12,84)
            g.line(84,84)
        case .pyramid:
            targets = [pt(50,22), pt(5,77), pt(92,77)]
            g.move(50,22)
            g.line(5,77)
            g.line(92,77)
            g.line(50,22)
        case .inverted:
            targets = [pt(50,78), pt(18,24), pt(82,24)]
            g.move(50,78)
            g.line(18,24)
            g.line(82,24)
            g.line(50,78)
        case .diamond:
            targets = [pt(50,50), pt(14,50), pt(86,50)]
            g.move(50,10)
            g.line(86,50)
            g.line(50,90)
            g.line(14,50)
            g.line(50,10)
            g.move(45,50)
            g.line(55,50)
        case .circle:
            targets = [pt(50,50), pt(35,50), pt(65,50)]
            g.ring(50,50,37)
            g.ring(50,50,3)
        case .oval:
            targets = [pt(50,22), pt(16,50), pt(84,50)]
            g.oval(50,50,34,28)
        case .cross:
            targets = [pt(50,44), pt(24,44), pt(76,44)]
            g.move(50,0)
            g.line(50,100)
            g.move(0,44)
            g.line(100,44)
        case .xShape:
            targets = [pt(50,50), pt(25,25), pt(75,25)]
            g.move(0,0)
            g.line(100,100)
            g.move(100,0)
            g.line(0,100)
        case .lShape:
            targets = [pt(24,72), pt(24,28), pt(73,72)]
            g.move(24,4)
            g.line(24,72)
            g.line(96,72)
        case .vShape:
            targets = [pt(50,69), pt(25,39), pt(75,39)]
            g.move(0,9)
            g.line(50,69)
            g.line(100,9)
        case .arch:
            targets = [pt(50,58), pt(32,58), pt(68,58)]
            g.move(15,95)
            g.line(15,43)
            g.cubic(15,0,85,0,85,43)
            g.line(85,95)
            g.move(41,58)
            g.line(59,58)
        case .reflection:
            targets = [pt(36,28), pt(36,72), pt(70,50)]
            g.move(0,50)
            g.line(100,50)
            g.move(27,28)
            g.line(45,28)
            g.move(27,72)
            g.line(45,72)
            g.move(36,25)
            g.line(36,31)
            g.move(36,69)
            g.line(36,75)
        case .asymmetric:
            targets = [pt(37,39), pt(89,31), pt(68,70)]
            g.ring(37,39,27)
            g.ring(89,31,5)
            g.move(57,70)
            g.line(73,70)
        case .pair:
            targets = [pt(26,50), pt(74,50), pt(50,50)]
            g.rect(8,24,36,52)
            g.rect(56,24,36,52)
            g.move(50,15)
            g.line(50,85)
        case .split:
            targets = [pt(30,36), pt(80,64), pt(60,50)]
            g.move(60,0)
            g.line(60,100)
            g.move(21,36)
            g.line(39,36)
            g.move(71,64)
            g.line(89,64)
        case .pattern:
            targets = [pt(50,50), pt(17,50), pt(83,50)]
            for x:CGFloat in [17,50,83] {
                for y:CGFloat in [17,50,83] { g.ring(x,y,7) }
            }
        case .breakPattern:
            targets = [pt(70,50), pt(30,50), pt(50,50)]
            for x:CGFloat in [10,30,50,70,90] {
                for y:CGFloat in [24,50,76] where x != 70 || y != 50 { g.ring(x,y,5) }
            }
            g.move(70,43); g.line(77,50); g.line(70,57); g.line(63,50); g.line(70,43)
        case .texture:
            targets = [pt(44,44), pt(65,65), pt(23,65)]
            g.rect(12,12,76,76)
            g.move(31,44)
            g.line(57,44)
            g.move(44,31)
            g.line(44,57)
            g.move(16,72)
            g.line(28,60)
            g.move(22,78)
            g.line(34,66)
            g.move(28,84)
            g.line(40,72)
        case .rhythm:
            targets = [pt(23,62), pt(57,40), pt(70,30)]
            g.ring(23,62,18)
            g.ring(57,40,11)
            g.ring(70,30,7)
            g.ring(80,23,4)
        case .foreground:
            targets = [pt(32,76), pt(78,18), pt(50,49)]
            g.oval(32,76,23,14)
            g.move(0,46)
            g.line(100,46)
            g.move(32,62)
            g.line(50,49)
            g.line(78,18)
        case .overlap:
            targets = [pt(27,72), pt(49,46), pt(76,29)]
            g.rect(7,51,40,42)
            g.rect(29,25,40,42)
            g.rect(56,8,40,42)
        case .scale:
            targets = [pt(32,78), pt(60,21), pt(80,78)]
            g.ring(32,78,4)
            g.move(5,78)
            g.line(95,78)
            g.move(12,67)
            g.line(60,21)
            g.line(90,67)
        case .context:
            targets = [pt(29,35), pt(71,57), pt(29,74)]
            g.ring(29,35,11)
            g.move(12,84)
            g.line(12,61)
            g.quad(29,43,46,61)
            g.line(46,84)
            g.rect(54,36,34,42)
        case .lowAngle:
            targets = [pt(50,26), pt(30,84), pt(70,84)]
            g.move(0,84)
            g.line(100,84)
            g.move(30,84)
            g.line(43,26)
            g.line(57,26)
            g.line(70,84)
        case .birdsEye:
            targets = [pt(33,32), pt(72,41), pt(41,75)]
            g.rect(12,12,42,40)
            g.rect(61,20,22,42)
            g.rect(19,60,44,30)
        case .tunnelFrame:
            targets = [pt(50,46), pt(34,64), pt(66,64)]
            g.rect(8,6,84,88)
            g.rect(21,16,58,65)
            g.rect(34,28,32,36)
            g.ring(50,46,3)
        case .peek:
            targets = [pt(57,42), pt(38,60), pt(73,65)]
            g.move(0,8)
            g.quad(47,23,38,60)
            g.line(17,100)
            g.move(100,4)
            g.quad(66,26,73,65)
            g.line(96,100)
            g.ring(57,42,7)
        case .minimal:
            targets = [pt(50,68), pt(40,68), pt(60,68)]
            g.ring(50,68,10)
            g.move(30,83)
            g.line(70,83)
        case .isolate:
            targets = [pt(46,43), pt(28,43), pt(64,43)]
            g.ring(46,43,18)
            g.ring(46,43,28)
        case .copySpace:
            targets = [pt(23,51), pt(23,31), pt(23,71)]
            g.move(23,19)
            g.line(23,82)
            g.rect(43,22,48,56)
            g.move(50,38)
            g.line(83,38)
            g.move(50,48)
            g.line(76,48)
        case .headroom:
            targets = [pt(50,32), pt(39,32), pt(61,32)]
            g.move(24,9)
            g.line(76,9)
            g.move(12,32)
            g.line(88,32)
            g.oval(50,38,25,29)
        case .readingOrder:
            targets = [pt(85,46), pt(24,58), pt(52,51)]
            g.ring(24,58,5)
            g.ring(52,51,7)
            g.ring(85,46,10)
            g.move(12,79)
            g.line(88,79)
            g.move(82,75)
            g.line(88,79)
            g.line(82,83)
        case .edge:
            targets = [pt(14,45), pt(14,70), pt(14,22)]
            g.move(7,5)
            g.line(7,95)
            g.move(21,5)
            g.line(21,95)
            g.move(7,45)
            g.line(21,45)
        case .contrast:
            targets = [pt(44,72), pt(61,40), pt(46,70)]
            g.move(0,0)
            g.line(100,91)
            g.ring(44,72,9)
            g.move(51,40)
            g.line(71,40)
            g.move(31,90)
            g.line(57,90)
        case .silhouette:
            targets = [pt(61,56), pt(32,81), pt(81,81)]
            g.move(0,81)
            g.line(100,81)
            g.move(51,81)
            g.line(51,49)
            g.line(71,49)
            g.line(71,81)
            g.ring(61,56,5)
        case .lightPool:
            targets = [pt(54,67), pt(40,87), pt(68,87)]
            g.move(26,0)
            g.line(31,87)
            g.move(66,0)
            g.line(77,87)
            g.oval(54,87,23,4)
        case .colorPair:
            targets = [pt(34,64), pt(70,31), pt(70,69)]
            g.ring(34,64,12)
            g.move(18,30)
            g.line(18,14)
            g.line(82,14)
            g.line(82,82)
            g.line(60,82)
            g.move(65,31)
            g.line(75,31)
            g.move(65,69)
            g.line(75,69)
        case .mono:
            targets = [pt(50,50), pt(20,34), pt(80,66)]
            g.move(0,66)
            g.line(66,0)
            g.move(34,100)
            g.line(100,34)
            g.move(12,34)
            g.line(28,34)
            g.move(42,50)
            g.line(58,50)
            g.move(72,66)
            g.line(88,66)
        case .shadowPlay:
            targets = [pt(22,45), pt(84,88), pt(22,15)]
            g.move(22,15)
            g.line(22,45)
            g.line(84,88)
            g.move(18,45)
            g.line(26,45)
            g.line(88,88)
            g.line(80,88)
            g.line(18,45)
        case .decisive:
            targets = [pt(50,33), pt(28,33), pt(78,33)]
            g.move(42,16)
            g.line(42,84)
            g.move(64,16)
            g.line(64,84)
            g.move(7,33)
            g.line(99,33)
            g.ring(50,33,7)
        case .wander:
            targets = [pt(17,47), pt(78,12), pt(68,77)]
            g.move(17,47)
            g.quad(49,7,78,12)
            g.quad(94,58,68,77)
            g.quad(16,88,17,47)
        case .dialogue:
            targets = [pt(26,27), pt(75,38), pt(50,58)]
            g.ring(26,27,11)
            g.ring(75,38,11)
            g.move(37,29)
            g.line(64,35)
            g.move(43,58)
            g.line(57,58)
        case .triptych:
            targets = [pt(50,50), pt(17,50), pt(83,50)]
            g.move(33,0)
            g.line(33,100)
            g.move(67,0)
            g.line(67,100)
            g.move(12,50)
            g.line(22,50)
            g.move(45,50)
            g.line(55,50)
            g.move(78,50)
            g.line(88,50)
        case .echo:
            targets = [pt(33,33), pt(76,8), pt(33,55)]
            g.move(6,55)
            g.line(33,33)
            g.line(55,55)
            g.line(6,55)
            g.move(54,34)
            g.line(76,8)
            g.line(98,34)
            g.line(54,34)
        case .stage:
            targets = [pt(50,60), pt(29,60), pt(71,60)]
            g.move(0,0)
            g.quad(49,18,18,55)
            g.line(24,100)
            g.move(100,0)
            g.quad(51,18,82,55)
            g.line(76,100)
            g.move(20,60)
            g.line(80,60)
        default: return GuideLayout(targets:[],path:Path())
        }
        return GuideLayout(targets:targets,path:g.path)
    }
}

enum GuideGroup:String,CaseIterable {
    case all = "All guides"
    case basics = "Essentials"
    case golden = "Golden geometry"
    case lines = "Lines and curves"
    case shapes = "Shapes"
    case balance = "Balance and rhythm"
    case depth = "Depth and viewpoint"
    case space = "Space"
    case light = "Light and color"
    case story = "Storytelling"
}

extension Guide {
    var group:GuideGroup {
        switch self {
        case .off,.thirds,.center,.horizon: .basics
        case .spiral,.triangle,.phi,.goldenRect,.armature,.diagonalMethod,.rebate: .golden
        case .diagonal,.tunnel,.sCurve,.cCurve,.zigzag,.radial,.parallel,.twoPoint,.upward,.implied,.flowZ: .lines
        case .symmetry,.odds,.reflection,.asymmetric,.pair,.split,.pattern,.breakPattern,.texture,.rhythm: .balance
        case .frame,.layers,.foreground,.overlap,.scale,.context,.lowAngle,.birdsEye,.tunnelFrame,.peek: .depth
        case .negative,.lead,.fill,.minimal,.isolate,.copySpace,.headroom,.readingOrder,.edge: .space
        case .pyramid,.inverted,.diamond,.circle,.oval,.cross,.xShape,.lShape,.vShape,.arch: .shapes
        case .contrast,.silhouette,.lightPool,.colorPair,.mono,.shadowPlay: .light
        case .decisive,.wander,.dialogue,.triptych,.echo,.stage: .story
        }
    }
}
