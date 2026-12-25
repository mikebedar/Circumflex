import Testing
import UIKit
@testable import Circumflex

@Suite("Settling on useful places")
struct SettlingTests {
    @Test("It never jumps, never goes backwards, and never strays far from the finger")
    func gentle() {
        let settling = Settling(hold: 4, reach: 10)
        for seed in 0..<20 {
            var random = TouchSample(seed)
            let places = (0..<Int(random.number(1...30))).map { _ in random.number(0...200) }
            var last: CGFloat?, rested = 0, strayed = 0, jumped = 0, reversed = 0
            for step in -40...440 {
                let finger = CGFloat(step) / 2, at = finger + settling.shift(toward: places.map { $0 - finger })
                if abs(at - finger) > 4.0001 { strayed += 1 }
                if let last, at < last - 0.0001 { reversed += 1 }
                // It catches up at under twice the finger's speed.
                if let last, at - last > 0.5 * 10 / 6 + 0.0001 { jumped += 1 }
                if places.contains(where: { abs($0 - at) < 1e-9 }) { rested += 1 }
                last = at
            }
            #expect((strayed, jumped, reversed) == (0, 0, 0), "seed \(seed)")
            #expect(rested > 5, "seed \(seed)")
        }
    }

    @Test("It rests exactly on a place, and is under the finger again once it's away from it", arguments: [-1.0, 1])
    func rests(_ side: CGFloat) {
        let settling = Settling(hold: 4, reach: 10)
        func at(_ distance: CGFloat) -> CGFloat { distance * side + settling.shift(toward: [-distance * side]) }
        #expect(at(0) == 0)
        #expect(at(3.99) == 0)
        #expect(at(7) * side > 0 && at(7) * side < 7)
        #expect(at(10) == 10 * side)
        #expect(at(50) == 50 * side)
    }

    @Test("With nowhere to settle, nothing moves")
    func nowhere() {
        #expect(Settling(hold: 4, reach: 10).shift(toward: []) == 0)
        #expect(Settling(hold: 4, reach: 10).shift(toward: [.nan, .infinity]) == 0)
    }

    /// A page of 600 by 800 with three columns of text, 148 wide and 21 apart, and two pictures. One of those lies on its
    /// side, so that it takes up 77 by 41 with its corner at 411, 733.
    private var page: PageLayout {
        PageLayout(size: TouchSample.pageSize, items: [
            .text(id: "text", frame: CGRect(x: 60, y: 90, width: 500, height: 611), columns: 3, gutter: 21, insets: 7),
            .picture(id: "other", image: UIImage(), frame: CGRect(x: 429, y: 715, width: 41, height: 77),
                     rotation: .radians(.pi / 2)),
            .picture(id: "moved", image: UIImage(), frame: CGRect(x: 251, y: 331, width: 63, height: 57)),
        ])
    }
    private static let across: [CGFloat] = [0, 600, 60, 560, 411, 488, 67, 215, 236, 384, 405, 553]
    private static let down: [CGFloat] = [0, 800, 90, 701, 97, 694, 733, 774]
    private static let middles: [CGFloat] = [300, 310, 449.5, 141, 479]

    @Test("Edges settle on the edges of the page, of other items and of their columns", arguments: [0, 0.5, .pi / 2], [true, false])
    func edges(_ rotation: CGFloat, isAcross: Bool) throws {
        var page = page, checked = 0
        page["moved"]?.radians = rotation
        let item = try #require(page["moved"]), bounds = item.bounds, middle = CGPoint(x: bounds.midX, y: bounds.midY)
        let places = isAcross ? Self.across : Self.down
        let edges = isAcross ? [bounds.minX, bounds.maxX] : [bounds.minY, bounds.maxY]
        let offsets = places.flatMap { place in edges.map { place - $0 } }
        for place in places {
            for (index, edge) in edges.enumerated() {
                // Places very close together share what pull they have, so leave those out, and any that are off the page.
                let offset = place - edge, near = offsets.filter { abs($0 - offset) < 3 }
                let to = isAcross ? CGPoint(x: middle.x + offset - 0.4, y: middle.y + 13.7)
                    : CGPoint(x: middle.x + 21.3, y: middle.y + offset - 0.4)
                guard near.count == 1, CGRect(origin: .zero, size: page.size).contains(to) else { continue }
                var hold = Hold(item, by: .whole, on: page, fingers: [middle], point: 1)
                hold.move([to])
                let now = hold.item.bounds, at = (isAcross ? [now.minX, now.maxX] : [now.minY, now.maxY])[index]
                #expect(abs(at - place) < 0.001, "\(place)")
                #expect(hold.lines.contains { $0.isVertical == isAcross && abs($0.position - place) < 0.001 }, "\(place)")
                checked += 1
            }
        }
        #expect(checked >= places.count)
    }

    @Test("The center settles on the centers of the page, of other items and of their columns", arguments: middles)
    func centers(_ place: CGFloat) throws {
        let item = try #require(page["moved"]), finger = CGPoint(x: item.frame.midX, y: item.frame.midY)
        var hold = Hold(item, by: .whole, on: page, fingers: [finger], point: 1)
        hold.move([CGPoint(x: place + 0.4, y: finger.y + 13.7)])
        #expect(abs(hold.item.frame.midX - place) < 0.001)
        #expect(hold.lines.contains { $0.isVertical && abs($0.position - place) < 0.001 })
    }

    @Test("Only the edges that a handle moves settle, and there's no line where they don't get to")
    func resizing() throws {
        let page = page, item = try #require(page["moved"])
        var hold = Hold(item, by: .handle(.right), on: page, fingers: [CGPoint(x: 314, y: 360)], point: 1)
        hold.move([CGPoint(x: 385, y: 371)])
        #expect(abs(hold.item.frame.maxX - 384) < 0.001)
        #expect(hold.item.frame.minY == 331 && abs(hold.item.frame.height - 57) < 0.001)
        #expect(hold.lines == [SettledLine(isVertical: true, position: 384)])
        // Drawn back past its own left edge, the box is as narrow as it goes, and isn't on the frame's edge.
        hold.move([CGPoint(x: 60, y: 371)])
        #expect(abs(hold.item.frame.width - Hold.smallest) < 0.001)
        #expect(hold.lines.isEmpty)
    }

    @Test("How close is close depends on the screen, not the page")
    func scale() {
        let page = PageLayout(size: TouchSample.pageSize, items: [
            .picture(id: "moved", image: UIImage(), frame: CGRect(x: 51, y: 50, width: 100, height: 100)),
        ])
        for (point, settles) in [(0.25, false), (1, false), (4, true)] as [(CGFloat, Bool)] {
            var hold = Hold(page.items[0], by: .whole, on: page, fingers: [CGPoint(x: 100, y: 100)], point: point)
            hold.move([CGPoint(x: 61, y: 100)])
            #expect((hold.item.frame.minX == 0) == settles, "\(point)")
        }
    }
}
