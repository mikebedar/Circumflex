import UIKit
@testable import Circumflex

/// One thing that somebody might do to a page, written down so that it can be printed and done again.
///
/// Every edit says where things end up and not how far they went, so that a list of them still makes sense when some are taken
/// out. One that's about something that isn't on the page does nothing.
enum PageEdit: Sendable {
    case add(PageItem)
    case remove(PageItem.ID)
    case move(PageItem.ID, to: CGPoint)
    case resize(PageItem.ID, to: CGSize)
    case turn(PageItem.ID, to: CGFloat)
    case bringToFront(PageItem.ID)
    case sendToBack(PageItem.ID)
    case divide(PageItem.ID, PageItem.TextFrame)
    case runaround(PageItem.ID, Runaround?)
    case picture(PageItem.ID, PageItem.Picture)
    case write(PageStory.ID, Copy)
    case wrap(PageStory.ID, TextWrapping)
    case place(PageStory.ID, in: [PageItem.ID])
    case link(PageItem.ID, to: PageItem.ID)
    case unlink(PageItem.ID)
    /// Puts the page back as it was a number of steps ago.
    case goBack(Int)

    func apply(to page: inout PageLayout) {
        switch self {
        case .add(let item): page[item.id] = item
        case .remove(let id): page.remove(id)
        case .move(let id, let origin): page[id]?.frame.origin = origin
        case .resize(let id, let size): page[id]?.frame.size = size
        case .turn(let id, let angle): page[id]?.radians = angle
        case .bringToFront(let id): page.bringToFront(id)
        case .sendToBack(let id): page.sendToBack(id)
        case .divide(let id, let frame): page[id]?.textFrame = frame
        case .runaround(let id, let runaround): page[id]?.runaround = runaround
        case .picture(let id, let picture): page[id]?.picture = picture
        case .write(let id, let copy): Self.change(id, on: &page) { $0.text = copy.text }
        case .wrap(let id, let wrapping): Self.change(id, on: &page) { $0.wrapping = wrapping }
        case .place(let id, let frames): Self.change(id, on: &page) { $0.frames = frames }
        case .link(let source, let target): try? page.link(source, to: target)
        case .unlink(let id): page.unlink(after: id)
        case .goBack: break
        }
    }

    /// Changes a story, which is put on the page if it isn't there.
    private static func change(_ id: PageStory.ID, on page: inout PageLayout, _ body: (inout PageStory) -> Void) {
        if !page.stories.contains(where: { $0.id == id }) {
            page.stories.append(PageStory(id: id, text: NSAttributedString(), frames: []))
        }
        for index in page.stories.indices where page.stories[index].id == id { body(&page.stories[index]) }
    }
}

/// What's needed to make a failing script shorter.
extension PageEdit {
    /// How much there is in it to read.
    var size: Int {
        switch self {
        case .write(_, let copy): 1 + copy.paragraphs.reduce(0) { $0 + 1 + $1.words + ($1.kind == .english ? 0 : 1) }
        default: 1
        }
    }

    var paragraphs: [Copy.Paragraph] { if case .write(_, let copy) = self { copy.paragraphs } else { [] } }

    func replacing(_ paragraph: Copy.Paragraph, with other: Copy.Paragraph?) -> PageEdit {
        guard case .write(let story, let copy) = self else { return self }
        return .write(story, Copy(copy.paragraphs.compactMap { $0 == paragraph ? other : $0 }))
    }

    /// The same edit with less in it.
    var plainer: [PageEdit] {
        switch self {
        case .add(let item): item.plainer.map { .add($0) }
        case .move(let id, let origin) where origin != origin.rounded: [.move(id, to: origin.rounded)]
        case .resize(let id, let size) where size != size.rounded: [.resize(id, to: size.rounded)]
        case .divide(let id, let frame): frame.plainer.map { .divide(id, $0) }
        case .runaround(let id, let runaround?): runaround.plainer.map { .runaround(id, $0) }
        case .write(let story, let copy): copy.plainer.map { .write(story, $0) }
        case .wrap(let story, let wrapping): wrapping.plainer.map { .wrap(story, $0) }
        case .place(let story, let frames): frames.indices.map { index in
            .place(story, in: frames.enumerated().filter { $0.offset != index }.map(\.element))
        }
        default: []
        }
    }
}

private extension Copy {
    var plainer: [Copy] {
        paragraphs.indices.flatMap { index in
            paragraphs[index].plainer.map { plainer in
                var copy = self
                if let plainer { copy.paragraphs[index] = plainer } else { copy.paragraphs.remove(at: index) }
                return copy
            }
        }
    }
}

extension Copy.Paragraph {
    /// The same paragraph with less in it, the first of which is none at all.
    var plainer: [Copy.Paragraph?] {
        var plainer: [Copy.Paragraph?] = [nil]
        for words in Set([words / 2, words - 1]) where words >= 0 && words < self.words {
            plainer.append(.init(kind, words, seed: seed, wrapping: wrapping))
        }
        if kind != .english { plainer.append(.init(.english, words, seed: seed, wrapping: wrapping)) }
        if let wrapping { plainer += ([nil] + wrapping.plainer).map { .init(kind, words, seed: seed, wrapping: $0) } }
        return plainer
    }
}

private extension PageItem {
    var plainer: [PageItem] {
        var plainer: [PageItem] = []
        func add(_ change: (inout PageItem) -> Void) {
            var item = self
            change(&item)
            if item != self { plainer.append(item) }
        }
        add { $0.frame = CGRect(origin: $0.frame.origin.rounded, size: $0.frame.size.rounded) }
        add { $0.radians = 0 }
        add { $0.runaround = nil }
        for runaround in runaround?.plainer ?? [] { add { $0.runaround = runaround } }
        for frame in textFrame?.plainer ?? [] { add { $0.textFrame = frame } }
        return plainer
    }
}

private extension Runaround {
    var plainer: [Runaround] {
        let plainest = Runaround(.box, outset: 0)
        return [plainest, Runaround(shape, outset: 0), Runaround(shape, outset: outset, side: side, behavior: behavior)]
            .filter { $0 != self && $0.differences(from: plainest) < differences(from: plainest) }
    }

    private func differences(from other: Runaround) -> Int {
        [shape != other.shape, outset != other.outset, side != other.side, behavior != other.behavior,
         isInverted != other.isInverted, ignoresHoles != other.ignoresHoles,
         minimumTextWidth != other.minimumTextWidth].count { $0 }
    }
}

private extension PageItem.TextFrame {
    var plainer: [PageItem.TextFrame] {
        [PageItem.TextFrame(), PageItem.TextFrame(columns: columns), PageItem.TextFrame(columns: columns, gutter: gutter),
         PageItem.TextFrame(columns: columns, gutter: 0, insets: insets), PageItem.TextFrame(shape: shape),
         PageItem.TextFrame(columns: columns, gutter: gutter, insets: insets), PageItem.TextFrame(insets: insets, shape: shape)]
            .filter { $0 != self && $0.differences < differences }
    }

    private var differences: Int {
        columns * 3 + (gutter == 0 ? 0 : gutter == 14 ? 1 : 2) + (insets == 0 ? 0 : insets.isUniform ? 1 : 2)
            + (shape == .rectangle ? 0 : shape == .ellipse ? 1 : 2)
    }
}

private extension CGPoint {
    var rounded: CGPoint { CGPoint(x: x.rounded(), y: y.rounded()) }
}

private extension CGSize {
    var rounded: CGSize { CGSize(width: width.rounded(), height: height.rounded()) }
}

/// Edits print as the code that makes them, so that what a failing test says can be pasted into another.
extension PageEdit: CustomStringConvertible {
    var description: String {
        switch self {
        case .add(let item): ".add(\(item.code))"
        case .remove(let id): ".remove(\"\(id)\")"
        case .move(let id, let origin): ".move(\"\(id)\", to: \(origin.code))"
        case .resize(let id, let size): ".resize(\"\(id)\", to: \(size.code))"
        case .turn(let id, let angle): ".turn(\"\(id)\", to: \(angle.code))"
        case .bringToFront(let id): ".bringToFront(\"\(id)\")"
        case .sendToBack(let id): ".sendToBack(\"\(id)\")"
        case .divide(let id, let frame): ".divide(\"\(id)\", PageItem.TextFrame(\(frame.code)))"
        case .runaround(let id, let runaround): ".runaround(\"\(id)\", \(runaround?.code ?? "nil"))"
        case .picture(let id, let picture): ".picture(\"\(id)\", \(picture.code))"
        case .write(let id, let copy): ".write(\"\(id)\", \(copy))"
        case .wrap(let id, let wrapping): ".wrap(\"\(id)\", \(wrapping.code))"
        case .place(let id, let frames): ".place(\"\(id)\", in: \(frames))"
        case .link(let source, let target): ".link(\"\(source)\", to: \"\(target)\")"
        case .unlink(let id): ".unlink(\"\(id)\")"
        case .goBack(let count): ".goBack(\(count))"
        }
    }
}

private extension CGFloat {
    var code: String { self == rounded() ? "\(Int(self))" : "\(self)" }
}

private extension CGPoint {
    var code: String { "CGPoint(x: \(x.code), y: \(y.code))" }
}

private extension CGSize {
    var code: String { "CGSize(width: \(width.code), height: \(height.code))" }
}

private extension Edges {
    var code: String {
        isUniform ? top.code : "Edges(top: \(top.code), left: \(left.code), bottom: \(bottom.code), right: \(right.code))"
    }
}

extension TextWrapping {
    var code: String {
        let settings = [("hyphenates", hyphenates), ("hangsPunctuation", hangsPunctuation), ("spreadsLetters", spreadsLetters)]
        return "TextWrapping(\(([".\(mode)"] + settings.filter(\.1).map { $0.0 + ": true" }).joined(separator: ", ")))"
    }

    /// The same with less to it.
    fileprivate var plainer: [TextWrapping] {
        [.standard, TextWrapping(mode), TextWrapping(mode, hyphenates: hyphenates),
         TextWrapping(mode, hangsPunctuation: hangsPunctuation)].filter { $0 != self && $0.differences < differences }
    }

    private var differences: Int { [mode != .standard, hyphenates, hangsPunctuation, spreadsLetters].count { $0 } }
}

private extension UnitPath {
    var code: String { ".\(UnitPath.named.first { $0.value == self }?.key ?? "unnamed")" }
}

private extension ClippingPath {
    var code: String {
        switch self {
        case .path(let path): ".path(\(path.code))"
        case .alphaChannel(let threshold, let noise, let smoothness):
            ".alphaChannel(threshold: \(threshold), noise: \(noise), smoothness: \(smoothness))"
        case .nonWhiteAreas(let threshold, let noise, let smoothness):
            ".nonWhiteAreas(threshold: \(threshold), noise: \(noise), smoothness: \(smoothness))"
        }
    }
}

private extension PageItem.Picture {
    var code: String {
        let name = Artwork.named.first { $0.value.image === image }?.key ?? "unnamed"
        return "PageItem.Picture(Artwork.\(name).image, scaling: .\(scaling), clippingPath: \(clippingPath?.code ?? "nil"))"
    }
}

private extension PageItem.TextFrame {
    var code: String { "columns: \(columns), gutter: \(gutter.code), insets: \(insets.code), shape: \(shape.code)" }
}

private extension Runaround {
    var code: String {
        let shape = switch shape {
        case .box: ".box"
        case .clippingPath: ".clippingPath"
        case .contour(let path): ".contour(\(path.code))"
        case .lines: ".lines"
        }
        return "Runaround(\(shape), outset: \(outset.code), side: .\(side), behavior: .\(behavior), isInverted: \(isInverted), "
            + "ignoresHoles: \(ignoresHoles), minimumTextWidth: \(minimumTextWidth.code))"
    }
}

private extension PageItem {
    var code: String {
        let (origin, size) = (frame.origin, frame.size), runaround = runaround?.code ?? "nil"
        let box = "CGRect(x: \(origin.x.code), y: \(origin.y.code), width: \(size.width.code), height: \(size.height.code))"
        let place = "frame: \(box), rotation: .radians(\(radians.code))"
        return switch content {
        case .text(let text): ".text(id: \"\(id)\", \(place), \(text.code), runaround: \(runaround))"
        case .picture(let picture):
            "PageItem(id: \"\(id)\", \(place), runaround: \(runaround), content: .picture(\(picture.code)))"
        }
    }
}
