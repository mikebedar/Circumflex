import Testing
import UIKit
@testable import Circumflex

/// A text frame can have any shape, and its text fills that.
@Suite("Text that fills a shape")
struct ShapeAcceptance {
    /// A page that's nothing but a frame, 500 points on every side. Its words are so short that every line reaches both ends of
    /// its room.
    private static func page(_ frame: PageItem.TextFrame) -> PageLayout {
        .filled(with: Copy.shortWords(1500), width: 500, height: 500, frame)
    }

    @Test("In a circle every line reaches from one side to the other, and stays as far from both as the insets say",
          arguments: [0, 12, 40] as [CGFloat])
    func circle(inset: CGFloat) throws {
        let page = Self.page(PageItem.TextFrame(insets: Edges(inset), shape: .ellipse)), lines = proofread(page).stories[0].lines
        /// How far a corner of a line is from the circle.
        func depth(_ x: CGFloat, _ y: CGFloat) -> CGFloat { 250 - hypot(x - 250, y - 250) }
        for line in lines where line.text.dropLast().contains(" ") {
            let rect = line.rect
            let left = min(depth(rect.minX, rect.minY), depth(rect.minX, rect.maxY))
            let right = min(depth(rect.maxX, rect.minY), depth(rect.maxX, rect.maxY))
            #expect(abs(left - inset) < 0.3 && abs(right - inset) < 0.3, "“\(line.text)” is \(left) and \(right) from the circle")
        }
        // Where it's narrower than 24 points there's no text.
        let foot = 250 + sqrt(pow(250 - inset, 2) - 12 * 12)
        let first = try #require(lines.first).rect, last = try #require(lines.last).rect
        #expect(abs(first.minY - (500 - foot)) < 1.5 && last.maxY < foot + 0.1 && last.maxY > foot - last.height - 1)
    }

    @Test("Each inset is on its own side of the shape")
    func sides() throws {
        let box = UnitPath.polygon([(0.25, 0.25), (0.75, 0.25), (0.75, 0.75), (0.25, 0.75)].map { CGPoint(x: $0, y: $1) })
        let insets = Edges(top: 10, left: 40, bottom: 30, right: 5)
        let lines = proofread(Self.page(PageItem.TextFrame(insets: insets, shape: box))).stories[0].lines
        let first = try #require(lines.first).rect, last = try #require(lines.last).rect
        #expect(lines.allSatisfy { abs($0.rect.minX - 165) < 0.1 && abs($0.rect.maxX - 370) < 0.1 })
        #expect(abs(first.minY - 135) < 0.1 && last.maxY < 345.1 && last.maxY > 345 - last.height)
    }

    @Test("Columns are cut out of the shape, so in a circle the ones at the sides are shorter", arguments: [3, 5])
    func columns(count: Int) {
        let page = Self.page(PageItem.TextFrame(columns: count, gutter: 20, shape: .ellipse))
        let columns = proofread(page).stories[0].frames[0].columns
        let heads = columns.compactMap { $0.lines.first?.rect.minY }, feet = columns.compactMap { $0.lines.last?.rect.maxY }
        #expect(columns.count == count && heads.count == count)
        for (number, (head, foot)) in zip(heads, feet).enumerated() where number != count / 2 {
            #expect(head > heads[count / 2] + 10 && foot < feet[count / 2] - 10, "column \(number + 1)")
        }
    }

    @Test("With nothing inside its outline a shape is the whole frame", arguments: [
        .rectangle, UnitPath(), .polygon([CGPoint(x: 0, y: 0.5), CGPoint(x: 1, y: 0.5)]),
    ] as [UnitPath])
    func nothingInside(shape: UnitPath) {
        let insets = Edges(top: 10, left: 20, bottom: 30, right: 40)
        let plain = PageComposer().compose(Self.page(PageItem.TextFrame(columns: 2, insets: insets)))
        #expect(proofread(Self.page(PageItem.TextFrame(columns: 2, insets: insets, shape: shape))).looksLike(plain))
    }

    @Test("Text keeps out of a shape's holes and goes on in all of its pieces")
    func holesAndPieces() {
        let ring = proofread(Self.page(PageItem.TextFrame(shape: .ring))).stories[0].lines
        let beside = ring.filter { abs($0.rect.midY - 250) < 40 }
        #expect(beside.contains { $0.rect.midX < 125 } && beside.contains { $0.rect.midX > 375 })
        #expect(beside.allSatisfy { $0.rect.maxX < 135 || $0.rect.minX > 365 })
        let pieces = UnitPath(elements: UnitPath.polygon([.zero, CGPoint(x: 0.4, y: 0), CGPoint(x: 0, y: 0.4)]).elements
            + UnitPath.polygon([CGPoint(x: 1, y: 0.6), CGPoint(x: 1, y: 1), CGPoint(x: 0.6, y: 1)]).elements)
        let lines = proofread(Self.page(PageItem.TextFrame(shape: pieces))).stories[0].lines
        #expect(lines.contains { $0.rect.maxY < 200 } && lines.contains { $0.rect.minY > 300 })
        #expect(lines.allSatisfy { $0.rect.maxY < 200 || $0.rect.minY > 300 })
    }

    @Test("When a frame is turned, its shape turns with it, and the text in it stays as it was")
    func turned() {
        var page = Self.page(PageItem.TextFrame(columns: 2, insets: 5, shape: .pear))
        let upright = proofread(page)
        page.items[0].rotation = .degrees(33)
        #expect(proofread(page).looksLike(upright))
    }

    @Test("A story runs through frames of any shape, and around whatever is in front of them",
          arguments: TextWrapping.Mode.allCases)
    func chain(mode: TextWrapping.Mode) {
        let page = PageLayout(size: PageScript.pageSize, items: [
            .text(id: "circle", frame: CGRect(x: 30, y: 30, width: 340, height: 340), insets: 6, shape: .ellipse),
            .text(id: "pear", frame: CGRect(x: 400, y: 30, width: 330, height: 330), rotation: .degrees(12), columns: 2,
                  shape: .pear),
            .text(id: "triangle", frame: CGRect(x: 60, y: 420, width: 620, height: 480), columns: 3, insets: 10,
                  shape: .triangle),
            .picture(id: "picture", image: Artwork.pear.image, frame: CGRect(x: 280, y: 180, width: 200, height: 320),
                     clippingPath: .alphaChannel()),
        ], stories: [PageStory(id: "story", text: Copy.english(1200).text, frames: ["circle", "pear", "triangle"],
                               wrapping: TextWrapping(mode, hyphenates: true, hangsPunctuation: true))])
        let frames = proofread(page).stories[0].frames
        #expect(frames.map(\.columns.count) == [1, 2, 3] && frames.allSatisfy { $0.lines.count > 5 })
    }
}
