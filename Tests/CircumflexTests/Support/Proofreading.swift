import os
import Testing
import UIKit
@testable import Circumflex

/// Whether there's all the time in the world. `CIRCUMFLEX_LONG=1 Scripts/test.sh` follows many more random scripts, and longer
/// ones.
let isLong = longing != nil
let longing = ProcessInfo.processInfo.environment["CIRCUMFLEX_LONG"]

/// The seeds that a test tries, which are the usual ones unless `CIRCUMFLEX_SEEDS=17,61-90` asks for others.
func seeds(_ usual: ClosedRange<UInt64>) -> [UInt64] {
    guard let wanted = ProcessInfo.processInfo.environment["CIRCUMFLEX_SEEDS"] else { return Array(usual) }
    return wanted.split(separator: ",").flatMap { part in
        let ends = part.split(separator: "-").compactMap { UInt64($0) }
        return Array((ends.first ?? usual.lowerBound)...(ends.last ?? usual.upperBound))
    }
}

/// Sets a page from the beginning, records everything the proofreader finds wrong with it, and gives back where the text went.
@discardableResult
func proofread(_ page: PageLayout, _ comment: String = "", sourceLocation: SourceLocation = #_sourceLocation) -> PageFlow {
    let flow = PageComposer().compose(page), problems = Proofreader().problems(in: flow, on: page)
    if !problems.isEmpty {
        let more = problems.count > 6 ? ["… and \(problems.count - 6) more"] : []
        let lines = (comment.isEmpty ? [] : [comment + ":"]) + problems.prefix(6).map(\.description) + more
        Issue.record("\(lines.joined(separator: "\n"))", sourceLocation: sourceLocation)
    }
    return flow
}

/// Follows a script and records the first thing that goes wrong, with the shortest script that can be found that shows it.
func follow(_ script: PageScript, _ comment: String = "", sourceLocation: SourceLocation = #_sourceLocation) {
    guard let failure = script.failure() else { return }
    let shortest = shortenings.withLock { left in left -= 1; return left >= 0 } ? script.shortest(within: 5) : nil
    Issue.record("""
        \(comment.isEmpty ? "" : comment + ": ")\(failure)
        \(shortest.map { "The shortest way found to see it:\n\($0.script)\n\($0.failure)" } ?? "")
        """, sourceLocation: sourceLocation)
}

/// Making a script shorter takes a while, so when a great many fail it's only done for the first few.
private let shortenings = OSAllocatedUnfairLock(initialState: 4)

extension PageLayout {
    /// A page that's nothing but a text frame called “text”, and whatever is in front of it.
    static func filled(with text: NSAttributedString, width: CGFloat, height: CGFloat,
                       _ frame: PageItem.TextFrame = PageItem.TextFrame(),
                       wrapping: TextWrapping = .standard, under items: [PageItem] = []) -> PageLayout {
        var item = PageItem.text(id: "text", frame: CGRect(x: 0, y: 0, width: width, height: height))
        item.textFrame = frame
        return PageLayout(size: item.frame.size, items: [item] + items,
                          stories: [PageStory(id: "story", text: text, frames: ["text"], wrapping: wrapping)])
    }
}

extension PageFlow {
    /// The part of its story that's in a frame. There has to be some.
    func range(in frame: PageItem.ID, sourceLocation: SourceLocation = #_sourceLocation) throws -> NSRange {
        try #require(self[frame: frame]?.range, "there's no text in “\(frame)”", sourceLocation: sourceLocation)
    }

    /// Whether the same text is on the same lines in the same places, give or take a hair.
    func looksLike(_ other: PageFlow, within slack: CGFloat = 0.1) -> Bool {
        let lines = stories.flatMap(\.lines), others = other.stories.flatMap(\.lines)
        return lines.count == others.count && zip(lines, others).allSatisfy { a, b in
            a.range == b.range && abs(a.rect.minX - b.rect.minX) < slack && abs(a.rect.minY - b.rect.minY) < slack
                && abs(a.rect.width - b.rect.width) < slack
        }
    }
}
