import Algorithms
import Domain
import ImageIO
import SwiftUI
import UIKit
import UniformTypeIdentifiers
import zlib

enum ShareCardRenderer {
    @MainActor
    static func pngData(for model: ShareCardModel) -> Data? {
        let view = ShareCardCanvasView(model: model)
            .frame(width: 360, height: 480)
            .environment(\.colorScheme, .light)
            .dynamicTypeSize(.medium)
            .environment(\.displayScale, 3)
            .environment(\.layoutDirection, .leftToRight)
        let renderer = ImageRenderer(content: view)
        renderer.proposedSize = ProposedViewSize(width: 360, height: 480)
        renderer.scale = 3
        renderer.isOpaque = false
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
        ctx.interpolationQuality = .high
        drawUnditheredBackground(in: ctx, kind: model.kind)
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: 1080, height: 1440))
        guard let out = ctx.makeImage() else { return nil }
        if let optimized = ShareCardPNGEncoder.encodeOpaqueSRGB(out), optimized.count <= ShareCardPolicy.exportPNGMaxBytes {
            return optimized
        }
        let data = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(dest, out, nil)
        guard CGImageDestinationFinalize(dest) else { return nil }
        return data as Data
    }

    static func previewImage(from data: Data) -> UIImage? {
        UIImage(data: data)
    }

    private static func drawUnditheredBackground(in ctx: CGContext, kind: ShareCardKind) {
        let width = 1080
        let height = 1440
        ctx.setFillColor(CGColor(srgbRed: 250 / 255, green: 247 / 255, blue: 240 / 255, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let breakthrough = kind == .singlePB
        let center = CGPoint(x: 540, y: breakthrough ? 1440 * 0.64 : 1440 * 0.67)
        let radius = hypot(540, max(center.y, 1440 - center.y))
        let colors: [CGColor]
        let locations: [CGFloat]
        if breakthrough {
            colors = [
                CGColor(srgbRed: 255 / 255, green: 243 / 255, blue: 221 / 255, alpha: 1),
                CGColor(srgbRed: 255 / 255, green: 247 / 255, blue: 237 / 255, alpha: 1),
                CGColor(srgbRed: 250 / 255, green: 247 / 255, blue: 240 / 255, alpha: 1)
            ]
            locations = [0, 0.53, 1]
        } else {
            colors = [
                CGColor(srgbRed: 255 / 255, green: 253 / 255, blue: 247 / 255, alpha: 1),
                CGColor(srgbRed: 250 / 255, green: 247 / 255, blue: 240 / 255, alpha: 0.72),
                CGColor(srgbRed: 250 / 255, green: 247 / 255, blue: 240 / 255, alpha: 1)
            ]
            locations = [0, 0.72, 1]
        }
        guard let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: colors as CFArray, locations: locations) else { return }
        ctx.drawRadialGradient(
            gradient,
            startCenter: center,
            startRadius: 0,
            endCenter: center,
            endRadius: radius,
            options: [.drawsAfterEndLocation]
        )
    }
}

enum ShareCardPNGEncoder {
    static func encodeOpaqueSRGB(_ image: CGImage) -> Data? {
        let width = image.width
        let height = image.height
        guard width > 0, height > 0,
              let rgb = CGColorSpace(name: CGColorSpace.sRGB)
        else { return nil }
        let bytesPerRow = width * 4
        var pixels = [UInt8](repeating: 0, count: height * bytesPerRow)
        guard let ctx = CGContext(
            data: &pixels,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: rgb,
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ) else { return nil }
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))

        var raw = Data()
        raw.reserveCapacity(height * (1 + width * 3))
        var previous = [UInt8](repeating: 0, count: width * 3)
        for y in 0..<height {
            var row = [UInt8](repeating: 0, count: width * 3)
            let src = y * bytesPerRow
            for x in 0..<width {
                row[x * 3] = pixels[src + x * 4]
                row[x * 3 + 1] = pixels[src + x * 4 + 1]
                row[x * 3 + 2] = pixels[src + x * 4 + 2]
            }
            raw.append(2) // Up filter compresses smooth illustration rows well.
            for i in 0..<row.count {
                raw.append(row[i] &- previous[i])
            }
            previous = row
        }
        guard let compressed = deflate(raw) else { return nil }

        var png = Data([137, 80, 78, 71, 13, 10, 26, 10])
        var ihdr = Data()
        ihdr.append(contentsOf: u32(UInt32(width)))
        ihdr.append(contentsOf: u32(UInt32(height)))
        ihdr.append(contentsOf: [8, 2, 0, 0, 0])
        appendChunk(&png, type: "IHDR", payload: ihdr)
        appendChunk(&png, type: "sRGB", payload: Data([0]))
        appendChunk(&png, type: "IDAT", payload: compressed)
        appendChunk(&png, type: "IEND", payload: Data())
        return png
    }

    private static func deflate(_ data: Data) -> Data? {
        var stream = z_stream()
        var status = deflateInit2_(
            &stream,
            Z_BEST_COMPRESSION,
            Z_DEFLATED,
            15,
            9,
            Z_DEFAULT_STRATEGY,
            ZLIB_VERSION,
            Int32(MemoryLayout<z_stream>.size)
        )
        guard status == Z_OK else { return nil }
        defer { deflateEnd(&stream) }

        var output = Data()
        let chunk = 64 * 1024
        var buffer = [UInt8](repeating: 0, count: chunk)
        data.withUnsafeBytes { src in
            stream.next_in = UnsafeMutablePointer<Bytef>(mutating: src.bindMemory(to: Bytef.self).baseAddress)
            stream.avail_in = uInt(data.count)
            repeat {
                buffer.withUnsafeMutableBytes { dest in
                    stream.next_out = dest.bindMemory(to: Bytef.self).baseAddress
                    stream.avail_out = uInt(chunk)
                    status = zlib.deflate(&stream, Z_FINISH)
                    let produced = chunk - Int(stream.avail_out)
                    if produced > 0 {
                        output.append(dest.bindMemory(to: UInt8.self).baseAddress!, count: produced)
                    }
                }
            } while status == Z_OK
        }
        return status == Z_STREAM_END ? output : nil
    }

    private static func appendChunk(_ png: inout Data, type: String, payload: Data) {
        png.append(contentsOf: u32(UInt32(payload.count)))
        let typeData = Data(type.utf8)
        png.append(typeData)
        png.append(payload)
        var crc = crc32(0, nil, 0)
        typeData.withUnsafeBytes { ptr in
            crc = crc32(crc, ptr.bindMemory(to: Bytef.self).baseAddress, uInt(typeData.count))
        }
        payload.withUnsafeBytes { ptr in
            if payload.isEmpty { return }
            crc = crc32(crc, ptr.bindMemory(to: Bytef.self).baseAddress, uInt(payload.count))
        }
        png.append(contentsOf: u32(UInt32(crc)))
    }

    private static func u32(_ value: UInt32) -> [UInt8] {
        [
            UInt8((value >> 24) & 0xff),
            UInt8((value >> 16) & 0xff),
            UInt8((value >> 8) & 0xff),
            UInt8(value & 0xff)
        ]
    }
}
