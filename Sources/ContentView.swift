import SwiftUI
import PhotosUI
import AVKit

struct ContentView: View {
    @StateObject private var engine = VideoEngine()
    @State private var activeTab: EditorToolTab = .edit
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var newTextInput: String = ""
    @State private var selectedTextColorHex: UInt = 0xFFFFFF
    @State private var selectedCategory: StudioFeatureCategory = .all
    @State private var featureSearchText: String = ""
    @State private var showFeatureHubSheet: Bool = false

    private let stickerChoices = ["🔥", "✨", "🎬", "❤️", "🚀", "💎", "🎵", "⚡", "👑", "🌟"]
    private let textColorChoices: [(String, UInt)] = [
        ("ស", 0xFFFFFF),
        ("លឿង", 0xFFD60A),
        ("ខៀវ", 0x00F5D4),
        ("ក្រហម", 0xFF375F),
        ("បៃតង", 0x30D158)
    ]

    var body: some View {
        ZStack {
            Color(red: 0.05, green: 0.06, blue: 0.09)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                topBarView
                previewStageView
                statusBannerView
                toolWorkspaceView
                timelineSectionView
                bottomPrimaryTabsView
            }

            if engine.isExporting {
                exportOverlayView
            }
        }
        .preferredColorScheme(.dark)
        .onChange(of: selectedPhotoItem) { newItem in
            guard let item = newItem else { return }
            Task {
                if let movie = try? await item.loadTransferable(type: PickedVideoTransferable.self) {
                    engine.importVideo(from: movie.url)
                }
            }
        }

        .sheet(isPresented: $showFeatureHubSheet) {
            NavigationStack {
                VStack(spacing: 10) {
                    TextField("ស្វែងរកមុខងារក្នុងចំណោម \(StudioCatalog.allItems.count)+ មុខងារ...", text: $featureSearchText)
                        .font(.caption)
                        .padding(10)
                        .background(Color.white.opacity(0.1))
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .padding(.horizontal, 12)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(StudioFeatureCategory.allCases) { cat in
                                Button {
                                    selectedCategory = cat
                                } label: {
                                    Text(cat.rawValue)
                                        .font(.caption2.bold())
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .background(selectedCategory == cat ? Color.cyan : Color.white.opacity(0.08))
                                        .foregroundStyle(selectedCategory == cat ? .black : .white)
                                        .clipShape(Capsule())
                                }
                            }
                        }
                        .padding(.horizontal, 12)
                    }

                    let filtered: [StudioFeatureItem] = {
                        let byCat = selectedCategory == .all
                            ? StudioCatalog.allItems
                            : StudioCatalog.allItems.filter { $0.category == selectedCategory }
                        if featureSearchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            return byCat
                        }
                        return byCat.filter { $0.name.localizedCaseInsensitiveContains(featureSearchText) }
                    }()

                    List(filtered) { item in
                        Button {
                            engine.applyStudioFeature(item)
                            showFeatureHubSheet = false
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.name)
                                        .font(.caption.bold())
                                        .foregroundStyle(.white)
                                    Text(item.category.rawValue)
                                        .font(.system(size: 10))
                                        .foregroundStyle(.gray)
                                }
                                Spacer()
                                Text(item.badge)
                                    .font(.caption2.bold())
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(Color.cyan.opacity(0.2))
                                    .foregroundStyle(.cyan)
                                    .clipShape(Capsule())
                            }
                        }
                        .listRowBackground(Color.white.opacity(0.04))
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                }
                .background(Color(red: 0.06, green: 0.07, blue: 0.11).ignoresSafeArea())
                .navigationTitle("CamCut 1,000+ Studio Tools")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("បិទ") { showFeatureHubSheet = false }
                    }
                }
            }
            .preferredColorScheme(.dark)
        }

        .alert(engine.alertTitle, isPresented: $engine.showAlert) {
            Button("យល់ព្រម", role: .cancel) {}
        } message: {
            Text(engine.alertMessage)
        }
    }

    private var topBarView: some View {
        HStack(spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "film.stack.fill")
                    .foregroundStyle(.cyan)
                Text("CamCut")
                    .font(.headline.bold())
                    .foregroundStyle(.white)
                Text("PRO")
                    .font(.caption2.bold())
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.cyan.opacity(0.2))
                    .foregroundStyle(.cyan)
                    .clipShape(Capsule())
            }

            Spacer()

            PhotosPicker(selection: $selectedPhotoItem, matching: .videos) {
                Label("បន្ថែម", systemImage: "plus.circle.fill")
                    .font(.subheadline.bold())
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.white.opacity(0.12))
                    .foregroundStyle(.white)
                    .clipShape(Capsule())
            }


            Button {
                showFeatureHubSheet = true
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "square.grid.3x3.fill")
                    Text("1000+")
                }
                .font(.caption.bold())
                .lineLimit(1)
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(Color.purple.opacity(0.28))
                .foregroundStyle(.white)
                .clipShape(Capsule())
            }

            Button {
                engine.exportVideoToPhotos()
            } label: {
                Label("Export", systemImage: "square.and.arrow.up")
                    .font(.subheadline.bold())
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(LinearGradient(colors: [.cyan, .blue], startPoint: .leading, endPoint: .trailing))
                    .foregroundStyle(.black)
                    .clipShape(Capsule())
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color.black.opacity(0.5))
    }

    private var previewStageView: some View {
        VStack(spacing: 8) {
            GeometryReader { geo in
                let maxW = geo.size.width - 32
                let maxH = max(140, geo.size.height - 8)
                let targetRatio = engine.aspectRatio.ratio
                let frameSize: CGSize = {
                    if maxW / maxH > targetRatio {
                        let h = maxH
                        return CGSize(width: h * targetRatio, height: h)
                    } else {
                        let w = maxW
                        return CGSize(width: w, height: w / targetRatio)
                    }
                }()

                ZStack {
                    RoundedRectangle(cornerRadius: 16)
                        .fill(Color.black)
                        .overlay(
                            RoundedRectangle(cornerRadius: 16)
                                .stroke(Color.white.opacity(0.15), lineWidth: 1)
                        )

                    if let clip = engine.selectedClip, clip.assetURL != nil {
                        VideoPlayer(player: engine.player)
                            .disabled(true)
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                    } else {
                        VStack(spacing: 8) {
                            Image(systemName: "play.rectangle.on.rectangle.fill")
                                .font(.system(size: 36))
                                .foregroundStyle(.cyan.opacity(0.85))
                            Text(engine.selectedClip?.title ?? "CamCut Preview")
                                .font(.subheadline.bold())
                                .foregroundStyle(.white)
                            Text("Ratio \(engine.aspectRatio.rawValue) • Filter: \(engine.selectedFilter.rawValue)")
                                .font(.caption)
                                .foregroundStyle(.gray)
                        }
                    }

                    ForEach(engine.stickerOverlays) { sticker in
                        Text(sticker.symbol)
                            .font(.system(size: 36 * sticker.scale))
                            .offset(x: sticker.offsetX, y: sticker.offsetY)
                    }

                    ForEach(engine.textOverlays) { item in
                        Text(item.text)
                            .font(.system(size: item.fontSize, weight: .bold))
                            .foregroundStyle(Color(hex: item.colorHex))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Color.black.opacity(0.45))
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                            .offset(x: item.offsetX, y: item.offsetY)
                    }
                }
                .frame(width: frameSize.width, height: frameSize.height)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(height: 225)

            HStack(spacing: 14) {
                Button {
                    engine.togglePlayback()
                } label: {
                    Image(systemName: engine.isPlaying ? "pause.fill" : "play.fill")
                        .font(.title3)
                        .foregroundStyle(.white)
                }

                Text(formatSeconds(engine.currentTime))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.cyan)

                Slider(
                    value: Binding(
                        get: { engine.currentTime },
                        set: { engine.seek(to: $0) }
                    ),
                    in: 0...max(0.1, engine.totalDuration)
                )
                .tint(.cyan)

                Text(formatSeconds(engine.totalDuration))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.gray)
            }
            .padding(.horizontal, 16)
        }
    }

    private var statusBannerView: some View {
        HStack {
            Image(systemName: "sparkles")
                .foregroundStyle(.cyan)
                .font(.caption)
            Text(engine.statusMessage)
                .font(.caption)
                .foregroundStyle(.white.opacity(0.85))
                .lineLimit(1)
            Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 5)
        .background(Color.white.opacity(0.04))
    }

    private var toolWorkspaceView: some View {
        Group {
            switch activeTab {
            case .edit:
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        actionChip(title: "Split", icon: "scissors") { engine.splitSelectedClip() }
                        actionChip(title: "Trim -0.5s", icon: "backward.end") { engine.trimSelectedClipStart(delta: 0.5) }
                        actionChip(title: "End -0.5s", icon: "forward.end") { engine.trimSelectedClipEnd(delta: -0.5) }
                        actionChip(title: "Speed 1.5x", icon: "gauge.with.dots.needle.67percent") { engine.updateSelectedClipSpeed(1.5) }
                        actionChip(title: "Speed 1.0x", icon: "speedometer") { engine.updateSelectedClipSpeed(1.0) }
                        actionChip(title: "Speed 2.0x", icon: "hare.fill") { engine.updateSelectedClipSpeed(2.0) }
                        actionChip(title: "Move <", icon: "chevron.left.circle") { engine.moveSelectedClipLeft() }
                        actionChip(title: "Move >", icon: "chevron.right.circle") { engine.moveSelectedClipRight() }
                        actionChip(title: "Duplicate", icon: "plus.square.on.square") { engine.duplicateSelectedClip() }
                        actionChip(title: "Delete", icon: "trash", tint: .red) { engine.deleteSelectedClip() }
                    }
                    .padding(.horizontal, 14)
                }
                .frame(height: 62)

            case .text:
                HStack(spacing: 8) {
                    TextField("វាយអត្ថបទបញ្ចូលវីដេអូ...", text: $newTextInput)
                        .textFieldStyle(.roundedBorder)
                        .foregroundStyle(.black)

                    ForEach(textColorChoices, id: \.1) { _, hex in
                        Circle()
                            .fill(Color(hex: hex))
                            .frame(width: 22, height: 22)
                            .overlay(
                                Circle().stroke(selectedTextColorHex == hex ? Color.cyan : Color.clear, lineWidth: 2)
                            )
                            .onTapGesture { selectedTextColorHex = hex }
                    }

                    Button("បន្ថែម") {
                        engine.addTextOverlay(text: newTextInput, colorHex: selectedTextColorHex)
                        newTextInput = ""
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.cyan)
                    .foregroundStyle(.black)
                }
                .padding(.horizontal, 14)
                .frame(height: 62)

            case .sticker:
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(stickerChoices, id: \.self) { emoji in
                            Button {
                                engine.addStickerOverlay(emoji)
                            } label: {
                                Text(emoji)
                                    .font(.title2)
                                    .frame(width: 44, height: 44)
                                    .background(Color.white.opacity(0.08))
                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                }
                .frame(height: 62)

            case .filter:
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(VideoFilterPreset.allCases) { preset in
                            Button {
                                engine.selectedFilter = preset
                                engine.statusMessage = "បានជ្រើសរើស Filter: \(preset.rawValue)"
                            } label: {
                                Text(preset.rawValue)
                                    .font(.caption.bold())
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(engine.selectedFilter == preset ? Color.cyan : Color.white.opacity(0.08))
                                    .foregroundStyle(engine.selectedFilter == preset ? .black : .white)
                                    .clipShape(Capsule())
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                }
                .frame(height: 62)

            case .adjust:
                HStack(spacing: 12) {
                    VStack(spacing: 2) {
                        Text("Bright").font(.caption2).foregroundStyle(.gray)
                        Slider(value: $engine.colorGrade.brightness, in: -0.4...0.4).tint(.cyan)
                    }
                    VStack(spacing: 2) {
                        Text("Contrast").font(.caption2).foregroundStyle(.gray)
                        Slider(value: $engine.colorGrade.contrast, in: 0.6...1.4).tint(.cyan)
                    }
                    Button("Reset") {
                        engine.colorGrade.reset()
                    }
                    .font(.caption.bold())
                }
                .padding(.horizontal, 14)
                .frame(height: 62)

            case .ratio:
                HStack(spacing: 10) {
                    ForEach(AspectRatioPreset.allCases) { preset in
                        Button {
                            engine.aspectRatio = preset
                            engine.statusMessage = "សមាមាត្រវីដេអូ: \(preset.rawValue)"
                        } label: {
                            Text(preset.rawValue)
                                .font(.subheadline.bold())
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(engine.aspectRatio == preset ? Color.cyan : Color.white.opacity(0.08))
                                .foregroundStyle(engine.aspectRatio == preset ? .black : .white)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                    }
                }
                .padding(.horizontal, 14)
                .frame(height: 62)
            }
        }
        .background(Color.white.opacity(0.03))
    }

    private var timelineSectionView: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("TIMELINE TRACKS")
                    .font(.caption2.bold())
                    .foregroundStyle(.gray)
                Spacer()
                Text("\(engine.clips.count) Clips")
                    .font(.caption2)
                    .foregroundStyle(.cyan)
            }
            .padding(.horizontal, 14)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(engine.clips) { clip in
                        let isSelected = (engine.selectedClip?.id == clip.id)
                        let width = max(84, CGFloat(clip.effectiveDuration) * 14)

                        VStack(alignment: .leading, spacing: 4) {
                            Text(clip.title)
                                .font(.caption.bold())
                                .lineLimit(1)
                                .foregroundStyle(.white)
                            Text("\(String(format: "%.1fs", clip.effectiveDuration)) • \(String(format: "%.1fx", clip.speed))")
                                .font(.caption2)
                                .foregroundStyle(.white.opacity(0.75))
                        }
                        .padding(10)
                        .frame(width: width, height: 64, alignment: .leading)
                        .background(clip.accentColor.opacity(isSelected ? 0.45 : 0.2))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .stroke(isSelected ? Color.cyan : Color.white.opacity(0.12), lineWidth: isSelected ? 2 : 1)
                        )
                        .onTapGesture {
                            engine.selectClip(clip)
                        }
                    }
                }
                .padding(.horizontal, 14)
            }
            .frame(height: 74)
        }
        .padding(.vertical, 6)
    }

    private var bottomPrimaryTabsView: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(EditorToolTab.allCases) { tab in
                    let isSelected = (activeTab == tab)
                    Button {
                        activeTab = tab
                    } label: {
                        VStack(spacing: 4) {
                            Image(systemName: tab.icon)
                                .font(.system(size: 16))
                            Text(tab.rawValue.components(separatedBy: " ").first ?? tab.rawValue)
                                .font(.caption2.bold())
                        }
                        .frame(width: 68, height: 52)
                        .background(isSelected ? Color.cyan.opacity(0.18) : Color.clear)
                        .foregroundStyle(isSelected ? .cyan : .gray)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
        }
        .background(Color.black.opacity(0.65))
    }

    private var exportOverlayView: some View {
        ZStack {
            Color.black.opacity(0.75).ignoresSafeArea()
            VStack(spacing: 14) {
                ProgressView(value: engine.exportProgress)
                    .tint(.cyan)
                    .frame(width: 220)
                Text("កំពុង Render & Export វីដេអូ...")
                    .font(.headline)
                    .foregroundStyle(.white)
                Text("\(Int(engine.exportProgress * 100))%")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.cyan)
            }
            .padding(24)
            .background(Color(red: 0.1, green: 0.12, blue: 0.16))
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
    }

    private func actionChip(title: String, icon: String, tint: Color = .white, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 15))
                Text(title)
                    .font(.caption2.bold())
                    .lineLimit(1)
            }
            .padding(.horizontal, 10)
            .frame(height: 50)
            .background(Color.white.opacity(0.08))
            .foregroundStyle(tint)
            .clipShape(RoundedRectangle(cornerRadius: 10))
        }
    }

    private func formatSeconds(_ sec: Double) -> String {
        let clamped = max(0, sec)
        let mins = Int(clamped) / 60
        let secs = Int(clamped) % 60
        let tenths = Int((clamped - floor(clamped)) * 10)
        return String(format: "%02d:%02d.%d", mins, secs, tenths)
    }
}

extension Color {
    init(hex: UInt, alpha: Double = 1.0) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: alpha
        )
    }
}

struct PickedVideoTransferable: Transferable {
    let url: URL
    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { movie in
            SentTransferredFile(movie.url)
        } importing: { received in
            let dest = FileManager.default.temporaryDirectory
                .appendingPathComponent("CamCut_Import_\(UUID().uuidString).mp4")
            if FileManager.default.fileExists(atPath: dest.path) {
                try? FileManager.default.removeItem(at: dest)
            }
            try FileManager.default.copyItem(at: received.file, to: dest)
            return Self(url: dest)
        }
    }
}
