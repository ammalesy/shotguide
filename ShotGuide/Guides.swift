import SwiftUI

let samples = ["LakeBoat","TreeTunnel","Lighthouse","ForestFalls","Cypress","MistyHills"]
func sample(_ index:Int) -> UIImage { UIImage(named:samples[index % samples.count]+".jpg") ?? UIImage() }


func demoFrame(_ index:Int,ratio:CGFloat) -> UIImage { sample(index) }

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
    case goldenRect = "Golden rectangle"
    case armature = "Dynamic symmetry"
    case diagonalMethod = "Diagonal method"
    case rebate = "Rabatment"
    case sCurve = "S-curve"
    case cCurve = "C-curve"
    case zigzag = "Zigzag"
    case radial = "Radial lines"
    case parallel = "Parallel lines"
    case twoPoint = "Two-point perspective"
    case upward = "Vertical convergence"
    case implied = "Implied line"
    case flowZ = "Z flow"
    case pyramid = "Pyramid"
    case inverted = "Inverted triangle"
    case diamond = "Diamond"
    case circle = "Circular framing"
    case oval = "Oval grouping"
    case cross = "Cross structure"
    case xShape = "X composition"
    case lShape = "L composition"
    case vShape = "V composition"
    case arch = "Archway"
    case reflection = "Reflection"
    case asymmetric = "Visual balance"
    case pair = "Juxtaposition"
    case split = "Split frame"
    case pattern = "Repetition"
    case breakPattern = "Break the pattern"
    case texture = "Texture"
    case rhythm = "Progressive rhythm"
    case foreground = "Foreground anchor"
    case overlap = "Overlap"
    case scale = "Human scale"
    case context = "Environmental portrait"
    case lowAngle = "Low angle"
    case birdsEye = "Bird’s-eye view"
    case tunnelFrame = "Nested frames"
    case peek = "Foreground framing"
    case minimal = "Minimalism"
    case isolate = "Isolation"
    case copySpace = "Copy space"
    case headroom = "Headroom"
    case readingOrder = "Left to right"
    case edge = "Edge tension"
    case contrast = "Tonal contrast"
    case silhouette = "Silhouette"
    case lightPool = "Pool of light"
    case colorPair = "Color contrast"
    case mono = "Black and white"
    case shadowPlay = "Cast shadow"
    case decisive = "Decisive moment"
    case wander = "Visual journey"
    case dialogue = "Face to face"
    case triptych = "Triptych"
    case echo = "Visual echo"
    case stage = "Stage framing"
    static let grids = allCases
    static let freeGuides:[Guide] = [.thirds,.center,.diagonal,.horizon,.symmetry,.tunnel,.triangle,.negative]
    static let proGuides = grids.filter { $0.requiresPro }
    static let showcase:[Guide] = [.spiral,.sCurve,.reflection,.breakPattern,.silhouette]
    var requiresPro:Bool { self != .off && !Self.freeGuides.contains(self) }
    static func available(pro:Bool) -> [Guide] { pro ? grids : [.off] + freeGuides }
    func accessible(pro:Bool) -> Guide { requiresPro && !pro ? .thirds : self }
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
        default: rawValue + ".tip"
        }
    }
}

struct Lines:Shape {
    let guide:Guide
    var showSquares = true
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
            let a:CGFloat = guide == .phi ? GoldenGeometry.inset : 1/3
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
        case .spiral: return GoldenGeometry.fit(.spiral,w,h,squares:showSquares).path
        default: return guide.layout(w,h).path
        }
        return p
    }
}

struct Overlay:View {
    let guide:Guide
    var flip = false
    @AppStorage("spiralSquares") var showSquares = true
    var body:some View {
        if guide != .off {
            Lines(guide:guide,showSquares:showSquares).stroke(.white,lineWidth:1)
                .shadow(color:.black.opacity(0.65),radius:1)
                .scaleEffect(x:flip ? -1 : 1,y:1)
                .allowsHitTesting(false).accessibilityHidden(true)
        }
    }
}

extension Guide {
    static let oddPoints = [CGPoint(x:0.5,y:0.30),CGPoint(x:0.26,y:0.68),CGPoint(x:0.74,y:0.68)]
    // Keep atlas positions independent of picker order and translated titles.
    static let pages:[[Guide]] = [
        [.thirds,.center,.diagonal,.horizon,.symmetry,.spiral,.triangle,.phi,.tunnel],
        [.negative,.lead,.frame,.fill,.layers,.odds,.goldenRect,.armature,.diagonalMethod],
        [.rebate,.sCurve,.cCurve,.zigzag,.radial,.parallel,.twoPoint,.upward,.implied],
        [.flowZ,.pyramid,.inverted,.diamond,.circle,.oval,.cross,.xShape,.lShape],
        [.vShape,.arch,.reflection,.asymmetric,.pair,.split,.pattern,.breakPattern,.texture],
        [.rhythm,.foreground,.overlap,.scale,.context,.lowAngle,.birdsEye,.tunnelFrame,.peek],
        [.minimal,.isolate,.copySpace,.headroom,.readingOrder,.edge,.contrast,.silhouette,.lightPool],
        [.colorPair,.mono,.shadowPlay,.decisive,.wander,.dialogue,.triptych,.echo,.stage]
    ]
    static let slots = Dictionary(uniqueKeysWithValues:pages.flatMap { $0 }.enumerated().map { ($1,$0) })
    static let widePhotos:[Guide] = [.triangle,.goldenRect,.armature,.diagonalMethod,.rebate,.twoPoint,.overlap,.decisive,.echo]
    var photoRatio:CGFloat { Self.widePhotos.contains(self) ? 4/3 : 1 }

    var example:CGImage? {
        guard let slot = Self.slots[self] else { return nil }
        let wide = Self.widePhotos.firstIndex(of:self)
        let pageNumber = wide == nil ? slot/9+1 : 9
        guard let page = UIImage(named:"GuidePage\(pageNumber).jpg")?.cgImage else { return nil }
        let index = wide ?? slot%9
        let width = page.width/3, height = page.height/3
        let bounds = CGRect(x:index%3*width,y:index/3*height,width:width,height:height)
        // Keep adjacent tiles out, including the JPEG chroma boundary.
        let tile = bounds.insetBy(dx:wide == nil ? 4 : 6,dy:4)
        // Reframe within each source tile without stretching the photograph.
        let crop:(x:CGFloat,y:CGFloat,scale:CGFloat)
        switch self {
        case .thirds: crop = (0.042,0.18,0.82)
        case .spiral: crop = (0.145,0,0.80)
        case .phi: crop = (0.10,0,0.86)
        case .horizon: crop = (0.04,0,0.92)
        case .lead: crop = (0.02,0.095,0.895)
        case .headroom: crop = (0.07,0.08,0.90)
        default: crop = (0,0,1)
        }
        let area = CGRect(x:tile.minX + crop.x*tile.width,y:tile.minY + crop.y*tile.height,
                          width:tile.width*crop.scale,height:tile.height*crop.scale)
        return page.cropping(to:area.integral)
    }

    static func migrated(_ key:String) -> String {
        switch key {
        case "Golden ratio": spiral.rawValue
        case "Gaze room","Motion space": lead.rawValue
        default: key
        }
    }
}

struct GuidePhoto:View {
    let guide:Guide
    var flipped = false
    var body:some View {
        ZStack {
            if let photo = guide.example {
                Image(decorative:photo,scale:1).resizable()
                    .overlay(.black.opacity(0.13))
                    .overlay { Overlay(guide:guide) }
                    .scaleEffect(x:flipped ? -1 : 1,y:1)
            } else {
                Color.black
                Image(systemName:"circle.slash").foregroundStyle(.white)
            }
        }
        .aspectRatio(guide.photoRatio,contentMode:.fit).allowsHitTesting(false).accessibilityHidden(true)
    }
}

// Private search metadata follows the actual example tiles in Guide.pages order.
extension Guide {
    var searchKeywords:String {
        switch self {
        case .off: ""
        case .thirds: "เรือใบ เรือแดง ทะเล มหาสมุทร ฟ้า เมฆ น้ำ วิว ทิวทัศน์ เส้นกริด จุดตัดเก้าช่อง กฎสามส่วน นอกกึ่งกลาง 3x3 9 ช่อง rule of thirds grid intersection off center red sailboat boat ocean sea clouds sky seascape landscape"
        case .center: "สุนัข หมา โกลเด้น รีทรีฟเวอร์ สัตว์เลี้ยง ใบหน้า สบตา หน้าตรง บุคคล กลางภาพ สมดุล จุดเดียว dog puppy golden retriever pet animal face eyes portrait centered central focus"
        case .diagonal: "บันได ขั้นบันได ราวจับ ผนัง กำแพง ส้ม ฟ้า เขียว เงา เฉียง ลาดเอียง เส้นตรง สถาปัตยกรรม stairs staircase railing wall orange teal shadow slant angle slope geometry architecture"
        case .horizon: "ทะเล ชายหาด หาดทราย น้ำ คลื่น พระอาทิตย์ตก ดวงอาทิตย์ แสงเย็น ท้องฟ้า วิว ทิวทัศน์ เส้นระดับ แบ่งบนล่าง sunset sunrise ocean sea beach sky waves water landscape seascape horizontal level"
        case .symmetry: "ทางเดิน เสา โค้ง ซุ้ม อาคาร โถง โคมไฟ สมดุล ซ้ายขวา สองฝั่ง แกนกลาง สถาปัตยกรรม perspective mirror balance axis corridor hallway arches columns building architecture interior"
        case .spiral: "สัดส่วนทองคำ เกลียวทองคำ บันไดวน บันไดไม้ วงก้นหอย ขด โค้ง ฟีโบนัชชี ฟีโบนาชี สี่เหลี่ยม มองลง มุมสูง สถาปัตยกรรม golden ratio spiral fibonacci phi φ 1.618 nautilus shell swirl wooden staircase stairs architecture curve squares"
        case .triangle: "สะพาน ท่าเรือ ชายหาด ทะเล คลื่น น้ำ หาดทราย มุมสูง โดรน เส้นทแยง ตั้งฉาก สามเหลี่ยมทองคำ golden triangle diagonal perpendicular aerial drone pier beach coast sea ocean sand jetty"
        case .phi: "สัดส่วนทองคำ ตารางทองคำ จุดตัด สี่ช่อง เส้นกริด ดอกไม้ ดอกดาเลีย สีชมพู เกสร กลีบ ใกล้ มาโคร ธรรมชาติ phi φ golden ratio grid lines 1.618 intersection pink flower dahlia petals macro close up nature"
        case .tunnel: "ถนน ทางเดิน อุโมงค์ ต้นไม้ ป่า ร่มเงา แนวลึก เส้นนำสายตา จุดรวมสายตา จุดลับตา จุดเดียว ทางตรง perspective vanishing point leading lines road path trees tunnel forest avenue depth"
        case .negative: "ดอกไม้ กุหลาบ แดง ผนัง พื้นเรียบ ฉากโล่ง พื้นที่ว่าง เล็ก เดี่ยว มินิมอล โดดเดี่ยว น้อยแต่มาก red flower rose wall empty blank background minimal small single solitude whitespace"
        case .lead: "วิ่ง นักวิ่ง ผู้หญิง กีฬา ท้องฟ้า เว้นที่ พื้นที่ตามสายตา พื้นที่เคลื่อนไหว ทิศทาง การเคลื่อนที่ มองไปข้างหน้า gaze room motion space looking running runner woman sport movement action direction sky"
        case .frame: "หน้าต่าง ประตู สวน ต้นไม้ กิ่งไม้ กรอบในกรอบ ช่องเปิด วิว ธรรมชาติ ฉากหน้า window door garden trees natural frame within a frame foreground view opening"
        case .fill: "เสือ ลาย ตา ใบหน้า สัตว์ สัตว์ป่า ระยะใกล้ เต็มเฟรม เต็มภาพ ซูม รายละเอียด ภาพบุคคล tiger wildlife animal eyes face close up closeup detail zoom portrait full frame"
        case .layers: "ภูเขา ทิวเขา หมอก ป่า ต้นไม้ หญ้า วิว ทิวทัศน์ ธรรมชาติ ระยะลึก ฉากหน้า กลาง หลัง ซ้อนชั้น mountains hills mist fog forest grass landscape nature depth foreground middle ground background"
        case .odds: "ส้ม ผลไม้ อาหาร สามลูก สามชิ้น เลขคี่ จำนวนคี่ สามเหลี่ยม กลุ่ม จัดวาง หุ่นนิ่ง มุมบน 3 three orange fruit food still life group odd numbers triangle flat lay"
        case .goldenRect: "กรอบรูป ภาพวาด ผนัง ต้นไม้ ทุ่งนา เนินเขา วิว ทิวทัศน์ สี่เหลี่ยมผืนผ้า สัดส่วนทองคำ อัตราส่วนทองคำ phi φ 1.618 golden ratio rectangle painting picture frame wall tree field landscape"
        case .armature: "กระจก เพดาน หลังคา เหล็ก โครงสร้าง อาคาร สถาปัตยกรรม เส้นไขว้ ตาราง ทแยง สมมาตร พลวัต glass roof ceiling steel architecture geometric grid diagonals crossing armature symmetry"
        case .diagonalMethod: "อาคาร ตึก ขาว ท้องฟ้า ฟ้า เงย มุมต่ำ สี่มุม เส้นเฉียง เส้นทแยง 45 องศา สถาปัตยกรรม building architecture sky corners diagonal perspective low angle looking up"
        case .rebate: "บ้าน อาคาร ผนัง หน้าต่าง ส้ม ขาว สี่เหลี่ยมจัตุรัส ขอบ กรอบ รูปทรง สถาปัตยกรรม rabatment rabattement rectangle square geometry house wall windows orange white architecture"
        case .sCurve: "แม่น้ำ ลำธาร น้ำ ป่า ต้นไม้ วิว ธรรมชาติ มุมสูง โดรน เส้นโค้ง รูปตัวเอส คดเคี้ยว นำสายตา s curve scurve river stream forest landscape aerial drone bend winding serpentine"
        case .cCurve: "ทะเล อ่าว ชายฝั่ง หาดทราย น้ำ คลื่น ต้นไม้ โดรน มุมสูง วิว เส้นโค้ง รูปตัวซี ครึ่งวงกลม c curve ccurve sea ocean bay beach coast aerial drone arc crescent landscape"
        case .zigzag: "ถนน ภูเขา ทางโค้ง คดเคี้ยว หักเลี้ยว ฟันปลา ซิกแซก ซิกแซ็ก มุมสูง วิว นำสายตา road mountain winding switchback hairpin zig zag aerial landscape"
        case .radial: "ชิงช้าสวรรค์ สวนสนุก วงล้อ วงกลม ซี่ล้อ แผ่รัศมี ศูนย์กลาง กระจาย ท้องฟ้า ferris wheel amusement park circle spokes radiating rays center sky"
        case .parallel: "ต้นไม้ ลำต้น ป่า เส้นตรง แนวตั้ง ขนาน เรียงแถว ซ้ำ จังหวะ ธรรมชาติ trees trunks forest vertical straight rows repetition rhythm nature"
        case .twoPoint: "ตึก อาคาร บ้าน หัวมุม ถนน กระจก สถาปัตยกรรม มุมตึก จุดรวมสายตา สองจุด 2 จุด perspective building architecture street corner windows vanishing points modern"
        case .upward: "ตึกสูง อาคาร กระจก ท้องฟ้า เงย มุมต่ำ เส้นดิ่ง แนวตั้ง ลู่เข้า จุดรวมสายตา สถาปัตยกรรม skyscraper building architecture sky looking up low angle vertical perspective vanishing point"
        case .implied: "นก นกกระเต็น สัตว์ คู่ สองตัว สบตา มอง สายตา เส้นสมมติ ความสัมพันธ์ ธรรมชาติ bird kingfisher pair animal wildlife eye contact gaze invisible connection"
        case .flowZ: "สะพาน ทางเดิน ไม้ น้ำ สวน บ่อน้ำ เส้นหักมุม รูปตัวแซด รูปตัวซี เส้นนำสายตา ซิกแซก z shape zigzag walkway bridge garden pond water path leading lines"
        case .pyramid: "พีระมิด ปิรามิด อียิปต์ ทะเลทราย ทราย ท้องฟ้า สามเหลี่ยม ฐานกว้าง มั่นคง ยอด สถาปัตยกรรม egypt desert sand sky triangle stable base peak architecture"
        case .inverted: "หน้าผา หิน น้ำ ทะเล ช่องเขา มุมสูง สามเหลี่ยมกลับหัว ตัววี ปลายชี้ลง วิว cliff rocks sea water canyon aerial upside down triangle v shape landscape"
        case .diamond: "ต้นไม้ สวน ช่องเปิด หน้าต่าง ผนัง กรอบในกรอบ สี่เหลี่ยมขนมเปียกปูน เพชร เอียง เรขาคณิต tree garden window wall frame rhombus tilted square geometry"
        case .circle: "ประตูกลม สวนจีน ผู้หญิง ร่ม ทางเดิน ต้นไม้ วงกลม กรอบในกรอบ คน ภาพบุคคล moon gate round circle garden umbrella woman person portrait doorway frame"
        case .oval: "มะนาว เลมอน เหลือง ผลไม้ อาหาร ถาด จาน วงรี ล้อมรอบ หุ่นนิ่ง มุมบน จัดวาง lemon yellow fruit food tray plate ellipse ring still life overhead flat lay"
        case .cross: "ทุ่งนา ไร่ ทางแยก ถนน มุมสูง โดรน เครื่องหมายบวก กากบาท ตัดกัน ตั้งฉาก สี่ส่วน field crops road intersection crossroads aerial drone plus perpendicular quadrants"
        case .xShape: "ถนน ทางด่วน สะพาน รถ สี่แยก ป่า มุมสูง โดรน ไขว้ กากบาท รูปตัวเอ็กซ์ ทแยง x shape highway overpass traffic forest aerial drone crossing diagonal"
        case .lShape: "สระว่ายน้ำ น้ำ กระเบื้อง ดอกไม้ เงา มุมสูง มุมฉาก รูปตัวแอล ขอบภาพ สีคู่ตรงข้าม l shape swimming pool water tiles flowers shadow overhead corner right angle"
        case .vShape: "ภูเขา หุบเขา หมอก ป่า วิว ทิวทัศน์ ธรรมชาติ เส้นเฉียง บรรจบ รูปตัววี ลึก v shape valley mountains mist forest landscape nature converging depth"
        case .arch: "ซุ้มประตู โค้ง อิฐ ดอกไม้ ผู้หญิง คน วิว กรอบในกรอบ สถาปัตยกรรม บุคคล arch doorway brick flowers person woman portrait landscape architecture frame"
        case .reflection: "ต้นไม้ น้ำ ทะเลสาบ พระอาทิตย์ตก ท้องฟ้า วิว ทิวทัศน์ เงาสะท้อน กระจก สมมาตร กลับหัว บนล่าง tree water lake sunset sky landscape mirror symmetry reflected"
        case .asymmetric: "บอลลูน ท้องฟ้า ใหญ่เล็ก คู่ สมดุลไม่สมมาตร น้ำหนักภาพ ถ่วงดุล ต่างขนาด hot air balloons sky large small asymmetry asymmetrical counterweight scale balance"
        case .pair: "จักรยาน สองคัน คู่ กำแพง เก่า ใหม่ เปรียบเทียบ ตรงข้าม แตกต่าง ความสัมพันธ์ bicycle bike two pair wall old new comparison contrast opposites"
        case .split: "หน้าต่าง ผนัง อาคาร ฟ้า น้ำเงิน เหลือง แบ่งครึ่ง สองฝั่ง สีคู่ตรงข้าม เปรียบเทียบ สถาปัตยกรรม window wall building blue yellow halves divide complementary color contrast architecture"
        case .pattern: "หน้าต่าง อาคาร อิฐ ซุ้มโค้ง เรียงแถว ซ้ำ ลวดลาย แพทเทิร์น จังหวะ สถาปัตยกรรม windows building brick arches rows repeated pattern rhythm architecture"
        case .breakPattern: "แอปเปิล แอปเปิ้ล ผลไม้ อาหาร แดง เขียว เรียงแถว ซ้ำ แตกต่าง โดดเด่น แหวกแนว สีคู่ตรงข้าม apple fruit food red green rows repetition exception odd one out color contrast"
        case .texture: "เปลือกไม้ ต้นไม้ ป่า ธรรมชาติ ผิวสัมผัส พื้นผิว ลายไม้ หยาบ รอยแตก รายละเอียด ระยะใกล้ มาโคร tree bark wood nature rough cracks surface pattern detail close up macro"
        case .rhythm: "โคมไฟ โคมแดง จีน ดอกไม้ เรียงแถว ซ้ำ ลดหลั่น ใหญ่เล็ก ระยะลึก นำสายตา red lanterns chinese blossoms row repetition diminishing size depth perspective"
        case .foreground: "ประภาคาร หิน โขดหิน ทะเล น้ำ คลื่น พระอาทิตย์ตก วิว ทิวทัศน์ ฉากหน้า ระยะลึก lighthouse rocks coast sea ocean water waves sunset landscape seascape depth"
        case .overlap: "ร่ม กระดาษ สีสัน แดง ส้ม เหลือง ซ้อนกัน บังกัน หลายชั้น มุมบน ลวดลาย umbrellas parasols paper colorful red orange yellow layered depth pattern overhead"
        case .scale: "คน นักเดินเขา ภูเขา หน้าผา วิว ธรรมชาติ ตัวเล็ก ใหญ่โต สัดส่วน เทียบขนาด ระยะไกล person hiker mountain cliff landscape nature tiny huge size comparison distance"
        case .context: "คน ผู้หญิง ช่างปั้น หม้อ ดินเผา งานฝีมือ อาชีพ วิถีชีวิต ภาพบุคคล สารคดี สิ่งแวดล้อม เล่าเรื่อง person woman potter clay pottery craft work lifestyle documentary portrait storytelling"
        case .lowAngle: "ประภาคาร หอคอย อาคาร ท้องฟ้า เมฆ มุมเสย เงย มุมต่ำ สูง สถาปัตยกรรม lighthouse tower building sky clouds looking up worm eye architecture"
        case .birdsEye: "กล้อง สมุด หนังสือ โต๊ะ ของใช้ จัดวาง สินค้า หุ่นนิ่ง มุมบน มุมสูง ถ่ายจากด้านบน แนวดิ่ง camera notebook book desk table product still life flat lay flatlay overhead top down birds eye"
        case .tunnelFrame: "ทางเดิน ประตู หิน โบราณ โบราณสถาน ซุ้ม อุโมงค์ กรอบซ้อน กรอบในกรอบ ลึก จุดรวมสายตา สถาปัตยกรรม corridor doorway stone ruins tunnel frame within a frame depth perspective architecture"
        case .peek: "กวาง สัตว์ป่า ป่า ต้นไม้ ใบไม้ ธรรมชาติ แอบมอง ช่องว่าง ฉากหน้า เบลอ โบเก้ กรอบธรรมชาติ deer wildlife animal forest leaves nature blurred foreground bokeh natural frame"
        case .minimal: "ต้นไม้ หิมะ ขาว ฤดูหนาว วิว เดี่ยว โล่ง เรียบง่าย มินิมอล น้อยแต่มาก พื้นที่ว่าง tree snow white winter landscape alone simple minimal negative space"
        case .isolate: "ผีเสื้อ แมลง เหลือง เขียว สัตว์ ธรรมชาติ มาโคร ระยะใกล้ แยกตัวแบบ หน้าชัดหลังเบลอ ละลายหลัง โบเก้ butterfly insect yellow green wildlife nature macro close up subject separation blur bokeh shallow depth"
        case .copySpace: "แจกัน ดอกไม้ ผนัง โต๊ะ สินค้า พื้นที่ว่าง ข้อความ โฆษณา ตัวหนังสือ แบนเนอร์ มินิมอล หุ่นนิ่ง vase flower wall table product blank empty negative space text advertising banner minimal still life"
        case .headroom: "คน ผู้หญิง ชุดไทย ใบหน้า ผม ศีรษะ ภาพบุคคล พอร์ตเทรต ครึ่งตัว เว้นหัว เหนือหัว ระยะขอบ woman person thai portrait face head hair space above"
        case .readingOrder: "เป็ด ลูกเป็ด นก สัตว์ สามตัว กลุ่ม เดิน เรียงแถว ลำดับ ทิศทาง ซ้ายไปขวา เล่าเรื่อง duck ducklings birds animal three group walking row sequence direction story"
        case .edge: "คน ผู้หญิง ชุดเหลือง กำแพง ดำ พื้นที่ว่าง ขอบภาพ ริมภาพ ตึงเครียด โดดเดี่ยว ภาพบุคคล สตรีท person woman yellow dress black wall negative space tension solitude portrait street"
        case .contrast: "นกพิราบ นก ขาวดำ ขาว ดำ กำแพง แสงเงา เงาเข้ม สว่าง มืด ทแยง คอนทราสต์ pigeon dove bird black white wall light shadow bright dark diagonal high contrast"
        case .silhouette: "คน นักเดินเขา ภูเขา พระอาทิตย์ตก ดวงอาทิตย์ ท้องฟ้า ส้ม ย้อนแสง เงาดำ แสงเงา ซิลูเอต ภาพบุคคล person hiker mountains sunset sun sky orange backlight backlit shadow portrait"
        case .lightPool: "คน นักเต้น บัลเลต์ เวที สปอตไลต์ ลำแสง แสงเงา มืด สว่าง ภาพบุคคล ดราม่า person dancer ballet stage spotlight beam shadow dark dramatic portrait low key"
        case .colorPair: "ส้ม ผลไม้ อาหาร ชาม น้ำเงิน ฟ้า สีคู่ตรงข้าม สีตัดกัน สีสัน หุ่นนิ่ง สินค้า orange fruit food bowl blue complementary colors colour contrast still life product"
        case .mono: "ทะเลทราย เนินทราย ทราย ท้องฟ้า เมฆ วิว ขาวดำ ไร้สี แสงเงา พื้นผิว ลวดลาย โมโนโครม desert dunes sand sky clouds landscape monochrome grayscale black white bw b&w shadow texture"
        case .shadowPlay: "คน ผู้หญิง เดิน พื้น ถนน เงาทอดยาว แสงเงา แสงแดด มุมสูง ภาพบุคคล สตรีท person woman walking pavement street long shadow sunlight overhead portrait"
        case .decisive: "คน ผู้ชาย กระโดด วิ่ง น้ำ แอ่งน้ำ เงาสะท้อน ถนน ฝน จังหวะ หยุดการเคลื่อนไหว แอ็กชัน สตรีท person man jumping puddle water reflection rain timing freeze motion action street"
        case .wander: "ประภาคาร ทะเล ชายฝั่ง ทางเดิน ดอกไม้ เรือ วิว ทิวทัศน์ ท่องเที่ยว นำสายตา เล่าเรื่อง lighthouse ocean sea coast path flowers boat landscape travel leading lines story"
        case .dialogue: "คน คู่รัก ผู้ชาย ผู้หญิง ชุดไทย แต่งงาน สองคน สบตา สนทนา ความสัมพันธ์ ภาพบุคคล พอร์ตเทรต couple man woman thai wedding love two people gaze eye contact conversation portrait"
        case .triptych: "ประตู สีแดง น้ำเงิน เหลือง อาคาร สามบาน สามส่วน สามช่อง ชุดภาพ สีสัน สถาปัตยกรรม doors red blue yellow building three panels series colorful architecture"
        case .echo: "บ้าน หลังคา ภูเขา หิมะ วิว ทิวทัศน์ สามเหลี่ยม รูปทรงคล้ายกัน ซ้ำ ล้อกัน จังหวะ house roof mountains snow landscape triangle repeating shapes similarity rhythm"
        case .stage: "คน นักเต้น บัลเลต์ ม่านแดง เวที การแสดง กรอบในกรอบ สมมาตร ภาพบุคคล แสงเงา person dancer ballerina ballet red curtains theater theatre performance frame symmetry portrait spotlight"
        }
    }
}

enum GuideSearch {
    private static let separators = CharacterSet.whitespacesAndNewlines.union(.punctuationCharacters)
        .union(CharacterSet(charactersIn:"+#×"))
    private static func words(_ text:String) -> [String] {
        text.precomposedStringWithCompatibilityMapping.lowercased()
            .components(separatedBy:separators).filter { !$0.isEmpty }
    }
    private static let index:[Guide:String] = {
        let bundles = ["th","en"].compactMap { Bundle.main.path(forResource:$0,ofType:"lproj").flatMap(Bundle.init(path:)) }
        return Dictionary(uniqueKeysWithValues: Guide.grids.filter { $0 != .off }.map { guide in
            let keys = [guide.rawValue,guide.tip,guide.group.rawValue]
            let translated = bundles.flatMap { bundle in
                keys.map { bundle.localizedString(forKey:$0,value:$0,table:nil) }
            }
            let fields = [guide.rawValue,guide.searchKeywords] + translated
            return (guide,words(fields.joined(separator:" ")).joined(separator:" "))
        })
    }()

    static func predicate(_ query:String) -> (Guide)->Bool {
        let terms = Set(words(query))
        return { guide in
            guard guide != .off else { return false }
            if terms.isEmpty { return true }
            guard let document = index[guide] else { return false }
            // Literal matching also covers partially typed Thai syllables without stripping tone marks.
            return terms.allSatisfy { document.range(of:$0,options:.literal) != nil }
        }
    }
}
