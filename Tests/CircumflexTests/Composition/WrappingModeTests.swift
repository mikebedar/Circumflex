import Testing
import UIKit
@testable import Circumflex

/// How good the lines are that each mode makes, by measures that have nothing to do with how it finds them.
@Suite("Balanced and optimal lines")
struct WrappingModeTests {
    /// Places where lines have different amounts of room, or different sizes of text on them.
    enum Setting: String, CaseIterable {
        case plain, besideABox, inTwoFrames, mixedSizes

        func planner(_ seed: Int, _ mode: TextWrapping.Mode) -> LinePlanner {
            let words = self == .mixedSizes ? 12...30 : 30...70
            let copy = RandomCopy(seed: seed, .init(words: words, hasPictures: false, hasMixedSizes: self == .mixedSizes,
                                                    hasSpacing: false, alignments: [.left, .center]))
            func frame(_ width: CGFloat, _ height: CGFloat, _ obstacles: [Obstacle] = []) -> FlowFrame {
                FlowFrame(id: "\(width)", size: CGSize(width: width, height: height), textFrame: PageItem.TextFrame(),
                          obstacles: obstacles)
            }
            let paragraph = Paragraph(copy.text, at: 0, wrapping: TextWrapping(mode))
            let frames = switch self {
            case .plain, .mixedSizes: [frame(330, 2000)]
            case .besideABox:
                [frame(330, 2000, [Obstacle(.picture(id: "p", image: UIImage(), frame: Self.box,
                                                     runaround: Runaround(.box, outset: 0)),
                                            over: .text(id: "a", frame: CGRect(x: 0, y: 0, width: 330, height: 2000)),
                                            contours: ContourCache())].compactMap { $0 })]
            case .inTwoFrames: [frame(330, 70), frame(210, 2000)]
            }
            return LinePlanner(metrics: paragraph.metrics, wrapping: paragraph.wrapping, strip: GalleyStrip(frames: frames))
        }

        private static let box = CGRect(x: 200, y: 30, width: 140, height: 60)

        /// How much room there is on the line that part of a plan is on.
        func room(for line: PlannedFragment) -> CGFloat {
            switch self {
            case .plain, .mixedSizes: 330
            case .besideABox: line.y < Self.box.maxY && line.y + line.box.height > Self.box.minY ? Self.box.minX : 330
            case .inTwoFrames: line.column == 0 ? 330 : 210
            }
        }
    }

    /// How wide some text is by itself.
    private static func width(_ line: PlannedFragment, of text: NSAttributedString) -> CGFloat {
        let line = text.attributedSubstring(from: NSRange(line.range)), end = line.string.trimmingCharacters(in: .whitespaces)
        return line.attributedSubstring(from: NSRange(location: 0, length: end.utf16.count)).size().width
    }

    @Test("Balanced lines are all about as full as each other, wherever they are, and no more of them are needed",
          arguments: Setting.allCases)
    func balanced(setting: Setting) {
        var even: CGFloat = 0, uneven: CGFloat = 0
        for seed in 0..<40 {
            func fullness(_ mode: TextWrapping.Mode) -> [CGFloat] {
                let planner = setting.planner(seed, mode), plan = planner.plan(at: .init(y: 0))
                #expect(plan.isComplete)
                return plan.fragments.map { Self.width($0, of: planner.metrics.text) / setting.room(for: $0) }
            }
            func spread(_ lines: [CGFloat]) -> CGFloat {
                let average = lines.reduce(0, +) / CGFloat(lines.count)
                return (lines.reduce(0) { $0 + ($1 - average) * ($1 - average) } / CGFloat(lines.count)).squareRoot()
            }
            let standard = fullness(.standard), balanced = fullness(.balanced)
            #expect(balanced.count == standard.count, "seed \(seed)")
            guard standard.count > 1 else { continue }
            #expect(spread(balanced) < spread(standard) + 0.02, "seed \(seed): \(balanced), and \(standard) in standard mode")
            #expect(balanced.last! > balanced.dropLast().min()! - 0.15, "seed \(seed): \(balanced)")
            even += spread(balanced)
            uneven += spread(standard)
        }
        #expect(even < 0.65 * uneven, "\(even) against \(uneven)")
    }

    @Test("The edge of ragged text is never less even in optimal mode than in standard mode, the last line aside")
    func raggedEdge() {
        var better = 0, compared = 0
        for seed in 0..<80 {
            func lines(_ mode: TextWrapping.Mode) -> (raggedness: CGFloat, hasSingleWord: Bool) {
                let planner = Setting.plain.planner(seed, mode), text = planner.metrics.text, em = planner.metrics.em
                let lines = planner.plan(at: .init(y: 0)).fragments
                let words = lines.map { text.attributedSubstring(from: NSRange($0.range)).string.split(separator: " ").count }
                let raggedness = lines.dropLast().reduce(0) { sum, line in
                    let room = 330 - (line.range.lowerBound == 0 ? planner.metrics.style.firstLineHeadIndent : 0)
                    return sum + pow((room - Self.width(line, of: text)) / em, 2)
                }
                return (raggedness, words.contains(1))
            }
            // It can be worth making the edge less even to keep a word from being left by itself.
            let standard = lines(.standard), optimal = lines(.optimal)
            guard !standard.hasSingleWord else { continue }
            compared += 1
            #expect(optimal.raggedness < standard.raggedness + 0.2, "seed \(seed)")
            if optimal.raggedness < 0.9 * standard.raggedness { better += 1 }
        }
        #expect(better > compared / 3, "It's only better in \(better) of \(compared)")
    }

    /// Whether some words can be set in so many lines of a width with no more than one word by itself: the last one.
    private static func canAvoidSingleWords(_ words: [CGFloat], space: CGFloat, indent: CGFloat, width: CGFloat,
                                            lines limit: Int, evenOnTheLast: Bool) -> Bool {
        var starts: Set<Int> = [0]
        for _ in 0..<limit {
            var next: Set<Int> = []
            for start in starts {
                var length = start == 0 ? indent : 0
                for end in start..<words.count {
                    length += words[end] + (end > start ? space : 0)
                    guard length <= width - 0.02 else { break }
                    if end == words.count - 1, end > start || !evenOnTheLast { return true }
                    if end > start { next.insert(end + 1) }
                }
            }
            starts = next
        }
        return false
    }

    @Test("No optimal line has a single word on it, unless every way of breaking the paragraph has one",
          arguments: [NSTextAlignment.left, .justified])
    func singleWords(alignment: NSTextAlignment) {
        var avoided = 0
        for seed in 0..<250 {
            let copy = RandomCopy(seed: seed, .init(words: 8...50, width: 110...330, hasPictures: false, hasMixedSizes: false,
                                                    hasSpacing: false, alignments: [alignment]))
            func lines(_ mode: TextWrapping.Mode) -> [String] {
                copy.planner(TextWrapping(mode)).plan(at: .init(y: 0)).fragments.map {
                    (copy.text.string as NSString).substring(with: NSRange($0.range)).trimmingCharacters(in: .whitespaces)
                }
            }
            let standard = lines(.standard), optimal = lines(.optimal), column = copy.strip.columns[0].rect.width
            let attributes = copy.text.attributes(at: 0, effectiveRange: nil)
            func width(_ string: String) -> CGFloat { NSAttributedString(string: string, attributes: attributes).size().width }
            // In ragged text it does no harm to have a word by itself if it's a long one.
            func hasSingleWord(_ lines: some Sequence<String>) -> Bool {
                lines.contains { !$0.contains(" ") && (alignment == .justified || width($0) < 0.6 * column) }
            }
            // Dashes and hyphens are places to break as well.
            guard standard.count > 1, !standard.contains(where: { $0.contains("—") || $0.contains("-") }) else { continue }
            let words = copy.text.string.split(separator: " ").map { width(String($0)) }
            let style = attributes[.paragraphStyle] as! NSParagraphStyle
            // The last line of justified text can be a word by itself if the one before would have holes in it otherwise.
            let canAvoid = Self.canAvoidSingleWords(words, space: width(" "), indent: style.firstLineHeadIndent, width: column,
                                                    lines: standard.count + 1, evenOnTheLast: alignment != .justified)
            guard canAvoid else { continue }
            if hasSingleWord(alignment == .justified ? standard.dropLast() : standard) { avoided += 1 }
            #expect(!hasSingleWord(alignment == .justified ? optimal.dropLast() : optimal), "\(copy), \(column) wide: \(optimal)")
        }
        #expect(avoided > 5, "Standard lines only have \(avoided) single words that can be avoided, so this shows nothing")
    }

    /// Where there's only room for a few words, it can take several lines with wide holes in them to avoid it.
    @Test("Beside a picture, a word hardly ever has a justified line to itself when the next one would fit as well")
    func singleWordsBesideAPicture() {
        var alone: [String] = [], count = 0
        for seed in 0..<200 {
            var chance = Chance(seed)
            let font = Sample.georgia.withSize(chance.number(12...18)), width = chance.number(190...330)
            let words = Sample.paragraphs(4).split { $0 == " " || $0 == "\n" }.dropFirst(chance.count(0...90))
            let text = Sample.text(words.joined(separator: " "), font: font) { $0.alignment = .justified }
            let box = CGRect(x: chance.number(5.5...8.5) * font.pointSize, y: 0, width: width, height: chance.number(80...260))
            let frame = CGRect(x: 0, y: 0, width: width, height: 2000)
            let picture = PageItem.picture(id: "p", image: UIImage(), frame: box, runaround: Runaround(.box, outset: 0))
            let page = PageLayout(size: frame.size, items: [.text(id: "a", frame: frame), picture],
                                  stories: [PageStory(id: "a", text: text, frames: ["a"], wrapping: TextWrapping(.optimal))])
            let lines = PageComposer().compose(page).stories[0].lines
            for (line, next) in zip(lines, lines.dropFirst()) where line.rect.minY < box.maxY {
                count += 1
                let word = line.text.trimmingCharacters(in: .whitespaces)
                guard !word.contains(" "), let other = next.text.split(separator: " ").first else { continue }
                func width(_ string: String) -> CGFloat { Sample.text(string, font: font).size().width }
                guard width(word) < box.minX / 2, width("\(word) \(other)") < box.minX - 0.1 else { continue }
                alone.append("seed \(seed): “\(word)” without “\(other)”")
            }
        }
        #expect(count > 1000 && alone.count < count / 300, "\(alone.count) of \(count): \(alone)")
    }

    // MARK: Proofs

    /// Headlines and body text in every mode, side by side.
    @Test("Proofs", .enabled(if: ProcessInfo.processInfo.environment["CIRCUMFLEX_PROOFS"] != nil))
    func proofs() {
        let headline = "The compositor’s eye: how to tell from across the room whether a column is even"
        let body = Sample.paragraphs(3) + "\n“Quotes,” he said, “hang; so do commas, full stops – and hyphens.”"
        for (name, alignment, options) in [
            ("ragged", NSTextAlignment.left, TextWrapping()), ("justified", .justified, TextWrapping()),
            ("ragged-hyphens-hanging", .left, TextWrapping(hyphenates: true, hangsPunctuation: true)),
            ("justified-hyphens-hanging", .justified, TextWrapping(hyphenates: true, hangsPunctuation: true)),
        ] {
            for hasPicture in [false, true] {
                var items: [PageItem] = [], stories: [PageStory] = []
                for (column, mode) in TextWrapping.Mode.allCases.enumerated() {
                    var wrapping = options
                    wrapping.mode = mode
                    let x = 24 + CGFloat(column) * 230
                    items.append(.text(id: "h\(column)", frame: CGRect(x: x, y: 40, width: 200, height: 110)))
                    items.append(.text(id: "b\(column)", frame: CGRect(x: x, y: 160, width: 200, height: 690)))
                    items.append(.text(id: "t\(column)", frame: CGRect(x: x, y: 14, width: 200, height: 20)))
                    if hasPicture {
                        items.append(.picture(id: "p\(column)", image: UIImage(),
                                              frame: CGRect(x: x + 100, y: 300, width: 130, height: 150),
                                              clippingPath: .path(.ellipse),
                                              runaround: Runaround(.contour(.path(.ellipse)), outset: 8)))
                    }
                    let bold = UIFont(name: "Georgia-Bold", size: 19)!, small = UIFont.systemFont(ofSize: 11)
                    stories.append(PageStory(id: "h\(column)", text: Sample.text(headline, font: bold) {
                        $0.alignment = column % 2 == 0 ? .left : .center
                    }, frames: ["h\(column)"], wrapping: wrapping))
                    stories.append(PageStory(id: "b\(column)",
                                             text: Sample.text(body, font: UIFont(name: "Georgia", size: 11.5)!) {
                        $0.alignment = alignment
                        $0.firstLineHeadIndent = 12
                    }, frames: ["b\(column)"], wrapping: wrapping))
                    stories.append(PageStory(id: "t\(column)", text: Sample.text(mode.rawValue, font: small),
                                             frames: ["t\(column)"]))
                }
                let page = PageLayout(size: CGSize(width: 940, height: 870), items: items, stories: stories)
                Render.save(Render.proof(of: page, PageComposer().compose(page)),
                            as: "modes-\(name)\(hasPicture ? "-picture" : "")")
            }
        }
    }
}
