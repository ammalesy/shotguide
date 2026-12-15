import SwiftUI
import PhotosUI

extension MainView {
    var visibleGuides:[Guide] {
        if favoritesOnly { return Guide.allCases.filter { isFavorite($0) } }
        if libraryPage == 0 { return Guide.grids.filter { $0 != .off } }
        return Array(Guide.portraits[(female ? 20 : 0)..<(female ? 40 : 20)])
    }
    func isFavorite(_ g:Guide)->Bool { favoriteIDs.split(separator:"|").contains(Substring(g.rawValue)) }
    func toggleFavorite(_ g:Guide) {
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
            if !favoritesOnly {
                Picker(tr("หมวดไกด์"),selection:$libraryPage) {
                    Text(tr("เส้นองค์ประกอบ")).tag(0)
                    Text(tr("ท่าโพส")).tag(1)
                }.pickerStyle(.segmented)
                if libraryPage == 1 {
                    HStack(spacing:10) {
                        ForEach([false,true],id:\.self) { woman in
                            Button { female = woman } label:{
                                Text(woman ? tr("หญิง") : tr("ชาย")).font(.subheadline.bold())
                                    .padding(.horizontal,18).frame(height:36)
                                    .foregroundStyle(female == woman ? .black : .white)
                                    .background(female == woman ? accent : .white.opacity(0.10),in:Capsule())
                            }.accessibilityIdentifier(woman ? "women" : "men").accessibilityAddTraits(female == woman ? .isSelected : [])
                        }
                        Spacer()
                        Text(tr("แตะเพื่อใช้เงา")).font(.caption).foregroundStyle(.secondary)
                    }
                }
            } else {
                Text(tr("รายการโปรด")).font(.headline)
            }
            if visibleGuides.isEmpty {
                ContentUnavailableView(tr("ยังไม่มีรายการโปรด"),systemImage:"heart",description:Text(tr("แตะหัวใจบนภาพเพื่อเก็บไกด์ที่ใช้บ่อย")))
            } else {
                ScrollView {
                    LazyVGrid(columns:[GridItem(.adaptive(minimum:wide ? 130 : 140),spacing:12)],spacing:18) {
                        ForEach(visibleGuides,id:\.self) { g in
                            libraryCard(g)
                        }
                    }.padding(.top,3).padding(.bottom,20)
                }.id("\(libraryPage)-\(female)-\(favoritesOnly)")
            }
        }.padding(.horizontal,16).padding(.top,wide ? 2 : 10)
    }
    func libraryCard(_ g:Guide)->some View {
        VStack(alignment:.leading,spacing:8) {
            Button {
                if !store.allows(g) { packSelection = g.pack; return }
                guide = g
                tab = .camera
            } label:{
                VStack(alignment:.leading,spacing:8) {
                    GuidePhoto(guide:g,flipped:flip)
                        .aspectRatio(g.pose ? Guide.data[g.index].aspect : 0.82,contentMode:.fit)
                        .clipShape(RoundedRectangle(cornerRadius:15))
                        .overlay(RoundedRectangle(cornerRadius:15).strokeBorder(guide == g ? accent : .clear,lineWidth:2))
                        .overlay(alignment:.bottomLeading) {
                            if !store.allows(g) {
                                Image(systemName:"lock.fill").font(.caption.bold())
                                    .padding(6).background(.black.opacity(0.6),in:Capsule()).padding(7)
                            }
                        }
                    HStack(spacing:4) {
                        Text(tr(g.rawValue)).font(.subheadline.bold()).lineLimit(1).minimumScaleFactor(0.72)
                        Spacer()
                        if g == guide { Image(systemName:"checkmark.circle.fill").foregroundStyle(accent) }
                    }
                    if !g.pose {
                        Text(tr(g.tip)).font(.caption).foregroundStyle(.secondary).lineLimit(3,reservesSpace:true).multilineTextAlignment(.leading)
                    }
                }.contentShape(Rectangle())
            }.accessibilityIdentifier("item-"+g.rawValue)
        }.overlay(alignment:.topTrailing) {
            Button { toggleFavorite(g) } label:{
                Image(systemName:isFavorite(g) ? "heart.fill" : "heart").font(.system(size:15,weight:.semibold))
                    .foregroundStyle(isFavorite(g) ? accent : Color.white)
                    .frame(width:31,height:31).background(.black.opacity(0.5),in:Circle()).frame(width:44,height:44)
            }.accessibilityAddTraits(isFavorite(g) ? .isSelected : []).accessibilityLabel(tr("รายการโปรด ")+tr(g.rawValue)).accessibilityIdentifier("favorite-"+g.rawValue)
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
                Section(tr("Purchases")) {
                    restoreButton
                    if !store.message.isEmpty { Text(store.message).font(.footnote) }
                }
                Section(tr("Composition")) {
                    Toggle(tr("แนะนำตำแหน่งวัตถุและแสดงคะแนน"),isOn:$smart)
                    if smart {
                        Text(tr("แตะเลือกวัตถุหลัก กด + แล้วแตะเพิ่มได้อีก 2 จุด กดค้างที่หมายเลขบนภาพเพื่อเปลี่ยนตัวหลัก แตะซ้ำเพื่อลบ หรือกด × เพื่อล้างทั้งหมด")).font(.footnote).foregroundStyle(.secondary)
                    }
                    if smart {
                        Text(tr("แตะคะแนนแต่ละจุดเพื่อดูตำแหน่งแนะนำ คะแนนรวมให้น้ำหนักตามลำดับ 65/35 เมื่อเลือก 2 จุด และ 60/25/15 เมื่อเลือก 3 จุด หากจุดใดหาย การถ่ายอัตโนมัติจะพักจนกว่าจะเลือกใหม่หรือลบจุดนั้น")).font(.footnote).foregroundStyle(.secondary)
                    }
                    Toggle(tr("แสดงคำแนะนำขณะถ่าย"),isOn:$tips)
                    Toggle(tr("กลับด้านไกด์"),isOn:$flip)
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
                    Text(tr("แตะเพื่อเลือกวัตถุและโฟกัส กดค้างเพื่อวัดแสงและโฟกัสครั้งเดียว แตะอีกครั้งเพื่อกลับสู่โหมดอัตโนมัติ ใช้สองนิ้วเพื่อซูม ภาพที่บันทึกจะไม่มีเส้นไกด์")).font(.footnote).foregroundStyle(.secondary)
                }
            }.navigationTitle(tr("Settings")).scrollContentBackground(.hidden).background(ink)
        }
    }
    var opacityRow:some View {
        VStack(alignment:.leading) {
            HStack { Text(guide.pose ? tr("ความเข้มของเงา") : tr("ความชัดของเส้น")); Spacer(); Text(guide.pose ? poseDimming : opacity,format:.percent.precision(.fractionLength(0))).foregroundStyle(accent) }
            Slider(value:guide.pose ? $poseDimming : $opacity,in:0.1...(guide.pose ? 0.95 : 1),step:0.01).accessibilityLabel(tr("Guide opacity"))
        }
    }
    var controls:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:18) {
                HStack { Text(tr("Camera controls")).font(.title2.bold()); Spacer(); Button(tr("Done")) { panel = nil }.accessibilityIdentifier("Done") }
                if camera.minEV < camera.maxEV {
                    HStack { Label(tr("Exposure"),systemImage:"plusminus.circle"); Spacer()
                        Button(String(format:"%+.1f EV",effectiveEV)) { ev = 0; manualEV = false; meter(reading.light) }.foregroundStyle(accent).accessibilityHint(tr("Reset"))
                    }
                    Slider(value:Binding(get:{ effectiveEV },set:{ manualEV = true; assistedEV = 0; ev = $0 }),in:camera.minEV...camera.maxEV,step:0.1).accessibilityLabel(tr("Exposure"))
                }
                opacityRow
                Toggle(tr("กลับด้านไกด์"),isOn:$flip)
                Toggle(tr("แสดงคำแนะนำขณะถ่าย"),isOn:$tips)
                Button(tr("Reset controls")) { ev = 0; manualEV = false; assistedEV = 0; zoom = 1; opacity = 0.7; poseDimming = 0.78; flip = false; timer = 0; flash = 0; ratio = .standard; tips = false }.accessibilityIdentifier("Reset controls").foregroundStyle(accent)
            }.padding(24)
        }
    }
    var instructions:some View {
        ScrollView {
            LazyVStack(spacing:15) {
                Button { panel = nil; libraryPage = guide.pose ? 1 : 0; favoritesOnly = false; tab = .library } label:{
                    Label(tr("เปิด Guide Item ทั้งหมด"),systemImage:"square.grid.2x2").foregroundStyle(accent)
                }
                ForEach(availableGuides,id:\.self) { g in
                    Button { guide = g; panel = nil; tab = .camera } label:{
                        HStack(spacing:15) {
                            GuidePhoto(guide:g,flipped:flip).frame(width:78,height:56).clipShape(RoundedRectangle(cornerRadius:9))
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
