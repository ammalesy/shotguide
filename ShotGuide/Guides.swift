import SwiftUI

let samples = ["1501785888041-af3ef285b470","1500530855697-b586d89ba3ee","1470770841072-f978cf4d019e","1473448912268-2022ce9509d8","1470252649378-9c29740c9fa8","1470071459604-3b5ec3a7fe05"] + (0..<40).map { "Pose"+String($0) }
func sample(_ index:Int) -> UIImage { UIImage(named:samples[index % samples.count]+".jpg") ?? UIImage() }

// Keep the complete demo subject aligned with the aspect-fit pose mask.
private let demoFrames = NSCache<NSString,UIImage>()
func demoFrame(_ index:Int,ratio:CGFloat) -> UIImage {
    let source = sample(index)
    guard index >= 6,source.size.width > 0,ratio > 0 else { return source }
    let key = "\(index)-\(ratio)" as NSString
    if let frame = demoFrames.object(forKey:key) { return frame }
    let size = CGSize(width:(ratio*1080).rounded(),height:1080)
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    format.opaque = true
    let frame = UIGraphicsImageRenderer(size:size,format:format).image { ctx in
        let bounds = CGRect(origin:.zero,size:size)
        UIColor(white:0.14,alpha:1).setFill()
        ctx.fill(bounds)
        let scale = min(size.width/source.size.width,size.height/source.size.height)
        let w = source.size.width*scale, h = source.size.height*scale
        source.draw(in:CGRect(x:(size.width-w)/2,y:(size.height-h)/2,width:w,height:h))
    }
    demoFrames.countLimit = 3
    demoFrames.setObject(frame,forKey:key)
    return frame
}

enum Theme:String,CaseIterable {
    case amber = "Amber", mint = "Lagoon", pink = "Sakura", blue = "Glacier"
    var color:Color {
        switch self {
        case .amber: Color(red:1,green:0.8,blue:0.25)
        case .mint: Color(red:0.35,green:0.94,blue:0.77)
        case .pink: Color(red:1,green:0.6,blue:0.73)
        case .blue: Color(red:0.49,green:0.79,blue:1)
        }
    }
}

enum Guide:String,CaseIterable {
    case off = "Off", thirds = "Thirds", center = "Center", diagonal = "Diagonal", horizon = "Horizon", symmetry = "Symmetry", spiral = "Spiral", triangle = "Triangle", phi = "Golden grid", tunnel = "Leading lines"
    case negative = "Negative space", lead = "Lead room", frame = "Framing", fill = "Fill frame", layers = "Layers", odds = "Rule of odds"
    case pose00 = "ล้วงกระเป๋า"
    case pose01 = "กอดอกสบาย ๆ"
    case pose02 = "เสยผม"
    case pose03 = "พับแขนเสื้อ"
    case pose04 = "พิงกำแพง"
    case pose05 = "หันกลับมอง"
    case pose06 = "สะพายเป้"
    case pose07 = "ขยับแว่น"
    case pose08 = "จัดปกเสื้อ"
    case pose09 = "ยิ้มแตะท้ายทอย"
    case pose10 = "นั่งโน้มตัว"
    case pose11 = "ไขว่ห้างบนม้านั่ง"
    case pose12 = "นั่งชันเข่า"
    case pose13 = "เท้าคางข้างเดียว"
    case pose14 = "อ่านหนังสือ"
    case pose15 = "จิบกาแฟ"
    case pose16 = "เดินเข้ากล้อง"
    case pose17 = "พิงราวด้านข้าง"
    case pose18 = "ถือกล้อง"
    case pose19 = "นั่งเอนหลัง"
    case pose20 = "ทัดผม"
    case pose21 = "เท้าเอว"
    case pose22 = "กอดอกพิงผนัง"
    case pose23 = "เหลียวข้ามไหล่"
    case pose24 = "จับปีกหมวก"
    case pose25 = "กอดช่อดอกไม้"
    case pose26 = "ลดแว่นกันแดด"
    case pose27 = "ประสานมือด้านหลัง"
    case pose28 = "จับสายกระเป๋า"
    case pose29 = "แนบมือที่แก้ม"
    case pose30 = "นั่งไขว่ห้าง"
    case pose31 = "รองแก้มสองมือ"
    case pose32 = "อ่านใต้ต้นไม้"
    case pose33 = "นั่งขั้นบันได"
    case pose34 = "พับขาบนสนาม"
    case pose35 = "เดินมองข้าง"
    case pose36 = "พลิ้วชายกระโปรง"
    case pose37 = "หันหลังพิงราว"
    case pose38 = "ถือแก้วข้างไหล่"
    case pose39 = "ยกมือบังแดด"

    static let portraits = Array(allCases.suffix(40))
    static let grids = Array(allCases.dropLast(40))
    var pose:Bool { Self.portraits.contains(self) }
    var index:Int { Self.portraits.firstIndex(of:self) ?? 0 }
    struct PoseData {
        let tip:String
        let face:CGPoint
        let aspect:CGFloat
        init(_ tip:String,_ x:CGFloat,_ y:CGFloat,_ aspect:CGFloat) {
            self.tip = tip; self.face = CGPoint(x:x,y:y); self.aspect = aspect
        }
    }
    static let data:[PoseData] = [
        PoseData("ล้วงมือทั้งสองข้าง ผ่อนหัวไหล่ แล้วเอียงศีรษะเล็กน้อย",0.5297,0.1727,0.73510),
        PoseData("พับแขนหลวม ๆ ให้มือโผล่พ้นข้อศอก เชิดคางนิดเดียว",0.4996,0.1917,0.73510),
        PoseData("ยกมือเสยผม เปิดข้อศอกออกด้านข้าง อีกมือล้วงกระเป๋า",0.4743,0.2097,0.73510),
        PoseData("ก้มตามองข้อมือ ใช้อีกมือค่อย ๆ พับแขนเสื้อ",0.5706,0.2540,0.73510),
        PoseData("พิงไหล่และศีรษะกับผนังเบา ๆ หันหน้าเข้าหาแสง",0.6364,0.1787,0.73510),
        PoseData("หันหลังเฉียงแล้วมองกลับข้ามไหล่ ยิ้มบาง ๆ",0.6526,0.1980,0.73510),
        PoseData("สะพายเป้ข้างเดียว จับสายระดับอก เปิดไหล่ข้างหนึ่ง",0.6430,0.1931,0.73510),
        PoseData("จับขอบแว่นด้วยปลายนิ้ว เอียงหน้าเข้าหากล้อง",0.5182,0.2309,0.73510),
        PoseData("จับปกเสื้อสองข้าง ยกคางแล้วมองเลยกล้องขึ้นไป",0.5405,0.1809,0.73510),
        PoseData("ยกมือแตะท้ายทอย เปิดข้อศอกแล้วหัวเราะตามสบาย",0.5357,0.1616,0.73510),
        PoseData("แยกเท้าพอประมาณ วางแขนบนต้นขา โน้มตัวมาด้านหน้า",0.5997,0.1840,0.73510),
        PoseData("พาดข้อเท้าบนเข่า วางแขนอีกข้างตามพนักพิง",0.5165,0.1537,0.73510),
        PoseData("นั่งต่างระดับบนขั้นบันได วางแขนลงบนเข่าที่ชันขึ้น",0.5435,0.1532,0.73510),
        PoseData("วางศอกบนโต๊ะ รองคางด้วยกำปั้นหลวม ๆ",0.4835,0.1465,0.73510),
        PoseData("นั่งไขว่ห้าง เปิดหนังสือระดับอก มองลงที่หน้ากระดาษ",0.6025,0.1851,0.73510),
        PoseData("ยกแก้วขึ้นจิบ เหลือบมองด้านข้าง อีกมือล้วงกระเป๋า",0.4922,0.0876,0.73510),
        PoseData("ก้าวเท้าเข้าหากล้อง แกว่งแขนสลับขาอย่างเป็นธรรมชาติ",0.5374,0.0907,0.73510),
        PoseData("วางท่อนแขนบนราว หันลำตัวด้านข้างแล้วมองกลับมา",0.6645,0.1302,0.73510),
        PoseData("คล้องกล้องไว้ด้านหน้า ประคองด้วยสองมือระดับเอว",0.4882,0.0816,0.73510),
        PoseData("นั่งบนขอบเตี้ย วางฝ่ามือสองข้างข้างสะโพก ไขว้ข้อเท้า",0.5162,0.0969,0.73510),
        PoseData("ยกมือทัดผมข้างหู ปล่อยไหล่สบาย ๆ แล้วสบตากล้อง",0.4920,0.2777,0.73510),
        PoseData("หันลำตัวเฉียง วางมือที่เอว ทิ้งน้ำหนักลงขาข้างเดียว",0.5377,0.1973,0.73510),
        PoseData("พิงผนังเบา ๆ กอดอกต่ำแล้วเอียงศีรษะเข้าหาแสง",0.5228,0.2527,0.73510),
        PoseData("หันหลังให้กล้องบางส่วน แล้วเหลียวกลับมองข้ามไหล่",0.6572,0.2575,0.73510),
        PoseData("แตะปีกหมวกสองข้าง แล้วยกปีกให้แสงถึงดวงตา",0.5350,0.2367,0.73510),
        PoseData("ประคองช่อดอกไม้เฉียงข้างตัว ให้ดอกไม้อยู่ใต้คาง",0.4934,0.2247,0.73510),
        PoseData("ใช้นิ้วแตะกรอบแว่น ลดแว่นลงเล็กน้อยแล้วมองกล้อง",0.4956,0.2409,0.73510),
        PoseData("เก็บมือไว้ด้านหลัง โน้มตัวมาหากล้องพร้อมรอยยิ้ม",0.6503,0.2148,0.73510),
        PoseData("หันไหล่ข้างที่สะพายกระเป๋าเข้าหากล้อง จับสายใกล้ไหล่",0.5685,0.2037,0.73510),
        PoseData("ประกบฝ่ามือข้างแก้ม เอียงศีรษะเข้าหามือ",0.5055,0.2871,0.73510),
        PoseData("นั่งกลางม้านั่ง วางมือสองข้างข้างลำตัว ไขว้ขาเล็กน้อย",0.5422,0.1440,0.78169),
        PoseData("วางศอกบนโต๊ะ รองแก้มทั้งสองข้างแล้วมองกล้อง",0.4699,0.1791,0.78169),
        PoseData("นั่งเฉียง ไขว้ขา เปิดหนังสือบนตัก ก้มมองหน้ากระดาษ",0.5422,0.1988,0.78169),
        PoseData("หันตัวเฉียงบนบันได ชันเข่าหนึ่งข้าง วางศอกแล้วรองคาง",0.5436,0.1342,0.78169),
        PoseData("นั่งบนพื้นหญ้า พับขาไปด้านเดียว วางมือบนเข่า",0.5845,0.2186,0.78169),
        PoseData("เดินก้าวยาวพอดี แกว่งแขนเบา ๆ แล้วหันมองด้านข้าง",0.5645,0.0942,0.69375),
        PoseData("จับชายกระโปรงสองข้าง กางออกแล้วหมุนตัวเบา ๆ",0.5320,0.0776,0.69375),
        PoseData("วางแขนบนราว ยกส้นเท้าข้างหนึ่ง แล้วเหลียวมองกล้อง",0.3878,0.1139,0.69375),
        PoseData("ถือแก้วไว้ข้างไหล่ อีกมือล้วงกระเป๋า ยืนไขว้เท้า",0.5035,0.0857,0.69375),
        PoseData("ยกแขนเหนือคิ้วให้เกิดเงาบาง ๆ บนหน้าผาก มองไปทางแสง",0.5401,0.0979,0.69375),
    ]
    func faceAnchor(_ ratio:CGFloat)->CGPoint {
        let ref = Self.data[index]
        let width = min(1,ref.aspect/ratio)
        let height = min(1,ratio/ref.aspect)
        return CGPoint(x:0.5+(ref.face.x-0.5)*width,y:0.5+(ref.face.y-0.5)*height)
    }
    var tip:String {
        switch self {
        case .negative: "วางตัวแบบในกรอบเล็ก เหลือพื้นที่ว่างเรียบ ๆ รอบตัวแบบให้มากกว่าครึ่งภาพ"
        case .lead: "วางตัวแบบที่เส้นตั้ง ให้มีพื้นที่ด้านที่มองหรือกำลังเคลื่อนที่ กลับด้านไกด์ได้ตามทิศทาง"
        case .frame: "ใช้ประตู หน้าต่าง หรือกิ่งไม้เป็นกรอบรอบตัวแบบ ระวังขอบกรอบทับใบหน้า"
        case .fill: "ให้รายละเอียดของตัวแบบเต็มกรอบ ตรวจมุมทั้งสี่และอย่าตัดส่วนสำคัญ"
        case .layers: "วางฉากหน้าไว้ช่วงล่าง แยกตัวแบบชั้นกลางออกจากฉากหลังด้านบน"
        case .odds: "จัดของ 3 ชิ้นต่างระดับตามวงกลม เว้นช่องว่างให้เห็นขอบแต่ละชิ้น"
        case .off: "จัดภาพได้อิสระโดยไม่มีเส้นช่วย"
        case .thirds: "วางจุดเด่นของภาพไว้ที่จุดตัดใดจุดหนึ่ง"
        case .center: "วางตัวแบบไว้กลางวงกลม แล้วตรวจพื้นที่รอบตัวแบบ"
        case .diagonal: "จัดแนวถนนหรือขอบอาคารให้พาดตามเส้นทแยง"
        case .horizon: "ทาบขอบฟ้ากับเส้นบนเพื่อเน้นพื้น หรือเส้นล่างเพื่อเน้นท้องฟ้า"
        case .symmetry: "วางแกนสมมาตรตรงกลาง แล้วเทียบระยะขอบสองฝั่ง"
        case .spiral: "วางจุดเด่นตรงปลายขด แล้วใช้ส่วนโค้งนำสายตา"
        case .triangle: "จัดแนวหลักตามเส้นยาว วางตัวแบบไว้ตรงจุดตัด"
        case .phi: "วางตัวแบบบนจุดตัดที่ขยับเข้าหากลางภาพ"
        case .tunnel: "ให้ขอบถนนหรือแนวอาคารวิ่งเข้าหาจุดรวมสายตา"
        default: Self.data[index].tip
        }
    }
}

struct Lines:Shape {
    let guide:Guide
    func path(in rect:CGRect)->Path {
        var p = Path()
        let w = rect.width, h = rect.height
        func point(_ x:CGFloat,_ y:CGFloat)->CGPoint { CGPoint(x:x*w,y:y*h) }
        func line(_ a:CGFloat,_ b:CGFloat,_ c:CGFloat,_ d:CGFloat) {
            p.move(to:point(a,b)); p.addLine(to:point(c,d))
        }
        switch guide {
        case .negative:
            p.addRoundedRect(in:CGRect(x:0.10*w,y:0.66*h,width:0.28*w,height:0.22*h),cornerSize:CGSize(width:9,height:9))
        case .lead:
            line(0.28,0,0.28,1); line(0.28,0.42,0.93,0.42)
            line(0.93,0.35,0.93,0.49)
        case .frame:
            p.addRoundedRect(in:CGRect(x:w*0.19,y:h*0.14,width:w*0.62,height:h*0.72),cornerSize:CGSize(width:0.22*w,height:0.22*w))
        case .fill:
            for x:CGFloat in [0.065,0.935] { for y:CGFloat in [0.065,0.935] {
                line(x,y,x+(x<0.5 ? 0.16 : -0.16),y); line(x,y,x,y+(y<0.5 ? 0.13 : -0.13))
            }}
        case .layers:
            line(0,0.25,1,0.25); line(0,0.72,1,0.72)
            for y:CGFloat in [0.14,0.49,0.86] { line(0.45,y,0.55,y) }
        case .odds:
            for q in Guide.oddPoints {
                let r = min(w,h)*0.14
                p.addEllipse(in:CGRect(x:q.x*w-r,y:q.y*h-r,width:2*r,height:2*r))
            }
        case .off: line(0,1,1,0)
        case .thirds,.phi,.horizon:
            let a:CGFloat = guide == .phi ? 0.381966 : 1/3
            for i in [a,1-a] {
                line(0,i,1,i)
                if guide != .horizon { line(i,0,i,1) }
            }
        case .center:
            line(0,0.5,1,0.5); line(0.5,0,0.5,1)
            let r = min(w,h)*0.16
            p.addEllipse(in:CGRect(x:w/2-r,y:h/2-r,width:2*r,height:2*r))
        case .diagonal:
            line(0,1,1,0); line(0,0.5,0.5,0); line(0.5,1,1,0.5)
        case .symmetry:
            line(0.5,0,0.5,1)
            for y:CGFloat in [0.25,0.5,0.75] { line(0.35,y,0.65,y) }
        case .triangle:
            let t = h*h/(w*w+h*h)
            line(0,0,1,1); line(0,1,t,t); line(1,0,1-t,1-t)
        case .tunnel:
            for x:CGFloat in [0,1] { for y:CGFloat in [0,1] { line(x,y,0.5,0.42) } }
        case .spiral:
            for i in 0...360 {
                let a = CGFloat(i)*CGFloat.pi/90
                let radius = 0.6 * exp(-a*log(1.618034)*2 / .pi)
                let q = point(0.61-radius*cos(a),0.39+radius*sin(a))
                if i == 0 { p.move(to:q) } else { p.addLine(to:q) }
            }
        default: break
        }
        return p
    }
}

struct Overlay:View {
    let guide:Guide
    var flip = false
    var body:some View {
        if guide.pose {
            // Punch the alpha mask only through the scrim, never through the live preview.
            if let mask = UIImage(named:"Shadow"+String(guide.index)+".png") {
                Color.black.overlay {
                    Image(uiImage:mask).resizable().scaledToFit()
                        .scaleEffect(x:flip ? -1 : 1,y:1)
                        .blendMode(.destinationOut)
                }.compositingGroup().allowsHitTesting(false).accessibilityHidden(true)
            }
        } else if guide != .off {
            Lines(guide:guide).stroke(.white,lineWidth:1)
                .shadow(color:.black.opacity(0.65),radius:1)
                .scaleEffect(x:flip ? -1 : 1,y:1)
                .allowsHitTesting(false).accessibilityHidden(true)
        }
    }
}

extension Guide {
    static let oddPoints = [CGPoint(x:0.5,y:0.30),CGPoint(x:0.26,y:0.68),CGPoint(x:0.74,y:0.68)]
    var example:String {
        switch self {
        case .negative: "Layout0"
        case .lead: "Layout1"
        case .frame: "Layout2"
        case .fill: "Layout3"
        case .layers: "Layout4"
        case .odds: "Layout5"
        case .off: samples[5]
        case .thirds: samples[0]
        case .center: "1517849845537-4d257902454a"
        case .diagonal: "1487958449943-2429e8be8625"
        case .horizon: "1519681393784-d120267933ba"
        case .symmetry: "1476514525535-07fb3b4ae5f1"
        case .spiral: "1512621776951-a57141f2eefd"
        case .triangle: "1511818966892-d7d671e672a2"
        case .phi: "1490750967868-88aa4486c946"
        case .tunnel: samples[1]
        default: "Pose"+String(index)
        }
    }
}

struct GuidePhoto:View {
    let guide:Guide
    var flipped = false
    var body:some View {
        GeometryReader { geo in
            Image(uiImage:UIImage(named:guide.example + ".jpg") ?? UIImage()).resizable().scaledToFill()
                .frame(width:geo.size.width,height:geo.size.height,alignment:guide.pose ? .top : (guide == .thirds ? .bottomLeading : .center))
                .clipped().overlay(.black.opacity(0.15))
                .overlay { if !guide.pose { Overlay(guide:guide) } }
                .scaleEffect(x:flipped ? -1 : 1,y:1)
        }.clipped().allowsHitTesting(false).accessibilityHidden(true)
    }
}
