import SwiftUI
import PhotosUI

extension MainView {
    var visibleGuides:[Guide] {
        let matches = GuideSearch.predicate(guideQuery)
        let catalog = store.isPro ? Guide.grids : Guide.freeGuides + Guide.proGuides
        return catalog.filter { g in
            guard g != .off, !favoritesOnly || isFavorite(g),
                  guideGroup == .all || guideGroup == g.group else { return false }
            return matches(g)
        }
    }
    func isLocked(_ g:Guide) -> Bool { g.requiresPro && !store.isPro }
    func isFavorite(_ g:Guide)->Bool {
        !isLocked(g) && favoriteIDs.split(separator:"|").contains(Substring(g.rawValue))
    }
    func toggleFavorite(_ g:Guide) {
        guard !isLocked(g) else { return }
        var ids = favoriteIDs.split(separator:"|").map(String.init)
        if isFavorite(g) { ids.removeAll { $0 == g.rawValue } } else { ids.append(g.rawValue) }
        favoriteIDs = ids.joined(separator:"|")
    }
    var library:some View {
        VStack(alignment:.leading,spacing:12) {
            HStack {
                Text(tr("Guide Item")).font(wide ? .title2.bold() : .largeTitle.bold())
                Spacer()
                Button { favoritesOnly.toggle() } label:{
                    Image(systemName:favoritesOnly ? "heart.fill" : "heart").font(.title3).foregroundStyle(accent).frame(width:44,height:44)
                }.accessibilityLabel(tr("รายการโปรด")).accessibilityIdentifier("favorites")
            }
            HStack {
                Image(systemName:"magnifyingglass").foregroundStyle(.secondary)
                TextField(tr("Search guides"),text:$guideQuery).autocorrectionDisabled()
                    .accessibilityIdentifier("guideSearch")
                if !guideQuery.isEmpty {
                    Button { guideQuery = "" } label:{ Image(systemName:"xmark.circle.fill") }
                }
                Divider().frame(height:20)
                Picker(tr("All guides"),selection:$guideGroup) {
                    ForEach(GuideGroup.allCases,id:\.self) { group in
                        Text(tr(group.rawValue)).tag(group)
                    }
                }.pickerStyle(.menu).tint(accent).accessibilityIdentifier("guideCategory")
            }.padding(.horizontal,10).frame(minHeight:44).background(.thinMaterial,in:RoundedRectangle(cornerRadius:12))
            let results = visibleGuides
            if results.isEmpty {
                if !guideQuery.isEmpty || guideGroup != .all {
                    ContentUnavailableView(tr("No matching guides"),systemImage:"magnifyingglass")
                } else {
                    ContentUnavailableView(tr("ยังไม่มีรายการโปรด"),systemImage:"heart",description:Text(tr("แตะหัวใจบนภาพเพื่อเก็บไกด์ที่ใช้บ่อย")))
                }
            } else {
                ScrollView {
                    LazyVGrid(columns:[GridItem(.adaptive(minimum:wide ? 130 : 140),spacing:12)],spacing:18) {
                        ForEach(results,id:\.self) { g in
                            libraryCard(g)
                        }
                    }.padding(.top,3).padding(.bottom,20)
                }.scrollDismissesKeyboard(.immediately).id("\(favoritesOnly)-\(guideGroup)-\(guideQuery)")
            }
        }.padding(.horizontal,16).padding(.top,wide ? 2 : 10)
    }
    func libraryCard(_ g:Guide)->some View {
        let locked = isLocked(g)
        return VStack(alignment:.leading,spacing:8) {
            Button {
                guide = g
                if !locked { tab = .camera }
            } label:{
                VStack(alignment:.leading,spacing:8) {
                    GuidePhoto(guide:g,flipped:flip)
                        .aspectRatio(g.photoRatio,contentMode:.fit)
                        .overlay { if locked { Color.black.opacity(0.68).allowsHitTesting(false) } }
                        .clipShape(RoundedRectangle(cornerRadius:15))
                        .overlay(RoundedRectangle(cornerRadius:15).strokeBorder(guide == g ? accent : .clear,lineWidth:2))
                        .overlay(alignment:.bottomLeading) {
                            if locked {
                                Label("Pro",systemImage:"lock.fill").font(.caption.bold()).foregroundStyle(.yellow)
                                    .padding(.horizontal,9).padding(.vertical,5).background(.black.opacity(0.85),in:Capsule()).padding(8)
                            }
                        }
                    HStack(spacing:4) {
                        Text(tr(g.rawValue)).font(.subheadline.bold()).lineLimit(1).minimumScaleFactor(0.72)
                        Spacer()
                        if g == guide { Image(systemName:"checkmark.circle.fill").foregroundStyle(accent) }
                    }
                        Text(tr(g.tip)).font(.caption).foregroundStyle(.secondary).lineLimit(5,reservesSpace:false).multilineTextAlignment(.leading)
                }.contentShape(Rectangle())
            }.accessibilityIdentifier("item-"+g.rawValue)
        }.overlay(alignment:.topTrailing) {
            if !locked {
                Button { toggleFavorite(g) } label:{
                    Image(systemName:isFavorite(g) ? "heart.fill" : "heart").font(.system(size:15,weight:.semibold))
                        .foregroundStyle(isFavorite(g) ? accent : Color.white)
                        .frame(width:31,height:31).background(.black.opacity(0.5),in:Circle()).frame(width:44,height:44)
                }.accessibilityAddTraits(isFavorite(g) ? .isSelected : []).accessibilityLabel(tr("รายการโปรด ")+tr(g.rawValue)).accessibilityIdentifier("favorite-"+g.rawValue)
            }
        }
    }
    var settings:some View {
        NavigationStack {
            Form {
                Section(tr("Language")) {
                    Picker(tr("Language"),selection:$language) {
                        Text(tr("ไทย")).tag("th")
                        Text("English").tag("en")
                    }.pickerStyle(.segmented).accessibilityIdentifier("languageSwitch")
                    Button(tr("Camera tour")) { tab = .camera; tourDone = false }.accessibilityIdentifier("repeatTour")
                }
                purchaseSection
                Section(tr("Composition")) {
                    Toggle(tr("Camera level"),isOn:$showLevel).accessibilityIdentifier("cameraLevel")
                    Toggle(tr(store.isPro ? "แนะนำตำแหน่งวัตถุและแสดงคะแนน" : "Subject scoring"),isOn:$smart)
                    if smart {
                        Text(tr("Press and hold your main subject. Tap + and hold another subject to add it, up to three in total. Hold a number to make it primary. Hold a score to remove a subject, or tap × to clear all.")).font(.footnote).foregroundStyle(.secondary)
                    }
                    if smart {
                        if store.isPro { Text(tr("แตะคะแนนแต่ละจุดเพื่อดูตำแหน่งแนะนำ คะแนนรวมให้น้ำหนักตามลำดับ 65/35 เมื่อเลือก 2 จุด และ 60/25/15 เมื่อเลือก 3 จุด หากจุดใดหาย การถ่ายอัตโนมัติจะพักจนกว่าจะเลือกใหม่หรือลบจุดนั้น")).font(.footnote).foregroundStyle(.secondary) }
                    }
                    Toggle(tr("แสดงคำแนะนำขณะถ่าย"),isOn:$tips)
                    Toggle(tr("กลับด้านไกด์"),isOn:$flip)
                    if store.isPro { Toggle(tr("Spiral squares"),isOn:$spiralSquares).accessibilityIdentifier("spiralSquares") }
                    opacityRow
                    Button(tr("วิธีใช้ไกด์")) { panel = .guide }.foregroundStyle(accent)
                }
                Section(tr("Camera")) {
                    Toggle(tr("Low-light assist"),isOn:$lowLight)
                    Toggle(tr("บันทึกเซลฟีแบบกระจก"),isOn:$mirror)
                    Toggle(tr("สั่นตอบสนอง"),isOn:$haptics)
                    Picker(tr("สัดส่วนภาพ"),selection:$ratio) {
                        ForEach(Ratio.allCases,id:\.self) { Text($0.rawValue).tag($0) }
                    }
                    Button(tr("สิทธิ์กล้องและรูปภาพ"),action:openSettings).foregroundStyle(accent)
                }
                Section(tr("ธีม")) {
                    ForEach(Theme.allCases,id:\.self) { t in
                        Button { theme = t } label:{
                            HStack {
                                RoundedRectangle(cornerRadius:5).fill(t.color).frame(width:36,height:20)
                                Text(t.rawValue)
                                Spacer()
                                if theme == t { Image(systemName:"checkmark").foregroundStyle(accent) }
                            }.contentShape(Rectangle())
                        }.buttonStyle(.plain).accessibilityIdentifier("theme-"+t.rawValue)
                    }
                }
                Section {
                    Text(tr("Tap to focus without changing your selection. Press and hold a subject to select it. Pinch to zoom. Guides do not appear in saved photos.")).font(.footnote).foregroundStyle(.secondary)
                }
                Section {
                    if ads.optionsRequired && !store.isPro {
                        Button(tr("Ad privacy choices")) { ads.showOptions() }
                            .disabled(ads.presenting).accessibilityIdentifier("adPrivacyOptions")
                    }
                    if ads.failed && !store.isPro {
                        Button(tr("Retry ad privacy settings")) { ads.prepare(manual:true) }
                            .disabled(ads.presenting)
                    }
                    Link(language == "th" ? "ความเป็นส่วนตัว" : "Privacy Policy", destination:URL(string:"https://ammalesy.github.io/shotguide/privacy.html")!)
                    Link(language == "th" ? "ศูนย์ช่วยเหลือ" : "Support", destination:URL(string:"https://ammalesy.github.io/shotguide/")!)
                } header: {
                    HStack {
                        Image("ShotGuideMark").resizable().frame(width:28,height:28)
                            .clipShape(RoundedRectangle(cornerRadius:6)).accessibilityHidden(true)
                        Text("ShotGuide").textCase(nil)
                    }
                }
            }.navigationTitle(tr("Settings")).scrollContentBackground(.hidden).background(ink)
        }
    }
    var opacityRow:some View {
        VStack(alignment:.leading) {
            HStack { Text(tr("ความชัดของเส้น")); Spacer(); Text(opacity,format:.percent.precision(.fractionLength(0))).foregroundStyle(accent) }
            Slider(value:$opacity,in:0.1...1,step:0.01).accessibilityLabel(tr("Guide opacity"))
        }
    }
    var controls:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:18) {
                HStack { Text(tr("Camera controls")).font(.title2.bold()); Spacer(); Button(tr("Done")) { panel = nil }.accessibilityIdentifier("Done") }
                VStack(alignment:.leading,spacing:4) {
                    Toggle(isOn:$autoCapture) {
                        Label(tr("Auto capture"),systemImage:"camera.fill")
                    }.accessibilityIdentifier("autoCapture").tint(accent)
                        .disabled(!smart || guide == .off)
                        .onChange(of:autoCapture) { if autoCapture { autoCount = 0 } }
                    Text(tr(!smart || guide == .off ? "Enable guidance and choose a guide first" : "ถ่ายทุก 2 วิ เมื่อได้ 95 คะแนนขึ้นไป"))
                        .font(.footnote).foregroundStyle(.secondary)
                }
                if camera.minEV < camera.maxEV {
                    HStack { Label(tr("Exposure"),systemImage:"plusminus.circle"); Spacer()
                        Button(String(format:"%+.1f EV",effectiveEV)) { ev = 0; manualEV = false; meter(reading.light) }.foregroundStyle(accent).accessibilityHint(tr("Reset"))
                    }
                    HStack { exposureStep(-1); Spacer(); exposureStep(1) }
                }
                opacityRow
                Toggle(tr("กลับด้านไกด์"),isOn:$flip)
                if guide == .spiral { Toggle(tr("Spiral squares"),isOn:$spiralSquares).accessibilityIdentifier("spiralSquares") }
                Toggle(tr("แสดงคำแนะนำขณะถ่าย"),isOn:$tips)
                Button(tr("Reset controls")) { autoCapture = false; exposureExpanded = false; ev = 0; manualEV = false; assistedEV = 0; zoom = 1; opacity = 0.7; flip = false; spiralSquares = true; timer = 0; flash = 0; ratio = .standard; tips = false }.accessibilityIdentifier("Reset controls").foregroundStyle(accent)
            }.padding(24)
        }
    }
    var instructions:some View {
        ScrollView {
            LazyVStack(spacing:15) {
                Button { panel = nil; favoritesOnly = false; tab = .library } label:{
                    Label(tr("เปิด Guide Item ทั้งหมด"),systemImage:"square.grid.2x2").foregroundStyle(accent)
                }
                ForEach(availableGuides,id:\.self) { g in
                    Button { guide = g; panel = nil; tab = .camera } label:{
                        HStack(spacing:15) {
                            GuidePhoto(guide:g,flipped:flip).frame(width:56,height:56).clipShape(RoundedRectangle(cornerRadius:9))
                            VStack(alignment:.leading) {
                                Text(tr(g.rawValue)).bold()
                                Text(tr(g.tip)).font(.footnote).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if g == guide { Image(systemName:"checkmark").foregroundStyle(accent) }
                        }.contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
            }.padding(25)
        }
    }
    var photo:some View {
        VStack {
            HStack {
                Button(tr("Done")) { panel = nil }.accessibilityIdentifier("Done")
                Spacer()
                if let data = camera.unsaved {
                    Button(tr("บันทึกอีกครั้ง")) { camera.save(data); panel = nil }.disabled(camera.busy)
                } else {
                    PhotosPicker(selection:$imported,matching:.images) { Image(systemName:"photo.stack") }
                }
            }.padding(22)
            Spacer()
            if let image = picked ?? camera.last {
                Image(uiImage:image).resizable().scaledToFit()
                Spacer()
                ShareLink(item:Image(uiImage:image),preview:SharePreview("ShotGuide",image:Image(uiImage:image))) { Label(tr("Share"),systemImage:"square.and.arrow.up") }.padding()
            }
        }.background(.black)
    }
}

extension MainView {
    var filters:some View {
        VStack(alignment:.leading,spacing:12) {
            HStack {
                Text(tr("Filters")).font(.title2.bold())
                Spacer()
                Toggle(tr("Auto"),isOn:$automaticLook).fixedSize().accessibilityIdentifier("autoFilter")
                Button(tr("Done")) { panel = nil }.accessibilityIdentifier("Done").padding(.leading,10)
            }.padding(.horizontal,18)
            Text(automaticLook ? tr("Auto")+" · "+activeLook.rawValue+tr("  ตามไกด์ แสง และโทนสี") : tr("แตะเพื่อดูสีบนหน้ากล้อง"))
                .font(.footnote).foregroundStyle(.secondary).padding(.horizontal,18)
            ScrollView(.horizontal,showsIndicators:false) {
                HStack(spacing:10) {
                    ForEach(Look.allCases,id:\.self) { look in
                        Button { manualLook = look; automaticLook = false } label:{
                            VStack {
                                FilterExample(look:look,scene:camera.status == .demo ? camera.sceneIndex : 7)
                                    .clipShape(RoundedRectangle(cornerRadius:10))
                                    .overlay(RoundedRectangle(cornerRadius:10).strokeBorder(look == activeLook ? accent : .clear,lineWidth:2))
                                Text(tr(look.rawValue)).font(.caption.bold()).foregroundStyle(look == activeLook ? accent : .white)
                            }
                        }.buttonStyle(.plain).accessibilityIdentifier("look-"+look.rawValue)
                    }
                }.padding(.horizontal,18)
            }
        }.padding(.vertical,18)
    }
}
