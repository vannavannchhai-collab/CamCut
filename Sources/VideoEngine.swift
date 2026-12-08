import Foundation
import AVFoundation
import CoreImage
import UIKit
import Photos

@MainActor
class VideoEngine: ObservableObject {
    @Published var clips: [VideoClipItem] = []
    @Published var audioURL: URL?
    @Published var selectedFilter: VideoFilterOption = .none
    @Published var selectedRatio: AspectRatioOption = .tiktok
    @Published var textOverlay = TextOverlayConfig()
    @Published var isExporting = false
    @Published var exportProgress: Double = 0
    @Published var statusMessage = "រួចរាល់សម្រាប់កាត់ត (Pro Free 100%)"

    func addVideo(url: URL) async {
        let asset = AVURLAsset(url: url)
        do {
            let duration = try await asset.load(.duration)
            let seconds = CMTimeGetSeconds(duration)
            let clip = VideoClipItem(url: url, startTime: 0, endTime: max(seconds, 1.0))
            clips.append(clip)
            statusMessage = "បានបន្ថែមវីដេអូ (\(clips.count) ឈុត)"
        } catch {
            statusMessage = "មិនអាចអានវីដេអូបានទេ"
        }
    }

    func splitClip(at index: Int, splitPoint: Double) {
        guard clips.indices.contains(index) else { return }
        var first = clips[index]
        guard splitPoint > first.startTime && splitPoint < first.endTime else { return }
        
        var second = first
        first.endTime = splitPoint
        second.startTime = splitPoint
        
        clips[index] = first
        clips.insert(second, at: index + 1)
        statusMessage = "បានកាត់បំបែកវីដេអូរួចរាល់"
    }

    func exportFinalVideo() async {
        guard !clips.isEmpty else {
            statusMessage = "សូមជ្រើសរើសវីដេអូយ៉ាងតិច ១ សិន!"
            return
        }

        isExporting = true
        statusMessage = "កំពុងដំណើរការ Render វីដេអូគុណភាពខ្ពស់..."

        let composition = AVMutableComposition()
        guard let compVideoTrack = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid),
              let compAudioTrack = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) else {
            isExporting = false
            return
        }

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

                    if let audioTrack = try? await asset.loadTracks(withMediaType: .audio).first {
                        try compAudioTrack.insertTimeRange(timeRange, of: audioTrack, at: currentTime)
                        compAudioTrack.scaleTimeRange(CMTimeRange(start: currentTime, duration: duration), toDuration: scaledDuration)
                    }

                    currentTime = CMTimeAdd(currentTime, scaledDuration)
                }
            }

            if let bgmURL = audioURL {
                let bgmAsset = AVURLAsset(url: bgmURL)
                if let bgmTrack = try? await bgmAsset.loadTracks(withMediaType: .audio).first,
                   let extraAudioTrack = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) {
                    let bgmDuration = try await bgmAsset.load(.duration)
                    let insertDur = min(bgmDuration, currentTime)
                    try extraAudioTrack.insertTimeRange(CMTimeRange(start: .zero, duration: insertDur), of: bgmTrack, at: .zero)
                }
            }

            let finalSize = selectedRatio.size(for: baseRenderSize)
            let outputURL = FileManager.default.temporaryDirectory.appendingPathComponent("CamCut_Pro_\(UUID().uuidString).mp4")

            let videoComposition = AVMutableVideoComposition(asset: composition) { request in
                var image = request.sourceImage.clampedToExtent()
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
                request.finish(with: image, context: nil)
            }
            videoComposition.renderSize = finalSize
            videoComposition.frameDuration = CMTime(value: 1, timescale: 30)

            if !textOverlay.text.isEmpty {
                let parentLayer = CALayer()
                let videoLayer = CALayer()
                parentLayer.frame = CGRect(origin: .zero, size: finalSize)
                videoLayer.frame = CGRect(origin: .zero, size: finalSize)
                parentLayer.addSublayer(videoLayer)

                let textLayer = CATextLayer()
                textLayer.string = textOverlay.text
                textLayer.fontSize = textOverlay.fontSize
                textLayer.foregroundColor = UIColor(textOverlay.color).cgColor
                textLayer.alignmentMode = .center
                textLayer.contentsScale = 2.0
                let yPos = finalSize.height * (1.0 - textOverlay.positionY)
                textLayer.frame = CGRect(x: 20, y: yPos, width: finalSize.width - 40, height: 100)
                parentLayer.addSublayer(textLayer)

                videoComposition.animationTool = AVVideoCompositionCoreAnimationTool(postProcessingAsVideoLayer: videoLayer, in: parentLayer)
            }

            guard let exportSession = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetHighestQuality) else {
                isExporting = false
                return
            }

            exportSession.outputURL = outputURL
            exportSession.outputFileType = .mp4
            exportSession.videoComposition = videoComposition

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
            statusMessage = "✅ រក្សាទុកវីដេអូ CamCut ចូល Gallery រួចរាល់ (គ្មាន Watermark)!"
        } catch {
            statusMessage = "មិនអាចរក្សាទុកបានទេ៖ \(error.localizedDescription)"
        }
    }
}
