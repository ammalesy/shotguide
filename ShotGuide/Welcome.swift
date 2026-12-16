import SwiftUI

private let languageBundles = Dictionary(uniqueKeysWithValues:["th","en"].map { code in
    (code, Bundle.main.path(forResource:code,ofType:"lproj").flatMap(Bundle.init(path:)) ?? .main)
})

func tr(_ key:String,_ args: String...) -> String {
    let lang = UserDefaults.standard.string(forKey:"language") ?? "th"
    let bundle = languageBundles[lang] ?? .main
    let format = bundle.localizedString(forKey:key,value:key,table:nil)
    return args.isEmpty ? format : String(format:format,arguments:args)
}

struct StartView:View {
    @AppStorage("language") var language = "th"
    @AppStorage("introComplete") var complete = false
    @EnvironmentObject var store:ProStore
    @State private var offer = false
    @State private var welcome = false
    @State private var glow = false
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        Group {
            if complete { MainView() }
            else if offer { ProOffer { complete = true } }
            else {
                ZStack {
                    ink.ignoresSafeArea()
                    RadialGradient(colors:[Color.orange.opacity(0.13),.clear],center:.center,startRadius:0,endRadius:350).ignoresSafeArea()
                    GeometryReader { geo in
                        ScrollView {
                            VStack(spacing:20) {
                                Spacer(minLength:18)
                                let markSize:CGFloat = geo.size.height < 500 ? 76 : 142
                                Image("ShotGuideMark")
                                    .resizable().scaledToFit()
                                    .frame(width:markSize,height:markSize)
                                    .clipShape(RoundedRectangle(cornerRadius:markSize * 0.225,style:.continuous))
                                    .scaleEffect(glow ? 1.035 : 1)
                                    .shadow(color:.yellow.opacity(glow ? 0.22 : 0.08),radius:24)
                                    .accessibilityHidden(true)
                                if welcome {
                                    Text(tr("Welcome to")).foregroundStyle(.secondary)
                                    Text("ShotGuide").font(.system(size:46,weight:.bold,design:.rounded)).tracking(-1.5)
                                    Text(tr("Find your frame")).font(.title3)
                                    Spacer(minLength:10)
                                    Button { if store.isPro { complete = true } else { offer = true } } label:{ Text(tr("Continue")).frame(maxWidth:.infinity).padding(10) }
                                        .buttonStyle(.borderedProminent).tint(.yellow).foregroundStyle(.black).accessibilityIdentifier("introOpen")
                                } else {
                                    Text("ShotGuide").font(.largeTitle.bold())
                                    Text("เลือกภาษา  /  Choose language").foregroundStyle(.secondary)
                                    ForEach(["th","en"],id:\.self) { code in
                                        Button {
                                            language = code
                                            withAnimation(reduce ? nil : .easeOut(duration:0.5)) { welcome = true }
                                            withAnimation(reduce ? nil : .easeInOut(duration:2).repeatForever(autoreverses:true)) { glow = true }
                                        } label:{
                                            HStack { Text(code == "th" ? "ไทย" : "English"); Spacer(); Image(systemName:"arrow.right").foregroundStyle(.yellow) }
                                                .padding(20).background(.white.opacity(0.1),in:RoundedRectangle(cornerRadius:18))
                                        }.buttonStyle(.plain).accessibilityIdentifier("intro-"+code)
                                    }
                                }
                                Spacer(minLength:20)
                            }.frame(maxWidth:390,minHeight:geo.size.height).padding(.horizontal,28).frame(maxWidth:.infinity)
                        }
                    }
                }
            }
        }.environment(\.locale,Locale(identifier:language))
    }
}

struct CameraTour:View {
    @Binding var finished:Bool
    @State private var step = 0
    let pages = [("hand.tap","Pick your subject","Tap to focus. Press and hold a subject to select it and see its score. Tap + and hold another subject to add it."),
                 ("viewfinder","Choose your guide","Choose a guide below the camera. With Pro, press and hold a subject for a guide suggestion."),
                 ("sun.max","Adjust light","Tap EV at the top right, then tap + or − to adjust brightness. Pinch to zoom."),
                 ("sparkles","Ask for advice","With Pro, tap the sparkles to analyze a scene. Use the white shutter to save a photo.")]
    private var last:Bool { step == pages.count-1 }

    var body:some View {
        ZStack {
            Color.black.opacity(0.48).ignoresSafeArea()
            VStack(alignment:.leading,spacing:16) {
                HStack {
                    Image(systemName:pages[step].0).font(.title).foregroundStyle(.yellow)
                    Spacer()
                    ForEach(pages.indices,id:\.self) { i in
                        Capsule().fill(i == step ? Color.yellow : Color.gray)
                            .frame(width:i == step ? 22 : 6,height:6)
                    }
                }.accessibilityHidden(true)
                // Only the copy scrolls. Buttons keep one identity and stay on screen.
                ViewThatFits(in:.vertical) {
                    instructions.fixedSize(horizontal:false,vertical:true)
                    ScrollView { instructions }.id(step)
                }
                HStack(spacing:12) {
                    Button { finished = true } label:{
                        Text(tr("Skip")).frame(minWidth:64,minHeight:48).contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityIdentifier("skipTour")
                    Spacer(minLength:0)
                    Button {
                        if last { finished = true } else { step += 1 }
                    } label:{
                        Text(tr(last ? "Get started" : "Next")).bold()
                            .frame(maxWidth:.infinity,minHeight:48)
                            .background(.yellow,in:RoundedRectangle(cornerRadius:14))
                            .foregroundStyle(.black).contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityIdentifier("tourNext")
                }
            }
            .padding(20).frame(maxWidth:400)
            .background(ink,in:RoundedRectangle(cornerRadius:24))
            .padding(16)
        }.accessibilityAddTraits(.isModal)
    }

    private var instructions:some View {
        VStack(alignment:.leading,spacing:10) {
            Text(tr(pages[step].1)).font(.title2.bold())
                .accessibilityAddTraits(.isHeader).accessibilityIdentifier("tourStep-\(step)")
            Text(tr(pages[step].2)).foregroundStyle(.secondary)
        }.frame(maxWidth:.infinity,alignment:.leading)
    }
}
