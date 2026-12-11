import CoreImage
import CoreImage.CIFilterBuiltins
import UIKit

enum MediaFilterService {
    static let context = CIContext(options: [.useSoftwareRenderer: false])

    static func apply(
        to ciImage: CIImage,
        preset: FilterPreset,
        adjustments: ColorAdjustments
    ) -> CIImage {
        var output = ciImage

        if let filterName = preset.ciFilterName {
            switch filterName {
            case "CIColorControls":
                if let f = CIFilter(name: "CIColorControls") {
                    f.setValue(output, forKey: kCIInputImageKey)
                    f.setValue(preset.intensity, forKey: kCIInputSaturationKey)
                    f.setValue(1.08, forKey: kCIInputContrastKey)
                    if let res = f.outputImage { output = res }
                }
            case "CITemperatureAndTint":
                if let f = CIFilter(name: "CITemperatureAndTint") {
                    f.setValue(output, forKey: kCIInputImageKey)
                    let neutral = preset.intensity > 0 ? CIVector(x: 5200, y: 0) : CIVector(x: 8200, y: 0)
                    f.setValue(neutral, forKey: "inputNeutral")
                    f.setValue(CIVector(x: 6500, y: 0), forKey: "inputTargetNeutral")
                    if let res = f.outputImage { output = res }
                }
            case "CISepiaTone":
                if let f = CIFilter(name: "CISepiaTone") {
                    f.setValue(output, forKey: kCIInputImageKey)
                    f.setValue(preset.intensity, forKey: kCIInputIntensityKey)
                    if let res = f.outputImage { output = res }
                }
            default:
                if let f = CIFilter(name: filterName) {
                    f.setValue(output, forKey: kCIInputImageKey)
                    if let res = f.outputImage { output = res }
                }
            }
        }

        if adjustments.brightness != 0.0 || adjustments.contrast != 1.0 || adjustments.saturation != 1.0 {
            if let f = CIFilter(name: "CIColorControls") {
                f.setValue(output, forKey: kCIInputImageKey)
                f.setValue(adjustments.brightness, forKey: kCIInputBrightnessKey)
                f.setValue(adjustments.contrast, forKey: kCIInputContrastKey)
                f.setValue(adjustments.saturation, forKey: kCIInputSaturationKey)
                if let res = f.outputImage { output = res }
            }
        }

        if adjustments.warmth != 0.0 {
            if let f = CIFilter(name: "CITemperatureAndTint") {
                f.setValue(output, forKey: kCIInputImageKey)
                let temp = 6500.0 - (adjustments.warmth * 2000.0)
                f.setValue(CIVector(x: temp, y: 0), forKey: "inputNeutral")
                f.setValue(CIVector(x: 6500, y: 0), forKey: "inputTargetNeutral")
                if let res = f.outputImage { output = res }
            }
        }

        if adjustments.vignette > 0.01 {
            if let f = CIFilter(name: "CIVignette") {
                f.setValue(output, forKey: kCIInputImageKey)
                f.setValue(adjustments.vignette, forKey: kCIInputIntensityKey)
                f.setValue(1.5, forKey: kCIInputRadiusKey)
                if let res = f.outputImage { output = res }
            }
        }

        return output
    }

    static func renderUIImage(
        _ image: UIImage,
        preset: FilterPreset,
        adjustments: ColorAdjustments,
        overlays: [OverlayItem]
    ) -> UIImage {
        guard let ciInput = CIImage(image: image) else { return image }
        let filtered = apply(to: ciInput, preset: preset, adjustments: adjustments)
        guard let cgImage = context.createCGImage(filtered, from: filtered.extent) else {
            return image
        }
        let baseImage = UIImage(cgImage: cgImage, scale: image.scale, orientation: image.imageOrientation)
        if overlays.isEmpty { return baseImage }

        let size = baseImage.size
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { _ in
            baseImage.draw(in: CGRect(origin: .zero, size: size))
            for item in overlays {
                let scaleFactor = max(1.0, size.width / 380.0)
                let font = UIFont.boldSystemFont(ofSize: item.fontSize * scaleFactor)
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: font,
                    .foregroundColor: UIColor(item.color)
                ]
                let textSize = (item.text as NSString).size(withAttributes: attrs)
                let origin = CGPoint(
                    x: item.normalizedPosition.x * size.width - textSize.width / 2,
                    y: item.normalizedPosition.y * size.height - textSize.height / 2
                )
                if item.backgroundColor != .clear {
                    let bgRect = CGRect(
                        x: origin.x - 10 * scaleFactor,
                        y: origin.y - 6 * scaleFactor,
                        width: textSize.width + 20 * scaleFactor,
                        height: textSize.height + 12 * scaleFactor
                    )
                    UIColor(item.backgroundColor).setFill()
                    UIBezierPath(roundedRect: bgRect, cornerRadius: 8 * scaleFactor).fill()
                }
                (item.text as NSString).draw(at: origin, withAttributes: attrs)
            }
        }
    }
}
