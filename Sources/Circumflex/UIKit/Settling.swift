import CoreGraphics

/// How something that's dragged close to a useful place comes to rest on it.
///
/// This has to help without ever getting in the way. Something rests on a place for as long as the finger is within `hold`
/// of it. Then it catches up, and by the time the finger is `reach` away it's where the finger says. So it never jumps, and
/// it's never further than `hold` from where it would be without this.
struct Settling {
    let hold: CGFloat
    let reach: CGFloat

    /// How far to move something, given how far off each place it could rest is.
    func shift(toward places: [CGFloat]) -> CGFloat {
        let before = places.filter { $0 <= 0 }.max() ?? -.infinity, after = places.filter { $0 >= 0 }.min() ?? .infinity
        let nearest = -before < after ? before : after, distance = abs(nearest)
        // Two places that are close together have half the room between them each.
        let reach = min(reach, (after - before) / 2), hold = hold * reach / self.reach
        guard distance < reach else { return 0 }
        guard distance > hold else { return nearest }
        let left = (distance - hold) * reach / (reach - hold)
        return nearest < 0 ? nearest + left : nearest - left
    }
}

/// The places on a page where the edges and center of an item look right: the edges and centers of the page, of the other
/// items, and of the columns in them.
struct SettlingPlaces {
    /// The places along one direction of the page. Edges settle on edges, and centers on centers.
    struct Axis {
        fileprivate(set) var edges: [CGFloat] = []
        fileprivate(set) var centers: [CGFloat] = []
    }

    private(set) var x = Axis()
    private(set) var y = Axis()

    init(on page: PageLayout, for id: PageItem.ID) {
        add(CGRect(origin: .zero, size: page.size))
        for item in page.items where item.id != id {
            add(item.bounds)
            guard item.isSquare, let text = item.textFrame else { continue }
            for column in text.columnRects(in: item.box.size) { add(column.applying(item.placement.toPage)) }
        }
    }

    private mutating func add(_ rect: CGRect) {
        x.edges += [rect.minX, rect.maxX]
        x.centers.append(rect.midX)
        y.edges += [rect.minY, rect.maxY]
        y.centers.append(rect.midY)
    }
}

/// A line across the page that something has settled on.
struct SettledLine: Hashable {
    let isVertical: Bool
    let position: CGFloat
}
