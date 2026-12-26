import Domain
import ImageIO
import SwiftUI
import UIKit
import UniformTypeIdentifiers

enum ShareCardRenderer {
    @MainActor
    static func pngData(for model: ShareCardModel) -> Data? {
        let view = ShareCardCanvasView(model: model)
            .frame(width: 360, height: 480)
            .background(DesignTokens.ColorToken.paper)
            .environment(\.colorScheme, .light)
            .dynamicTypeSize(.medium)
            .environment(\.displayScale, 3)
            .environment(\.layoutDirection, .leftToRight)
        let renderer = ImageRenderer(content: view)
        renderer.proposedSize = ProposedViewSize(width: 360, height: 480)
        renderer.scale = 3
        renderer.isOpaque = true
        renderer.colorMode = ColorRenderingMode.nonLinear
        guard let image = renderer.cgImage,
              image.width == 1080, image.height == 1440,
              let rgb = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(
                data: nil,
                width: 1080,
                height: 1440,
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: rgb,
                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
              )
        else { return nil }
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: 1080, height: 1440))
        let data = NSMutableData()
        guard let out = ctx.makeImage(),
              let dest = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil)
        else { return nil }
        CGImageDestinationAddImage(dest, out, nil)
        guard CGImageDestinationFinalize(dest) else { return nil }
        return data as Data
    }

    static func previewImage(from data: Data) -> UIImage? {
        UIImage(data: data)
    }
}
