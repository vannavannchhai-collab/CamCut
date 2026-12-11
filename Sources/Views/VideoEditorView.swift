import SwiftUI
import AVKit
import PhotosUI

enum VideoToolTab: String, CaseIterable, Identifiable {
    case edit = "Edit"
    case speed = "Speed"
    case filters = "Filters"
    case adjust = "Adjust"
    case text = "Text"
    case ratio = "Ratio"

    var id: String { rawValue }
    var icon: String {
        switch self {
        case .edit: return "scissors"
        case .speed: return "gauge.with.dots.needle.67percent"
        case .filters: return "camera.filters"
        case .adjust: return "slider.horizontal.3"
        case .text: return "textformat"
        case .ratio: return "aspectratio"
        }
    }
}

struct VideoEditorView: View {
    @State var clips: [VideoClipItem]
    @State private var selectedClipIndex: Int = 0
    @State private var activeTab: VideoToolTab = .edit
    @State private var selectedPreset: FilterPreset = FilterPreset.allFreePresets[0]
    @State private var adjustments = ColorAdjustments()
    @State private var overlays: [OverlayItem] = []
    @State private var aspectRatio: AspectRatioPreset = .original
    @State private var exportResolution: ExportResolution = .fhd1080

    @State private var player: AVPlayer?
    @State private var isPlaying = false
    @State private var addClipItem: PhotosPickerItem?

    @State private var newTextInput = ""
    @State private var showTextSheet = false
    @State private var isExporting = false
    @State private var exportProgress: Double = 0
    @State private var statusAlert: String?

    private let stickerBank = ["🔥", "✨", "🎬", "❤️", "😂", "👑", "🇰🇭", "⚡️", "🎵", "💯"]

    var body: some View {
        VStack(spacing: 0) {
            previewCanvas
            playbackControls
            timelineStrip
            toolPanel
            bottomTabBar
        }
        .background(Color(red: 0.05, green: 0.05, blue: 0.07).ignoresSafeArea())
        .navigationTitle("Video Editor")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Menu {
                    ForEach(ExportResolution.allCases) { res in
                        Button("Export \(res.rawValue) (Free)") {
                            exportResolution = res
                            startExport()
                        }
                    }
                } label: {
                    Text("Export")
                        .font(.subheadline.bold())
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color(red: 0.0, green: 0.90, blue: 0.82))
                        .foregroundColor(.black)
                        .clipShape(Capsule())
                }
            }
        }
        .onAppear { setupPlayer() }
        .onDisappear { player?.pause() }
        .onChange(of: selectedClipIndex) { _ in setupPlayer() }
        .onChange(of: addClipItem) { newItem in
            guard let newItem else { return }
            appendClip(item: newItem)
        }
        .sheet(isPresented: $showTextSheet) {
            textCreatorSheet
        }
        .overlay {
            if isExporting {
                exportProgressOverlay
            }
        }
        .alert("CamCut", isPresented: .constant(statusAlert != nil)) {
            Button("OK") { statusAlert = nil }
        } message: {
            Text(statusAlert ?? "")
        }
    }

    private var previewCanvas: some View {
        GeometryReader { geo in
            ZStack {
                Color.black
                if let player {
                    VideoPlayer(player: player)
                        .aspectRatio(aspectRatio.ratio, contentMode: .fit)
                        .clipped()
                }
                ForEach($overlays) { $item in
                    Text(item.text)
                        .font(.system(size: item.fontSize, weight: .bold))
                        .foregroundColor(item.color)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(item.backgroundColor)
                        .cornerRadius(8)
                        .position(
                            x: item.normalizedPosition.x * geo.size.width,
                            y: item.normalizedPosition.y * geo.size.height
                        )
                        .gesture(
                            DragGesture()
                                .onChanged { value in
                                    item.normalizedPosition = CGPoint(
                                        x: min(0.95, max(0.05, value.location.x / geo.size.width)),
                                        y: min(0.95, max(0.05, value.location.y / geo.size.height))
                                    )
                                }
                        )
                }
            }
        }
        .frame(maxHeight: 280)
    }

    private var playbackControls: some View {
        HStack {
            Text("\(clips.count) Clip\(clips.count == 1 ? "" : "s") • \(String(format: "%.1fs", totalDuration))")
                .font(.caption)
                .foregroundColor(.gray)
            Spacer()
            Button {
                if isPlaying {
                    player?.pause()
                } else {
                    player?.play()
                }
                isPlaying.toggle()
            } label: {
                Image(systemName: isPlaying ? "pause.circle.fill" : "play.circle.fill")
                    .font(.system(size: 30))
                    .foregroundColor(.white)
            }
            Spacer()
            PhotosPicker(selection: $addClipItem, matching: .videos) {
                Label("Add Clip", systemImage: "plus.circle.fill")
                    .font(.caption.bold())
                    .foregroundColor(Color(red: 0.0, green: 0.90, blue: 0.82))
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Color(white: 0.09))
    }

    private var timelineStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Array(clips.enumerated()), id: \.element.id) { idx, clip in
                    Button {
                        selectedClipIndex = idx
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(clip.title)
                                .font(.caption2.bold())
                                .foregroundColor(.white)
                            Text("\(String(format: "%.1fs", clip.effectiveDuration)) • \(String(format: "%.2gx", clip.speed))")
                                .font(.system(size: 10))
                                .foregroundColor(.white.opacity(0.75))
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(idx == selectedClipIndex ? Color(red: 0.0, green: 0.72, blue: 0.68) : Color(white: 0.16))
                        .cornerRadius(10)
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .stroke(idx == selectedClipIndex ? Color.white : Color.clear, lineWidth: 1.5)
                        )
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
        .background(Color(white: 0.07))
    }

    @ViewBuilder
    private var toolPanel: some View {
        ScrollView {
            VStack(spacing: 12) {
                switch activeTab {
                case .edit:
                    editControls
                case .speed:
                    speedControls
                case .filters:
                    filterControls
                case .adjust:
                    adjustmentControls
                case .text:
                    textAndStickerControls
                case .ratio:
                    ratioControls
                }
            }
            .padding(14)
        }
        .frame(maxHeight: 200)
        .background(Color(white: 0.10))
    }

    private var editControls: some View {
        VStack(spacing: 10) {
            if clips.indices.contains(selectedClipIndex) {
                HStack {
                    Text("Trim Start: \(String(format: "%.1fs", clips[selectedClipIndex].trimStart))")
                        .font(.caption)
                    Slider(
                        value: $clips[selectedClipIndex].trimStart,
                        in: 0...max(0.1, clips[selectedClipIndex].trimEnd - 0.5)
                    )
                }
                HStack {
                    Text("Trim End: \(String(format: "%.1fs", clips[selectedClipIndex].trimEnd))")
                        .font(.caption)
                    Slider(
                        value: $clips[selectedClipIndex].trimEnd,
                        in: min(clips[selectedClipIndex].totalDuration, clips[selectedClipIndex].trimStart + 0.5)...clips[selectedClipIndex].totalDuration
                    )
                }
                HStack(spacing: 12) {
                    Button {
                        splitCurrentClip()
                    } label: {
                        Label("Split", systemImage: "scissors")
                            .font(.caption.bold())
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Color(white: 0.18))
                            .cornerRadius(8)
                    }
                    Button {
                        clips[selectedClipIndex].isMuted.toggle()
                    } label: {
                        Label(clips[selectedClipIndex].isMuted ? "Unmute" : "Mute", systemImage: clips[selectedClipIndex].isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                            .font(.caption.bold())
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Color(white: 0.18))
                            .cornerRadius(8)
                    }
                    if clips.count > 1 {
                        Button(role: .destructive) {
                            clips.remove(at: selectedClipIndex)
                            selectedClipIndex = max(0, selectedClipIndex - 1)
                        } label: {
                            Label("Delete", systemImage: "trash")
                                .font(.caption.bold())
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(Color.red.opacity(0.25))
                                .cornerRadius(8)
                        }
                    }
                }
            }
        }
    }

    private var speedControls: some View {
        VStack(spacing: 10) {
            if clips.indices.contains(selectedClipIndex) {
                Text("Clip Speed: \(String(format: "%.2gx", clips[selectedClipIndex].speed))")
                    .font(.subheadline.bold())
                Slider(value: $clips[selectedClipIndex].speed, in: 0.25...4.0, step: 0.25)
                HStack(spacing: 8) {
                    ForEach([0.5, 1.0, 1.5, 2.0, 3.0], id: \.self) { val in
                        Button("\(String(format: "%.2gx", val))") {
                            clips[selectedClipIndex].speed = val
                        }
                        .font(.caption.bold())
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(clips[selectedClipIndex].speed == val ? Color.cyan : Color(white: 0.18))
                        .foregroundColor(clips[selectedClipIndex].speed == val ? .black : .white)
                        .cornerRadius(8)
                    }
                }
            }
        }
    }

    private var filterControls: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(FilterPreset.allFreePresets) { preset in
                    Button {
                        selectedPreset = preset
                    } label: {
                        VStack(spacing: 6) {
                            RoundedRectangle(cornerRadius: 10)
                                .fill(selectedPreset.id == preset.id ? Color.cyan : Color(white: 0.20))
                                .frame(width: 58, height: 58)
                                .overlay(
                                    Image(systemName: "sparkles")
                                        .foregroundColor(selectedPreset.id == preset.id ? .black : .white)
                                )
                            Text(preset.name)
                                .font(.caption2)
                                .foregroundColor(.white)
                        }
                    }
                }
            }
        }
    }

    private var adjustmentControls: some View {
        VStack(spacing: 8) {
            sliderRow(label: "Brightness", value: $adjustments.brightness, range: -0.4...0.4)
            sliderRow(label: "Contrast", value: $adjustments.contrast, range: 0.5...1.6)
            sliderRow(label: "Saturation", value: $adjustments.saturation, range: 0.0...2.0)
            sliderRow(label: "Warmth", value: $adjustments.warmth, range: -1.0...1.0)
            sliderRow(label: "Vignette", value: $adjustments.vignette, range: 0.0...1.5)
        }
    }

    private func sliderRow(label: String, value: Binding<Double>, range: ClosedRange<Double>) -> some View {
        HStack {
            Text(label)
                .font(.caption)
                .frame(width: 75, alignment: .leading)
            Slider(value: value, in: range)
        }
    }

    private var textAndStickerControls: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Button {
                    showTextSheet = true
                } label: {
                    Label("Add Text", systemImage: "plus.bubble.fill")
                        .font(.caption.bold())
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color.cyan)
                        .foregroundColor(.black)
                        .cornerRadius(8)
                }
                if !overlays.isEmpty {
                    Button("Clear All") {
                        overlays.removeAll()
                    }
                    .font(.caption)
                    .foregroundColor(.red)
                }
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(stickerBank, id: \.self) { emoji in
                        Button(emoji) {
                            overlays.append(OverlayItem(text: emoji, isSticker: true, fontSize: 42))
                        }
                        .font(.title2)
                        .padding(6)
                        .background(Color(white: 0.18))
                        .cornerRadius(8)
                    }
                }
            }
        }
    }

    private var ratioControls: some View {
        HStack(spacing: 10) {
            ForEach(AspectRatioPreset.allCases) { ratio in
                Button(ratio.rawValue) {
                    aspectRatio = ratio
                }
                .font(.caption.bold())
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(aspectRatio == ratio ? Color.cyan : Color(white: 0.18))
                .foregroundColor(aspectRatio == ratio ? .black : .white)
                .cornerRadius(8)
            }
        }
    }

    private var bottomTabBar: some View {
        HStack {
            ForEach(VideoToolTab.allCases) { tab in
                Button {
                    activeTab = tab
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: tab.icon)
                            .font(.system(size: 16))
                        Text(tab.rawValue)
                            .font(.system(size: 10))
                    }
                    .frame(maxWidth: .infinity)
                    .foregroundColor(activeTab == tab ? Color(red: 0.0, green: 0.90, blue: 0.82) : .gray)
                }
            }
        }
        .padding(.vertical, 10)
        .background(Color(white: 0.06))
    }

    private var textCreatorSheet: some View {
        NavigationStack {
            Form {
                TextField("Enter overlay text...", text: $newTextInput)
                Button("Add to Canvas") {
                    if !newTextInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        overlays.append(OverlayItem(text: newTextInput, isSticker: false, color: .white, backgroundColor: .black.opacity(0.6)))
                        newTextInput = ""
                        showTextSheet = false
                    }
                }
            }
            .navigationTitle("Add Text")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { showTextSheet = false }
                }
            }
        }
        .presentationDetents([.medium])
    }

    private var exportProgressOverlay: some View {
        ZStack {
            Color.black.opacity(0.75).ignoresSafeArea()
            VStack(spacing: 14) {
                ProgressView(value: exportProgress)
                    .tint(Color(red: 0.0, green: 0.90, blue: 0.82))
                    .frame(width: 220)
                Text("Exporting \(exportResolution.rawValue)... \(Int(exportProgress * 100))%")
                    .font(.subheadline.bold())
                    .foregroundColor(.white)
                Text("100% Free • Zero Watermark")
                    .font(.caption)
                    .foregroundColor(.gray)
            }
            .padding(24)
            .background(Color(white: 0.14))
            .cornerRadius(16)
        }
    }

    private var totalDuration: Double {
        clips.reduce(0) { $0 + $1.effectiveDuration }
    }

    private func setupPlayer() {
        guard clips.indices.contains(selectedClipIndex) else { return }
        player?.pause()
        player = AVPlayer(url: clips[selectedClipIndex].url)
        isPlaying = false
    }

    private func splitCurrentClip() {
        guard clips.indices.contains(selectedClipIndex) else { return }
        let current = clips[selectedClipIndex]
        let mid = (current.trimStart + current.trimEnd) / 2.0
        guard mid - current.trimStart > 0.3, current.trimEnd - mid > 0.3 else { return }
        var firstHalf = current
        firstHalf.trimEnd = mid
        var secondHalf = VideoClipItem(
            url: current.url,
            title: "Clip \(clips.count + 1)",
            totalDuration: current.totalDuration,
            trimStart: mid,
            trimEnd: current.trimEnd,
            speed: current.speed,
            isMuted: current.isMuted
        )
        secondHalf.volume = current.volume
        clips[selectedClipIndex] = firstHalf
        clips.insert(secondHalf, at: selectedClipIndex + 1)
    }

    private func appendClip(item: PhotosPickerItem) {
        Task {
            if let movie = try? await item.loadTransferable(type: MovieTransferable.self) {
                let asset = AVURLAsset(url: movie.url)
                let duration = (try? await asset.load(.duration).seconds) ?? 3.0
                let newClip = VideoClipItem(
                    url: movie.url,
                    title: "Clip \(clips.count + 1)",
                    totalDuration: max(0.5, duration),
                    trimStart: 0,
                    trimEnd: max(0.5, duration)
                )
                await MainActor.run {
                    clips.append(newClip)
                    addClipItem = nil
                }
            }
        }
    }

    private func startExport() {
        isExporting = true
        exportProgress = 0
        Task {
            do {
                let url = try await VideoEngine.exportVideo(
                    clips: clips,
                    preset: selectedPreset,
                    adjustments: adjustments,
                    overlays: overlays,
                    aspectRatio: aspectRatio,
                    resolution: exportResolution
                ) { prog in
                    exportProgress = prog
                }
                try await VideoEngine.saveVideoToPhotos(url: url)
                await MainActor.run {
                    isExporting = false
                    statusAlert = "Saved \(exportResolution.rawValue) video to Photos (No Watermark)!"
                }
            } catch {
                await MainActor.run {
                    isExporting = false
                    statusAlert = "Export failed: \(error.localizedDescription)"
                }
            }
        }
    }
}
