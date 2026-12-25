import CoreGraphics

/// A page: the boxes on it from back to front, and the text that flows through them.
///
/// It's a plain value. Change it however you like, hand it to a ``LayoutCanvasView``, a ``LayoutCanvas`` or a
/// ``PageComposer``, and the text is set again to suit.
public struct PageLayout: Equatable, Sendable {
    public var size: CGSize
    /// The page's items, back to front. Text gives way only to items in front of it.
    public var items: [PageItem]
    public var stories: [PageStory]

    public init(size: CGSize, items: [PageItem] = [], stories: [PageStory] = []) {
        self.size = size
        self.items = items
        self.stories = stories
    }

    /// The item with an identifier. Setting one that isn't on the page puts it in front of the others, and setting `nil`
    /// removes it as ``remove(_:)`` does.
    public subscript(id: PageItem.ID) -> PageItem? {
        get { items.first { $0.id == id } }
        set {
            guard let newValue else { return remove(id) }
            if let index = items.firstIndex(where: { $0.id == id }) { items[index] = newValue } else { items.append(newValue) }
        }
    }

    /// The story with an identifier. Setting one that isn't on the page adds it, and setting `nil` takes it away and leaves its
    /// frames empty.
    public subscript(story id: PageStory.ID) -> PageStory? {
        get { stories.first { $0.id == id } }
        set {
            guard let newValue else { return stories.removeAll { $0.id == id } }
            if let index = stories.firstIndex(where: { $0.id == id }) {
                stories[index] = newValue
            } else {
                stories.append(newValue)
            }
        }
    }

    /// The story that flows through a text frame.
    public func story(in frame: PageItem.ID) -> PageStory? {
        stories.first { $0.frames.contains(frame) }
    }

    // MARK: Order

    public mutating func bringToFront(_ id: PageItem.ID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items.append(items.remove(at: index))
    }

    public mutating func sendToBack(_ id: PageItem.ID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items.insert(items.remove(at: index), at: 0)
    }

    /// Takes an item off the page. If it's a text frame in the middle of a chain, the frames either side are joined and no
    /// text is lost.
    public mutating func remove(_ id: PageItem.ID) {
        items.removeAll { $0.id == id }
        for index in stories.indices { stories[index].frames.removeAll { $0 == id } }
    }

    // MARK: Linking

    /// Why two frames can't be linked.
    public enum LinkError: Error, Equatable, Sendable {
        /// One of them isn't a text frame on this page.
        case notATextFrame(PageItem.ID)
        /// Text already flows into the target from another frame, or from the source itself.
        case alreadyLinked(PageItem.ID)
        /// The target has text of its own, which the link would leave without a place to start.
        case holdsText(PageItem.ID)
    }

    /// Links one text frame to another, so that text the first has no room for carries on in the second.
    ///
    /// If the source was already linked to a frame, the target goes between them. The target must be empty: either it has no
    /// story, or it starts one that has no text, in which case any frames linked after it come along.
    public mutating func link(_ source: PageItem.ID, to target: PageItem.ID) throws(LinkError) {
        for id in [source, target] where self[id]?.textFrame == nil { throw .notATextFrame(id) }
        guard source != target else { throw .alreadyLinked(target) }
        var arriving = [target]
        if let held = stories.firstIndex(where: { $0.frames.contains(target) }) {
            guard stories[held].frames.first == target, !stories[held].frames.contains(source) else {
                throw .alreadyLinked(target)
            }
            guard stories[held].text.length == 0 else { throw .holdsText(target) }
            arriving = stories.remove(at: held).frames
        }
        if let index = stories.firstIndex(where: { $0.frames.contains(source) }) {
            let after = stories[index].frames.firstIndex(of: source).map { $0 + 1 } ?? stories[index].frames.endIndex
            stories[index].frames.insert(contentsOf: arriving, at: after)
        } else {
            stories.append(PageStory(id: source, text: "", frames: [source] + arriving))
        }
    }

    /// Breaks the chain after a text frame. The frames that followed it are left empty, and the text they held is overset
    /// until there's room for it again.
    public mutating func unlink(after id: PageItem.ID) {
        guard let index = stories.firstIndex(where: { $0.frames.contains(id) }),
              let last = stories[index].frames.firstIndex(of: id) else { return }
        stories[index].frames.removeSubrange((last + 1)...)
    }
}
