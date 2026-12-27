import XCTest

/// What someone would see on the screen, to go by that and not only by what the app says about itself.
@MainActor
struct Photograph {
    private let pixels: [UInt8]
    private let width: Int
    private let scale: CGFloat

    /// Takes one after another until two are the same, so that nothing is still moving.
    ///
    /// They're of the whole screen. In one of the app alone, everything is in the wrong place if the iPad lies on its side.
    static func take() -> Photograph {
        var last = now()
        for _ in 0..<20 {
            let next = now()
            if next.pixels == last.pixels { return next }
            last = next
        }
        XCTFail("The screen never came to rest")
        return last
    }

    /// Takes one of what there is to see right now.
    static func now() -> Photograph { Photograph(XCUIScreen.main.screenshot().image) }

    private init(_ image: UIImage) {
        let width = Int(image.size.width * image.scale), height = Int(image.size.height * image.scale)
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        pixels.withUnsafeMutableBytes {
            let context = CGContext(data: $0.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                    bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            context.translateBy(x: 0, y: CGFloat(height))
            context.scaleBy(x: 1, y: -1)
            UIGraphicsPushContext(context)
            image.draw(in: CGRect(x: 0, y: 0, width: width, height: height))
            UIGraphicsPopContext()
        }
        (self.pixels, self.width, scale) = (pixels, width, image.scale)
    }

    enum Kind { case paper, ink, color, other }

    func kind(at place: CGPoint) -> Kind { kind(Int(place.x * scale), Int(place.y * scale)) }

    private func kind(_ x: Int, _ y: Int) -> Kind {
        let start = (y * width + x) * 4
        guard x >= 0, x < width, y >= 0, start + 3 < pixels.count else { return .other }
        let channels = pixels[start..<start + 3], darkest = channels.min()!, lightest = channels.max()!
        if darkest > 235 { return .paper }
        if lightest - darkest > 50 { return .color }
        return lightest < 120 && lightest - darkest < 25 ? .ink : .other
    }

    /// The smallest rectangle around everything that's changed in part of the screen since another photograph, or `nil` if it
    /// looks the same.
    func change(since other: Photograph, in part: CGRect) -> CGRect? {
        box(in: part) { x, y in
            let start = (y * width + x) * 4
            return (start..<start + 4).contains { abs(Int(pixels[$0]) - Int(other.pixels[$0])) > 2 }
        }
    }

    /// The smallest rectangle around all there is of something in part of the screen, or `nil` if there's nothing.
    func extent(of kind: Kind, in part: CGRect) -> CGRect? { box(in: part) { self.kind($0, $1) == kind } }

    private func box(in part: CGRect, around counts: (Int, Int) -> Bool) -> CGRect? {
        let part = inPixels(part)
        var box = CGRect.null
        for y in part.rows {
            for x in part.columns where counts(x, y) { box = box.union(CGRect(x: x, y: y, width: 1, height: 1)) }
        }
        return box.isNull ? nil : box.applying(CGAffineTransform(scaleX: 1 / scale, y: 1 / scale))
    }

    /// From where to where the ink reaches in each line of text in part of the screen, from the top down. There has to be some
    /// paper between the lines.
    func lines(in part: CGRect) -> [ClosedRange<CGFloat>] {
        let part = inPixels(part)
        var lines: [ClosedRange<CGFloat>] = [], isInLine = false
        for y in part.rows {
            let ink = part.columns.filter { kind($0, y) == .ink }
            defer { isInLine = !ink.isEmpty }
            guard let first = ink.first, let last = ink.last else { continue }
            let start = CGFloat(first) / scale, end = CGFloat(last + 1) / scale
            if isInLine, let line = lines.popLast() {
                lines.append(min(line.lowerBound, start)...max(line.upperBound, end))
            } else {
                lines.append(start...end)
            }
        }
        return lines
    }

    /// How much there is of something in part of the screen, in square points. Text that has only moved comes to as much ink as
    /// before, and text that's covered doesn't.
    func amount(of kind: Kind, in part: CGRect) -> CGFloat {
        let part = inPixels(part)
        let count = part.rows.reduce(0) { sum, y in sum + part.columns.filter { self.kind($0, y) == kind }.count }
        return CGFloat(count) / (scale * scale)
    }

    /// The least distance between anything black and anything colored in part of the screen, or `nil` if there isn't both.
    func distanceFromInkToColor(in part: CGRect) -> CGFloat? {
        let part = inPixels(part)
        /// Where the ink is in each row, from left to right.
        let ink = part.rows.map { y in part.columns.filter { kind($0, y) == .ink } }
        var nearest: Int?
        for y in part.rows {
            for x in part.columns where kind(x, y) == .color {
                // It gets no nearer in a row that's further away than the nearest so far.
                for away in 0..<part.rows.count {
                    if let nearest, away * away >= nearest { break }
                    for row in Set([y - away, y + away]) where part.rows.contains(row) {
                        let ink = ink[row - part.rows.lowerBound], next = ink.partitioningIndex { $0 >= x }
                        for beside in [next - 1, next] where ink.indices.contains(beside) {
                            let distance = (ink[beside] - x) * (ink[beside] - x) + away * away
                            nearest = min(nearest ?? distance, distance)
                        }
                    }
                }
            }
        }
        return nearest.map { CGFloat($0).squareRoot() / scale }
    }

    private func inPixels(_ part: CGRect) -> (columns: Range<Int>, rows: Range<Int>) {
        let whole = CGRect(x: 0, y: 0, width: width, height: pixels.count / 4 / width)
        let part = part.applying(CGAffineTransform(scaleX: scale, y: scale)).intersection(whole)
        return part.isNull ? (0..<0, 0..<0) : (Int(part.minX)..<Int(part.maxX), Int(part.minY)..<Int(part.maxY))
    }
}

private extension [Int] {
    /// The first place where something is so, if it's so from there on.
    func partitioningIndex(where isSo: (Int) -> Bool) -> Int {
        var low = 0, high = count
        while low < high {
            let middle = (low + high) / 2
            if isSo(self[middle]) { high = middle } else { low = middle + 1 }
        }
        return low
    }
}
