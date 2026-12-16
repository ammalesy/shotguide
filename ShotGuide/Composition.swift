import SwiftUI

struct SelectedPoint {
    var point:CGPoint?
    let name:String?
    var bounds:CGRect? = nil
}

struct Composition {
    let hints:[AlignmentHint?]
    let weights:[Int]
    var total:Double? {
        Self.weighted(hints.map { $0?.score })
    }
    static func shares(_ count:Int)->[Int] {
        switch count {
        case 1: [100]
        case 2: [65,35]
        case 3: [60,25,15]
        default: []
        }
    }
    static func weighted(_ values:[Int?])->Double? {
        let weights = shares(values.count)
        guard !weights.isEmpty,values.allSatisfy({ $0 != nil }) else { return nil }
        return Double(zip(weights,values).reduce(0) { $0 + $1.0*($1.1 ?? 0) })/100
    }
    init(_ reading:Reading,guide:Guide,flip:Bool,ratio:CGFloat) {
        let items = reading.items
        weights = Self.shares(items.count)
        guard guide != .off,!items.isEmpty else { hints = []; return }
        if items.count == 1 { hints = [reading.match(guide,flip:flip,ratio:ratio)]; return }
        let visible = items.compactMap(\.point)
        guard visible.count == items.count else {
            hints = Array(repeating:nil,count:items.count)
            return
        }
        let targets = Self.targets(visible,guide:guide,flip:flip,ratio:ratio)
        hints = items.indices.map { i in
            AlignmentHint(point:visible[i],target:targets[i],guide:guide,subject:items[i].name ?? tr("วัตถุ %@",String(i+1)))
        }
    }

    // Score all distinct assignments. Prefer layouts that preserve the observed spacing.
    static func targets(_ points:[CGPoint],guide:Guide,flip:Bool,ratio:CGFloat)->[CGPoint] {
        let n = points.count
        let a:CGFloat = guide == .phi ? GoldenGeometry.inset : 1/3
        let b = 1-a
        let grid = [CGPoint(x:a,y:a),CGPoint(x:b,y:a),CGPoint(x:a,y:b),CGPoint(x:b,y:b)]
        var templates:[[CGPoint]] = []
        var pinFirst = false
        switch guide {
        case .off: return points
        case .thirds,.phi: templates = [grid]
        case .odds: templates = [Guide.oddPoints]
        case .negative: templates = [[CGPoint(x:0.16,y:0.80),CGPoint(x:0.32,y:0.80),CGPoint(x:0.24,y:0.70)]]
        case .lead: templates = [[CGPoint(x:0.28,y:0.42),CGPoint(x:0.28,y:0.64),CGPoint(x:0.28,y:0.22)]]
        case .layers: templates = [[CGPoint(x:0.5,y:0.49),CGPoint(x:0.28,y:0.86),CGPoint(x:0.72,y:0.14)]]
        case .frame,.fill:
            let xs:[CGFloat] = n == 2 ? [0.34,0.66] : [0.29,0.5,0.71]
            templates = [xs.map { CGPoint(x:$0,y:0.50) }]
        case .triangle where n == 3:
            templates = [[CGPoint(x:0.5,y:a),CGPoint(x:0.25,y:b),CGPoint(x:0.75,y:b)],
                         [CGPoint(x:0.5,y:b),CGPoint(x:0.25,y:a),CGPoint(x:0.75,y:a)]]
        case .triangle:
            let t = abs(ratio-1) < 0.05 ? 0.64 : 1/(1+ratio*ratio)
            templates = [[CGPoint(x:t,y:t),CGPoint(x:1-t,y:1-t)]]
        case .diagonal:
            let xs:[CGFloat] = n == 2 ? [0.28,0.72] : [0.22,0.5,0.78]
            templates = [xs.map { CGPoint(x:$0,y:1-$0) }]
        case .center,.symmetry:
            let xs:[CGFloat] = n == 2 ? [0.31,0.69] : [0.21,0.5,0.79]
            let mid = guide == .center ? 0.5 : min(0.76,max(0.24,points.map(\.y).reduce(0,+)/CGFloat(n)))
            templates = [xs.map { CGPoint(x:$0,y:mid) }]
            if guide == .center { templates.append(xs.map { CGPoint(x:0.5,y:$0) }) }
        case .horizon:
            let xs:[CGFloat] = n == 2 ? [a,b] : [0.2,0.5,0.8]
            templates = [a,b].map { y in xs.map { CGPoint(x:$0,y:y) } }
        case .tunnel:
            pinFirst = true
            templates = [[CGPoint(x:0.5,y:0.42),CGPoint(x:0.26,y:0.70),CGPoint(x:0.74,y:0.70)]]
        default:
            pinFirst = guide == .spiral
            templates = [guide.layout(ratio,1).targets]
        }
        let shares = shares(n)
        var best = points
        var minimum = CGFloat.infinity
        func distance(_ u:CGPoint,_ v:CGPoint)->CGFloat { hypot((u.x-v.x)*ratio,u.y-v.y) }
        for template in templates {
            let pool = template.map { CGPoint(x:flip ? 1-$0.x : $0.x,y:$0.y) }
            func assign(_ order:[Int],_ cost:CGFloat) {
                let i = order.count
                if cost >= minimum { return }
                if i == n {
                    minimum = cost
                    best = order.map { pool[$0] }
                    return
                }
                for j in pool.indices where !order.contains(j) {
                    if pinFirst && i == 0 && j != 0 { continue }
                    var delta = distance(points[i],pool[j])*CGFloat(shares[i])/100
                    for k in 0..<i {
                        delta += 0.14*abs(distance(points[i],points[k])-distance(pool[j],pool[order[k]]))
                    }
                    assign(order+[j],cost+delta)
                }
            }
            assign([],0)
        }
        return best
    }
}

enum RoleColor {
    static func at(_ i:Int)->Color { [Color(red:1,green:0.81,blue:0.19),Color(red:0.28,green:0.78,blue:1),Color(red:1,green:0.57,blue:0.80)][i] }
}

struct MultipleMarks:View {
    let reading:Reading
    let layout:Composition
    let guide:Guide
    let opacity:Double
    let remove:(Int)->Void
    let promote:(Int)->Void
    var body:some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            if guide == .triangle && layout.hints.count == 3 && !reading.lost {
                Path { path in
                    for (i,mark) in layout.hints.compactMap({ $0 }).enumerated() {
                        let p = CGPoint(x:mark.target.x*w,y:mark.target.y*h)
                        if i == 0 { path.move(to:p) } else { path.addLine(to:p) }
                    }
                    path.closeSubpath()
                }.stroke(.white.opacity(opacity),style:StrokeStyle(lineWidth:1.2,dash:[5,3])).allowsHitTesting(false)
            }
            ForEach(reading.items.indices,id:\.self) { i in
                let hint = layout.hints.indices.contains(i) ? layout.hints[i] : nil
                let color = hint?.good == true ? Color.green : RoleColor.at(i)
                if let hint {
                    Circle().stroke(color,lineWidth:2).frame(width:31,height:31)
                        .overlay(alignment:.topTrailing) {
                            Text("\(i+1)").font(.system(size:10,weight:.bold)).foregroundStyle(.black)
                                .frame(width:14,height:14).background(color,in:Circle()).offset(x:5,y:-5)
                        }
                        .shadow(radius:1).position(x:w*hint.target.x,y:h*hint.target.y).allowsHitTesting(false)
                }
                if let point = reading.items[i].point {
                    Text("\(i+1)").font(.system(size:12,weight:.heavy)).foregroundStyle(.black)
                        .frame(width:19,height:19).background(color,in:Circle())
                        .overlay(Circle().stroke(.white,lineWidth:1)).shadow(radius:2)
                        .frame(width:38,height:38).contentShape(Circle())
                        .allowsHitTesting(false)
                        .accessibilityLabel(tr("วัตถุ %@",String(i+1))).accessibilityIdentifier("subject-\(i+1)")
                        .accessibilityAction(named:tr("ตั้งเป็นวัตถุหลัก")) { promote(i) }
                        .accessibilityAction(named:tr("ลบ")) { remove(i) }
                        .position(x:w*point.x,y:h*point.y)
                }
            }
        }
    }
}

extension MainView {
    var composition:Composition { Composition(namedReading,guide:guide,flip:flip,ratio:frameRatio) }
    var missingIndex:Int? { reading.items.firstIndex { $0.point == nil } }
    var multiTitle:String {
        if adding { return tr("Press and hold subject %@",String(reading.items.count+1)) }
        if let lost = missingIndex { return tr("Point %@ lost. Press and hold to select again.",String(lost+1)) }
        guard store.isPro else { return tr("%@ วัตถุ",String(reading.items.count)) }
        let i = min(detailIndex,max(0,reading.items.count-1))
        guard composition.hints.indices.contains(i),let mark = composition.hints[i] else { return tr("Press and hold the subject you want to photograph") }
        let x = mark.target.x, y = mark.target.y
        let row = y < 0.41 ? tr("บน") : y > 0.59 ? tr("ล่าง") : tr("กลาง")
        let col = x < 0.43 ? tr("ซ้าย") : x > 0.57 ? tr("ขวา") : ""
        let location = row == tr("กลาง") && col == "" ? tr("กลางภาพ") : row+col
        if mark.good { return tr("%@ ตรงตำแหน่งแล้ว",tr(mark.subject)) }
        return tr("วาง%@ ที่วง %@ · %@",tr(mark.subject),String(i+1),String(location))
    }
    func modify(_ action:Coach.SelectionAction) {
        adding = false
        detailIndex = 0
        marker = nil
        waitingForSelection = true
        camera.coach.change(action)
        if haptics { UISelectionFeedbackGenerator().selectionChanged() }
    }
    func promote(_ index:Int) {
        guard !shooting,reading.items.indices.contains(index),reading.items[index].point != nil else { return }
        modify(.promote(index))
    }
    func remove(_ index:Int) {
        guard !shooting else { return }
        modify(.remove(index))
    }
    var plusButton:some View {
        Button {
            adding.toggle()
            if haptics { UISelectionFeedbackGenerator().selectionChanged() }
        } label:{
            Image(systemName:adding ? "minus" : "plus").font(.subheadline.bold())
                .foregroundStyle(adding ? Color.black : .white)
                .frame(width:34,height:34).background(adding ? accent : .black.opacity(0.72),in:Circle())
                .frame(width:40,height:42).contentShape(Rectangle())
        }.accessibilityLabel(adding ? tr("ยกเลิกการเพิ่ม") : tr("เพิ่มวัตถุ")).accessibilityIdentifier("addSubject")
    }
    var clearButton:some View {
        Button { modify(.clear) } label:{
            Image(systemName:"xmark").font(.subheadline.bold()).frame(width:34,height:34)
                .background(.black.opacity(0.72),in:Circle()).frame(width:40,height:42).contentShape(Rectangle())
        }.accessibilityLabel(tr("ยกเลิกการเลือกทั้งหมด")).accessibilityIdentifier("clearSubject")
    }
    @ViewBuilder var selectionControls:some View {
        let layout = composition
        let count = reading.items.count
        if count < 2 {
            HStack(spacing:3) {
                if adding {
                    Text(multiTitle).font(.subheadline.bold()).padding(8).background(.black.opacity(0.7),in:Capsule()).allowsHitTesting(false)
                } else {
                    if store.isPro {
                        PlacementPill(lost:reading.lost,guide:guide,hint:layout.hints.first ?? nil,color:accent)
                    } else if count == 0 || reading.lost {
                        Text(tr(reading.lost ? "Subject lost. Press and hold to select again." : "Press and hold the subject you want to photograph"))
                            .font(.subheadline.bold()).padding(.horizontal,13).padding(.vertical,8)
                            .background(.black.opacity(0.7),in:Capsule())
                            .accessibilityIdentifier("placementHint").allowsHitTesting(false)
                    }
                }
                if count == 1 {
                    if !reading.lost { plusButton }
                    clearButton
                }
            }
        } else {
            VStack(spacing:2) {
                Text(multiTitle).font(.caption.bold()).multilineTextAlignment(.center).padding(.horizontal,10).padding(.vertical,5)
                    .background(.black.opacity(0.68),in:Capsule()).accessibilityIdentifier("groupHint").allowsHitTesting(false)
                HStack(spacing:3) {
                    ForEach(reading.items.indices,id:\.self) { i in
                        let score = layout.hints[i]?.score
                        let color = RoleColor.at(i)
                        Button {
                            if reading.items[i].point == nil { remove(i) }
                            else { detailIndex = i }
                        } label:{
                            HStack(spacing:4) {
                                Text("\(i+1)").font(.caption2.bold()).foregroundStyle(.black).frame(width:17,height:17).background(color,in:Circle())
                                Text(score.map(String.init) ?? (reading.items[i].point == nil ? "×" : "–")).font(.caption.bold().monospacedDigit())
                            }.padding(.horizontal,7).frame(height:32).background(.black.opacity(0.74),in:Capsule())
                                .overlay(Capsule().strokeBorder(detailIndex == i ? color : .clear,lineWidth:1.4))
                                .frame(height:40).contentShape(Capsule())
                        }.accessibilityIdentifier("subjectScore-\(i+1)")
                        .accessibilityLabel(tr("วัตถุ %@ น้ำหนัก %@ เปอร์เซ็นต์",String(i+1),String(layout.weights[i])))
                        .accessibilityValue(score.map(String.init) ?? "–")
                        .contextMenu {
                            if reading.items[i].point != nil { Button(tr("ตั้งเป็นวัตถุหลัก")) { promote(i) } }
                            Button(tr("ลบวัตถุนี้"),role:.destructive) { remove(i) }.accessibilityIdentifier("removeSubject")
                        }
                    }
                    if count < 3 && !reading.lost { plusButton }
                    clearButton
                }
            }
        }
    }
}
