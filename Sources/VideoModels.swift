import Foundation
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
