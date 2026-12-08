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

    let tabs = ["កាត់ត", "ល្បឿន", "អក្សរ", "Filter", "ខ្នាត (Ratio)", "ភ្លេង"]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("CamCut")
                    .font(.title2.bold())
                    .foregroundStyle(LinearGradient(colors: [.cyan, .mint], startPoint: .leading, endPoint: .trailing))
                Text("PRO FREE")
                    .font(.caption2.bold())
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.cyan.opacity(0.2))
                    .foregroundColor(.cyan)
                    .cornerRadius(4)
                Spacer()
                Button {
                    Task { await engine.exportFinalVideo() }
                } label: {
                    Text(engine.isExporting ? "កំពុង Export..." : "Export 1080P")
                        .font(.subheadline.bold())
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Color.cyan)
                        .foregroundColor(.black)
                        .cornerRadius(8)
                }
                .disabled(engine.isExporting || engine.clips.isEmpty)
            }
            .padding()
            .background(Color(white: 0.1))

            ZStack {
                Color.black
                if let firstURL = engine.clips.indices.contains(selectedClipIndex) ? engine.clips[selectedClipIndex].url : engine.clips.first?.url {
                    VideoPlayer(player: AVPlayer(url: firstURL))
                        .overlay(
                            Text(engine.textOverlay.text)
                                .font(.system(size: 24, weight: .bold))
                                .foregroundColor(engine.textOverlay.color)
                                .shadow(radius: 4)
                        )
                } else {
                    PhotosPicker(selection: $selectedItems, matching: .videos) {
                        VStack(spacing: 12) {
                            Image(systemName: "plus.circle.fill")
                                .font(.system(size: 50))
                                .foregroundColor(.cyan)
                            Text("បង្កើតគម្រោងថ្មី (+ New Project)")
                                .font(.headline)
                                .foregroundColor(.white)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color(white: 0.14))
                        .cornerRadius(16)
                        .padding(30)
                    }
                }
            }
            .frame(height: 300)

            Text(engine.statusMessage)
                .font(.caption)
                .foregroundColor(.mint)
                .padding(.vertical, 6)

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Timeline (\(engine.clips.count) Clips)")
                        .font(.caption.bold())
                        .foregroundColor(.gray)
                    Spacer()
                    PhotosPicker(selection: $selectedItems, matching: .videos) {
                        Label("បន្ថែមវីដេអូ", systemImage: "plus")
                            .font(.caption.bold())
                            .foregroundColor(.cyan)
                    }
                }
                .padding(.horizontal)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Array(engine.clips.enumerated()), id: \.element.id) { index, clip in
                            VStack(alignment: .leading) {
                                Text("ឈុតទី \(index + 1)")
                                    .font(.caption.bold())
                                Text("\(String(format: "%.1f", clip.endTime - clip.startTime))s • \(String(format: "%.1fx", clip.speed))")
                                    .font(.caption2)
                                    .foregroundColor(.gray)
                            }
                            .padding(10)
                            .frame(width: 110, height: 55)
                            .background(selectedClipIndex == index ? Color.cyan.opacity(0.3) : Color(white: 0.18))
                            .overlay(
                                RoundedRectangle(cornerRadius: 8)
                                    .stroke(selectedClipIndex == index ? Color.cyan : Color.clear, lineWidth: 2)
                            )
                            .cornerRadius(8)
                            .onTapGesture { selectedClipIndex = index }
                        }
                    }
                    .padding(.horizontal)
                }
            }
            .padding(.vertical, 8)
            .background(Color(white: 0.08))

            ScrollView {
                VStack(spacing: 14) {
                    if engine.clips.indices.contains(selectedClipIndex) {
                        if activeTab == "កាត់ត" {
                            VStack(alignment: .leading) {
                                Text("ចាប់ផ្តើម: \(String(format: "%.1f", engine.clips[selectedClipIndex].startTime))s")
                                Slider(value: $engine.clips[selectedClipIndex].startTime, in: 0...max(engine.clips[selectedClipIndex].endTime - 0.5, 0.5))
                                
                                Text("បញ្ចប់: \(String(format: "%.1f", engine.clips[selectedClipIndex].endTime))s")
                                Slider(value: $engine.clips[selectedClipIndex].endTime, in: (engine.clips[selectedClipIndex].startTime + 0.5)...max(engine.clips[selectedClipIndex].endTime + 30, 10))
                                
                                HStack {
                                    Button("Split (កាត់ពាក់កណ្តាល)") {
                                        let mid = (engine.clips[selectedClipIndex].startTime + engine.clips[selectedClipIndex].endTime) / 2
                                        engine.splitClip(at: selectedClipIndex, splitPoint: mid)
                                    }
                                    .buttonStyle(.bordered)
                                    
                                    Button("លុបឈុតនេះ", role: .destructive) {
                                        engine.clips.remove(at: selectedClipIndex)
                                        selectedClipIndex = 0
                                    }
                                    .buttonStyle(.bordered)
                                }
                            }
                        } else if activeTab == "ល្បឿន" {
                            VStack {
                                Text("ល្បឿនវីដេអូ: \(String(format: "%.2fx", engine.clips[selectedClipIndex].speed))")
                                Slider(value: $engine.clips[selectedClipIndex].speed, in: 0.25...4.0, step: 0.25)
                            }
                        }
                    }

                    if activeTab == "អក្សរ" {
                        VStack(spacing: 10) {
                            TextField("វាយអក្សរដាក់លើវីដេអូ...", text: $engine.textOverlay.text)
                                .textFieldStyle(.roundedBorder)
                            ColorPicker("ពណ៌អក្សរ", selection: $engine.textOverlay.color)
                            Slider(value: $engine.textOverlay.positionY, in: 0.1...0.9) {
                                Text("ទីតាំងលើ-ក្រោម")
                            }
                        }
                    } else if activeTab == "Filter" {
                        Picker("Filter ពណ៌", selection: $engine.selectedFilter) {
                            ForEach(VideoFilterOption.allCases) { filter in
                                Text(filter.rawValue).tag(filter)
                            }
                        }
                        .pickerStyle(.segmented)
                    } else if activeTab == "ខ្នាត (Ratio)" {
                        Picker("ខ្នាតវីដេអូ", selection: $engine.selectedRatio) {
                            ForEach(AspectRatioOption.allCases) { ratio in
                                Text(ratio.rawValue).tag(ratio)
                            }
                        }
                        .pickerStyle(.segmented)
                    } else if activeTab == "ភ្លេង" {
                        Button("ជ្រើសរើសឯកសារភ្លេង (MP3/M4A)") {
                            showAudioPicker = true
                        }
                        .buttonStyle(.borderedProminent)
                        if let audio = engine.audioURL {
                            Text("ភ្លេងបានភ្ជាប់៖ \(audio.lastPathComponent)")
                                .font(.caption)
                        }
                    }
                }
                .padding()
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 20) {
                    ForEach(tabs, id: \.self) { tab in
                        Button {
                            activeTab = tab
                        } label: {
                            VStack(spacing: 4) {
                                Image(systemName: iconForTab(tab))
                                    .font(.title3)
                                Text(tab)
                                    .font(.caption2)
                            }
                            .foregroundColor(activeTab == tab ? .cyan : .gray)
                        }
                    }
                }
                .padding(.horizontal)
                .padding(.vertical, 10)
            }
            .background(Color(white: 0.1))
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
        case "ល្បឿន": return "speedometer"
        case "អក្សរ": return "textformat"
        case "Filter": return "camera.filters"
        case "ខ្នាត (Ratio)": return "aspectratio"
        case "ភ្លេង": return "music.note"
        default: return "slider.horizontal.3"
        }
    }
}
