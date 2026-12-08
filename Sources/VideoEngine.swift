import Foundation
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
            statusMessage = "បានបន្ថែមវីដេអូ (សរុប \(clips.count) ឈុត)"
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
                let recordURL = FileManager.default.temporaryDirectory.appendingPathComponent("Voiceover_\(UUID().uuidString).m4a")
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
                statusMessage = "មិនអាចបើកមីក្រូហ្វូនបានទេ៖ \(error.localizedDescription)"
            }
        }
    }

    func exportFinalVideo() async {
        guard !clips.isEmpty else {
            statusMessage = "សូមជ្រើសរើសវីដេអូយ៉ាងតិច ១ សិន!"
            return
        }

        isExporting = true
        statusMessage = "⏳ កំពុង Render វីដេអូ \(exportResolution.rawValue) \(exportFPS)FPS..."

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

            let outputURL = FileManager.default.temporaryDirectory.appendingPathComponent("CamCut_Pro_\(UUID().uuidString).mp4")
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
                statusMessage = "Export បរាជ័យ៖ \(exportSession.error?.localizedDescription ?? "")"
            }
        } catch {
            statusMessage = "កំហុស៖ \(error.localizedDescription)"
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
            statusMessage = "មិនអាចរក្សាទុកបានទេ៖ \(error.localizedDescription)"
        }
    }
}
