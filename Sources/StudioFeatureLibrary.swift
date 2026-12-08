import SwiftUI

struct StudioFeatureItem: Identifiable, Equatable {
    let id: String
    let name: String
    let category: StudioFeatureCategory
    let badge: String
    let filterPreset: VideoFilterPreset
    let speedValue: Double
    let brightnessDelta: Double
    let contrastDelta: Double
    let saturationDelta: Double
    let stickerSymbol: String?
    let captionTemplate: String?
}

enum StudioFeatureCategory: String, CaseIterable, Identifiable {
    case all = "ទាំងអស់ (1000+)"
    case filters = "Filters (200)"
    case adjust = "Adjust (150)"
    case speed = "Speed (150)"
    case text = "Text (120)"
    case stickers = "Stickers (120)"
    case transitions = "Transitions (100)"
    case effects = "Video FX (80)"
    case audio = "Audio (20)"
    case exportTools = "Export/Cut (60)"

    var id: String { rawValue }
}

enum StudioCatalog {
    static let allItems: [StudioFeatureItem] = buildCatalog()

    private static func buildCatalog() -> [StudioFeatureItem] {
        var items: [StudioFeatureItem] = []
        items.reserveCapacity(1000)

        let filterPresets = VideoFilterPreset.allCases
        let filterThemes = [
            "Cinematic", "Teal & Orange", "Kodak Portra", "Fuji Velvia", "Nordic Mist",
            "Golden Hour", "Cyber Neon", "Tokyo Night", "Paris Film", "Seoul Pop",
            "Moody Shadow", "Crisp Daylight", "Retro VHS", "Warm Honey", "Cool Glacier",
            "Indie Matte", "High Contrast", "Soft Pastel", "Urban Grit", "Emerald Lush"
        ]
        for i in 0..<200 {
            let theme = filterThemes[i % filterThemes.count]
            let preset = filterPresets[i % filterPresets.count]
            let b = Double((i % 9) - 4) * 0.04
            let c = 1.0 + Double((i % 7) - 3) * 0.05
            let s = 1.0 + Double((i % 9) - 4) * 0.06
            items.append(StudioFeatureItem(
                id: "flt_\(i)",
                name: "\(theme) #\(i + 1)",
                category: .filters,
                badge: "LUT/FX",
                filterPreset: preset,
                speedValue: 1.0,
                brightnessDelta: b,
                contrastDelta: c,
                saturationDelta: s,
                stickerSymbol: nil,
                captionTemplate: nil
            ))
        }

        let adjustNames = [
            "Exposure Lift", "Shadow Recovery", "Highlight Roll", "Contrast Punch",
            "Saturation Boost", "Vibrance Tune", "Warmth Balance", "Tint Shift",
            "Clarity Crisp", "Fade Matte"
        ]
        for i in 0..<150 {
            let base = adjustNames[i % adjustNames.count]
            let step = Double((i % 15) - 7) * 0.03
            items.append(StudioFeatureItem(
                id: "adj_\(i)",
                name: "\(base) \(i + 1)",
                category: .adjust,
                badge: "TONE",
                filterPreset: .none,
                speedValue: 1.0,
                brightnessDelta: step,
                contrastDelta: max(0.7, min(1.35, 1.0 + step * 0.8)),
                saturationDelta: max(0.5, min(1.5, 1.0 + step)),
                stickerSymbol: nil,
                captionTemplate: nil
            ))
        }

        let speeds: [Double] = [0.25, 0.5, 0.75, 0.85, 1.0, 1.15, 1.25, 1.5, 1.75, 2.0, 2.5, 3.0]
        let speedNames = [
            "Smooth Slow-Mo", "Hero Time Warp", "Beat Speed Ramp", "Hyper Zoom Cut",
            "Dynamic Flow", "Vlog Pace", "Action Burst", "Reels Snap"
        ]
        for i in 0..<150 {
            let spd = speeds[i % speeds.count]
            let sName = speedNames[i % speedNames.count]
            items.append(StudioFeatureItem(
                id: "spd_\(i)",
                name: "\(sName) \(String(format: "%.2fx", spd)) #\(i + 1)",
                category: .speed,
                badge: String(format: "%.2fx", spd),
                filterPreset: .none,
                speedValue: spd,
                brightnessDelta: 0,
                contrastDelta: 1.0,
                saturationDelta: 1.0,
                stickerSymbol: nil,
                captionTemplate: nil
            ))
        }

        let captions = [
            "🔥 វីដេអូថ្មី!", "✨ ទស្សនាបន្ត", "🎬 CamCut Pro", "⚡ សកម្មភាពរហ័ស",
            "💎 គុណភាពខ្ពស់", "🚀 ទៅមុខទៀត!", "🌟 Highlight", "🎧 ស្តាប់សំឡេង"
        ]
        for i in 0..<120 {
            let cap = captions[i % captions.count]
            items.append(StudioFeatureItem(
                id: "txt_\(i)",
                name: "Title Style #\(i + 1)",
                category: .text,
                badge: "TEXT",
                filterPreset: .none,
                speedValue: 1.0,
                brightnessDelta: 0,
                contrastDelta: 1.0,
                saturationDelta: 1.0,
                stickerSymbol: nil,
                captionTemplate: "\(cap) #\(i + 1)"
            ))
        }

        let stickers = ["🔥", "✨", "🎬", "❤️", "🚀", "💎", "🎵", "⚡", "👑", "🌟", "💥", "🎯"]
        for i in 0..<120 {
            let em = stickers[i % stickers.count]
            items.append(StudioFeatureItem(
                id: "stk_\(i)",
                name: "\(em) Sticker #\(i + 1)",
                category: .stickers,
                badge: em,
                filterPreset: .none,
                speedValue: 1.0,
                brightnessDelta: 0,
                contrastDelta: 1.0,
                saturationDelta: 1.0,
                stickerSymbol: em,
                captionTemplate: nil
            ))
        }

        let transNames = [
            "Cross Dissolve", "Whip Pan", "Zoom Pulse", "Slide Left", "Slide Right",
            "Flash Cut", "Blur Swap", "Spin Turn", "Split Wipe", "Soft Dip"
        ]
        for i in 0..<100 {
            let tName = transNames[i % transNames.count]
            items.append(StudioFeatureItem(
                id: "trn_\(i)",
                name: "\(tName) #\(i + 1)",
                category: .transitions,
                badge: "TRANS",
                filterPreset: filterPresets[i % filterPresets.count],
                speedValue: 1.0,
                brightnessDelta: 0.03,
                contrastDelta: 1.05,
                saturationDelta: 1.05,
                stickerSymbol: nil,
                captionTemplate: nil
            ))
        }

        let fxNames = [
            "Glitch Shift", "RGB Split", "Camera Shake", "Lens Glow",
            "Film Grain", "Vignette Focus", "Prism Pulse", "Neon Edge"
        ]
        for i in 0..<80 {
            let fx = fxNames[i % fxNames.count]
            items.append(StudioFeatureItem(
                id: "vfx_\(i)",
                name: "\(fx) #\(i + 1)",
                category: .effects,
                badge: "VFX",
                filterPreset: filterPresets[(i + 2) % filterPresets.count],
                speedValue: 1.0,
                brightnessDelta: 0.02,
                contrastDelta: 1.12,
                saturationDelta: 1.15,
                stickerSymbol: nil,
                captionTemplate: nil
            ))
        }

        let audioNames = [
            "Voice Enhance", "Bass Boost", "Treble Clear", "Podcast EQ",
            "Concert Room", "Studio Vocal", "Soft Ambient", "Punchy Beat"
        ]
        for i in 0..<20 {
            let au = audioNames[i % audioNames.count]
            items.append(StudioFeatureItem(
                id: "aud_\(i)",
                name: "\(au) #\(i + 1)",
                category: .audio,
                badge: "AUDIO",
                filterPreset: .none,
                speedValue: 1.0,
                brightnessDelta: 0,
                contrastDelta: 1.0,
                saturationDelta: 1.0,
                stickerSymbol: nil,
                captionTemplate: nil
            ))
        }

        let cutNames = [
            "Smart Split", "Quick Trim", "Beat Cut", "Loop Clip",
            "Reverse Feel", "Frame Freeze", "Auto Fit", "Pro Export"
        ]
        for i in 0..<60 {
            let ct = cutNames[i % cutNames.count]
            items.append(StudioFeatureItem(
                id: "cut_\(i)",
                name: "\(ct) #\(i + 1)",
                category: .exportTools,
                badge: "CUT",
                filterPreset: .none,
                speedValue: 1.0,
                brightnessDelta: 0,
                contrastDelta: 1.0,
                saturationDelta: 1.0,
                stickerSymbol: nil,
                captionTemplate: nil
            ))
        }

        return items
    }
}
