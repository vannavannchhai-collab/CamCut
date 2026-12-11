import SwiftUI
import AVFoundation
import PhotosUI

struct MovieTransferable: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { movie in
            SentTransferredFile(movie.url)
        } importing: { received in
            let fileName = UUID().uuidString + "." + received.file.pathExtension
            let copy = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
            if FileManager.default.fileExists(atPath: copy.path) {
                try FileManager.default.removeItem(at: copy)
            }
            try FileManager.default.copyItem(at: received.file, to: copy)
            return Self(url: copy)
        }
    }
}

enum AspectRatioPreset: String, CaseIterable, Identifiable {
    case original = "Original"
    case portrait9_16 = "9:16"
    case landscape16_9 = "16:9"
    case square1_1 = "1:1"
    case social4_5 = "4:5"

    var id: String { rawValue }

    var ratio: CGFloat? {
        switch self {
        case .original: return nil
        case .portrait9_16: return 9.0 / 16.0
        case .landscape16_9: return 16.0 / 9.0
        case .square1_1: return 1.0
        case .social4_5: return 4.0 / 5.0
        }
    }

    var exportSize: CGSize {
        switch self {
        case .original, .portrait9_16: return CGSize(width: 1080, height: 1920)
        case .landscape16_9: return CGSize(width: 1920, height: 1080)
        case .square1_1: return CGSize(width: 1080, height: 1080)
        case .social4_5: return CGSize(width: 1080, height: 1350)
        }
    }
}

enum ExportResolution: String, CaseIterable, Identifiable {
    case hd720 = "720p"
    case fhd1080 = "1080p"
    case uhd4k = "4K"

    var id: String { rawValue }

    var presetName: String {
        switch self {
        case .hd720: return AVAssetExportPreset1280x720
        case .fhd1080: return AVAssetExportPreset1920x1080
        case .uhd4k: return AVAssetExportPreset3840x2160
        }
    }
}

struct FilterPreset: Identifiable, Hashable {
    let id: String
    let name: String
    let ciFilterName: String?
    let intensity: Double
    let category: String

    static let allFreePresets: [FilterPreset] = [
        FilterPreset(id: "none", name: "Original", ciFilterName: nil, intensity: 0, category: "Basic"),
        FilterPreset(id: "vivid", name: "Vivid", ciFilterName: "CIColorControls", intensity: 1.35, category: "Life"),
        FilterPreset(id: "warm", name: "Golden", ciFilterName: "CITemperatureAndTint", intensity: 1.0, category: "Life"),
        FilterPreset(id: "cool", name: "Arctic", ciFilterName: "CITemperatureAndTint", intensity: -1.0, category: "Life"),
        FilterPreset(id: "chrome", name: "Chrome", ciFilterName: "CIPhotoEffectChrome", intensity: 1.0, category: "Film"),
        FilterPreset(id: "fade", name: "Fade", ciFilterName: "CIPhotoEffectFade", intensity: 1.0, category: "Film"),
        FilterPreset(id: "instant", name: "Retro", ciFilterName: "CIPhotoEffectInstant", intensity: 1.0, category: "Film"),
        FilterPreset(id: "noir", name: "Noir", ciFilterName: "CIPhotoEffectNoir", intensity: 1.0, category: "B&W"),
        FilterPreset(id: "mono", name: "Mono", ciFilterName: "CIPhotoEffectMono", intensity: 1.0, category: "B&W"),
        FilterPreset(id: "process", name: "Cinema", ciFilterName: "CIPhotoEffectProcess", intensity: 1.0, category: "Movie"),
        FilterPreset(id: "transfer", name: "Vintage", ciFilterName: "CIPhotoEffectTransfer", intensity: 1.0, category: "Movie"),
        FilterPreset(id: "sepia", name: "Sepia", ciFilterName: "CISepiaTone", intensity: 0.8, category: "Retro")
    ]
}

struct ColorAdjustments: Equatable {
    var brightness: Double = 0.0    // -0.5 to 0.5
    var contrast: Double = 1.0      // 0.5 to 1.8
    var saturation: Double = 1.0    // 0.0 to 2.0
    var warmth: Double = 0.0        // -1.0 to 1.0
    var vignette: Double = 0.0      // 0.0 to 1.5

    var isDefault: Bool {
        brightness == 0.0 && contrast == 1.0 && saturation == 1.0 && warmth == 0.0 && vignette == 0.0
    }
}

struct VideoClipItem: Identifiable {
    let id = UUID()
    let url: URL
    var title: String
    var totalDuration: Double
    var trimStart: Double
    var trimEnd: Double
    var speed: Double = 1.0
    var isMuted: Bool = false
    var volume: Float = 1.0

    var effectiveDuration: Double {
        max(0.2, (trimEnd - trimStart) / max(0.25, speed))
    }
}

struct OverlayItem: Identifiable {
    let id = UUID()
    var text: String
    var isSticker: Bool
    var color: Color = .white
    var backgroundColor: Color = .clear
    var fontSize: CGFloat = 28
    var normalizedPosition: CGPoint = CGPoint(x: 0.5, y: 0.5)
}
