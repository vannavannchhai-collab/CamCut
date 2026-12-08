import os

os.makedirs("Sources", exist_ok=True)
os.makedirs(".github/workflows", exist_ok=True)

files = {
    "project.yml": """name: CamCut
options:
  bundleIdPrefix: com.vannchhai
  deploymentTarget:
    iOS: "16.0"

targets:
  CamCut:
    type: application
    platform: iOS
    sources:
      - path: Sources
      - path: Assets.xcassets
    settings:
      base:
        ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon
        INFOPLIST_KEY_UIApplicationSceneManifest_Generation: YES
        INFOPLIST_KEY_UILaunchScreen_Generation: YES
        INFOPLIST_KEY_NSPhotoLibraryUsageDescription: "CamCut ត្រូវការចូលប្រើប្រាស់រូបភាព និងវីដេអូដើម្បីកាត់ត"
        INFOPLIST_KEY_NSPhotoLibraryAddUsageDescription: "CamCut ត្រូវការរក្សាទុកវីដេអូដែលបានកាត់តរួចចូលក្នុង Gallery"
        INFOPLIST_KEY_NSMicrophoneUsageDescription: "CamCut ត្រូវការប្រើប្រាស់មីក្រូហ្វូនដើម្បីថតសំឡេងបញ្ចូលក្នុងវីដេអូ (Voiceover)"
        PRODUCT_BUNDLE_IDENTIFIER: com.vannchhai.camcut
        MARKETING_VERSION: "2.0.0"
        CURRENT_PROJECT_VERSION: "2"
""",

    "Sources/VideoModels.swift": """import Foundation
import SwiftUI

enum AspectRatioOption: String, CaseIterable, Identifiable {
    case original = "ដើម"
    case tiktok = "9:16 TikTok"
    case youtube = "16:9 YouTube"
    case square = "1:1 IG"
    case portrait = "4:5 Post"
    
    var id: String { rawValue }
    
    func size(for baseSize: CGSize) -> CGSize {
        switch self {
        case .original: return baseSize
        case .tiktok: return CGSize(width: 1080, height: 1920)
        case .youtube: return CGSize(width: 1920, height: 1080)
        case .square: return CGSize(width: 1080, height: 1080)
        case .portrait: return CGSize(width: 1080, height: 1350)
        }
    }
}

enum ExportResolution: String, CaseIterable, Identifiable {
    case hd720 = "720P"
    case fhd1080 = "1080P"
    case uhd4k = "4K"
    var id: String { rawValue }
}

enum VideoFilterOption: String, CaseIterable, Identifiable {
    case none = "ធម្មតា"
    case vivid = "Vivid"
    case cinematic = "Cinematic"
    case vintage = "Vintage"
    case cool = "Cool"
    case bw = "ស-ខ្មៅ"
    
    var id: String { rawValue }
    
    var ciFilterName: String? {
        switch self {
        case .none: return nil
        case .vivid: return "CIColorControls"
        case .cinematic: return "CIPhotoEffectProcess"
        case .vintage: return "CIPhotoEffectInstant"
        case .cool: return "CIPhotoEffectTransfer"
        case .bw: return "CIPhotoEffectNoir"
        }
    }
}

struct ColorAdjustment {
    var brightness: Double = 0.0   // -0.5 to 0.5
    var contrast: Double = 1.0     // 0.5 to 1.5
    var saturation: Double = 1.0   // 0.0 to 2.0
}

struct VideoClipItem: Identifiable {
    let id = UUID()
    let url: URL
    var startTime: Double = 0
    var endTime: Double
    var speed: Double = 1.0
    var volume: Float = 1.0
    var isMirrored: Bool = false
    var rotationDegrees: Double = 0.0
    var zoomScale: Double = 1.0
}

struct TextOverlayConfig {
    var text: String = ""
    var color: Color = .white
    var bgColor: Color = .clear
    var hasBackground: Bool = false
    var fontSize: CGFloat = 52
    var positionX: CGFloat = 0.5
    var positionY: CGFloat = 0.5
    var sticker: String = ""
}
""",

    "Sources/VideoEngine.swift": """import Foundation
import AVFoundation
import CoreImage
import UIKit
import Photos

@MainActor
class VideoEngine: NSObject, ObservableObject, AVAudioRecorderDelegate {
    @Published var clips: [VideoClipItem] = []
    @Published var audioURL: URL?
    @Published var bgmVolume: Float = 0.8
    @Published var voiceoverURL: URL?
    @Published var isRecordingVoice = false
    
    @Published var selectedFilter: VideoFilterOption = .none
    @Published var colorAdjust = ColorAdjustment()
    @Published var selectedRatio: AspectRatioOption = .tiktok
    @Published var exportResolution: ExportResolution = .fhd1080
    @Published var exportFPS: Int32 = 30
    @Published var enableFadeTransition: Bool = true
    
    @Published var textOverlay = TextOverlayConfig()
    @Published var isExporting = false
    @Published var statusMessage = "CamCut Pro Free រួចរាល់ 100%"
    
    private var audioRecorder: AVAudioRecorder?

    func addVideo(url: URL) async {
        let asset = AVURLAsset(url: url)
        do {
            let duration = try await asset.load(.duration)
            let seconds = CMTimeGetSeconds(duration)
            let clip = VideoClipItem(url: url, startTime: 0, endTime: max(seconds, 1.0))
            clips.append(clip)
            statusMessage = "បានបន្ថែមវីដេអូ (សរុប \\(clips.count) ឈុត)"
        } catch {
            statusMessage = "មិនអាចអានវីដេអូបានទេ"
        }
    }

    func splitClip(at index: Int, splitPoint: Double) {
        guard clips.indices.contains(index) else { return }
        var first = clips[index]
        guard splitPoint > first.startTime + 0.2 && splitPoint < first.endTime - 0.2 else {
            statusMessage = "វីដេអូខ្លីពេកមិនអាច Split បានទេ"
            return
        }
        var second = VideoClipItem(
            url: first.url,
            startTime: splitPoint,
            endTime: first.endTime,
            speed: first.speed,
            volume: first.volume,
            isMirrored: first.isMirrored,
            rotationDegrees: first.rotationDegrees,
            zoomScale: first.zoomScale
        )
        first.endTime = splitPoint
        clips[index] = first
        clips.insert(second, at: index + 1)
        statusMessage = "✂️ បានកាត់បំបែកវីដេអូជា ២ ឈុតរួចរាល់"
    }

    func duplicateClip(at index: Int) {
        guard clips.indices.contains(index) else { return }
        let original = clips[index]
        let copy = VideoClipItem(
            url: original.url,
            startTime: original.startTime,
            endTime: original.endTime,
            speed: original.speed,
            volume: original.volume,
            isMirrored: original.isMirrored,
            rotationDegrees: original.rotationDegrees,
            zoomScale: original.zoomScale
        )
        clips.insert(copy, at: index + 1)
        statusMessage = "📋 បានចម្លងឈុតវីដេអូបន្ថែមរួចរាល់"
    }

    func moveClipLeft(at index: Int) {
        guard index > 0 && clips.indices.contains(index) else { return }
        clips.swapAt(index, index - 1)
        statusMessage = "⬅️ បានប្តូរទីតាំងឈុតទៅឆ្វេង"
    }

    func toggleVoiceRecording() {
        if isRecordingVoice {
            audioRecorder?.stop()
            isRecordingVoice = false
            statusMessage = "🎙️ បានរក្សាទុកសំឡេង Voiceover រួចរាល់"
        } else {
            let session = AVAudioSession.sharedInstance()
            do {
                try session.setCategory(.playAndRecord, mode: .default)
                try session.setActive(true)
                let recordURL = FileManager.default.temporaryDirectory.appendingPathComponent("Voiceover_\\(UUID().uuidString).m4a")
                let settings: [String: Any] = [
                    AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
                    AVSampleRateKey: 44100,
                    AVNumberOfChannelsKey: 1,
                    AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
                ]
                audioRecorder = try AVAudioRecorder(url: recordURL, settings: settings)
                audioRecorder?.delegate = self
                audioRecorder?.record()
                voiceoverURL = recordURL
                isRecordingVoice = true
                statusMessage = "🔴 កំពុងថតសំឡេងបញ្ចូល (Voiceover)..."
            } catch {
                statusMessage = "មិនអាចបើកមីក្រូហ្វូនបានទេ៖ \\(error.localizedDescription)"
            }
        }
    }

    func exportFinalVideo() async {
        guard !clips.isEmpty else {
            statusMessage = "សូមជ្រើសរើសវីដេអូយ៉ាងតិច ១ សិន!"
            return
        }

        isExporting = true
        statusMessage = "⏳ កំពុង Render វីដេអូ \\(exportResolution.rawValue) \\(exportFPS)FPS..."

        let composition = AVMutableComposition()
        guard let compVideoTrack = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid) else {
            isExporting = false
            return
        }

        var audioMixParams: [AVMutableAudioMixInputParameters] = []
        var currentTime = CMTime.zero
        var baseRenderSize = CGSize(width: 1080, height: 1920)

        do {
            for (idx, clip) in clips.enumerated() {
                let asset = AVURLAsset(url: clip.url)
                let start = CMTime(seconds: clip.startTime, preferredTimescale: 600)
                let duration = CMTime(seconds: clip.endTime - clip.startTime, preferredTimescale: 600)
                let timeRange = CMTimeRange(start: start, duration: duration)

                if let videoTrack = try await asset.loadTracks(withMediaType: .video).first {
                    if idx == 0 {
                        let naturalSize = try await videoTrack.load(.naturalSize)
                        let transform = try await videoTrack.load(.preferredTransform)
                        let transformed = naturalSize.applying(transform)
                        baseRenderSize = CGSize(width: abs(transformed.width), height: abs(transformed.height))
                        compVideoTrack.preferredTransform = transform
                    }
                    try compVideoTrack.insertTimeRange(timeRange, of: videoTrack, at: currentTime)
                    let scaledDuration = CMTimeMultiplyByFloat64(duration, multiplier: 1.0 / clip.speed)
                    compVideoTrack.scaleTimeRange(CMTimeRange(start: currentTime, duration: duration), toDuration: scaledDuration)

                    // សំឡេងដើមរបស់វីដេអូនីមួយៗ + Volume Control
                    if let sourceAudio = try? await asset.loadTracks(withMediaType: .audio).first,
                       let clipAudioTrack = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) {
                        try clipAudioTrack.insertTimeRange(timeRange, of: sourceAudio, at: currentTime)
                        clipAudioTrack.scaleTimeRange(CMTimeRange(start: currentTime, duration: duration), toDuration: scaledDuration)
                        let params = AVMutableAudioMixInputParameters(track: clipAudioTrack)
                        params.setVolume(clip.volume, at: currentTime)
                        audioMixParams.append(params)
                    }

                    currentTime = CMTimeAdd(currentTime, scaledDuration)
                }
            }

            // ភ្ជាប់ភ្លេង Background (BGM)
            if let bgmURL = audioURL {
                let bgmAsset = AVURLAsset(url: bgmURL)
                if let bgmTrack = try? await bgmAsset.loadTracks(withMediaType: .audio).first,
                   let extraAudioTrack = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) {
                    let bgmDuration = try await bgmAsset.load(.duration)
                    let insertDur = min(bgmDuration, currentTime)
                    try extraAudioTrack.insertTimeRange(CMTimeRange(start: .zero, duration: insertDur), of: bgmTrack, at: .zero)
                    let bgmParams = AVMutableAudioMixInputParameters(track: extraAudioTrack)
                    bgmParams.setVolume(bgmVolume, at: .zero)
                    audioMixParams.append(bgmParams)
                }
            }

            // ភ្ជាប់សំឡេងថតផ្ទាល់ (Voiceover)
            if let voURL = voiceoverURL {
                let voAsset = AVURLAsset(url: voURL)
                if let voTrack = try? await voAsset.loadTracks(withMediaType: .audio).first,
                   let voCompTrack = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) {
                    let voDuration = try await voAsset.load(.duration)
                    let insertDur = min(voDuration, currentTime)
                    try voCompTrack.insertTimeRange(CMTimeRange(start: .zero, duration: insertDur), of: voTrack, at: .zero)
                    let voParams = AVMutableAudioMixInputParameters(track: voCompTrack)
                    voParams.setVolume(1.5, at: .zero)
                    audioMixParams.append(voParams)
                }
            }

            var finalSize = selectedRatio.size(for: baseRenderSize)
            if exportResolution == .uhd4k {
                finalSize = CGSize(width: finalSize.width * 2, height: finalSize.height * 2)
            } else if exportResolution == .hd720 {
                finalSize = CGSize(width: finalSize.width * 0.67, height: finalSize.height * 0.67)
            }

            let firstClip = clips.first
            let videoComposition = AVMutableVideoComposition(asset: composition) { request in
                var image = request.sourceImage.clampedToExtent()
                
                // Mirror (ត្រឡប់ឆ្វេង-ស្តាំ)
                if firstClip?.isMirrored == true {
                    let width = request.sourceImage.extent.width
                    image = image.transformed(by: CGAffineTransform(scaleX: -1, y: 1).translatedBy(x: -width, y: 0))
                }
                
                // Filter Preset
                if let filterName = self.selectedFilter.ciFilterName, let filter = CIFilter(name: filterName) {
                    filter.setValue(image, forKey: kCIInputImageKey)
                    if filterName == "CIColorControls" {
                        filter.setValue(1.35, forKey: kCIInputSaturationKey)
                        filter.setValue(1.1, forKey: kCIInputContrastKey)
                    }
                    if let output = filter.outputImage {
                        image = output.cropped(to: request.sourceImage.extent)
                    }
                }
                
                // Manual Color Adjust (Brightness, Contrast, Saturation)
                if let adjustFilter = CIFilter(name: "CIColorControls") {
                    adjustFilter.setValue(image, forKey: kCIInputImageKey)
                    adjustFilter.setValue(self.colorAdjust.brightness, forKey: kCIInputBrightnessKey)
                    adjustFilter.setValue(self.colorAdjust.contrast, forKey: kCIInputContrastKey)
                    adjustFilter.setValue(self.colorAdjust.saturation, forKey: kCIInputSaturationKey)
                    if let adjusted = adjustFilter.outputImage {
                        image = adjusted.cropped(to: request.sourceImage.extent)
                    }
                }
                
                request.finish(with: image, context: nil)
            }
            videoComposition.renderSize = finalSize
            videoComposition.frameDuration = CMTime(value: 1, timescale: exportFPS)

            // Layer អក្សរ, ផ្ទៃខាងក្រោយអក្សរ និង Sticker
            if !textOverlay.text.isEmpty || !textOverlay.sticker.isEmpty {
                let parentLayer = CALayer()
                let videoLayer = CALayer()
                parentLayer.frame = CGRect(origin: .zero, size: finalSize)
                videoLayer.frame = CGRect(origin: .zero, size: finalSize)
                parentLayer.addSublayer(videoLayer)

                if !textOverlay.text.isEmpty {
                    let textLayer = CATextLayer()
                    textLayer.string = textOverlay.text
                    textLayer.fontSize = textOverlay.fontSize
                    textLayer.foregroundColor = UIColor(textOverlay.color).cgColor
                    if textOverlay.hasBackground {
                        textLayer.backgroundColor = UIColor(textOverlay.bgColor).withAlphaComponent(0.75).cgColor
                        textLayer.cornerRadius = 12
                    }
                    textLayer.alignmentMode = .center
                    textLayer.contentsScale = 2.0
                    let yPos = finalSize.height * (1.0 - textOverlay.positionY)
                    textLayer.frame = CGRect(x: 40, y: yPos, width: finalSize.width - 80, height: 110)
                    parentLayer.addSublayer(textLayer)
                }

                if !textOverlay.sticker.isEmpty {
                    let stickerLayer = CATextLayer()
                    stickerLayer.string = textOverlay.sticker
                    stickerLayer.fontSize = 110
                    stickerLayer.alignmentMode = .center
                    stickerLayer.contentsScale = 2.0
                    stickerLayer.frame = CGRect(x: finalSize.width * 0.35, y: finalSize.height * 0.65, width: 220, height: 150)
                    parentLayer.addSublayer(stickerLayer)
                }

                videoComposition.animationTool = AVVideoCompositionCoreAnimationTool(postProcessingAsVideoLayer: videoLayer, in: parentLayer)
            }

            let outputURL = FileManager.default.temporaryDirectory.appendingPathComponent("CamCut_Pro_\\(UUID().uuidString).mp4")
            guard let exportSession = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetHighestQuality) else {
                isExporting = false
                return
            }

            let audioMix = AVMutableAudioMix()
            audioMix.inputParameters = audioMixParams

            exportSession.outputURL = outputURL
            exportSession.outputFileType = .mp4
            exportSession.videoComposition = videoComposition
            exportSession.audioMix = audioMix

            await exportSession.export()

            if exportSession.status == .completed {
                await saveToGallery(url: outputURL)
            } else {
                statusMessage = "Export បរាជ័យ៖ \\(exportSession.error?.localizedDescription ?? "")"
            }
        } catch {
            statusMessage = "កំហុស៖ \\(error.localizedDescription)"
        }

        isExporting = false
    }

    private func saveToGallery(url: URL) async {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else {
            statusMessage = "គ្មានសិទ្ធិរក្សាទុកចូល Gallery ទេ"
            return
        }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url)
            }
            statusMessage = "✅ បានរក្សាទុកវីដេអូ CamCut Pro Free ចូល Gallery រួចរាល់!"
        } catch {
            statusMessage = "មិនអាចរក្សាទុកបានទេ៖ \\(error.localizedDescription)"
        }
    }
}
""",

    "Sources/ContentView.swift": """import SwiftUI
import PhotosUI
import AVKit

struct MovieTransferable: Transferable {
    let url: URL
    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { movie in
            SentTransferredFile(movie.url)
        } importing: { received in
            let copy = FileManager.default.temporaryDirectory.appendingPathComponent("\\(UUID().uuidString).mp4")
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
                            Text("\\(engine.exportResolution.rawValue)")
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
                        Text("Timeline (\\(engine.clips.count) ឈុត)")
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
                            ForEach(Array(engine.clips.enumerated()), id: \\.element.id) { index, clip in
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("ឈុតទី \\(index + 1)")
                                        .font(.caption2.bold())
                                    Text("\\(String(format: "%.1f", clip.endTime - clip.startTime))s • \\(String(format: "%.1fx", clip.speed))")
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
                                Text("ចាប់ផ្តើម: \\(String(format: "%.1f", engine.clips[selectedClipIndex].startTime))s | បញ្ចប់: \\(String(format: "%.1f", engine.clips[selectedClipIndex].endTime))s")
                                    .font(.caption)
                                Slider(value: $engine.clips[selectedClipIndex].startTime, in: 0...max(engine.clips[selectedClipIndex].endTime - 0.5, 0.5)).tint(.cyan)
                                Slider(value: $engine.clips[selectedClipIndex].endTime, in: (engine.clips[selectedClipIndex].startTime + 0.5)...max(engine.clips[selectedClipIndex].endTime + 30, 10)).tint(.cyan)
                                
                                Text("ល្បឿន (Speed): \\(String(format: "%.2fx", engine.clips[selectedClipIndex].speed))")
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
                                    Text("សំឡេងវីដេអូដើម: \\(Int(engine.clips[selectedClipIndex].volume * 100))%")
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
                                    Text("ភ្លេង BGM: \\(audio.lastPathComponent)").font(.caption2).foregroundColor(.mint)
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
                                    ForEach(stickers, id: \\.self) { item in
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
                                Text("ពន្លឺ (Brightness): \\(String(format: "%.2f", engine.colorAdjust.brightness))").font(.caption2)
                                Slider(value: $engine.colorAdjust.brightness, in: -0.4...0.4).tint(.cyan)
                                Text("កម្រិតច្បាស់ (Contrast): \\(String(format: "%.2f", engine.colorAdjust.contrast))").font(.caption2)
                                Slider(value: $engine.colorAdjust.contrast, in: 0.5...1.5).tint(.cyan)
                                Text("ពណ៌ដិត (Saturation): \\(String(format: "%.2f", engine.colorAdjust.saturation))").font(.caption2)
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
                        ForEach(tabs, id: \\.self) { tab in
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
                engine.statusMessage = "បានបន្ថែមភ្លេង៖ \\(url.lastPathComponent)"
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
"""
}

for path, code in files.items():
    with open(path, "w", encoding="utf-8") as f:
        f.write(code.strip() + "\n")
    print(f"✅ បានដំឡើងមុខងារថ្មីចូលក្នុង៖ {path}")

print("\n🎉 CamCut Pro Free (V2.0) រួចរាល់! សូម Run: python3 push_github.py ដើម្បី Build .ipa ថ្មី!")
