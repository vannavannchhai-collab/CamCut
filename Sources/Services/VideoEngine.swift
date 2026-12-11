import AVFoundation
import CoreImage
import Photos
import SwiftUI
import UIKit

final class VideoEngine {
    static func exportVideo(
        clips: [VideoClipItem],
        preset: FilterPreset,
        adjustments: ColorAdjustments,
        overlays: [OverlayItem],
        aspectRatio: AspectRatioPreset,
        resolution: ExportResolution,
        progressHandler: @escaping (Double) -> Void
    ) async throws -> URL {
        let composition = AVMutableComposition()
        guard let compVideoTrack = composition.addMutableTrack(
            withMediaType: .video,
            preferredTrackID: kCMPersistentTrackID_Invalid
        ) else {
            throw NSError(domain: "CamCut", code: -1, userInfo: [NSLocalizedDescriptionKey: "Failed to create video track"])
        }

        let compAudioTrack = composition.addMutableTrack(
            withMediaType: .audio,
            preferredTrackID: kCMPersistentTrackID_Invalid
        )

        var cursor = CMTime.zero
        var renderSize = aspectRatio.exportSize
        var firstPreferredTransform: CGAffineTransform = .identity

        for (index, clip) in clips.enumerated() {
            let asset = AVURLAsset(url: clip.url)
            let videoTracks = try await asset.loadTracks(withMediaType: .video)
            guard let sourceVideo = videoTracks.first else { continue }

            let naturalSize = try await sourceVideo.load(.naturalSize)
            let preferredTransform = try await sourceVideo.load(.preferredTransform)
            if index == 0 {
                firstPreferredTransform = preferredTransform
                if aspectRatio == .original {
                    let transformed = naturalSize.applying(preferredTransform)
                    renderSize = CGSize(width: abs(transformed.width), height: abs(transformed.height))
                }
            }

            let start = CMTime(seconds: clip.trimStart, preferredTimescale: 600)
            let end = CMTime(seconds: clip.trimEnd, preferredTimescale: 600)
            let range = CMTimeRange(start: start, end: end)

            try compVideoTrack.insertTimeRange(range, of: sourceVideo, at: cursor)

            let scaledDuration = CMTimeMultiplyByFloat64(range.duration, multiplier: 1.0 / max(0.25, clip.speed))
            let insertedRange = CMTimeRange(start: cursor, duration: range.duration)
            compVideoTrack.scaleTimeRange(insertedRange, toDuration: scaledDuration)

            if !clip.isMuted, let compAudioTrack {
                let audioTracks = try await asset.loadTracks(withMediaType: .audio)
                if let sourceAudio = audioTracks.first {
                    try? compAudioTrack.insertTimeRange(range, of: sourceAudio, at: cursor)
                    compAudioTrack.scaleTimeRange(insertedRange, toDuration: scaledDuration)
                }
            }

            cursor = CMTimeAdd(cursor, scaledDuration)
        }

        compVideoTrack.preferredTransform = firstPreferredTransform

        let needsCustomComposition = preset.ciFilterName != nil || !adjustments.isDefault || !overlays.isEmpty || aspectRatio != .original

        let outputURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("CamCut_Export_\(UUID().uuidString).mp4")
        if FileManager.default.fileExists(atPath: outputURL.path) {
            try FileManager.default.removeItem(at: outputURL)
        }

        guard let exportSession = AVAssetExportSession(
            asset: composition,
            presetName: needsCustomComposition ? AVAssetExportPresetHighestQuality : resolution.presetName
        ) ?? AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetHighestQuality) else {
            throw NSError(domain: "CamCut", code: -2, userInfo: [NSLocalizedDescriptionKey: "Cannot initialize export session"])
        }

        if needsCustomComposition {
            let videoComp = AVMutableVideoComposition(asset: composition) { request in
                let source = request.sourceImage.clampedToExtent()
                let filtered = MediaFilterService.apply(to: source, preset: preset, adjustments: adjustments)
                request.finish(with: filtered.cropped(to: request.sourceImage.extent), context: MediaFilterService.context)
            }
            videoComp.renderSize = renderSize
            videoComp.frameDuration = CMTime(value: 1, timescale: 30)

            if !overlays.isEmpty {
                let parentLayer = CALayer()
                parentLayer.frame = CGRect(origin: .zero, size: renderSize)

                let videoLayer = CALayer()
                videoLayer.frame = CGRect(origin: .zero, size: renderSize)
                parentLayer.addSublayer(videoLayer)

                let overlayLayer = CALayer()
                overlayLayer.frame = CGRect(origin: .zero, size: renderSize)
                overlayLayer.isGeometryFlipped = true

                for item in overlays {
                    let scale = max(1.0, renderSize.width / 380.0)
                    let textLayer = CATextLayer()
                    textLayer.string = item.text
                    textLayer.fontSize = item.fontSize * scale
                    textLayer.foregroundColor = UIColor(item.color).cgColor
                    textLayer.backgroundColor = item.backgroundColor == .clear ? nil : UIColor(item.backgroundColor).cgColor
                    textLayer.cornerRadius = 8 * scale
                    textLayer.alignmentMode = .center
                    textLayer.contentsScale = 2.0

                    let estimatedWidth = min(renderSize.width * 0.9, CGFloat(item.text.count) * item.fontSize * scale * 0.65 + 24 * scale)
                    let estimatedHeight = item.fontSize * scale * 1.45
                    textLayer.frame = CGRect(
                        x: item.normalizedPosition.x * renderSize.width - estimatedWidth / 2,
                        y: item.normalizedPosition.y * renderSize.height - estimatedHeight / 2,
                        width: estimatedWidth,
                        height: estimatedHeight
                    )
                    overlayLayer.addSublayer(textLayer)
                }
                parentLayer.addSublayer(overlayLayer)
                videoComp.animationTool = AVVideoCompositionCoreAnimationTool(
                    postProcessingAsVideoLayer: videoLayer,
                    in: parentLayer
                )
            }

            exportSession.videoComposition = videoComp
        }

        exportSession.outputURL = outputURL
        exportSession.outputFileType = .mp4
        exportSession.shouldOptimizeForNetworkUse = true

        let timerTask = Task {
            while !Task.isCancelled {
                await MainActor.run {
                    progressHandler(Double(exportSession.progress))
                }
                try? await Task.sleep(nanoseconds: 120_000_000)
            }
        }

        await exportSession.export()
        timerTask.cancel()

        if exportSession.status == .completed {
            await MainActor.run { progressHandler(1.0) }
            return outputURL
        } else {
            throw exportSession.error ?? NSError(domain: "CamCut", code: -3, userInfo: [NSLocalizedDescriptionKey: "Export failed"])
        }
    }

    static func saveVideoToPhotos(url: URL) async throws {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else {
            throw NSError(domain: "CamCut", code: -4, userInfo: [NSLocalizedDescriptionKey: "Photo Library permission denied"])
        }
        try await PHPhotoLibrary.shared().performChanges {
            PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url)
        }
    }

    static func saveImageToPhotos(image: UIImage) async throws {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else {
            throw NSError(domain: "CamCut", code: -4, userInfo: [NSLocalizedDescriptionKey: "Photo Library permission denied"])
        }
        try await PHPhotoLibrary.shared().performChanges {
            PHAssetChangeRequest.creationRequestForAsset(from: image)
        }
    }
}
