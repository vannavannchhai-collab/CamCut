import SwiftUI

struct PhotoEditorView: View {
    let originalImage: UIImage
    @State private var selectedPreset: FilterPreset = FilterPreset.allFreePresets[0]
    @State private var adjustments = ColorAdjustments()
    @State private var overlays: [OverlayItem] = []
    @State private var activeSection = 0
    @State private var showTextSheet = false
    @State private var newText = ""
    @State private var statusAlert: String?

    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { geo in
                ZStack {
                    Color.black
                    Image(uiImage: previewImage)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: geo.size.width, maxHeight: geo.size.height)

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
                                DragGesture().onChanged { val in
                                    item.normalizedPosition = CGPoint(
                                        x: min(0.95, max(0.05, val.location.x / geo.size.width)),
                                        y: min(0.95, max(0.05, val.location.y / geo.size.height))
                                    )
                                }
                            )
                    }
                }
            }

            Picker("Tool", selection: $activeSection) {
                Text("Filters").tag(0)
                Text("Adjust").tag(1)
                Text("Text & Stickers").tag(2)
            }
            .pickerStyle(.segmented)
            .padding(12)

            ScrollView {
                if activeSection == 0 {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(FilterPreset.allFreePresets) { preset in
                                Button {
                                    selectedPreset = preset
                                } label: {
                                    Text(preset.name)
                                        .font(.caption.bold())
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 10)
                                        .background(selectedPreset.id == preset.id ? Color.cyan : Color(white: 0.18))
                                        .foregroundColor(selectedPreset.id == preset.id ? .black : .white)
                                        .cornerRadius(10)
                                }
                            }
                        }
                        .padding(.horizontal, 12)
                    }
                } else if activeSection == 1 {
                    VStack(spacing: 8) {
                        adjustSlider("Brightness", value: $adjustments.brightness, range: -0.4...0.4)
                        adjustSlider("Contrast", value: $adjustments.contrast, range: 0.5...1.6)
                        adjustSlider("Saturation", value: $adjustments.saturation, range: 0.0...2.0)
                        adjustSlider("Warmth", value: $adjustments.warmth, range: -1.0...1.0)
                        adjustSlider("Vignette", value: $adjustments.vignette, range: 0.0...1.5)
                    }
                    .padding(.horizontal, 16)
                } else {
                    HStack(spacing: 12) {
                        Button("Add Text") { showTextSheet = true }
                            .font(.caption.bold())
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(Color.cyan)
                            .foregroundColor(.black)
                            .cornerRadius(8)
                        ForEach(["🔥", "✨", "❤️", "🇰🇭", "😎"], id: \.self) { emoji in
                            Button(emoji) {
                                overlays.append(OverlayItem(text: emoji, isSticker: true, fontSize: 40))
                            }
                            .font(.title2)
                        }
                    }
                    .padding(.horizontal, 12)
                }
            }
            .frame(height: 170)
            .background(Color(white: 0.09))
        }
        .background(Color(red: 0.05, green: 0.05, blue: 0.07).ignoresSafeArea())
        .navigationTitle("Photo Editor")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("Save") { savePhoto() }
                    .font(.subheadline.bold())
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color(red: 0.0, green: 0.90, blue: 0.82))
                    .foregroundColor(.black)
                    .clipShape(Capsule())
            }
        }
        .sheet(isPresented: $showTextSheet) {
            NavigationStack {
                Form {
                    TextField("Enter text...", text: $newText)
                    Button("Add") {
                        if !newText.isEmpty {
                            overlays.append(OverlayItem(text: newText, isSticker: false, color: .white, backgroundColor: .black.opacity(0.6)))
                            newText = ""
                            showTextSheet = false
                        }
                    }
                }
                .navigationTitle("Photo Text")
            }
            .presentationDetents([.medium])
        }
        .alert("CamCut", isPresented: .constant(statusAlert != nil)) {
            Button("OK") { statusAlert = nil }
        } message: {
            Text(statusAlert ?? "")
        }
    }

    private var previewImage: UIImage {
        MediaFilterService.renderUIImage(originalImage, preset: selectedPreset, adjustments: adjustments, overlays: [])
    }

    private func adjustSlider(_ title: String, value: Binding<Double>, range: ClosedRange<Double>) -> some View {
        HStack {
            Text(title)
                .font(.caption)
                .frame(width: 75, alignment: .leading)
            Slider(value: value, in: range)
        }
    }

    private func savePhoto() {
        let finalImage = MediaFilterService.renderUIImage(
            originalImage,
            preset: selectedPreset,
            adjustments: adjustments,
            overlays: overlays
        )
        Task {
            do {
                try await VideoEngine.saveImageToPhotos(image: finalImage)
                await MainActor.run {
                    statusAlert = "Photo saved to Photos Library (No Watermark)!"
                }
            } catch {
                await MainActor.run {
                    statusAlert = "Failed to save: \(error.localizedDescription)"
                }
            }
        }
    }
}
