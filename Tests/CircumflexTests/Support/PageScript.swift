import UIKit
@testable import Circumflex

/// A page, and a list of things to do to it with one composer watching, the way an app uses one while somebody works.
struct PageScript: CustomStringConvertible {
    /// What makes the page before its text is first set.
    var start: [PageEdit]
    /// What's done to it after that. Everything in one step is done at once, and then the text is set again.
    var steps: [[PageEdit]] = []

    static let pageSize = CGSize(width: 760, height: 980)

    /// A page that's being worked on, with every page it has been so that it's possible to go back.
    struct Desk {
        private(set) var page = PageLayout(size: PageScript.pageSize)
        private var earlier: [PageLayout] = []

        mutating func take(_ step: [PageEdit]) {
            earlier.append(page)
            for edit in step {
                edit.apply(to: &page)
                if case .goBack(let count) = edit { page = earlier[max(0, earlier.count - 1 - count)] }
            }
        }
    }

    struct Failure: CustomStringConvertible {
        /// How many of the steps had been taken when it went wrong.
        let step: Int
        let complaints: [Complaint]

        var description: String {
            "after step \(step): " + complaints.prefix(4).map(\.description).joined(separator: "; ")
                + (complaints.count > 4 ? "; and \(complaints.count - 4) more" : "")
        }
    }

    /// Something wrong with a page, and what sort of thing it is.
    struct Complaint: CustomStringConvertible {
        let kind: String
        let description: String
    }

    /// The page as it is when every step has been taken.
    var page: PageLayout {
        var desk = Desk()
        for step in [start] + steps { desk.take(step) }
        return desk.page
    }

    /// Follows the script, checking the page after every step or only after the last, and stops at the first that leaves
    /// something wrong.
    func failure(checkingOnlyTheEnd: Bool = false) -> Failure? {
        let composer = PageComposer(), proofreader = Proofreader()
        var desk = Desk()
        for (number, step) in ([start] + steps).enumerated() {
            desk.take(step)
            if checkingOnlyTheEnd, number < steps.count { _ = composer.compose(desk.page); continue }
            let complaints = Self.complaints(about: desk.page, composer, proofreader)
            if !complaints.isEmpty { return Failure(step: number, complaints: complaints) }
        }
        return nil
    }

    /// Everything that's wrong with how a composer sets a page: whatever the proofreader finds, and any way in which setting it
    /// again or from the beginning comes out differently.
    static func complaints(about page: PageLayout, _ composer: PageComposer, _ proofreader: Proofreader) -> [Complaint] {
        let flow = composer.compose(page), fresh = PageComposer().compose(page), again = composer.compose(page)
        return flow.differences(from: fresh).map { Complaint(kind: "fresh", description: "set from the beginning, \($0)") }
            + flow.differences(from: again).map { Complaint(kind: "again", description: "set again, \($0)") }
            + proofreader.problems(in: flow, on: page).map { Complaint(kind: $0.kind.rawValue, description: $0.description) }
    }

    // MARK: Making it shorter

    /// The shortest script that can be found in a time that fails in the same way as this one, and how it fails.
    ///
    /// It takes away whatever can be taken away, makes what's left as plain as it can be, and tries everything again until
    /// nothing helps any more.
    func shortest(within seconds: TimeInterval = 20) -> (script: PageScript, failure: Failure)? {
        guard var failure = failure() else { return nil }
        let kind = failure.complaints[0].kind, deadline = Date(timeIntervalSinceNow: seconds)
        var best = PageScript(start: start, steps: Array(steps.prefix(failure.step)))
        func attempt(_ change: (inout PageScript) -> Void) -> Bool {
            var script = best
            change(&script)
            guard Date() < deadline, let found = script.failure(checkingOnlyTheEnd: true),
                  found.complaints.contains(where: { $0.kind == kind }) else { return false }
            (best, failure) = (script, found)
            return true
        }
        // If it's wrong however the page came about, nothing matters but what's on it.
        _ = attempt { $0 = $0.still }
        var before = -1
        while before != best.size, Date() < deadline {
            before = best.size
            // Steps, in halves, then quarters, and so on down to one at a time.
            var length = max(1, best.steps.count / 2)
            while length >= 1 {
                var from = 0
                while from < best.steps.count {
                    if !attempt({ $0.steps.removeSubrange(from..<min(from + length, $0.steps.count)) }) { from += length }
                }
                length /= 2
            }
            // Steps that could have been taken before the text was first set, so that they only make the page.
            while let first = best.steps.first, attempt({ $0.start += first; $0.steps.removeFirst() }) {}
            for index in best.start.indices.reversed() { _ = attempt { $0.start.remove(at: index) } }
            for number in best.steps.indices {
                for index in best.steps[number].indices.reversed() where best.steps[number].count > 1 {
                    _ = attempt { $0.steps[number].remove(at: index) }
                }
            }
            // A paragraph that's in several steps is made plainer in all of them, because what matters is often that it stayed
            // the same.
            for paragraph in Set((best.start + best.steps.flatMap(\.self)).flatMap(\.paragraphs)) {
                var paragraph = paragraph
                func isEnough(_ plainer: Copy.Paragraph?) -> Bool { attempt { $0.replace(paragraph, with: plainer) } }
                while let plainer = paragraph.plainer.first(where: isEnough), let plainer { paragraph = plainer }
            }
            for index in best.start.indices {
                while best.start[index].plainer.contains(where: { plainer in attempt { $0.start[index] = plainer } }) {}
            }
            for number in best.steps.indices {
                for index in best.steps[number].indices {
                    func isEnough(_ plainer: PageEdit) -> Bool { attempt { $0.steps[number][index] = plainer } }
                    while best.steps[number][index].plainer.contains(where: isEnough) {}
                }
            }
        }
        return (best, failure)
    }

    /// A script that makes the same page without taking any steps.
    private var still: PageScript {
        let page = page, edits = start + steps.flatMap(\.self)
        return PageScript(start: page.items.map(PageEdit.add) + page.stories.flatMap { story -> [PageEdit] in
            let write = edits.last { if case .write(story.id, let copy) = $0 { copy.text == story.text } else { false } }
            return [write, .place(story.id, in: story.frames), .wrap(story.id, story.wrapping)].compactMap(\.self)
        })
    }

    private mutating func replace(_ paragraph: Copy.Paragraph, with plainer: Copy.Paragraph?) {
        start = start.map { $0.replacing(paragraph, with: plainer) }
        steps = steps.map { $0.map { $0.replacing(paragraph, with: plainer) } }
    }

    private var size: Int { (start + steps.flatMap(\.self)).reduce(steps.count) { $0 + $1.size } }

    var description: String {
        let steps = steps.map { "    [\($0.map(\.description).joined(separator: ", "))]," }
        return (["PageScript(start: ["] + start.map { "    \($0)," } + ["], steps: ["] + steps + ["])"]).joined(separator: "\n")
    }
}

extension PageFlow {
    /// Every way in which another flow of the same page isn't exactly the same as this one.
    func differences(from other: PageFlow) -> [String] {
        guard stories.map(\.id) == other.stories.map(\.id) else {
            return ["the stories are \(other.stories.map(\.id)) and not \(stories.map(\.id))"]
        }
        return zip(stories, other.stories).flatMap { a, b in a.differences(from: b).map { "“\(a.id)” differs: \($0)" } }
    }
}

private extension StoryFlow {
    func differences(from other: StoryFlow) -> [String] {
        guard frames.map(\.id) == other.frames.map(\.id),
              frames.map({ $0.columns.map(\.rect) }) == other.frames.map({ $0.columns.map(\.rect) }) else {
            return ["its frames or columns aren't the same"]
        }
        func name(_ range: NSRange?) -> String { range.map { "\($0.location)–\(NSMaxRange($0))" } ?? "nothing" }
        var differences: [String] = []
        if oversetRange != other.oversetRange {
            differences.append("\(name(other.oversetRange)) is overset and not \(name(oversetRange))")
        }
        for (a, b) in zip(frames, other.frames) {
            for (number, (mine, theirs)) in zip(a.columns, b.columns).enumerated() {
                let place = "column \(number + 1) of “\(a.id)”"
                if mine.lines.count != theirs.lines.count {
                    differences.append("\(place) has \(theirs.lines.count) lines and not \(mine.lines.count)")
                }
                if let (line, twin) = zip(mine.lines, theirs.lines).first(where: { !$0.isIdentical(to: $1) }) {
                    differences.append("“\(twin.text)” (\(name(twin.range))) is at \(twin.rect) in \(place), and not "
                                       + "“\(line.text)” (\(name(line.range))) at \(line.rect)")
                }
            }
        }
        return differences
    }
}

private extension LineFlow {
    /// Whether it says the same, looks the same and is in the same place, as near as TextKit can place it.
    func isIdentical(to other: LineFlow) -> Bool {
        range == other.range && baseline == other.baseline && endsInHyphen == other.endsInHyphen && text == other.text
            && zip(places, other.places).allSatisfy { abs($0 - $1) < 0.002 } && shown.isEqual(to: other.shown)
    }

    /// What it shows, without what TextKit adds of its own to leave room for an attachment. How far apart its characters are
    /// shows in where they are.
    private var shown: NSAttributedString {
        let own = fragment.attributedString.attributedSubstring(from: fragment.characterRange)
        let shown = NSMutableAttributedString(attributedString: own)
        for name in [NSAttributedString.Key(kCTRunDelegateAttributeName as String), .kern, .tracking] {
            shown.removeAttribute(name, range: NSRange(location: 0, length: shown.length))
        }
        return shown
    }

    /// Where its box is and how large, and how far along the line each of its characters is.
    private var places: [CGFloat] {
        let characters = fragment.characterRange.location...NSMaxRange(fragment.characterRange)
        return [rect.minX, rect.minY, rect.width, rect.height] + characters.map { fragment.locationForCharacter(at: $0).x }
    }
}
