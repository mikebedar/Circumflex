import UIKit

/// One paragraph of a story, and where its lines go.
///
/// It's measured once. It's planned again when it starts somewhere else or something near it changes, which is quick. And
/// it's typeset by TextKit again only if its lines then break differently, which isn't. When text above it takes up a line
/// more or less, its lines just move.
final class Paragraph {
    /// Where it starts in the story.
    var location: Int
    /// The paragraph as it's written in the story.
    let source: NSAttributedString
    private let attachments: [AttachmentLook]
    private let storyWrapping: TextWrapping

    // Most of a long story is often out of sight, so nothing's worked out about a paragraph until it's needed.

    private(set) lazy var string = source.string as NSString
    /// The style it was written with.
    private(set) lazy var style = Self.style(of: source)
    private(set) lazy var wrapping: TextWrapping = {
        var wrapping = source.attribute(.textWrapping, at: 0, effectiveRange: nil) as? TextWrapping ?? storyWrapping
        wrapping.hyphenates = wrapping.hyphenates || style.hyphenationFactor > 0 || style.usesDefaultHyphenation
        return wrapping
    }()
    private(set) lazy var isRightToLeft = ParagraphMetrics.isRightToLeft(source.string, style: style)
    /// Whether there's anything to tell which way the paragraph runs: its style, or a letter or mark that has a direction.
    private(set) lazy var saysWhichWayItRuns: Bool = {
        if isRightToLeft || style.baseWritingDirection != .natural { return true }
        // If there isn't, a mark that's put at its end decides. What's still open there has to be closed first.
        let words = source.string.trimmingCharacters(in: .newlines)
        let opened = words.unicodeScalars.count { ("\u{2066}"..."\u{2068}").contains($0) }
        return !ParagraphMetrics.isRightToLeft(words + String(repeating: "\u{2069}", count: opened) + "\u{200F}", style: style)
    }()
    /// The paragraph as TextKit gets it.
    private(set) lazy var text = Self.text(source, style: style, wrapping: wrapping, isRightToLeft: isRightToLeft)
    private(set) lazy var metrics = ParagraphMetrics(text, style: style)
    /// How wide a line its pictures were offered when it was measured. Some make themselves fit.
    private var offered: CGFloat?

    /// Where its lines go, or `nil` if it hasn't been planned or there was no room to start it.
    private(set) var plan: ParagraphPlan?
    /// How high up the strip it was planned to start.
    private var head: CGFloat = 0
    /// The lines TextKit set, and what they were set from: part of the plan, and how wide a line the pictures were offered.
    private var setting: (measures: [LineMeasure], offered: CGFloat?, lines: [SetLine])?

    init(_ source: NSAttributedString, at location: Int, wrapping: TextWrapping) {
        self.source = source
        self.location = location
        attachments = AttachmentLook.all(in: source)
        storyWrapping = wrapping
    }

    /// The same paragraph again, for its lines to go somewhere else. All that's known about its text is shared.
    init(_ other: Paragraph) {
        (source, location, attachments, storyWrapping) = (other.source, other.location, other.attachments, other.storyWrapping)
        (string, style, wrapping, isRightToLeft) = (other.string, other.style, other.wrapping, other.isRightToLeft)
        (text, metrics, offered) = (other.text, other.metrics, other.offered)
    }

    /// Whether some text would be set just as this is.
    func isSet(like source: NSAttributedString, wrapping: TextWrapping) -> Bool {
        storyWrapping == wrapping && self.source.isEqual(to: source)
            && (attachments.isEmpty || attachments == AttachmentLook.all(in: source))
    }

    /// The style that a paragraph starts with, or as much of it as makes sense. Dividing by zero gives a space that isn't a
    /// number, and all that comes after one would be nowhere.
    private static func style(of source: NSAttributedString) -> NSParagraphStyle {
        let style = source.attribute(.paragraphStyle, at: 0, effectiveRange: nil) as? NSParagraphStyle ?? .default
        let distances = [style.lineSpacing, style.paragraphSpacing, style.paragraphSpacingBefore, style.firstLineHeadIndent,
                         style.headIndent, style.tailIndent]
        guard !distances.allSatisfy(\.isFinite), let sound = style.mutableCopy() as? NSMutableParagraphStyle else { return style }
        func finite(_ distance: CGFloat) -> CGFloat { distance.isFinite ? distance : 0 }
        sound.lineSpacing = finite(style.lineSpacing)
        sound.paragraphSpacing = finite(style.paragraphSpacing)
        sound.paragraphSpacingBefore = finite(style.paragraphSpacingBefore)
        sound.firstLineHeadIndent = finite(style.firstLineHeadIndent)
        sound.headIndent = finite(style.headIndent)
        sound.tailIndent = finite(style.tailIndent)
        return sound
    }

    /// A paragraph without the parts of its style that the plan takes over, and with only one kind of line separator.
    private static func text(_ source: NSAttributedString, style: NSParagraphStyle, wrapping: TextWrapping,
                             isRightToLeft: Bool) -> NSAttributedString {
        // Indents and the space between paragraphs are the plan's business. In a container like ours TextKit would stretch a
        // justified line to the full width and then indent it.
        let set = style.mutableCopy() as? NSMutableParagraphStyle ?? NSMutableParagraphStyle()
        // Before iOS 26, TextKit doesn't go by the letters if a paragraph doesn't say which way it runs.
        set.baseWritingDirection = isRightToLeft ? .rightToLeft : .leftToRight
        set.paragraphSpacingBefore = 0
        set.paragraphSpacing = 0
        set.firstLineHeadIndent = 0
        set.headIndent = 0
        set.tailIndent = 0
        set.tabStops = TabRuler.stops(of: style, indent: style.firstLineHeadIndent, isRightToLeft: isRightToLeft)
        set.defaultTabInterval = TabRuler.interval(of: style)
        set.lineBreakMode = .byWordWrapping
        set.lineBreakStrategy = []
        set.hyphenationFactor = wrapping.hyphenates ? 1 : 0
        set.usesDefaultHyphenation = false

        let text = NSMutableAttributedString(attributedString: source), all = NSRange(location: 0, length: text.length)
        text.addAttribute(.paragraphStyle, value: set, range: all)
        // These have to be numbers as well.
        for key in [NSAttributedString.Key.kern, .tracking, .baselineOffset] {
            text.enumerateAttribute(key, in: all) { value, range, _ in
                if let distance = value as? NSNumber, !distance.doubleValue.isFinite { text.removeAttribute(key, range: range) }
            }
        }
        // TextKit doesn't break a line at a vertical tab, which is what some word processors put there.
        while true {
            let separator = text.mutableString.rangeOfCharacter(from: otherSeparators)
            guard separator.length > 0 else { return text }
            text.mutableString.replaceCharacters(in: separator, with: "\u{2028}")
        }
    }

    private static let otherSeparators = CharacterSet(charactersIn: "\u{0B}\u{0C}\u{85}")

    // MARK: Planning

    /// How much space there is above it if it comes after another one.
    func space(after previous: Paragraph) -> CGFloat {
        previous.style.lineSpacing + previous.style.paragraphSpacing + style.paragraphSpacingBefore
    }

    /// Whether the lines are where they'd go if the paragraph can start at `head`. `changes` are the parts of the strip that are
    /// different from when that was last worked out.
    func isPlanned(from head: CGFloat, despite changes: [GalleyStrip.Change]) -> Bool {
        guard let plan, self.head == head else { return false }
        return !changes.contains {
            $0.span.start < plan.reach && $0.span.end > head && (wrapping.hangsPunctuation || !$0.isBeside)
        }
    }

    /// Works out where the lines go, if that isn't known.
    func plan(from head: CGFloat, on strip: GalleyStrip, changes: [GalleyStrip.Change]) {
        if isPlanned(from: head, despite: changes) { return }
        self.head = head
        guard attachments.isEmpty else { return planWithPictures(on: strip) }
        plan = LinePlanner(metrics: metrics, wrapping: wrapping, strip: strip).plan(at: .init(y: head))
    }

    /// Plans a paragraph with pictures in it, which can be as wide as the column if they're made that way. So how much room it
    /// needs depends on where it goes, and that on how much room it needs.
    private func planWithPictures(on strip: GalleyStrip) {
        // A picture that's by itself is on the first line. In the middle of some text it seldom is.
        let startsWithPicture = source.attribute(.attachment, at: 0, effectiveRange: nil) != nil
        let indents = LineIndents(head: startsWithPicture ? style.firstLineHeadIndent : style.headIndent, tail: style.tailIndent,
                                  isRightToLeft: isRightToLeft)
        func measure(_ column: Int) -> CGFloat { strip.measure(in: column, indents: indents)?.width ?? 0 }

        // It's tried in columns that are as wide as the first, and if it doesn't end up in one of those, in the ones after them.
        // If there are none, it's nowhere.
        plan = nil
        var start = head, reach = head, next = strip.column(at: head)
        while let column = next {
            let width = measure(column)
            if width != offered { (metrics, offered) = (ParagraphMetrics(text, style: style, offering: width), width) }
            var plan = LinePlanner(metrics: metrics, wrapping: wrapping, strip: strip).plan(at: .init(y: start))
            reach = max(reach, plan.reach)
            plan.reach = reach
            self.plan = plan
            if let first = plan.fragments.first, width == measure(first.column) { return }
            next = strip.columns.indices[(column + 1)...].first { measure($0) != width }
            if let next { start = strip.columns[next].top }
        }
    }

    /// Forgets where the lines go, because there's no room to start the paragraph.
    func leaveOut() { plan = nil }

    /// Puts the lines where somebody else has planned them, or where they'd go by themselves if there's no such plan. It's a copy
    /// of `other`, which has been set in the meantime, and can use the lines of that if they're the same.
    func take(_ plan: ParagraphPlan?, from head: CGFloat, on strip: GalleyStrip, like other: Paragraph) {
        location = other.location
        (metrics, offered) = (other.metrics, other.offered)
        self.plan = plan
        if plan == nil { self.plan(from: head, on: strip, changes: []) }
        if lines == nil { setting = other.setting }
    }

    /// The planned fragment that starts at an offset into the paragraph.
    func fragment(startingAt offset: Int) -> PlannedFragment? {
        guard let plan, let index = plan.fragment(after: offset),
              plan.fragments[index].range.lowerBound == offset else { return nil }
        return plan.fragments[index]
    }

    /// Whether the plan has a line end at an offset into the paragraph, or start there.
    func isPlanned(toBreakAt offset: Int) -> Bool {
        guard let plan, let last = plan.fragments.last else { return false }
        guard let index = plan.fragment(after: offset) else { return last.range.upperBound == offset }
        return plan.fragments[index].range.lowerBound == offset
    }

    /// Plans what follows a line again, because TextKit ended the line sooner or later than it was asked to.
    func endLine(startingAt start: Int, at end: Int, on strip: GalleyStrip) {
        guard var plan, let index = plan.fragment(after: start) else { return }
        let planner = LinePlanner(metrics: metrics, wrapping: wrapping, strip: strip)
        var fragment = plan.fragments[index]
        fragment.range = fragment.range.lowerBound..<end
        fragment.endsInHyphen = false
        fragment.wordSpace = 0

        // If an obstacle divides the line, the text goes on beyond it, and the whole line shares one height and one baseline.
        let above = plan.fragments.prefix { $0.y < fragment.y }
        var line = plan.fragments[above.count..<index] + [fragment]
        line += planner.plan(from: end, at: .init(y: fragment.y, slot: fragment.slot + 1)).fragments.prefix { $0.y == fragment.y }
        guard let first = line.first?.range.lowerBound, let last = line.last?.range.upperBound else { return }
        let box = metrics.box(first..<last)
        for index in line.indices {
            line[index].box = box
            line[index].isContinued = index < line.endIndex - 1
        }

        let rest = planner.plan(from: last, at: .init(y: fragment.y + box.height + style.lineSpacing))
        plan.fragments = above + line + rest.fragments
        plan.end = rest.fragments.isEmpty ? fragment.y + box.height : rest.end
        plan.isComplete = rest.isComplete
        plan.reach = max(plan.reach, rest.reach)
        self.plan = plan
    }

    // MARK: Typesetting

    /// The lines, one for each fragment of the plan, or `nil` if TextKit has yet to set them.
    var lines: [SetLine]? {
        guard let plan, let setting, setting.offered == offered,
              setting.measures == plan.fragments.map(LineMeasure.init) else { return nil }
        return setting.lines
    }

    /// Takes the lines TextKit set, each of which starts where one was planned to. Whatever they turn out to hold is what the
    /// plan says from now on, so no text can go missing between the two.
    func take(_ lines: [SetLine], on strip: GalleyStrip) {
        if let last = lines.last?.range, fragment(startingAt: last.lowerBound)?.range != last {
            endLine(startingAt: last.lowerBound, at: last.upperBound, on: strip)
        }
        guard var plan else { return }
        plan.fragments = lines.compactMap { line in
            guard var fragment = fragment(startingAt: line.range.lowerBound) else { return nil }
            fragment.range = line.range
            return fragment
        }
        if let last = plan.fragments.last { plan.end = last.y + last.box.height }
        plan.isComplete = plan.fragments.last?.range.upperBound == text.length
        self.plan = plan
        setting = (plan.fragments.map(LineMeasure.init), offered, lines)
    }
}

extension ParagraphPlan {
    /// The fragments, line by line.
    var lines: [ArraySlice<PlannedFragment>] {
        var lines: [ArraySlice<PlannedFragment>] = [], start = 0
        for (index, fragment) in fragments.enumerated() where !fragment.isContinued {
            lines.append(fragments[start...index])
            start = index + 1
        }
        return lines
    }
}

private extension ParagraphPlan {
    /// The first fragment that ends after an offset into the paragraph.
    func fragment(after offset: Int) -> Int? {
        var low = 0, high = fragments.count
        while low < high {
            let middle = (low + high) / 2
            if fragments[middle].range.upperBound <= offset { low = middle + 1 } else { high = middle }
        }
        return low < fragments.count ? low : nil
    }
}

/// Everything about a planned fragment that makes a difference to how TextKit sets it. Where it goes doesn't.
struct LineMeasure: Equatable {
    let range: Range<Int>
    let endsInHyphen: Bool
    let width: CGFloat

    init(_ fragment: PlannedFragment) {
        range = fragment.range
        endsInHyphen = fragment.endsInHyphen
        width = Self.width(in: fragment.span)
    }

    /// The width TextKit gets for a line, and so the one to go by when deciding what fits. It's a hair wider than the room
    /// there is, so that a line which only just fits isn't lost to rounding, and in round numbers, so that columns of the same
    /// width really are.
    static func width(in span: Span) -> CGFloat { ((span.width + 0.02) * 1024).rounded() / 1024 }
}

/// A line that TextKit has set.
struct SetLine {
    let range: Range<Int>
    /// The story's own text in that range.
    let text: String
    /// How far its text starts from the left of the room it had, and how far it runs.
    let inset: CGFloat
    let width: CGFloat
    /// Where its words are, from where its text starts. `nil` if there are only spaces.
    let words: Span?
    let fragment: NSTextLineFragment
    /// What TextKit made the line a part of. The line draws nothing once that has gone.
    let layout: NSTextLayoutFragment
}
