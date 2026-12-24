import Testing
import UIKit
@testable import Circumflex

@Suite("Planning a paragraph")
struct ParagraphTests {
    /// Text with some letters larger than the rest, in columns that are divided some of the way down.
    static func planned(columns: Int = 2,
                        height: CGFloat = 250) throws -> (paragraph: Paragraph, strip: GalleyStrip, plan: ParagraphPlan) {
        let text = NSMutableAttributedString(attributedString: Sample.text(Sample.paragraphs(1)) { $0.lineSpacing = 2 })
        for start in stride(from: 20, to: text.length, by: 90) {
            text.addAttribute(.font, value: UIFont(name: "Georgia", size: 21)!, range: NSRange(location: start, length: 7))
        }
        let frame = GalleyStripTests.frame("a", width: CGFloat(columns) * 220 - 20, height: height, columns: columns,
                                           boxes: [CGRect(x: 80, y: 40, width: 30, height: 80)])
        let strip = GalleyStrip(frames: [frame])
        let paragraph = Paragraph(text, at: 0, wrapping: .standard)
        paragraph.plan(from: 0, on: strip, changes: [])
        return (paragraph, strip, try #require(paragraph.plan))
    }

    @Test("Wherever TextKit ends a line, the text goes on from there, and lines keep clear of each other")
    func breaksElsewhere() throws {
        let count = try Self.planned().plan.fragments.count
        #expect(try Self.planned().plan.fragments.contains(where: \.isContinued))
        for index in 0..<count {
            for change in [-9, -4, -1, 1, 3] {
                let (paragraph, strip, before) = try Self.planned()
                let line = before.fragments[index], end = line.range.upperBound + change
                guard end > line.range.lowerBound, end <= paragraph.text.length, !paragraph.isPlanned(toBreakAt: end) else { continue }
                paragraph.endLine(startingAt: line.range.lowerBound, at: end, on: strip)

                let after = try #require(paragraph.plan)
                let comment: Comment = "Fragment \(index) ends at \(end), not \(line.range.upperBound)"
                #expect(after.fragments[index].range == line.range.lowerBound..<end, comment)
                #expect(paragraph.isPlanned(toBreakAt: end), comment)
                #expect(after.fragments.first?.range.lowerBound == 0, comment)
                #expect(after.isComplete == (after.fragments.last?.range.upperBound == paragraph.text.length), comment)
                #expect(after.fragments.prefix { $0.y < line.y } == before.fragments.prefix { $0.y < line.y }, comment)
                for (a, b) in zip(after.fragments, after.fragments.dropFirst()) {
                    #expect(a.range.upperBound == b.range.lowerBound, comment)
                    #expect(a.isContinued == (a.y == b.y), comment)
                    #expect(a.y == b.y ? a.box == b.box && a.span.end <= b.span.start : a.y + a.box.height + 2 <= b.y + 0.001, comment)
                }
                for (_, line) in Dictionary(grouping: after.fragments, by: \.y) {
                    let words = line[0].range.lowerBound..<line[line.count - 1].range.upperBound
                    #expect(line[0].box == paragraph.metrics.box(words), comment)
                }
            }
        }
    }

    @Test("There's no line for text that there was no room for")
    func noRoom() throws {
        let (paragraph, _, plan) = try Self.planned(columns: 1, height: 50)
        let end = try #require(plan.fragments.last?.range.upperBound)
        #expect(!plan.isComplete)
        #expect(paragraph.isPlanned(toBreakAt: end))
        #expect(paragraph.fragment(startingAt: end) == nil)
        #expect(!paragraph.isPlanned(toBreakAt: end + 5))
        #expect(paragraph.fragment(startingAt: end + 5) == nil)
    }
}
