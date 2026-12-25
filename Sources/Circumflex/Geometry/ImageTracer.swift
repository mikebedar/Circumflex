import Accelerate
import UIKit

extension ClippingPath {
    /// The outline itself, in the picture's unit square: the one you drew, or the one that's traced from `image`.
    ///
    /// You don't need it to clip a picture or to run text around it, because that happens by itself. It's for keeping a traced
    /// outline, or for letting someone change it, and then you'd use it as a ``ClippingPath/path(_:)``. It's empty when there's
    /// nothing in the image to trace around.
    public func outline(of image: UIImage) -> UnitPath {
        switch self {
        case .path(let drawn): drawn
        case .alphaChannel(let threshold, let noise, let smoothness):
            ImageTracer(image, seesColor: false)?.outline(threshold: threshold, noise: noise, smoothness: smoothness)
                ?? UnitPath()
        case .nonWhiteAreas(let threshold, let noise, let smoothness):
            ImageTracer(image, seesColor: true)?.outline(threshold: threshold, noise: noise, smoothness: smoothness)
                ?? UnitPath()
        }
    }
}

/// Finds the edges of what's in an image.
///
/// The image is drawn fairly small, the way UIKit would show it, and every pixel gets a number from 0 to 255 for how much is
/// there. The numbers are taken to change evenly from the middle of one pixel to the middle of the next, so an edge can run
/// anywhere between them, and comes out finer than the pixels are.
struct ImageTracer {
    private let width: Int
    private let height: Int
    /// The numbers, row by row, with a border two pixels wide. The inner part of it repeats the image's own edge, so that what
    /// runs off the image is there right up to the edge. The outer part is always 0, so that it ends there.
    private var values: [UInt8]
    private var stride: Int { width + 4 }

    /// Images are drawn no larger than this. It's enough for a picture that fills a page.
    private static let largestSide: CGFloat = 1024
    /// An image with more things in it than this is mostly noise, and only the largest are kept.
    private static let mostContours = 500

    /// How much there is of a pixel is how opaque it is, or, if it `seesColor`, how far from white it is once it's drawn over
    /// white.
    init?(_ image: UIImage, seesColor: Bool) {
        let size = image.size, longest = max(size.width, size.height)
        guard size.width > 0, size.height > 0, longest < .infinity else { return nil }
        // Symbols say they're small, but they're drawn sharp at any size.
        let side = image.isSymbolImage ? Self.largestSide : min(Self.largestSide, longest * image.scale)
        let width = max(1, Int((size.width / longest * side).rounded()))
        let height = max(1, Int((size.height / longest * side).rounded()))
        let stride = width + 4
        // It's drawn in color even if only its opacity matters, because UIKit doesn't draw tinted images properly otherwise.
        var pixels = [UInt8](repeating: seesColor ? 255 : 0, count: 4 * stride * (height + 4))
        let isDrawn = pixels.withUnsafeMutableBytes { bytes in
            let first = bytes.baseAddress.map { $0 + 4 * (2 * stride + 2) }
            guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let context = CGContext(data: first, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 4 * stride,
                                          space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return false }
            context.interpolationQuality = .medium
            context.translateBy(x: 0, y: CGFloat(height))
            context.scaleBy(x: 1, y: -1)
            UIGraphicsPushContext(context)
            image.draw(in: CGRect(x: 0, y: 0, width: width, height: height))
            UIGraphicsPopContext()
            return true
        }
        guard isDrawn else { return nil }
        self.width = width
        self.height = height
        values = seesColor ? Self.distanceFromWhite(pixels) : Self.opacity(pixels)
        for row in 2..<(height + 2) {
            values[row * stride + 1] = values[row * stride + 2]
            values[row * stride + width + 2] = values[row * stride + width + 1]
        }
        for column in 1..<(width + 3) {
            values[stride + column] = values[2 * stride + column]
            values[(height + 2) * stride + column] = values[(height + 1) * stride + column]
        }
    }

    private static func opacity(_ pixels: [UInt8]) -> [UInt8] {
        var pixels = pixels, opacity = [UInt8](repeating: 0, count: pixels.count / 4)
        pixels.withUnsafeMutableBytes { pixels in
            opacity.withUnsafeMutableBytes { opacity in
                func row(_ bytes: UnsafeMutableRawBufferPointer) -> vImage_Buffer {
                    vImage_Buffer(data: bytes.baseAddress, height: 1, width: vImagePixelCount(opacity.count),
                                  rowBytes: bytes.count)
                }
                var source = row(pixels), result = row(opacity)
                vImageExtractChannel_ARGB8888(&source, &result, 3, vImage_Flags(kvImageNoFlags))
            }
        }
        return opacity
    }

    /// A color is as far from white as the darkest of its red, green and blue is.
    private static func distanceFromWhite(_ pixels: [UInt8]) -> [UInt8] {
        let count = pixels.count / 4
        var darkest = [Float](repeating: 255, count: count), channel = darkest, distances = [UInt8](repeating: 0, count: count)
        for offset in 0..<3 {
            pixels.withUnsafeBufferPointer { bytes in
                if let first = bytes.baseAddress { vDSP_vfltu8(first + offset, 4, &channel, 1, vDSP_Length(count)) }
            }
            darkest = vDSP.minimum(darkest, channel)
        }
        vDSP.convertElements(of: vDSP.add(255, vDSP.negative(darkest)), to: &distances, rounding: .towardNearestInteger)
        return distances
    }

    func outline(threshold: CGFloat, noise: CGFloat, smoothness: CGFloat) -> UnitPath {
        // However low the threshold, a pixel with nothing in it isn't there.
        var contours = contours(at: min(255, max(0.5, threshold * 255))).map { (points: $0, area: abs($0.signedArea)) }
        contours.removeAll { $0.area < noise * CGFloat(width * height) }
        if contours.count > Self.mostContours {
            contours = Array(contours.sorted { $0.area > $1.area }.prefix(Self.mostContours))
        }
        let path = CGMutablePath(), tolerance = smoothness * CGFloat(max(width, height))
        for (points, area) in contours {
            // Something thin would lose its shape if its outline strayed by more than part of its thickness. And pixels don't say
            // where an edge is to better than about a quarter of one.
            CurveFitter(points, within: max(0.5, min(tolerance, area / CGFloat(points.count) / 2))).draw(in: path)
        }
        return UnitPath(path, in: CGRect(x: 0, y: 0, width: width, height: height))
    }
}

// MARK: Finding edges

private extension ImageTracer {
    /// Every closed line along which the numbers pass `level`, in pixels from the top left of the image. What's there is on the
    /// right as you follow one, so outer edges run clockwise and the edges of holes the other way.
    func contours(at level: CGFloat) -> [[CGPoint]] {
        let isThere = values.looked(upIn: (0...255).map { CGFloat($0) >= level ? 1 : 0 })
        // Every one of them passes to the left of something. Rows are searched a stretch at a time, because most of an image is
        // stretches where nothing changes.
        var isFollowed = [Bool](repeating: false, count: values.count), contours: [[CGPoint]] = [], position = 0
        while let start = isThere.firstIndex(of: 1, from: position) {
            if !isFollowed[start] { contours.append(follow(from: start, at: level, isThere, &isFollowed)) }
            position = isThere.firstIndex(of: 0, from: start) ?? values.count
        }
        return contours
    }

    /// The edge that passes to the left of the pixel at `start`, all the way around.
    func follow(from start: Int, at level: CGFloat, _ isThere: [UInt8], _ isFollowed: inout [Bool]) -> [CGPoint] {
        // The edge passes between a pixel that's there and one beside it that isn't. These are the ways from one to the other, in
        // the order they come around when turning right. The edge itself goes the way of the next one.
        let ways = [-1, -stride, 1, stride]
        var points: [CGPoint] = [], pixel = start, way = 0
        repeat {
            let beside = pixel + ways[way], ahead = ways[(way + 1) % 4]
            if way == 0 { isFollowed[pixel] = true }
            let point = crossing(from: pixel, to: beside, at: level)
            if point != points.last { points.append(point) }
            let isNextThere = isThere[pixel + ahead] == 1
            if isThere[beside + ahead] == 1, isNextThere || isJoined(pixel, beside, ahead, at: level) {
                pixel = beside + ahead
                way = (way + 3) % 4
            } else if isNextThere {
                pixel += ahead
            } else {
                way = (way + 1) % 4
            }
        } while pixel != start || way != 0
        if points.count > 1, points.first == points.last { points.removeLast() }
        return points
    }

    /// The place between two pixels where the numbers pass `level`. Nothing goes outside the image.
    func crossing(from pixel: Int, to beside: Int, at level: CGFloat) -> CGPoint {
        let here = CGFloat(values[pixel]), there = CGFloat(values[beside]), part = (here - level) / (here - there)
        func place(_ a: Int, _ b: Int, within length: Int) -> CGFloat {
            min(CGFloat(length), max(0, CGFloat(a) + CGFloat(b - a) * part - 1.5))
        }
        return CGPoint(x: place(pixel % stride, beside % stride, within: width),
                       y: place(pixel / stride, beside / stride, within: height))
    }

    /// Whether two pixels that touch only at their corners are parts of one thing. They are if there's enough in the middle.
    func isJoined(_ pixel: Int, _ beside: Int, _ ahead: Int, at level: CGFloat) -> Bool {
        let sum = Int(values[pixel]) + Int(values[beside]) + Int(values[pixel + ahead]) + Int(values[beside + ahead])
        return CGFloat(sum) / 4 >= level
    }
}

private extension [UInt8] {
    /// Each value swapped for what a table of 256 has for it.
    func looked(upIn table: [UInt8]) -> [UInt8] {
        var results = self
        results.withUnsafeMutableBytes { bytes in
            var row = vImage_Buffer(data: bytes.baseAddress, height: 1, width: vImagePixelCount(bytes.count),
                                    rowBytes: bytes.count)
            _ = withUnsafePointer(to: &row) { vImageTableLookUp_Planar8($0, $0, table, vImage_Flags(kvImageNoFlags)) }
        }
        return results
    }

    /// The first place at or after `start` that a value is found.
    func firstIndex(of value: UInt8, from start: Int) -> Int? {
        withUnsafeBytes { bytes in
            guard start < bytes.count, let base = bytes.baseAddress,
                  let found = memchr(base + start, Int32(value), bytes.count - start) else { return nil }
            return UnsafeRawPointer(found) - base
        }
    }
}
