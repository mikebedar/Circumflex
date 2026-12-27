import Accelerate
import UIKit
@testable import Circumflex

/// Where there's ink on a page, pixel by pixel. That's what people see, whatever the numbers say.
struct Ink {
    /// Pixels to a point.
    static let scale: CGFloat = 2

    let width: Int
    let height: Int
    /// How much of each pixel is covered, from 0 to 1, in rows from the top.
    private let amounts: [Float]

    /// The ink of whatever is drawn on an empty page.
    init(_ size: CGSize, _ draw: (CGContext) -> Void) {
        let width = Int((size.width * Self.scale).rounded(.up)), height = Int((size.height * Self.scale).rounded(.up))
        let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
                                space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue)!
        context.translateBy(x: 0, y: CGFloat(height))
        context.scaleBy(x: Self.scale, y: -Self.scale)
        draw(context)
        let bytes = UnsafeBufferPointer(start: context.data!.assumingMemoryBound(to: UInt8.self), count: width * height)
        amounts = vDSP.multiply(1 / 255, vDSP.integerToFloatingPoint(bytes, floatingPointType: Float.self))
        (self.width, self.height) = (width, height)
    }

    /// A page's text, drawn by the package.
    static func text(of page: PageLayout, _ flow: PageFlow) -> Ink {
        Ink(page.size) { context in
            for item in page.items {
                guard let frame = flow[frame: item.id] else { continue }
                context.saveGState()
                context.concatenate(item.toPage)
                frame.draw(in: context)
                context.restoreGState()
            }
        }
    }

    /// What shows of a page's pictures, drawn by Core Graphics.
    static func pictures(of page: PageLayout) -> Ink {
        Ink(page.size) { context in
            for item in page.items {
                context.saveGState()
                context.concatenate(item.toPage)
                Render.draw(item.picture, in: item.frame.standardized.size, context)
                context.restoreGState()
            }
        }
    }

    /// The most ink there is anywhere.
    var most: Float { vDSP.maximum(amounts) }

    /// The place where two pages both have the most ink, and how much that is. If it's hardly any, they don't touch.
    func overlap(with other: Ink) -> (amount: Float, place: CGPoint) {
        largest(vDSP.minimum(amounts, other.amounts))
    }

    /// The place where two pages differ the most, and by how much.
    func difference(from other: Ink) -> (amount: Float, place: CGPoint) {
        largest(vDSP.absolute(vDSP.subtract(amounts, other.amounts)))
    }

    /// The place that looks the most different on two pages, going by how much ink there is around it. A letter that's a pixel
    /// further on or drawn a little softer hardly counts then, and one that's gone or somewhere else does.
    func jump(from other: Ink) -> (amount: Float, place: CGPoint) {
        largest(vDSP.absolute(vDSP.subtract(blurred, other.blurred)))
    }

    /// How much ink there is on average in the 5 by 5 pixels around each one.
    private var blurred: [Float] {
        var amounts = amounts, blurred = amounts
        amounts.withUnsafeMutableBytes { amounts in
            blurred.withUnsafeMutableBytes { blurred in
                func buffer(_ bytes: UnsafeMutableRawBufferPointer) -> vImage_Buffer {
                    vImage_Buffer(data: bytes.baseAddress, height: vImagePixelCount(height), width: vImagePixelCount(width),
                                  rowBytes: width * MemoryLayout<Float>.stride)
                }
                var source = buffer(amounts), target = buffer(blurred)
                vImageConvolve_PlanarF(&source, &target, nil, 0, 0, [Float](repeating: 1 / 25, count: 25), 5, 5, 0,
                                       vImage_Flags(kvImageBackgroundColorFill))
            }
        }
        return blurred
    }

    /// The smallest box around the ink in part of a page, in points, or `nil` if there isn't any. Less than `threshold` doesn't
    /// count.
    func bounds(in part: CGRect = .infinite, threshold: Float = 0.2) -> CGRect? {
        let all = CGRect(x: 0, y: 0, width: width, height: height), scale = CGAffineTransform(scaleX: Self.scale, y: Self.scale)
        let part = part.isInfinite ? all : part.applying(scale).integral.intersection(all)
        guard !part.isEmpty else { return nil }
        let columns = Int(part.minX)..<Int(part.maxX), rows = Int(part.minY)..<Int(part.maxY)
        return amounts.withUnsafeBufferPointer { amounts in
            func most(from start: Int, every stride: Int, _ count: Int) -> Float {
                var most: Float = 0
                vDSP_maxv(amounts.baseAddress! + start, stride, &most, vDSP_Length(count))
                return most
            }
            let inked = rows.filter { most(from: $0 * width + columns.lowerBound, every: 1, columns.count) > threshold }
            guard let top = inked.first, let bottom = inked.last else { return nil }
            let across = columns.filter { most(from: top * width + $0, every: width, bottom - top + 1) > threshold }
            return CGRect(x: across[0], y: top, width: across[across.count - 1] - across[0] + 1, height: bottom - top + 1)
                .applying(scale.inverted())
        }
    }

    private func largest(_ amounts: [Float]) -> (Float, CGPoint) {
        let (index, amount) = vDSP.indexOfMaximum(amounts)
        return (amount, CGPoint(x: (CGFloat(Int(index) % width) + 0.5) / Self.scale,
                                y: (CGFloat(Int(index) / width) + 0.5) / Self.scale))
    }
}
