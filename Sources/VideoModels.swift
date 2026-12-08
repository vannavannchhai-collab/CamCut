import Foundation
import SwiftUI

enum AspectRatioOption: String, CaseIterable, Identifiable {
    case original = "ដើម (Original)"
    case tiktok = "9:16 (TikTok)"
    case youtube = "16:9 (YouTube)"
    case square = "1:1 (Square)"
    
    var id: String { rawValue }
    
    func size(for baseSize: CGSize) -> CGSize {
        switch self {
        case .original: return baseSize
        case .tiktok: return CGSize(width: 1080, height: 1920)
        case .youtube: return CGSize(width: 1920, height: 1080)
        case .square: return CGSize(width: 1080, height: 1080)
        }
    }
}

enum VideoFilterOption: String, CaseIterable, Identifiable {
    case none = "ធម្មតា"
    case vivid = "Vivid (ច្បាស់)"
    case cinematic = "Cinematic"
    case bw = "ស-ខ្មៅ (B&W)"
    case warm = "កក់ក្តៅ (Warm)"
    
    var id: String { rawValue }
    
    var ciFilterName: String? {
        switch self {
        case .none: return nil
        case .vivid: return "CIColorControls"
        case .cinematic: return "CIPhotoEffectProcess"
        case .bw: return "CIPhotoEffectNoir"
        case .warm: return "CITemperatureAndTint"
        }
    }
}

struct VideoClipItem: Identifiable {
    let id = UUID()
    let url: URL
    var startTime: Double = 0
    var endTime: Double
    var speed: Double = 1.0
    var volume: Float = 1.0
}

struct TextOverlayConfig {
    var text: String = ""
    var color: Color = .white
    var fontSize: CGFloat = 48
    var positionY: CGFloat = 0.5
}
