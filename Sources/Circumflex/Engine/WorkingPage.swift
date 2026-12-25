import CoreGraphics

/// A page while its stories are being set.
///
/// Text can follow the lines of another text that's in front of it, and those have to be set first. So this decides which story
/// comes when, and has the outline of the lines ready for the text behind them.
struct WorkingPage {
    /// The page's items, back to front. A frame whose lines are followed has their outline for its shape, once they're set.
    private(set) var items: [PageItem]
    /// Every story, and the frames it flows through, by where they are in `items`. A frame belongs to the first story that has
    /// it.
    let chains: [(story: PageStory, frames: [Int])]
    /// The order that the stories are set in, by where they are in `chains`.
    private(set) var order: [Int] = []
    /// What text goes around in place of ``Runaround/Shape/lines``, in the frames where that's known.
    private(set) var outlines: [PageItem.ID: Runaround.Shape] = [:]
    /// Where on the page each item can matter to text.
    private var reaches: [CGRect?]
    /// The frames whose lines can't all be set before the text that would follow them. It goes around their boxes.
    private var boxes: Set<Int> = []
    private let contours: ContourCache

    init(_ page: PageLayout, _ contours: ContourCache) {
        let places = Dictionary(page.items.enumerated().map { ($1.id, $0) }) { first, _ in first }
        var chains: [(story: PageStory, frames: [Int])] = [], known: Set<PageStory.ID> = [], owners: [Int: Int] = [:]
        for story in page.stories where known.insert(story.id).inserted {
            let frames = story.frames.compactMap { id -> Int? in
                guard let index = places[id], page.items[index].textFrame != nil, owners[index] == nil else { return nil }
                owners[index] = chains.count
                return index
            }
            chains.append((story, frames))
        }
        (items, self.chains, self.contours) = (page.items, chains, contours)
        reaches = page.items.map { Obstacle.reach(of: $0, contours: contours) }
        let followed = items.indices.filter { items[$0].hasFollowedLines }
        for index in followed where owners[index] == nil { take([], in: index) }
        sort(followed.compactMap { index in owners[index].map { (index, $0) } })
    }

    /// What's in front of a text frame and near enough to be in the way of its text.
    func inFront(of index: Int) -> [PageItem] {
        let vicinity = items[index].vicinity
        return items.indices.dropFirst(index + 1).filter { reaches[$0]?.intersects(vicinity) == true }.map { items[$0] }
    }

    /// Takes a story's lines, now that they're set, for the text behind them to follow.
    mutating func take(_ flow: StoryFlow, of chain: Int) {
        for (index, frame) in zip(chains[chain].frames, flow.frames)
        where items[index].hasFollowedLines && !boxes.contains(index) {
            take(frame.lines, in: index)
        }
    }

    private mutating func take(_ lines: [LineFlow], in index: Int) {
        let shape = Runaround.Shape.contour(.path(UnitPath(.outline(ofLines: lines.compactMap(\.words)), in: items[index].box)))
        items[index].runaround?.shape = shape
        outlines[items[index].id] = shape
        reaches[index] = Obstacle.reach(of: items[index], contours: contours)
    }

    // MARK: The order

    /// A frame with lines that a story has to follow, so that it can't be set before the story in that frame.
    private struct Need {
        let frame: Int
        let story: Int
        /// Whether the frame is over the text that follows it, and not just beside it, where only punctuation can come near.
        let isOver: Bool
    }

    /// Puts every story after those whose lines it follows, as far as that can be done. `followed` are the frames whose lines
    /// are followed, and the story in each.
    private mutating func sort(_ followed: [(frame: Int, story: Int)]) {
        guard !followed.isEmpty else { order = Array(chains.indices); return }
        var needs = needs(followed), waiting = Array(chains.indices)
        var isSorted = [Bool](repeating: false, count: chains.count)
        // No story can be set before itself.
        for chain in waiting { boxes.formUnion(needs[chain].filter { $0.story == chain }.map(\.frame)) }
        while !waiting.isEmpty {
            for chain in waiting { needs[chain].removeAll { isSorted[$0.story] || boxes.contains($0.frame) } }
            var ready = waiting.filter { needs[$0].isEmpty }
            if ready.isEmpty { ready = waiting.first { !needs[$0].contains(where: \.isOver) }.map { [$0] } ?? [] }
            if ready.isEmpty, let frame = Self.front(ofCircleIn: needs) { boxes.insert(frame) }
            for chain in ready { isSorted[chain] = true }
            order += ready
            waiting.removeAll { isSorted[$0] }
        }
    }

    /// Every story still waits for another. So going from one to the next leads into a circle, and there it's the frame in front
    /// that text goes around the box of. That doesn't depend on which story comes first on the page.
    private static func front(ofCircleIn needs: [[Need]]) -> Int? {
        let next = needs.map { $0.filter(\.isOver).max { $0.frame < $1.frame } }
        guard var need = next.compactMap(\.self).max(by: { $0.frame < $1.frame }) else { return nil }
        for _ in next { need = next[need.story] ?? need }
        var front = need.frame
        for _ in next {
            need = next[need.story] ?? need
            front = max(front, need.frame)
        }
        return front
    }

    /// For every story, the frames with lines that it has to follow.
    private func needs(_ followed: [(frame: Int, story: Int)]) -> [[Need]] {
        // Until they're set, the lines could be anywhere in their columns, and punctuation can hang outside those.
        let areas = followed.map { frame, _ in
            reaches[frame].map { (box: $0, most: $0.union(items[frame].extent).union(items[frame].vicinity)) }
        }
        return chains.enumerated().map { number, chain in
            chain.frames.flatMap { index -> [Need] in
                let box = items[index].box.applying(items[index].placement.toPage), vicinity = items[index].vicinity
                return zip(followed, areas).compactMap { front, area in
                    guard front.frame > index, let area, area.most.intersects(vicinity) else { return nil }
                    let need = Need(frame: front.frame, story: front.story, isOver: area.box.intersects(box))
                    return need.story != number || need.isOver ? need : nil
                }
            }
        }
    }
}

private extension PageItem {
    var hasFollowedLines: Bool { runaround?.shape == .lines && textFrame != nil }

    /// The part of the page where something can be in the way of the text in it. Punctuation can hang outside the frame, so
    /// what's next to that counts too.
    var vicinity: CGRect { box.insetBy(dx: -box.width, dy: 0).applying(placement.toPage) }
}
