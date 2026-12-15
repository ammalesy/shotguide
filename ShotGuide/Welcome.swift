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
    @State private var welcome = false
    @State private var glow = false
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        Group {
            if complete { MainView() }
            else {
                ZStack {
                    ink.ignoresSafeArea()
                    RadialGradient(colors:[Color.indigo.opacity(0.38),.clear],center:.center,startRadius:0,endRadius:350).ignoresSafeArea()
                    GeometryReader { geo in
                        ScrollView {
                            VStack(spacing:20) {
                                Spacer(minLength:18)
                                Image(systemName:"camera.aperture")
                                    .font(.system(size:geo.size.height < 500 ? 54 : 94))
                                    .foregroundStyle(LinearGradient(colors:[.yellow,.orange,.pink],startPoint:.topLeading,endPoint:.bottomTrailing))
                                    .rotationEffect(.degrees(glow ? 60 : 0)).scaleEffect(glow ? 1 : 0.87)
                                    .shadow(color:.orange.opacity(glow ? 0.42 : 0.1),radius:24)
                                    .accessibilityHidden(true)
                                if welcome {
                                    Text(tr("Welcome to")).foregroundStyle(.secondary)
                                    Text("ShotGuide").font(.system(size:46,weight:.bold,design:.rounded)).tracking(-1.5)
                                    Text(tr("Find your frame")).font(.title3)
                                    Spacer(minLength:10)
                                    Button { complete = true } label:{ Text(tr("Open camera")).frame(maxWidth:.infinity).padding(10) }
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
    let pages = [("hand.tap","Pick your subject","Tap a subject to focus and see a score. Tap + to add another subject."),
                 ("viewfinder","Choose your guide","Tap the glowing suggestion or browse composition guides and pose silhouettes in the library."),
                 ("sun.max","Adjust light","Swipe up on the preview to brighten or down to darken. Pinch to zoom."),
                 ("sparkles","Ask for advice","Tap the sparkles to review a temporary frame on this iPhone. Use the white shutter to save a photo.")]
    var body:some View {
        ZStack {
            Color.black.opacity(0.42).ignoresSafeArea()
            ViewThatFits(in:.vertical) { card; ScrollView { card } }.padding(16)
        }.accessibilityAddTraits(.isModal)
    }
    var card:some View {
        VStack(alignment:.leading,spacing:15) {
            HStack {
                Image(systemName:pages[step].0).font(.title).foregroundStyle(.yellow)
                Spacer()
                ForEach(0..<pages.count,id:\.self) { i in Capsule().fill(i == step ? Color.yellow : Color.gray).frame(width:i == step ? 22 : 6,height:6) }
            }
            Text(tr(pages[step].1)).font(.title2.bold())
            Text(tr(pages[step].2)).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
            HStack {
                Button(tr("Skip")) { finished = true }.accessibilityIdentifier("skipTour")
                Spacer()
                Button(tr(step == pages.count-1 ? "Get started" : "Next")) {
                    if step == pages.count-1 { finished = true } else { step += 1 }
                }.buttonStyle(.borderedProminent).tint(.yellow).foregroundStyle(.black).accessibilityIdentifier("tourNext")
            }
        }.padding(24).frame(maxWidth:400).background(.ultraThickMaterial,in:RoundedRectangle(cornerRadius:26))
    }
}
