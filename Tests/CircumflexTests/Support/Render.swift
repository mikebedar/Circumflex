import UIKit
@testable import Circumflex

/// Pages drawn to pixels, for tests that look at where ink is, and for looking at with your own eyes.
enum Render {
    /// Draws a page's text and nothing else, black on transparent, in page coordinates.
    static func text(of page: PageLayout, _ flow: PageFlow, scale: CGFloat = 2) -> CGImage {
        draw(page.size, scale: scale) { context in
            for item in page.items {
                guard let frame = flow[frame: item.id] else { continue }
                context.saveGState()
                context.concatenate(item.placement.toPage)
                frame.draw(in: context)
                context.restoreGState()
            }
        }
    }

    /// A proof: the text, with the boxes, columns and links drawn in.
    static func proof(of page: PageLayout, _ flow: PageFlow, scale: CGFloat = 2) -> CGImage {
        draw(page.size, scale: scale) { context in
            context.setFillColor(UIColor.white.cgColor)
            context.fill(CGRect(origin: .zero, size: page.size))
            for item in page.items {
                context.saveGState()
                context.concatenate(item.placement.toPage)
                let box = CGRect(origin: .zero, size: item.frame.standardized.size)
                context.setLineWidth(0.5)
                if item.picture != nil {
                    context.setFillColor(UIColor.systemGreen.withAlphaComponent(0.15).cgColor)
                    context.fill(box)
                    draw(item.picture, in: item.frame.standardized.size, context)
                }
                context.setStrokeColor(UIColor.systemBlue.cgColor)
                context.stroke(box)
                if let frame = flow[frame: item.id] {
                    context.setStrokeColor(UIColor.systemBlue.withAlphaComponent(0.35).cgColor)
                    for column in frame.columns { context.stroke(column.rect) }
                    frame.draw(in: context)
                }
                context.restoreGState()
            }
        }
    }

    /// Draws what shows of a picture: its image where the scaling puts it, cut off by its box and by its clipping path.
    static func draw(_ picture: PageItem.Picture?, in size: CGSize, _ context: CGContext) {
        guard let picture, let image = picture.image.cgImage else { return }
        let rect = picture.imageRect(in: size)
        context.saveGState()
        defer { context.restoreGState() }
        context.clip(to: CGRect(origin: .zero, size: size))
        if let clippingPath = picture.clippingPath {
            let outline = if case .path(let drawn) = clippingPath { drawn } else {
                Artwork.outline(of: picture.image, by: clippingPath)
            }
            // Core Graphics doesn't clip at all if the path is empty.
            guard !outline.elements.isEmpty else { return }
            context.addPath(outline.cgPath(in: rect))
            context.clip(using: .winding)
        }
        context.translateBy(x: rect.minX, y: rect.maxY)
        context.scaleBy(x: 1, y: -1)
        context.draw(image, in: CGRect(origin: .zero, size: rect.size))
    }

    private static func draw(_ size: CGSize, scale: CGFloat, _ body: (CGContext) -> Void) -> CGImage {
        let context = CGContext(data: nil, width: Int(size.width * scale), height: Int(size.height * scale), bitsPerComponent: 8,
                                bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.translateBy(x: 0, y: size.height * scale)
        context.scaleBy(x: scale, y: -scale)
        body(context)
        return context.makeImage()!
    }

    /// Saves an image where `CIRCUMFLEX_PROOFS` says to, and does nothing if it isn't set. `Scripts/test.sh` passes it on.
    static func save(_ image: CGImage, as name: String) {
        guard let folder = ProcessInfo.processInfo.environment["CIRCUMFLEX_PROOFS"] else { return }
        try? FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
        try? UIImage(cgImage: image).pngData()?.write(to: URL(fileURLWithPath: folder).appendingPathComponent(name + ".png"))
    }
}
