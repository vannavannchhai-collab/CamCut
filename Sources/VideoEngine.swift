import SwiftUI
import AVFoundation
import Photos
import Combine

@MainActor
final class VideoEngine: ObservableObject {
    @Published var clips: [VideoClipItem] = []
    @Published var selectedClipID: UUID?
    @Published var currentTime: Double = 0.0
    @Published var isPlaying: Bool = false

    @Published var aspectRatio: AspectRatioPreset = .portrait9x16
    @Published var selectedFilter: VideoFilterPreset = .none
    @Published var colorGrade = ColorGradeSettings()

    @Published var textOverlays: [TextOverlayItem] = []
    @Published var stickerOverlays: [StickerOverlayItem] = []

    @Published var isExporting: Bool = false
    @Published var exportProgress: Double = 0.0
    @Published var statusMessage: String = "ត្រៀមខ្លួនកាត់តវីដេអូ"
    @Published var showAlert: Bool = false
    @Published var alertTitle: String = ""
    @Published var alertMessage: String = ""

    let player = AVPlayer()
    private var playbackTimer: Timer?
    private let ciContext = CIContext()

    var totalDuration: Double {
        clips.reduce(0) { $0 + $1.effectiveDuration }
    }

    var selectedClip: VideoClipItem? {
        guard let id = selectedClipID else { return clips.first }
        return clips.first(where: { $0.id == id }) ?? clips.first
    }

    init() {
        loadDemoTimeline()
    }

    func loadDemoTimeline() {
        let c1 = VideoClipItem(title: "Intro Scene", assetURL: nil, duration: 8.0, trimStart: 0.0, trimEnd: 8.0, speed: 1.0, accentColor: .cyan)
        let c2 = VideoClipItem(title: "Main Action", assetURL: nil, duration: 12.0, trimStart: 1.0, trimEnd: 11.0, speed: 1.0, accentColor: .purple)
        let c3 = VideoClipItem(title: "Outro Cut", assetURL: nil, duration: 6.0, trimStart: 0.0, trimEnd: 6.0, speed: 1.25, accentColor: .pink)
        clips = [c1, c2, c3]
        selectedClipID = c1.id
        currentTime = 0.0
        statusMessage = "បានផ្ទុក Timeline គំរូ — ចុច + ដើម្បីបញ្ចូលវីដេអូពិត"
    }

    func importVideo(from url: URL) {
        let asset = AVURLAsset(url: url)
        Task {
            let cmDuration = (try? await asset.load(.duration)) ?? CMTime(seconds: 10, preferredTimescale: 600)
            let seconds = max(1.0, CMTimeGetSeconds(cmDuration))
            let newClip = VideoClipItem(
                title: url.deletingPathExtension().lastPathComponent,
                assetURL: url,
                duration: seconds,
                trimStart: 0.0,
                trimEnd: seconds,
                speed: 1.0,
                accentColor: .mint
            )
            clips.append(newClip)
            selectedClipID = newClip.id
            loadPlayerItem(for: newClip)
            statusMessage = "បានបញ្ចូលវីដេអូ: \(newClip.title)"
        }
    }

    func selectClip(_ clip: VideoClipItem) {
        selectedClipID = clip.id
        loadPlayerItem(for: clip)
    }

    private func loadPlayerItem(for clip: VideoClipItem) {
        if let url = clip.assetURL {
            let item = AVPlayerItem(url: url)
            player.replaceCurrentItem(with: item)
            let seekCM = CMTime(seconds: clip.trimStart, preferredTimescale: 600)
            player.seek(to: seekCM, toleranceBefore: .zero, toleranceAfter: .zero)
            player.rate = Float(clip.speed)
            player.volume = clip.isMuted ? 0 : Float(clip.volume)
        } else {
            player.replaceCurrentItem(with: nil)
        }
    }

    func togglePlayback() {
        if isPlaying {
            pause()
        } else {
            play()
        }
    }

    func play() {
        if totalDuration <= 0 { return }
        if currentTime >= totalDuration {
            currentTime = 0
        }
        isPlaying = true
        if let clip = selectedClip, clip.assetURL != nil {
            player.rate = Float(clip.speed)
            player.play()
        }
        playbackTimer?.invalidate()
        playbackTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self = self, self.isPlaying else { return }
                self.currentTime += 0.05
                if self.currentTime >= self.totalDuration {
                    self.currentTime = self.totalDuration
                    self.pause()
                }
            }
        }
    }

    func pause() {
        isPlaying = false
        player.pause()
        playbackTimer?.invalidate()
        playbackTimer = nil
    }

    func seek(to time: Double) {
        currentTime = max(0, min(totalDuration, time))
        if let clip = selectedClip, clip.assetURL != nil {
            let target = CMTime(seconds: min(clip.trimEnd, clip.trimStart + currentTime), preferredTimescale: 600)
            player.seek(to: target, toleranceBefore: .zero, toleranceAfter: .zero)
        }
    }

    func splitSelectedClip() {
        guard let idx = clips.firstIndex(where: { $0.id == selectedClipID }) else { return }
        let clip = clips[idx]
        let span = clip.trimEnd - clip.trimStart
        guard span >= 1.0 else {
            presentAlert(title: "មិនអាចកាត់ចែកបាន", message: "រយៈពេល Clip ខ្លីពេកដើម្បី Split។")
            return
        }
        let mid = clip.trimStart + span / 2.0
        var firstHalf = clip
        firstHalf.trimEnd = mid
        firstHalf.title = "\(clip.title) (1)"

        let secondHalf = VideoClipItem(
            title: "\(clip.title) (2)",
            assetURL: clip.assetURL,
            duration: clip.duration,
            trimStart: mid,
            trimEnd: clip.trimEnd,
            speed: clip.speed,
            volume: clip.volume,
            isMuted: clip.isMuted,
            accentColor: .orange
        )

        clips[idx] = firstHalf
        clips.insert(secondHalf, at: idx + 1)
        selectedClipID = secondHalf.id
        statusMessage = "បាន Split Clip ជា 2 ផ្នែករួចរាល់"
    }

    func updateSelectedClipSpeed(_ newSpeed: Double) {
        guard let idx = clips.firstIndex(where: { $0.id == selectedClipID }) else { return }
        clips[idx].speed = newSpeed
        if isPlaying && clips[idx].assetURL != nil {
            player.rate = Float(newSpeed)
        }
        statusMessage = "ល្បឿន Clip: \(String(format: "%.2fx", newSpeed))"
    }

    func trimSelectedClipStart(delta: Double) {
        guard let idx = clips.firstIndex(where: { $0.id == selectedClipID }) else { return }
        let nextStart = max(0.0, min(clips[idx].trimEnd - 0.5, clips[idx].trimStart + delta))
        clips[idx].trimStart = nextStart
        statusMessage = "Trim Start: \(String(format: "%.1fs", nextStart))"
    }

    func trimSelectedClipEnd(delta: Double) {
        guard let idx = clips.firstIndex(where: { $0.id == selectedClipID }) else { return }
        let nextEnd = max(clips[idx].trimStart + 0.5, min(clips[idx].duration, clips[idx].trimEnd + delta))
        clips[idx].trimEnd = nextEnd
        statusMessage = "Trim End: \(String(format: "%.1fs", nextEnd))"
    }

    func duplicateSelectedClip() {
        guard let idx = clips.firstIndex(where: { $0.id == selectedClipID }) else { return }
        let source = clips[idx]
        let copy = VideoClipItem(
            title: "\(source.title) Copy",
            assetURL: source.assetURL,
            duration: source.duration,
            trimStart: source.trimStart,
            trimEnd: source.trimEnd,
            speed: source.speed,
            volume: source.volume,
            isMuted: source.isMuted,
            accentColor: source.accentColor
        )
        clips.insert(copy, at: idx + 1)
        selectedClipID = copy.id
        statusMessage = "បានចម្លង Clip ថ្មីមួយទៀត"
    }

    func deleteSelectedClip() {
        guard clips.count > 1, let idx = clips.firstIndex(where: { $0.id == selectedClipID }) else {
            presentAlert(title: "មិនអាចលុបបាន", message: "ត្រូវមានវីដេអូយ៉ាងហោចណាស់ 1 Clip នៅលើ Timeline។")
            return
        }
        clips.remove(at: idx)
        selectedClipID = clips[max(0, idx - 1)].id
        statusMessage = "បានលុប Clip ចេញពី Timeline"
    }

    func addTextOverlay(text: String, colorHex: UInt = 0xFFFFFF) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        textOverlays.append(TextOverlayItem(text: trimmed, colorHex: colorHex))
        statusMessage = "បានបន្ថែមអត្ថបទ: \(trimmed)"
    }

    func addStickerOverlay(_ symbol: String) {
        stickerOverlays.append(StickerOverlayItem(symbol: symbol))
        statusMessage = "បានបន្ថែមស្ទីគ័រ: \(symbol)"
    }

    func exportVideoToPhotos() {
        pause()
        guard let firstRealClip = clips.first(where: { $0.assetURL != nil }), let sourceURL = firstRealClip.assetURL else {
            presentAlert(
                title: "សូមជ្រើសរើសវីដេអូពិតជាមុន",
                message: "បច្ចុប្បន្នមានតែ Clip គំរូ។ សូមចុចប៊ូតុង '+' ដើម្បីជ្រើសរើសវីដេអូពី Photos ជាមុនសិន ទើបអាច Export ជាឯកសារ MP4 ពិតប្រាកដបាន។"
            )
            return
        }

        isExporting = true
        exportProgress = 0.15
        statusMessage = "កំពុងរៀបចំ Render វីដេអូ..."

        let asset = AVURLAsset(url: sourceURL)
        let activeFilter = selectedFilter
        let activeGrade = colorGrade
        let targetSize = aspectRatio.exportSize
        let context = ciContext

        let composition = AVVideoComposition(asset: asset) { request in
            var image = request.sourceImage.clampedToExtent()

            if let filterName = activeFilter.ciFilterName, let filter = CIFilter(name: filterName) {
                filter.setValue(image, forKey: kCIInputImageKey)
                if let out = filter.outputImage {
                    image = out
                }
            }

            if let colorControls = CIFilter(name: "CIColorControls") {
                colorControls.setValue(image, forKey: kCIInputImageKey)
                colorControls.setValue(activeGrade.brightness, forKey: kCIInputBrightnessKey)
                colorControls.setValue(activeGrade.contrast, forKey: kCIInputContrastKey)
                colorControls.setValue(activeGrade.saturation, forKey: kCIInputSaturationKey)
                if let out = colorControls.outputImage {
                    image = out
                }
            }

            let scaleX = targetSize.width / max(1, image.extent.width)
            let scaleY = targetSize.height / max(1, image.extent.height)
            let aspectFillScale = max(scaleX, scaleY)
            let scaled = image.transformed(by: CGAffineTransform(scaleX: aspectFillScale, y: aspectFillScale))
            let cropped = scaled.cropped(to: CGRect(origin: .zero, size: targetSize))
            request.finish(with: cropped, context: context)
        }

        let outputURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("CamCut_Export_\(UUID().uuidString).mp4")

        guard let exportSession = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetHighestQuality) else {
            isExporting = false
            presentAlert(title: "Export បរាជ័យ", message: "មិនអាចបង្កើត Export Session បានទេ។")
            return
        }

        exportSession.outputURL = outputURL
        exportSession.outputFileType = .mp4
        exportSession.videoComposition = composition

        let start = CMTime(seconds: firstRealClip.trimStart, preferredTimescale: 600)
        let end = CMTime(seconds: max(firstRealClip.trimStart + 0.5, firstRealClip.trimEnd), preferredTimescale: 600)
        exportSession.timeRange = CMTimeRangeFromTimeToTime(start: start, end: end)

        Task {
            exportProgress = 0.55
            await exportSession.export()

            if exportSession.status == .completed {
                exportProgress = 0.85
                saveToPhotoLibrary(fileURL: outputURL)
            } else {
                isExporting = false
                exportProgress = 0.0
                let errText = exportSession.error?.localizedDescription ?? "មិនអាច Export វីដេអូបាន។"
                presentAlert(title: "Export បរាជ័យ", message: errText)
            }
        }
    }

    private func saveToPhotoLibrary(fileURL: URL) {
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            Task { @MainActor in
                guard status == .authorized || status == .limited else {
                    self.isExporting = false
                    self.exportProgress = 0.0
                    self.presentAlert(title: "ខ្វះសិទ្ធិ Photos", message: "សូមអនុញ្ញាតឱ្យ CamCut រក្សាទុកវីដេអូក្នុង Settings > CamCut > Photos។")
                    return
                }
                PHPhotoLibrary.shared().performChanges({
                    PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: fileURL)
                }) { success, error in
                    Task { @MainActor in
                        self.isExporting = false
                        self.exportProgress = 1.0
                        if success {
                            self.statusMessage = "✅ Export វីដេអូចូល Photos ជោគជ័យ!"
                            self.presentAlert(title: "ជោគជ័យ", message: "វីដេអូ CamCut ត្រូវបានរក្សាទុកចូលក្នុង Photos Library រួចរាល់ហើយ!")
                        } else {
                            self.presentAlert(title: "រក្សាទុកបរាជ័យ", message: error?.localizedDescription ?? "មានបញ្ហាពេលរក្សាទុក។")
                        }
                    }
                }
            }
        }
    }


    func applyStudioFeature(_ item: StudioFeatureItem) {
        if item.category == .filters || item.category == .transitions || item.category == .effects {
            selectedFilter = item.filterPreset
        }
        if item.category == .speed {
            updateSelectedClipSpeed(item.speedValue)
        }
        if item.category == .adjust || item.category == .filters {
            colorGrade.brightness = max(-0.4, min(0.4, colorGrade.brightness + item.brightnessDelta))
            colorGrade.contrast = max(0.6, min(1.4, item.contrastDelta))
            colorGrade.saturation = max(0.5, min(1.5, item.saturationDelta))
        }
        if let symbol = item.stickerSymbol {
            addStickerOverlay(symbol)
        }
        if let caption = item.captionTemplate {
            addTextOverlay(text: caption, colorHex: 0x00F5D4)
        }
        if item.category == .exportTools {
            splitSelectedClip()
        }
        statusMessage = "អនុវត្ត [\(item.badge)] \(item.name) (1,000+ Tools Ready)"
    }


    func moveSelectedClipLeft() {
        guard let idx = clips.firstIndex(where: { $0.id == selectedClipID }), idx > 0 else { return }
        clips.swapAt(idx, idx - 1)
        statusMessage = "បានរុញ Clip ទៅឆ្វេង"
    }

    func moveSelectedClipRight() {
        guard let idx = clips.firstIndex(where: { $0.id == selectedClipID }), idx < clips.count - 1 else { return }
        clips.swapAt(idx, idx + 1)
        statusMessage = "បានរុញ Clip ទៅស្តាំ"
    }

    func updateSelectedClipVolume(_ vol: Double) {
        guard let idx = clips.firstIndex(where: { $0.id == selectedClipID }) else { return }
        let clamped = max(0.0, min(1.0, vol))
        clips[idx].volume = clamped
        clips[idx].isMuted = (clamped == 0.0)
        player.volume = clips[idx].isMuted ? 0 : Float(clamped)
        statusMessage = "កម្រិតសំឡេង Clip: \(Int(clamped * 100))%"
    }

    private func presentAlert(title: String, message: String) {
        alertTitle = title
        alertMessage = message
        showAlert = true
    }
}
