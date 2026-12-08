import SwiftUI
import AVFoundation

enum AspectRatioPreset: String, CaseIterable, Identifiable {
    case portrait9x16 = "9:16"
    case landscape16x9 = "16:9"
    case square1x1 = "1:1"
    case feed4x5 = "4:5"

    var id: String { rawValue }

    var ratio: CGFloat {
        switch self {
        case .portrait9x16: return 9.0 / 16.0
        case .landscape16x9: return 16.0 / 9.0
        case .square1x1: return 1.0
        case .feed4x5: return 4.0 / 5.0
        }
    }

    var exportSize: CGSize {
        switch self {
        case .portrait9x16: return CGSize(width: 1080, height: 1920)
        case .landscape16x9: return CGSize(width: 1920, height: 1080)
        case .square1x1: return CGSize(width: 1080, height: 1080)
        case .feed4x5: return CGSize(width: 1080, height: 1350)
        }
    }
}

enum VideoFilterPreset: String, CaseIterable, Identifiable {
    case none = "ដើម (Original)"
    case vivid = "Vivid"
    case chrome = "Chrome"
    case fade = "Fade"
    case noir = "Noir"
    case instant = "Instant"
    case process = "Process"
    case transfer = "Transfer"

    var id: String { rawValue }

    var ciFilterName: String? {
        switch self {
        case .none: return nil
        case .vivid: return "CIPhotoEffectVibrant"
        case .chrome: return "CIPhotoEffectChrome"
        case .fade: return "CIPhotoEffectFade"
        case .noir: return "CIPhotoEffectNoir"
        case .instant: return "CIPhotoEffectInstant"
        case .process: return "CIPhotoEffectProcess"
        case .transfer: return "CIPhotoEffectTransfer"
        }
    }
}

struct ColorGradeSettings: Equatable {
    var brightness: Double = 0.0    // -0.5 ... 0.5
    var contrast: Double = 1.0      // 0.5 ... 1.5
    var saturation: Double = 1.0    // 0.0 ... 2.0

    mutating func reset() {
        brightness = 0.0
        contrast = 1.0
        saturation = 1.0
    }
}

struct TextOverlayItem: Identifiable, Equatable {
    let id = UUID()
    var text: String
    var colorHex: UInt = 0xFFFFFF
    var fontSize: CGFloat = 26
    var offsetX: CGFloat = 0
    var offsetY: CGFloat = -60
}

struct StickerOverlayItem: Identifiable, Equatable {
    let id = UUID()
    var symbol: String
    var scale: CGFloat = 1.0
    var offsetX: CGFloat = 0
    var offsetY: CGFloat = 40
}

struct VideoClipItem: Identifiable, Equatable {
    let id = UUID()
    var title: String
    var assetURL: URL?
    var duration: Double
    var trimStart: Double = 0.0
    var trimEnd: Double
    var speed: Double = 1.0
    var volume: Double = 1.0
    var isMuted: Bool = false
    var accentColor: Color

    var effectiveDuration: Double {
        let raw = max(0.5, trimEnd - trimStart)
        return raw / max(0.25, speed)
    }

    init(
        title: String,
        assetURL: URL? = nil,
        duration: Double = 10.0,
        trimStart: Double = 0.0,
        trimEnd: Double? = nil,
        speed: Double = 1.0,
        volume: Double = 1.0,
        isMuted: Bool = false,
        accentColor: Color = .cyan
    ) {
        self.title = title
        self.assetURL = assetURL
        self.duration = max(1.0, duration)
        self.trimStart = max(0.0, trimStart)
        self.trimEnd = trimEnd ?? max(1.0, duration)
        self.speed = speed
        self.volume = volume
        self.isMuted = isMuted
        self.accentColor = accentColor
    }
}

enum EditorToolTab: String, CaseIterable, Identifiable {
    case edit = "កាត់ត (Edit)"
    case text = "អត្ថបទ (Text)"
    case sticker = "ស្ទីគ័រ (Stickers)"
    case filter = "ហ្វីលធឺ (Filters)"
    case adjust = "កែពណ៌ (Adjust)"
    case ratio = "សមាមាត្រ (Ratio)"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .edit: return "scissors"
        case .text: return "textformat"
        case .sticker: return "face.smiling"
        case .filter: return "camera.filters"
        case .adjust: return "slider.horizontal.3"
        case .ratio: return "aspectratio"
        }
    }
}\n