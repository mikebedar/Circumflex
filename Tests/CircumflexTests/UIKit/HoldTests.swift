import Testing
import UIKit
@testable import Circumflex

@Suite("Taking hold of an item")
struct HoldTests {
    private static let resizing = Handle.allCases.filter { $0 != .turn }
    private let page = PageLayout(size: TouchSample.pageSize)

    /// A page with an item on it that has nothing near it to settle on, however far it's moved.
    private func hold(_ item: PageItem, by part: Hold.Part, _ fingers: CGPoint...) -> Hold {
        Hold(item, by: part, on: PageLayout(size: CGSize(width: 1e6, height: 1e6), items: [item]), fingers: fingers, point: 1)
    }

    @Test("Resizing leaves the opposite handle where it is, however the item is turned", arguments: resizing)
    func opposite(_ handle: Handle) {
        for seed in 0..<300 {
            var random = TouchSample(seed)
            let item = random.box(), x = handle.edges.dx, y = handle.edges.dy, finger = item.place(x, y)
            let page = PageLayout(size: TouchSample.pageSize, items: [item, random.box("other")])
            var hold = Hold(item, by: .handle(handle), on: page, fingers: [finger], point: 1)
            for _ in 0..<5 {
                hold.move([random.point(in: CGRect(x: -200, y: -200, width: 1000, height: 1200))])
                let now = hold.item
                #expect(distance(now.place(-x, -y), item.place(-x, -y)) < 0.01, "seed \(seed)")
                #expect(now.frame.width >= Hold.smallest && now.frame.height >= Hold.smallest, "seed \(seed)")
                #expect(now.rotation == item.rotation, "seed \(seed)")
                if x == 0 { #expect(abs(now.frame.width - item.frame.width) < 0.01, "seed \(seed)") }
                if y == 0 { #expect(abs(now.frame.height - item.frame.height) < 0.01, "seed \(seed)") }
            }
        }
    }

    @Test("A handle goes where the finger goes, as far as the item lets it", arguments: resizing)
    func handleFollows(_ handle: Handle) {
        for seed in 0..<200 {
            var random = TouchSample(seed)
            let item = random.box(sides: 100...300), x = handle.edges.dx, y = handle.edges.dy, start = item.place(x, y)
            // The finger lands near the handle, not on it, and the handle mustn't jump to it.
            let finger = CGPoint(x: start.x + random.number(-20...20), y: start.y + random.number(-20...20))
            let offset = CGVector(dx: random.number(-40...40), dy: random.number(-40...40))
            var hold = hold(item, by: .handle(handle), finger)
            hold.move([CGPoint(x: finger.x + offset.dx, y: finger.y + offset.dy)])
            let moved = CGVector(dx: hold.item.place(x, y).x - start.x, dy: hold.item.place(x, y).y - start.y)
            // Along each side of the box that the handle moves, it has gone as far as the finger has.
            let across = CGVector(dx: cos(item.rotation), dy: sin(item.rotation)), down = CGVector(dx: -across.dy, dy: across.dx)
            for (edge, side) in [(x, across), (y, down)] {
                let wanted = edge == 0 ? 0 : offset.dx * side.dx + offset.dy * side.dy
                #expect(abs(moved.dx * side.dx + moved.dy * side.dy - wanted) < 0.01, "seed \(seed)")
            }
        }
    }

    @Test("A box that's already smaller than the smallest isn't made to grow")
    func small() {
        let rule = PageItem.picture("rule", Picture(UIImage()), frame: CGRect(x: 100, y: 100, width: 300, height: 1))
        var hold = hold(rule, by: .handle(.bottomRight), CGPoint(x: 400, y: 101))
        hold.move([CGPoint(x: 350, y: 101)])
        #expect(abs(hold.item.frame.height - 1) < 0.001)
        #expect(abs(hold.item.frame.width - 250) < 0.001)
    }

    @Test("Turning follows the finger around the middle, and settles on multiples of 45 degrees")
    func turning() {
        for seed in 0..<30 {
            var random = TouchSample(seed)
            let item = random.box(), radius = random.number(60...200), from = random.number(-.pi ... .pi)
            let center = CGPoint(x: item.frame.midX, y: item.frame.midY)
            func finger(_ angle: CGFloat) -> CGPoint {
                CGPoint(x: center.x + radius * cos(angle), y: center.y + radius * sin(angle))
            }
            var hold = hold(item, by: .handle(.turn), finger(from))
            for degree in -400...400 {
                let turn = CGFloat(degree) * .pi / 180 / 2.03, wanted = item.rotation + turn
                hold.move([finger(from + turn)])
                let off = (hold.item.rotation - wanted).remainder(dividingBy: 2 * .pi)
                let nearest = (wanted / (.pi / 4)).rounded() * .pi / 4
                #expect(abs(off) < 0.0501, "seed \(seed)")
                #expect(hold.item.rotation.magnitude <= .pi)
                #expect(distance(CGPoint(x: hold.item.frame.midX, y: hold.item.frame.midY), center) < 0.001)
                if abs(wanted - nearest) < 0.049 {
                    #expect(abs((hold.item.rotation - nearest).remainder(dividingBy: 2 * .pi)) < 1e-9, "seed \(seed)")
                } else if abs(wanted - nearest) > 0.141 {
                    #expect(abs(off) < 1e-6, "seed \(seed)")
                }
            }
        }
    }

    @Test("An item turned back upright is exactly upright, whichever way around it goes")
    func upright() {
        for seed in 0..<100 {
            var random = TouchSample(seed)
            let item = random.box(), from = random.number(-.pi ... .pi)
            func finger(_ angle: CGFloat) -> CGPoint {
                CGPoint(x: item.frame.midX + 100 * cos(angle), y: item.frame.midY + 100 * sin(angle))
            }
            var hold = hold(item, by: .handle(.turn), finger(from))
            hold.move([finger(from - item.rotation + 0.01)])
            #expect(hold.item.rotation == 0, "seed \(seed)")
        }
    }

    @Test("Two fingers keep hold of the same two places on the item")
    func twoFingers() {
        var checked = 0
        for seed in 0..<400 {
            var random = TouchSample(seed)
            let item = random.box(sides: 100...300)
            let a = CGPoint(x: random.number(-0.9...0), y: random.number(-0.9...0))
            let b = CGPoint(x: random.number(0.2...0.9), y: random.number(0.2...0.9))
            var hold = hold(item, by: .whole, item.place(a.x, a.y), item.place(b.x, b.y))
            let whole = CGRect(x: 0, y: 0, width: 600, height: 800), one = random.point(in: whole), other = random.point(in: whole)
            hold.move([one, other])
            let now = hold.item
            #expect(abs(now.frame.width / now.frame.height - item.frame.width / item.frame.height) < 0.001, "seed \(seed)")
            // Near a right angle, or as small as it goes, it can't quite keep up.
            let apart = distance(now.place(a.x, a.y), now.place(b.x, b.y))
            let askew = abs((now.rotation / (.pi / 4)).rounded() * .pi / 4 - now.rotation) > 0.15
            if askew, abs(apart - distance(one, other)) < 0.001 {
                checked += 1
                #expect(distance(now.place(a.x, a.y), one) < 0.01 && distance(now.place(b.x, b.y), other) < 0.01, "seed \(seed)")
            }
            let middle = CGPoint(x: (one.x + other.x) / 2, y: (one.y + other.y) / 2)
            #expect(distance(now.place((a.x + b.x) / 2, (a.y + b.y) / 2), middle) < 0.01, "seed \(seed)")
        }
        #expect(checked > 200)
    }

    @Test("Putting down or lifting a finger doesn't move the item, and it goes on from where it is")
    func fingersComeAndGo() {
        for seed in 0..<100 {
            var random = TouchSample(seed), item = random.box()
            // Well away from the edges of the page, where it would settle.
            (item.frame.origin.x, item.frame.origin.y) = (item.frame.minX + 5000, item.frame.minY + 5000)
            func fingers(_ count: Int) -> [CGPoint] {
                (0..<count).map { _ in random.point(in: CGRect(x: 5000, y: 5000, width: 600, height: 800)) }
            }
            var hold = hold(item, by: .whole, fingers(1)[0])
            hold.move(fingers(1))
            let dragged = hold.item
            hold.move(fingers(2))
            #expect(hold.item == dragged && dragged != item, "seed \(seed)")
            hold.move(fingers(2))
            let stretched = hold.item, last = fingers(1)[0]
            hold.move([last])
            #expect(hold.item == stretched && stretched != dragged, "seed \(seed)")
            hold.move([CGPoint(x: last.x + 31, y: last.y - 17)])
            let expected = CGPoint(x: stretched.frame.midX + 31, y: stretched.frame.midY - 17)
            #expect(distance(hold.item.place(0, 0), expected) < 0.001, "seed \(seed)")
            #expect(hold.item.frame.size == stretched.frame.size && hold.item.rotation == stretched.rotation, "seed \(seed)")
        }
    }

    @Test("A box that's inside out is held, found and settled on just as it is the right way around")
    func insideOut() {
        for seed in 0..<100 {
            var random = TouchSample(seed)
            let other = random.box("other"), item = random.box(sides: 60...300)
            func turnedOut(_ item: PageItem) -> PageItem {
                var item = item
                let box = item.frame
                item.frame = CGRect(x: box.maxX, y: seed % 2 == 0 ? box.minY : box.maxY,
                                    width: -box.width, height: seed % 2 == 0 ? box.height : -box.height)
                return item
            }
            let pages = [[item, other], [turnedOut(item), turnedOut(other)]].map { PageLayout(size: TouchSample.pageSize, items: $0) }
            let finger = random.point(in: CGRect(x: 0, y: 0, width: 600, height: 800)), place = item.place(0.3, -0.2)
            #expect(pages[0].item(at: finger, fingertip: 44) == pages[1].item(at: finger, fingertip: 44), "seed \(seed)")
            for part in [Hold.Part.whole] + Handle.allCases.map(Hold.Part.handle) {
                let held = pages.map { page in
                    var hold = Hold(page.items[0], by: part, on: page, fingers: [place], point: 1)
                    hold.move([finger])
                    return hold
                }
                #expect(held[0].lines.count == held[1].lines.count, "seed \(seed), \(part)")
                let corners = held.map { hold in [(-1, -1), (1, -1), (1, 1), (-1, 1)].map { hold.item.place($0, $1) } }
                for (one, two) in zip(corners[0], corners[1]) { #expect(distance(one, two) < 0.01, "seed \(seed), \(part)") }
            }
        }
    }

    @Test("An item stays within reach when the finger leaves the page")
    func withinReach() {
        for seed in 0..<100 {
            var random = TouchSample(seed)
            let item = random.box(sides: 100...300), u = random.number(-0.9...0.9), v = random.number(-0.9...0.9)
            let finger = item.place(u, v)
            var page = page
            page.items = [item]
            var hold = Hold(item, by: .whole, on: page, fingers: [finger], point: 1)
            let within = CGRect(origin: .zero, size: page.size).union(CGRect(origin: finger, size: .zero))
                .insetBy(dx: -4.01, dy: -4.01)
            for _ in 0..<20 {
                hold.move([random.point(in: CGRect(x: -3000, y: -3000, width: 6000, height: 6000))])
                #expect(within.contains(hold.item.place(u, v)), "seed \(seed)")
            }
        }
    }
}
