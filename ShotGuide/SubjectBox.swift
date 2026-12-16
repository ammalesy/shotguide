import SwiftUI

// Rectangles use normalized, top-left coordinates in the visible viewfinder.
struct SubjectBox {
    static let unit = CGRect(x:0,y:0,width:1,height:1)
    let index:Int
    let opensReview:Bool
    var rect:CGRect
    let minimum:CGSize

    init(point:CGPoint,index:Int,size:CGSize,existing:CGRect? = nil,opensReview:Bool = false) {
        self.opensReview = opensReview
        self.index = index
        let side = min(size.width,size.height)
        let limit = min(62,side*0.32)
        minimum = CGSize(width:limit/size.width,height:limit/size.height)
        let w = max(minimum.width,min(1,existing?.width ?? side*0.34/size.width))
        let h = max(minimum.height,min(1,existing?.height ?? side*0.34/size.height))
        rect = CGRect(x:max(0,min(1-w,point.x-w/2)),y:max(0,min(1-h,point.y-h/2)),width:w,height:h)
    }

    mutating func adjust(from start:CGRect,corner:Int?,dx:CGFloat,dy:CGFloat) {
        guard let corner else {
            rect.origin = CGPoint(x:min(1-start.width,max(0,start.minX+dx)),y:min(1-start.height,max(0,start.minY+dy)))
            return
        }
        let left = corner%2 == 0, top = corner<2
        let x = left ? max(0,min(start.maxX-minimum.width,start.minX+dx)) : start.minX
        let y = top ? max(0,min(start.maxY-minimum.height,start.minY+dy)) : start.minY
        let right = left ? start.maxX : min(1,max(start.minX+minimum.width,start.maxX+dx))
        let bottom = top ? start.maxY : min(1,max(start.minY+minimum.height,start.maxY+dy))
        rect = CGRect(x:x,y:y,width:right-x,height:bottom-y)
    }

    static func pixels(_ rect:CGRect,in image:CGImage) -> CGImage? {
        let bounds = CGRect(x:0,y:0,width:image.width,height:image.height)
        let area = rect.applying(CGAffineTransform(scaleX:bounds.width,y:bounds.height)).intersection(bounds)
        let x = ceil(area.minX), y = ceil(area.minY)
        guard !area.isNull, floor(area.maxX)-x >= 2, floor(area.maxY)-y >= 2 else { return nil }
        return image.cropping(to:CGRect(x:x,y:y,width:floor(area.maxX)-x,height:floor(area.maxY)-y))
    }
}

struct BoxEditor:View {
    @Binding var box:SubjectBox
    let accent:Color
    @State private var origin:CGRect?
    func drag(_ corner:Int?,_ size:CGSize)->some Gesture {
        DragGesture(minimumDistance:0,coordinateSpace:.named("boxCanvas"))
            .onChanged { input in
                let start = origin ?? box.rect
                origin = start
                box.adjust(from:start,corner:corner,dx:input.translation.width/size.width,dy:input.translation.height/size.height)
            }.onEnded { _ in origin = nil }
    }
    var body:some View {
        GeometryReader { geo in
            let size = geo.size
            let r = box.rect.applying(CGAffineTransform(scaleX:size.width,y:size.height))
            ZStack(alignment:.topLeading) {
                Path { p in p.addRect(CGRect(origin:.zero,size:size)); p.addRect(r) }
                    .fill(.black.opacity(0.58),style:FillStyle(eoFill:true))
                    .contentShape(Rectangle())
                Rectangle().strokeBorder(.white,lineWidth:1.5)
                    .overlay { Image(systemName:"plus").font(.caption).foregroundStyle(.white).shadow(radius:2) }
                    .frame(width:r.width,height:r.height).contentShape(Rectangle())
                    .gesture(drag(nil,size)).accessibilityElement().accessibilityIdentifier("boxBody")
                    .accessibilityLabel(tr("Subject area"))
                    .position(x:r.midX,y:r.midY)
                ForEach(0..<4,id:\.self) { i in
                    let x = i%2 == 0 ? r.minX : r.maxX
                    let y = i<2 ? r.minY : r.maxY
                    Circle().fill(accent).frame(width:15,height:15)
                        .overlay(Circle().stroke(.white,lineWidth:2)).shadow(radius:3)
                        .frame(width:44,height:44).contentShape(Rectangle())
                        .gesture(drag(i,size)).accessibilityElement().accessibilityIdentifier("boxCorner-\(i)")
                        .accessibilityLabel(tr("Resize subject area"))
                        .position(x:x,y:y)
                }
            }.coordinateSpace(name:"boxCanvas")
        }
    }
}

extension MainView {
    var boxActions:some View {
        controlLayout {
            Button { editingBox = nil } label:{
                Image(systemName:"xmark").frame(width:48,height:48).background(.white.opacity(0.12),in:Circle())
            }.accessibilityLabel(tr("Cancel")).accessibilityIdentifier("cancelBox")
            if !wide {
                Text(tr("Move the box or drag its corners")).font(.subheadline.weight(.medium)).multilineTextAlignment(.center)
                    .minimumScaleFactor(0.75).padding(.horizontal,12)
            } else { Spacer().frame(height:22) }
            Button {
                guard let box = editingBox else { return }
                editingBox = nil
                if box.opensReview {
                    guard store.isPro else { showingPro = true; return }
                    autoCapture = false
                    advice = nil
                    reviewFailed = false
                    // Respect disabled live scoring and never replace another lost subject.
                    standaloneReviewBox = smart && guide != .off && !reading.lost ? nil : box.rect
                    panel = .review
                    if standaloneReviewBox != nil { return }
                }
                modify(.box(box.rect,box.index))
                detailIndex = box.index
            } label:{
                Image(systemName:"checkmark").font(.title3.bold()).foregroundStyle(.black)
                    .frame(width:52,height:52).background(accent,in:Circle())
            }.accessibilityLabel(tr(editingBox?.opensReview == true ? "Confirm and analyze" : "Confirm subject")).accessibilityIdentifier("confirmBox")
        }.padding(8)
    }
}
