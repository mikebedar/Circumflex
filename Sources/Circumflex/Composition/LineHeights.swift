import UIKit

extension UIFont {
    /// What TextKit sets text in that doesn't say which font it's in.
    static var ofTextWithoutOne: UIFont { UIFont(name: "Helvetica", size: 12) ?? .systemFont(ofSize: 12) }
}

/// How tall a line of a paragraph is, which depends on what's on it.
///
/// These are TextKit's rules on iOS 27. Before that it gets lines wrong that have more than one size on them.
struct LineHeights {
    private struct Run {
        var range: Range<Int>
        var ascent: CGFloat
        var descent: CGFloat
        var leading: CGFloat

        mutating func add(_ other: Run) {
            ascent = max(ascent, other.ascent)
            descent = max(descent, other.descent)
            leading = max(leading, other.leading)
        }
    }

    private let runs: [Run]
    private let style: NSParagraphStyle
    /// Whether every line is as tall as every other.
    let areAlike: Bool

    init(_ text: NSAttributedString, style: NSParagraphStyle, attachments: Attachments) {
        var runs: [Run] = []
        text.enumerateAttributes(in: NSRange(location: 0, length: text.length)) { attributes, range, _ in
            // A line is as tall as the fonts that were asked for, not the ones that stand in for missing characters.
            let font = attributes[.font] as? UIFont ?? .ofTextWithoutOne
            let raised = attributes[.baselineOffset] as? CGFloat ?? 0, range = range.location..<NSMaxRange(range)
            let run = Run(range: range, ascent: font.ascender + raised, descent: -font.descender - raised, leading: font.leading)
            guard attributes[.attachment] != nil else { return runs.append(run) }
            for offset in range {
                var run = run
                run.range = offset..<(offset + 1)
                if let picture = attachments.bounds[offset] {
                    run.ascent = max(run.ascent, picture.maxY)
                    run.descent = max(run.descent, -picture.minY)
                }
                runs.append(run)
            }
        }
        self.runs = runs
        self.style = style
        areAlike = runs.allSatisfy {
            $0.ascent == runs[0].ascent && $0.descent == runs[0].descent && $0.leading == runs[0].leading
        }
    }

    /// The height of a line that a range of the text is on, and where its baseline is.
    func box(_ range: Range<Int>) -> LineBox {
        var line = Run(range: range, ascent: 0, descent: 0, leading: 0)
        for run in runs[firstRun(at: range.lowerBound)...] {
            guard run.range.lowerBound < range.upperBound else { break }
            line.add(run)
        }
        return box(line)
    }

    /// Where the first thing is that makes a line from `start` taller than `height`, or `nil` if nothing before `end` does.
    func rise(above height: CGFloat, from start: Int, to end: Int) -> Int? {
        guard !areAlike else { return nil }
        var line = Run(range: start..<end, ascent: 0, descent: 0, leading: 0)
        for run in runs[firstRun(at: start)...] {
            guard run.range.lowerBound < end else { break }
            line.add(run)
            if box(line).height > height + 0.01 { return max(start, run.range.lowerBound) }
        }
        return nil
    }

    private func firstRun(at offset: Int) -> Int {
        var low = 0, high = runs.count
        while low < high {
            let middle = (low + high) / 2
            if runs[middle].range.upperBound <= offset { low = middle + 1 } else { high = middle }
        }
        return low
    }

    private func box(_ line: Run) -> LineBox {
        var height = line.ascent + line.descent
        if style.lineHeightMultiple > 0 { height *= style.lineHeightMultiple }
        if style.minimumLineHeight > 0 { height = max(height, style.minimumLineHeight) }
        if style.maximumLineHeight > 0 { height = min(height, style.maximumLineHeight) }
        return LineBox(height: height + line.leading, baseline: height - line.descent)
    }
}

struct LineBox: Equatable {
    var height: CGFloat
    var baseline: CGFloat
}
