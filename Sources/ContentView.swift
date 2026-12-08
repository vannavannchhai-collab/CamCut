import SwiftUI
import PhotosUI
import AVKit

struct MovieTransferable: Transferable {
    let url: URL
    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { movie in
            SentTransferredFile(movie.url)
        } importing: { received in
            let copy = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).mp4")
            try FileManager.default.copyItem(at: received.file, to: copy)
            return Self(url: copy)
        }
    }
}

struct ContentView: View {
    @StateObject private var engine = VideoEngine()
    @State private var selectedItems: [PhotosPickerItem] = []
    @State private var selectedClipIndex: Int = 0
    @State private var activeTab: String = "កាត់ត"
    @State private var showAudioPicker = false
    @State private var showExportSheet = false

    let tabs = ["កាត់ត", "សំឡេង", "អក្សរ", "ស្ទីគ័រ", "Filter", "កែពណ៌", "ខ្នាត", "បែបផែន"]
    let stickers = ["", "🔥", "❤️", "😂", "🇰🇭", "✨", "🚀", "🎬", "👑", "💯"]

    var body: some View {
        GeometryReader { geo in
            let totalHeight = geo.size.height
            let totalWidth = geo.size.width
            let isCompact = totalHeight < 700

            VStack(spacing: 0) {
                // Top Bar
                HStack(spacing: 8) {
                    Text("CamCut")
                        .font(isCompact ? .headline.bold() : .title2.bold())
                        .foregroundStyle(LinearGradient(colors: [.cyan, .mint], startPoint: .leading, endPoint: .trailing))
                    Text("PRO FREE")
                        .font(.system(size: 9, weight: .bold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(Color.cyan.opacity(0.2))
                        .foregroundColor(.cyan)
                        .cornerRadius(4)

                    Spacer()

                    Button {
                        showExportSheet = true
                    } label: {
                        HStack(spacing: 4) {
                            Text("\(engine.exportResolution.rawValue)")
                            Image(systemName: "chevron.down")
                        }
                        .font(.caption2.bold())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                        .background(Color(white: 0.2))
                        .foregroundColor(.white)
                        .cornerRadius(6)
                    }

                    Button {
                        Task { await engine.exportFinalVideo() }
                    } label: {
                        Text(engine.isExporting ? "កំពុង Export..." : "Export")
                            .font(.caption.bold())
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(engine.clips.isEmpty ? Color.gray.opacity(0.4) : Color.cyan)
                            .foregroundColor(engine.clips.isEmpty ? .white : .black)
                            .cornerRadius(8)
                    }
                    .disabled(engine.isExporting || engine.clips.isEmpty)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, isCompact ? 8 : 10)
                .background(Color(white: 0.1))

                // Preview Canvas
                ZStack {
                    Color.black
                    if let firstURL = engine.clips.indices.contains(selectedClipIndex) ? engine.clips[selectedClipIndex].url : engine.clips.first?.url {
                        VideoPlayer(player: AVPlayer(url: firstURL))
                            .scaleEffect(x: (engine.clips.indices.contains(selectedClipIndex) && engine.clips[selectedClipIndex].isMirrored) ? -1 : 1, y: 1)
                            .brightness(engine.colorAdjust.brightness)
                            .contrast(engine.colorAdjust.contrast)
                            .saturation(engine.colorAdjust.saturation)
                            .overlay(
                                VStack {
                                    if !engine.textOverlay.sticker.isEmpty {
                                        Text(engine.textOverlay.sticker)
                                            .font(.system(size: 46))
                                    }
                                    if !engine.textOverlay.text.isEmpty {
                                        Text(engine.textOverlay.text)
                                            .font(.system(size: max(18, totalWidth * 0.052), weight: .bold))
                                            .foregroundColor(engine.textOverlay.color)
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 4)
                                            .background(engine.textOverlay.hasBackground ? engine.textOverlay.bgColor.opacity(0.8) : Color.clear)
                                            .cornerRadius(8)
                                            .shadow(color: .black.opacity(0.8), radius: 3)
                                    }
                                }
                            )
                    } else {
                        PhotosPicker(selection: $selectedItems, matching: .videos) {
                            VStack(spacing: 10) {
                                Image(systemName: "plus.circle.fill")
                                    .font(.system(size: isCompact ? 38 : 48))
                                    .foregroundColor(.cyan)
                                Text("បង្កើតគម្រោងថ្មី (+ New Project)")
                                    .font(isCompact ? .subheadline.bold() : .headline)
                                    .foregroundColor(.white)
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(Color(white: 0.14))
                            .cornerRadius(14)
                            .padding(isCompact ? 16 : 24)
                        }
                    }
                }
                .frame(height: totalHeight * 0.34)

                // Status Bar
                Text(engine.statusMessage)
                    .font(.caption2)
                    .foregroundColor(.mint)
                    .lineLimit(1)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .frame(maxWidth: .infinity)
                    .background(Color(white: 0.06))

                // Multi-Track Timeline
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Timeline (\(engine.clips.count) ឈុត)")
                            .font(.caption2.bold())
                            .foregroundColor(.gray)
                        Spacer()
                        PhotosPicker(selection: $selectedItems, matching: .videos) {
                            Label("បន្ថែមវីដេអូ", systemImage: "plus.circle.fill")
                                .font(.caption2.bold())
                                .foregroundColor(.cyan)
                        }
                    }
                    .padding(.horizontal, 14)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(Array(engine.clips.enumerated()), id: \.element.id) { index, clip in
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("ឈុតទី \(index + 1)")
                                        .font(.caption2.bold())
                                    Text("\(String(format: "%.1f", clip.endTime - clip.startTime))s • \(String(format: "%.1fx", clip.speed))")
                                        .font(.system(size: 10))
                                        .foregroundColor(.gray)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 7)
                                .frame(width: max(95, totalWidth * 0.27), height: isCompact ? 44 : 50)
                                .background(selectedClipIndex == index ? Color.cyan.opacity(0.3) : Color(white: 0.18))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8)
                                        .stroke(selectedClipIndex == index ? Color.cyan : Color.clear, lineWidth: 1.5)
                                )
                                .cornerRadius(8)
                                .onTapGesture { selectedClipIndex = index }
                            }
                        }
                        .padding(.horizontal, 14)
                    }
                }
                .padding(.vertical, 7)
                .background(Color(white: 0.08))

                // Tool Panel
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 12) {
                        if activeTab == "កាត់ត" && engine.clips.indices.contains(selectedClipIndex) {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("ចាប់ផ្តើម: \(String(format: "%.1f", engine.clips[selectedClipIndex].startTime))s | បញ្ចប់: \(String(format: "%.1f", engine.clips[selectedClipIndex].endTime))s")
                                    .font(.caption)
                                Slider(value: $engine.clips[selectedClipIndex].startTime, in: 0...max(engine.clips[selectedClipIndex].endTime - 0.5, 0.5)).tint(.cyan)
                                Slider(value: $engine.clips[selectedClipIndex].endTime, in: (engine.clips[selectedClipIndex].startTime + 0.5)...max(engine.clips[selectedClipIndex].endTime + 30, 10)).tint(.cyan)
                                
                                Text("ល្បឿន (Speed): \(String(format: "%.2fx", engine.clips[selectedClipIndex].speed))")
                                    .font(.caption)
                                Slider(value: $engine.clips[selectedClipIndex].speed, in: 0.25...4.0, step: 0.25).tint(.mint)

                                HStack(spacing: 8) {
                                    Button("✂️ Split") {
                                        let mid = (engine.clips[selectedClipIndex].startTime + engine.clips[selectedClipIndex].endTime) / 2
                                        engine.splitClip(at: selectedClipIndex, splitPoint: mid)
                                    }.buttonStyle(.bordered).tint(.cyan)

                                    Button("📋 Copy") {
                                        engine.duplicateClip(at: selectedClipIndex)
                                    }.buttonStyle(.bordered).tint(.mint)

                                    Button("⬅️ រំកិល") {
                                        engine.moveClipLeft(at: selectedClipIndex)
                                        if selectedClipIndex > 0 { selectedClipIndex -= 1 }
                                    }.buttonStyle(.bordered)

                                    Button("🗑️ លុប", role: .destructive) {
                                        engine.clips.remove(at: selectedClipIndex)
                                        selectedClipIndex = 0
                                    }.buttonStyle(.bordered)
                                }
                                .font(.caption2.bold())
                            }
                        } else if activeTab == "សំឡេង" {
                            VStack(spacing: 10) {
                                if engine.clips.indices.contains(selectedClipIndex) {
                                    Text("សំឡេងវីដេអូដើម: \(Int(engine.clips[selectedClipIndex].volume * 100))%")
                                        .font(.caption)
                                    Slider(value: $engine.clips[selectedClipIndex].volume, in: 0...2.0).tint(.cyan)
                                }
                                HStack(spacing: 10) {
                                    Button {
                                        showAudioPicker = true
                                    } label: {
                                        Label("ដាក់ភ្លេង BGM", systemImage: "music.note")
                                            .font(.caption.bold())
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 8)
                                    }
                                    .buttonStyle(.borderedProminent).tint(.cyan).foregroundColor(.black)

                                    Button {
                                        engine.toggleVoiceRecording()
                                    } label: {
                                        Label(engine.isRecordingVoice ? "ឈប់ថតសំឡេង" : "🎙️ ថតសំឡេង", systemImage: "mic.fill")
                                            .font(.caption.bold())
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 8)
                                    }
                                    .buttonStyle(.borderedProminent).tint(engine.isRecordingVoice ? .red : .mint).foregroundColor(.black)
                                }
                                if let audio = engine.audioURL {
                                    Text("ភ្លេង BGM: \(audio.lastPathComponent)").font(.caption2).foregroundColor(.mint)
                                }
                            }
                        } else if activeTab == "អក្សរ" {
                            VStack(spacing: 8) {
                                TextField("វាយអក្សរដាក់លើវីដេអូ...", text: $engine.textOverlay.text)
                                    .textFieldStyle(.roundedBorder)
                                HStack {
                                    ColorPicker("ពណ៌អក្សរ", selection: $engine.textOverlay.color).font(.caption)
                                    Toggle("ផ្ទៃខាងក្រោយ", isOn: $engine.textOverlay.hasBackground).font(.caption)
                                }
                                if engine.textOverlay.hasBackground {
                                    ColorPicker("ពណ៌ផ្ទៃខាងក្រោយ", selection: $engine.textOverlay.bgColor).font(.caption)
                                }
                                Slider(value: $engine.textOverlay.positionY, in: 0.1...0.9).tint(.cyan)
                            }
                        } else if activeTab == "ស្ទីគ័រ" {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 12) {
                                    ForEach(stickers, id: \.self) { item in
                                        Button {
                                            engine.textOverlay.sticker = item
                                        } label: {
                                            Text(item.isEmpty ? "គ្មាន" : item)
                                                .font(item.isEmpty ? .caption : .title)
                                                .padding(10)
                                                .background(engine.textOverlay.sticker == item ? Color.cyan.opacity(0.3) : Color(white: 0.2))
                                                .cornerRadius(10)
                                        }
                                    }
                                }
                            }
                        } else if activeTab == "Filter" {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(VideoFilterOption.allCases) { filter in
                                        Button {
                                            engine.selectedFilter = filter
                                        } label: {
                                            Text(filter.rawValue)
                                                .font(.caption.bold())
                                                .padding(.horizontal, 12)
                                                .padding(.vertical, 8)
                                                .background(engine.selectedFilter == filter ? Color.cyan : Color(white: 0.2))
                                                .foregroundColor(engine.selectedFilter == filter ? .black : .white)
                                                .cornerRadius(8)
                                        }
                                    }
                                }
                            }
                        } else if activeTab == "កែពណ៌" {
                            VStack(spacing: 8) {
                                Text("ពន្លឺ (Brightness): \(String(format: "%.2f", engine.colorAdjust.brightness))").font(.caption2)
                                Slider(value: $engine.colorAdjust.brightness, in: -0.4...0.4).tint(.cyan)
                                Text("កម្រិតច្បាស់ (Contrast): \(String(format: "%.2f", engine.colorAdjust.contrast))").font(.caption2)
                                Slider(value: $engine.colorAdjust.contrast, in: 0.5...1.5).tint(.cyan)
                                Text("ពណ៌ដិត (Saturation): \(String(format: "%.2f", engine.colorAdjust.saturation))").font(.caption2)
                                Slider(value: $engine.colorAdjust.saturation, in: 0.0...2.0).tint(.cyan)
                            }
                        } else if activeTab == "ខ្នាត" {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(AspectRatioOption.allCases) { ratio in
                                        Button {
                                            engine.selectedRatio = ratio
                                        } label: {
                                            Text(ratio.rawValue)
                                                .font(.caption.bold())
                                                .padding(.horizontal, 12)
                                                .padding(.vertical, 8)
                                                .background(engine.selectedRatio == ratio ? Color.cyan : Color(white: 0.2))
                                                .foregroundColor(engine.selectedRatio == ratio ? .black : .white)
                                                .cornerRadius(8)
                                        }
                                    }
                                }
                            }
                        } else if activeTab == "បែបផែន" {
                            VStack(spacing: 10) {
                                if engine.clips.indices.contains(selectedClipIndex) {
                                    Toggle("ត្រឡប់វីដេអូឆ្វេង-ស្តាំ (Mirror)", isOn: $engine.clips[selectedClipIndex].isMirrored)
                                        .font(.caption)
                                }
                                Toggle("ចលនាប្តូរឈុត (Smooth Transition)", isOn: $engine.enableFadeTransition)
                                    .font(.caption)
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                }
                .frame(maxHeight: .infinity)

                // Scrollable Bottom Toolbar
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 16) {
                        ForEach(tabs, id: \.self) { tab in
                            Button {
                                activeTab = tab
                            } label: {
                                VStack(spacing: 4) {
                                    Image(systemName: iconForTab(tab))
                                        .font(.system(size: isCompact ? 16 : 18))
                                    Text(tab)
                                        .font(.system(size: 10, weight: .medium))
                                }
                                .frame(minWidth: 52)
                                .padding(.vertical, isCompact ? 8 : 10)
                                .foregroundColor(activeTab == tab ? .cyan : .gray)
                            }
                        }
                    }
                    .padding(.horizontal, 12)
                }
                .background(Color(white: 0.1))
            }
            .frame(width: totalWidth, height: totalHeight)
            .background(Color.black.ignoresSafeArea())
        }
        .sheet(isPresented: $showExportSheet) {
            VStack(spacing: 16) {
                Text("កំណត់គុណភាព Export (Free 100%)")
                    .font(.headline)
                Picker("កម្រិតច្បាស់", selection: $engine.exportResolution) {
                    ForEach(ExportResolution.allCases) { res in
                        Text(res.rawValue).tag(res)
                    }
                }.pickerStyle(.segmented)
                Picker("Frame Rate", selection: $engine.exportFPS) {
                    Text("24 FPS").tag(Int32(24))
                    Text("30 FPS").tag(Int32(30))
                    Text("60 FPS").tag(Int32(60))
                }.pickerStyle(.segmented)
                Button("រួចរាល់") { showExportSheet = false }
                    .buttonStyle(.borderedProminent).tint(.cyan).foregroundColor(.black)
            }
            .padding()
            .presentationDetents([.height(250)])
        }
        .onChange(of: selectedItems) { newItems in
            Task {
                for item in newItems {
                    if let movie = try? await item.loadTransferable(type: MovieTransferable.self) {
                        await engine.addVideo(url: movie.url)
                    }
                }
                selectedItems.removeAll()
            }
        }
        .fileImporter(isPresented: $showAudioPicker, allowedContentTypes: [.audio]) { result in
            if case .success(let url) = result {
                engine.audioURL = url
                engine.statusMessage = "បានបន្ថែមភ្លេង៖ \(url.lastPathComponent)"
            }
        }
    }

    func iconForTab(_ tab: String) -> String {
        switch tab {
        case "កាត់ត": return "scissors"
        case "សំឡេង": return "waveform"
        case "អក្សរ": return "textformat"
        case "ស្ទីគ័រ": return "face.smiling"
        case "Filter": return "camera.filters"
        case "កែពណ៌": return "slider.horizontal.3"
        case "ខ្នាត": return "aspectratio"
        case "បែបផែន": return "sparkles"
        default: return "square.grid.2x2"
        }
    }
}
