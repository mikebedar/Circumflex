import Testing
import UIKit
@testable import Circumflex

@Suite("Keeping outlines")
struct ContourCacheTests {
    /// A bar that starts at the left edge of a picture 40 points wide.
    private func bar(width: CGFloat) -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: 40, height: 40)).image {
            $0.fill(CGRect(x: 0, y: 0, width: width, height: 40))
        }
    }

    @Test("Every image gets an outline of its own, even in the place of one that has gone")
    func newImages() {
        let cache = ContourCache()
        weak var last: UIImage?
        for number in 0..<400 {
            autoreleasepool {
                // Most of these land where the one before was, so nothing may go by an image's address.
                let width = 10 + CGFloat(number % 7) * 4, image = bar(width: width)
                #expect(last == nil, "The cache keeps images")
                last = image
                let picture = PageItem.Picture(image, clippingPath: .alphaChannel())
                let item = PageItem(id: "bar", frame: CGRect(x: 0, y: 0, width: 40, height: 40),
                                    runaround: Runaround(.clippingPath, outset: 0), content: .picture(picture))
                let outline = cache.outline(.alphaChannel(), of: image), edge = cache.runaroundPath(of: item)
                #expect(abs(outline.boundingBoxOfPath.width * 40 - width) < 0.6, "Image \(number)")
                #expect(abs((edge?.boundingBoxOfPath.width ?? 0) - width) < 0.6, "Image \(number)")
            }
        }
    }

    /// An image that counts how many times it's drawn, which is how it's traced.
    private final class CountedImage: UIImage, @unchecked Sendable {
        private(set) var timesDrawn = 0

        override func draw(in rect: CGRect) {
            timesDrawn += 1
            super.draw(in: rect)
        }
    }

    @Test("A picture is only traced once, however it's moved, turned and resized, and however text runs around it")
    func tracing() throws {
        let image = CountedImage(cgImage: try #require(bar(width: 20).cgImage)), cache = ContourCache()
        let frame = PageItem.text(id: "text", frame: CGRect(x: 0, y: 0, width: 300, height: 300))
        var item = PageItem.picture(id: "bar", image: image,
                                    frame: CGRect(x: 40, y: 40, width: 80, height: 80), clippingPath: .alphaChannel(),
                                    runaround: Runaround(.clippingPath, outset: 5))
        let changes: [(inout PageItem) -> Void] = [
            { _ in }, { $0.frame.origin.x += 20 }, { $0.radians = 1 }, { $0.frame.size.width = 120 },
            { $0.picture?.scaling = .fit }, { $0.runaround?.outset = 9 }, { $0.runaround?.side = .largest },
            { $0.runaround?.ignoresHoles.toggle() }, { $0.runaround?.isInverted = true },
            { $0.runaround = Runaround(.contour(.alphaChannel()), outset: 0) },
        ]
        for change in changes {
            change(&item)
            #expect(Obstacle(item, over: frame, contours: cache) != nil)
            #expect(cache.runaroundPath(of: item) != nil && !cache.outline(.alphaChannel(), of: image).isEmpty)
        }
        #expect(image.timesDrawn == 1)
        _ = cache.outline(.alphaChannel(threshold: 0.7), of: image)
        #expect(image.timesDrawn == 2, "Another way of tracing it")
    }

    @Test("Moving and turning something doesn't make its area be worked out again, and resizing it does")
    func moving() throws {
        let cache = ContourCache()
        var item = PageItem.picture(id: "star", image: UIImage(), frame: CGRect(x: 40, y: 40, width: 80, height: 80),
                                    runaround: Runaround(.contour(.path(Shapes.star())), outset: 5))
        let area = try #require(cache.area(of: item))
        item.frame.origin = CGPoint(x: -7, y: 90)
        item.radians = 2
        #expect(cache.area(of: item) === area)
        item.frame.size.width = 81
        #expect(cache.area(of: item) !== area)
    }

    @Test("An outline that was drawn is known by its shape, whatever image it's around")
    func drawnOutlines() {
        let cache = ContourCache(), star = cache.outline(.path(Shapes.star()), of: UIImage())
        #expect(cache.outline(.path(Shapes.star()), of: UIImage()) === star)
        #expect(cache.outline(.path(Shapes.star(points: 6)), of: UIImage()) !== star)
    }

    @Test("Nothing that's on a page has to be worked out again, however much there is")
    func fullPage() throws {
        let cache = ContourCache(), bar = try #require(bar(width: 20).cgImage)
        let images = (0..<300).map { _ in CountedImage(cgImage: bar) }
        var items = images.map {
            PageItem.picture(id: "bar", image: $0, frame: CGRect(x: 0, y: 0, width: 40, height: 40),
                             clippingPath: .alphaChannel(), runaround: Runaround(.clippingPath, outset: 0))
        }
        let areas = items.map(cache.area)
        for _ in 0..<3 {
            cache.forgetUnused()
            #expect(zip(items, areas).allSatisfy { cache.area(of: $0) === $1 })
        }
        // When they're resized they need other areas, but the outlines are still the same.
        for index in items.indices { items[index].frame.size.width = 50 }
        #expect(zip(items, areas).allSatisfy { cache.area(of: $0) !== $1 })
        #expect(images.allSatisfy { $0.timesDrawn == 1 })
    }

    @Test("Results are kept while they're asked for, and only the latest of the others are")
    func recentResults() {
        final class Result {}
        var results = RecentResults<Int, Result>(limit: 10)
        /// Asks for some results, and says which of them had to be made.
        func ask(for keys: some Sequence<Int>) -> [Int] {
            var made: [Int] = []
            for key in keys { _ = results.value(for: key) { made.append(key); return Result() } }
            return made
        }
        #expect(ask(for: 0..<50) == Array(0..<50))
        for key in 100..<200 {
            results.forgetUnused()
            #expect(ask(for: 0..<50) == [])
            #expect(ask(for: [key]) == [key])
        }
        results.forgetUnused()
        // The last one was in use until now.
        #expect(ask(for: (189..<200).reversed()) == [])
        #expect(ask(for: 100..<189) == Array(100..<189))
    }
}
