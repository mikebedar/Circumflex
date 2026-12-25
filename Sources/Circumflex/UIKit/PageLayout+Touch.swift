import CoreGraphics

extension PageLayout {
    /// The item under a finger: the one in front, or `nil` where the page is bare.
    ///
    /// A thin rule or a tiny picture would be hard to hit exactly. So something narrower than a fingertip can be hit close
    /// by, even over a larger item behind it, though not where the finger is right on another small one.
    func item(at finger: CGPoint, fingertip: CGFloat, where isWanted: (PageItem) -> Bool = { _ in true }) -> PageItem.ID? {
        var near: PageItem.ID?
        for item in items.reversed() where isWanted(item) {
            let place = finger.applying(item.placement.fromPage), box = item.box
            let dx = max(0, fingertip - box.width) / 2, dy = max(0, fingertip - box.height) / 2
            if box.contains(place) { return dx > 0 || dy > 0 ? item.id : near ?? item.id }
            if near == nil, box.insetBy(dx: -dx, dy: -dy).contains(place) { near = item.id }
        }
        return near
    }

    /// Takes back one change: what differs between `after` and `before` goes back to how it was before.
    ///
    /// The rest of the page stays as it is, because an app may have changed other things since, and they aren't what's being
    /// undone. No text is ever lost: a story that came with the change stays if there's anything in it by now.
    mutating func takeBack(_ after: PageLayout, to before: PageLayout) {
        // Nearly always nothing else has changed.
        guard self != after else { return self = before }
        let now = self
        items.takeBack(after.items, to: before.items, by: \.id)
        for old in before.items {
            guard let new = after[old.id], new != old, var item = self[old.id] else { continue }
            if new.frame != old.frame { item.frame = old.frame }
            if new.rotation != old.rotation { item.rotation = old.rotation }
            if new.picture?.clippingPath != old.picture?.clippingPath { item.picture?.clippingPath = old.picture?.clippingPath }
            self[old.id] = item
        }

        stories.takeBack(after.stories, to: before.stories, by: \.id) { story in
            story.text.length > 0 || story.frames.contains { after.story(in: $0)?.id != story.id }
        }
        for index in stories.indices {
            let id = stories[index].id
            guard let new = after.stories.first(where: { $0.id == id })?.frames else { continue }
            // One that came with the change and stays keeps its first frame, and those that were linked to that one already.
            let old = before.stories.first { $0.id == id }?.frames
                ?? new.filter { $0 == new[0] || before.story(in: new[0])?.frames.contains($0) == true }
            stories[index].frames.takeBack(new, to: old, by: \.self)
        }
        // A frame that the app has put in another story since stays there, and one that it has removed stays away.
        func had(_ frame: PageItem.ID, in story: PageStory) -> Bool {
            now.stories.contains { $0.id == story.id && $0.frames.contains(frame) }
        }
        let taken = Set(stories.flatMap { story in story.frames.filter { had($0, in: story) } })
        for index in stories.indices {
            let story = stories[index]
            stories[index].frames.removeAll { frame in
                !had(frame, in: story) && (taken.contains(frame) || (after[frame] != nil && now[frame] == nil))
            }
        }
    }
}

private extension Array {
    /// Takes back one change to a list: what it put in goes, what it took out comes back, and what it moved goes back to where it
    /// was. Anything that has been put in since stays, and anything that has been taken out since stays away.
    mutating func takeBack<ID: Hashable>(_ after: Self, to before: Self, by id: (Element) -> ID,
                                         unless hasToStay: (Element) -> Bool = { _ in false }) {
        let old = before.map(id), new = after.map(id)
        var taken: [ID: Element] = [:]
        for step in old.difference(from: new) {
            switch step {
            case .remove(_, let one, _):
                guard let index = firstIndex(where: { id($0) == one }), !hasToStay(self[index]) else { continue }
                taken[one] = remove(at: index)
            case .insert(let offset, let one, _):
                let now = map(id)
                guard !now.contains(one), let element = new.contains(one) ? taken[one] : before[offset] else { continue }
                // Right after what came before it, or if none of that's left, right before what came after it.
                let place = old[..<offset].reversed().lazy.compactMap(now.firstIndex(of:)).first.map { $0 + 1 }
                    ?? old[offset...].lazy.compactMap(now.firstIndex(of:)).first
                insert(element, at: place ?? endIndex)
            }
        }
    }
}
