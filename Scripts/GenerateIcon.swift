import CoreGraphics
import CoreText
import Foundation
import ImageIO
import UniformTypeIdentifiers

// Run `swift Scripts/GenerateIcon.swift` from the repository root to regenerate both app icons.

let purple: UInt32 = 0xCDB4FF, ink: UInt32 = 0x111111

func rgb(_ hex: UInt32, alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: alpha)
}

/// iOS rounds the corners itself and wants a full square. Mac icons bring their own shape and margin.
func writeIcon(pixels: Int, forMac: Bool, to path: String) {
    let full = CGFloat(pixels)
    let alpha: CGImageAlphaInfo = forMac ? .premultipliedLast : .noneSkipLast
    let context = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: alpha.rawValue)!
    var s = full
    if forMac {
        s = full * 824 / 1024
        context.translateBy(x: (full - s) / 2, y: (full - s) / 2)
        let radius = s * 0.225
        context.addPath(CGPath(roundedRect: CGRect(x: 0, y: 0, width: s, height: s), cornerWidth: radius, cornerHeight: radius, transform: nil))
        context.clip()
    }

    context.setFillColor(rgb(purple))
    context.fill(CGRect(x: 0, y: 0, width: s, height: s))

    // At small sizes the grid would only look like dirt.
    if pixels >= 128 {
        context.setStrokeColor(rgb(ink, alpha: 0.065))
        context.setLineWidth(max(1, s * 0.002))
        for i in 1..<16 {
            let p = CGFloat(i) * s / 16
            context.strokeLineSegments(between: [CGPoint(x: p, y: 0), CGPoint(x: p, y: s), CGPoint(x: 0, y: p), CGPoint(x: s, y: p)])
        }
    }

    let fontSize = s * 0.66
    let attributes: [CFString: Any] = [
        kCTFontAttributeName: CTFontCreateWithName("Georgia-Bold" as CFString, fontSize, nil),
        kCTForegroundColorAttributeName: rgb(ink),
        // Tighten the gap between the foot of the L and the dot.
        kCTKernAttributeName: -fontSize * 0.008,
    ]
    let line = CTLineCreateWithAttributedString(CFAttributedStringCreate(nil, "L." as CFString, attributes as CFDictionary)!)
    let bounds = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
    context.textPosition = CGPoint(x: (s - bounds.width) / 2 - bounds.minX + s * 0.02, y: (s - bounds.height) / 2 - bounds.minY)
    CTLineDraw(line, context)

    let file = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(file, context.makeImage()!, nil)
    precondition(CGImageDestinationFinalize(file), "Couldn’t write \(path)")
}

writeIcon(pixels: 1024, forMac: false, to: "Lumi/Assets.xcassets/AppIcon.appiconset/icon.png")
for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        writeIcon(pixels: size * scale, forMac: true, to: "LumiMac/Assets.xcassets/AppIcon.appiconset/icon_\(size)@\(scale)x.png")
    }
}
