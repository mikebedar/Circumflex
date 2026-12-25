import SwiftUI
import Testing
import UIKit
@testable import Circumflex

@Suite("Text flowing through a SwiftUI layout") @MainActor
struct TextFlowTests {
    private let text = Sample.text(Sample.paragraphs(5))

    /// Frames of different widths, so that a flow's columns tell which is which.
    private func widths(_ flow: StoryFlow?) -> [CGFloat] { flow?.frames.flatMap(\.columns).map(\.rect.width) ?? [] }

    @Test("Text fills the frames in the order they're written in, and none of it is lost on the way")
    func order() throws {
        var flow: StoryFlow?
        _ = Stage {
            TextFlow(text) {
                HStack(spacing: 20) {
                    TextFlowFrame(columns: 2, gutter: 20).frame(width: 300)
                    VStack {
                        TextFlowFrame().frame(width: 160, height: 100)
                        TextFlowFrame().frame(width: 100)
                    }
                }
            }
            .onFlowChange { flow = $0 }
        }
        let found = try #require(flow)
        #expect(widths(found) == [140, 140, 160, 100])
        let rest = found.oversetRange.map { (text.string as NSString).substring(with: $0) } ?? ""
        #expect(found.frames.map(\.text).joined() + rest == text.string)
        #expect(found.frames.allSatisfy { !$0.lines.isEmpty })
    }

    @Test("Views that are put straight into a flow lie on top of each other, and there's only one text among them")
    func stacked() throws {
        var flows: [StoryFlow] = []
        let pictures = [true, false].map { isInAStack in
            Stage {
                Group {
                    if isInAStack {
                        TextFlow(text) { ZStack { TextFlowFrame(); Color.red.frame(width: 90, height: 70).textFlowsAround() } }
                            .onFlowChange { flows.append($0) }
                    } else {
                        TextFlow(text) { TextFlowFrame(); Color.red.frame(width: 90, height: 70).textFlowsAround() }
                            .onFlowChange { flows.append($0) }
                    }
                }
                .background(.white)
            }
            .photograph()
        }
        try #require(flows.count == 2)
        #expect(flows[0].difference(from: flows[1]) == nil && flows.map(\.frames.count) == [1, 1])
        #expect(flows[1].frames[0].columns.map(\.rect) == [CGRect(x: 0, y: 0, width: 600, height: 400)])
        #expect(pictures[0].ink == pictures[1].ink && pictures[1].red[200].first.map { abs($0.lowerBound - 255) < 2 } == true)
    }

    @Test("The text can be plain, or styled for SwiftUI or for UIKit")
    func kinds() {
        var flows: [StoryFlow] = []
        let words = "Some words", styled = AttributedString(words), attributed = NSAttributedString(string: words)
        _ = Stage { TextFlow(words) { TextFlowFrame() }.onFlowChange { flows.append($0) } }
        _ = Stage { TextFlow("Some words") { TextFlowFrame() }.onFlowChange { flows.append($0) } }
        _ = Stage { TextFlow(styled) { TextFlowFrame() }.onFlowChange { flows.append($0) } }
        _ = Stage { TextFlow(attributed) { TextFlowFrame() }.onFlowChange { flows.append($0) } }
        #expect(flows.map(\.text.string) == Array(repeating: words, count: 4))
        #expect(Set(flows.flatMap(\.lines).map(\.rect)).count == 1)
    }

    @Test("Numbered frames are filled in the order of their numbers, and the rest as they're written")
    func numbered() {
        var flow: StoryFlow?
        _ = Stage {
            TextFlow(text) {
                HStack {
                    TextFlowFrame(order: 1).frame(width: 100)
                    TextFlowFrame().frame(width: 120)
                    TextFlowFrame(order: -1).frame(width: 140)
                    TextFlowFrame().frame(width: 160)
                }
            }
            .onFlowChange { flow = $0 }
        }
        #expect(widths(flow) == [140, 120, 160, 100])
    }

    @Test("Where people read from right to left, text starts at the right",
          arguments: [LayoutDirection.leftToRight, .rightToLeft])
    func rightToLeft(_ direction: LayoutDirection) {
        // Two frames of two columns each, with enough text for the first column only.
        let stage = Stage {
            TextFlow(Sample.text("One\nTwo\nThree")) {
                HStack(spacing: 0) {
                    TextFlowFrame(columns: 2, gutter: 0)
                    TextFlowFrame(columns: 2, gutter: 0)
                }
            }
            .background(.white)
            .environment(\.layoutDirection, direction)
        }
        let picture = stage.photograph()
        let ink = (0..<4).map { picture.inkedPixels(in: CGRect(x: $0 * 150 + 5, y: 0, width: 140, height: 400)) > 0 }
        #expect(ink == (direction == .leftToRight ? [true, false, false, false] : [false, false, false, true]))
    }

    @Test("A frame that's turned has its text turned with it")
    func turned() {
        // Turned a quarter to the right, text starts in the top right corner and its lines run down.
        let stage = Stage(size: CGSize(width: 400, height: 400)) {
            TextFlow(Sample.text("Down the side\nand again")) {
                TextFlowFrame().frame(width: 400, height: 400).rotationEffect(.degrees(90))
            }
            .background(.white)
        }
        let picture = stage.photograph()
        #expect(picture.inkedPixels() > 0)
        #expect(picture.inkedPixels(in: CGRect(x: 350, y: 0, width: 50, height: 120)) == picture.inkedPixels())
    }

    @Test("What the text does is reported once for each change, even if hearing about it changes the view")
    func reports() async throws {
        let model = Model()
        let stage = Stage {
            TextFlow(text) {
                ZStack(alignment: .topLeading) {
                    TextFlowFrame()
                    Color.red.frame(width: 80, height: 80).textFlowsAround().offset(x: model.x, y: 100)
                }
            }
            .onFlowChange { model.reports.append($0.oversetRange) }
            .overlay { Text("\(model.reports.count)") }
        }
        await stage.update()
        #expect(model.reports.count == 1)
        for x in 1...3 {
            model.x = CGFloat(x * 40)
            await stage.update()
            #expect(model.reports.count == x + 1)
        }
    }

    @Test("An app hears of its frames as a canvas would tell it: each with its columns, and lines where they are in the frame")
    func framesReported() throws {
        var flow: StoryFlow?
        _ = Stage {
            TextFlow(text) {
                HStack(spacing: 20) {
                    TextFlowFrame(columns: 2, gutter: 20).frame(width: 300, height: 120)
                    TextFlowFrame().frame(width: 160)
                }
            }
            .onFlowChange { flow = $0 }
        }
        let page = PageLayout(size: CGSize(width: 600, height: 400), items: [
            .text(id: "one", frame: CGRect(x: 60, y: 140, width: 300, height: 120), columns: 2, gutter: 20),
            .text(id: "two", frame: CGRect(x: 380, y: 0, width: 160, height: 400)),
        ], stories: [PageStory(id: "story", text: try #require(flow?.text), frames: ["one", "two"])])
        let expected = PageComposer().compose(page).stories[0], found = try #require(flow)
        #expect(found.frames.map(\.columns.count) == [2, 1] && Set(found.frames.map(\.id)).count == 2)
        #expect(found.frames.map { $0.columns.map(\.rect) } == expected.frames.map { $0.columns.map(\.rect) })
        #expect(found.lines.map(\.rect) == expected.lines.map(\.rect))
        #expect(found.lines.map(\.baseline) == expected.lines.map(\.baseline))
        #expect(found.lines.map(\.range) == expected.lines.map(\.range) && found.oversetRange == expected.oversetRange)
    }

    @Test("Where people read from right to left, an app hears of the column on the right first")
    func framesReportedFromTheRight() throws {
        var flow: StoryFlow?
        _ = Stage {
            TextFlow(text) { TextFlowFrame(columns: 2, gutter: 20).frame(width: 300) }.onFlowChange { flow = $0 }
                .environment(\.layoutDirection, .rightToLeft)
        }
        let columns = try #require(flow?.frames.first).columns
        #expect(columns.map(\.rect) == [160, 0].map { CGRect(x: $0, y: 0, width: 140, height: 400) })
        for column in columns {
            #expect(!column.lines.isEmpty)
            #expect(column.lines.allSatisfy { column.rect.contains($0.rect.insetBy(dx: 0.1, dy: 0.1)) })
        }
    }

    @Test("An app can make room bit by bit as it hears that there isn't enough, however often that is")
    func growing() async {
        let model = Model()
        model.height = 20
        var flow: StoryFlow?
        let stage = Stage {
            TextFlow(model.words) { TextFlowFrame().frame(width: 200, height: model.height) }
                .onFlowChange {
                    flow = $0
                    if $0.isOverset { model.height += 10 }
                }
        }
        for paragraphs in [1, 3, 9] {
            model.words = AttributedString(Sample.paragraphs(paragraphs))
            for _ in 1...10 { await stage.update() }
            #expect(flow?.isOverset == false && flow?.lines.last?.range.upperBound == Sample.paragraphs(paragraphs).utf16.count)
        }
        #expect(model.height > 500)
    }

    @Test("An app that answers every report with another layout never gets to the end of it, but it isn't stuck either")
    func restless() async {
        let model = Model()
        model.height = 100
        var isRestless = true, reports = 0
        let stage = Stage {
            TextFlow(text) { TextFlowFrame().frame(height: model.height) }
                .onFlowChange { _ in
                    reports += 1
                    // It stops at 5000, or the test would never end if this went wrong.
                    if isRestless, reports < 5000 { model.height = model.height == 100 ? 60 : 100 }
                }
        }
        #expect(reports < 200)
        for _ in 1...3 {
            let before = reports
            await withCheckedContinuation { done in
                DispatchQueue.main.async {
                    #expect(reports - before < 200, "The app has to wait too long for its turn")
                    done.resume()
                }
            }
            stage.window.layoutIfNeeded()
        }
        isRestless = false
        await stage.update()
        let last = reports
        for _ in 1...3 { await stage.update() }
        #expect(reports <= last + 1)
    }

    /// What's in some text that makes it different from the same text made again.
    enum Unlike: CaseIterable { case color, picture, style }

    /// An app that keeps what it hears about the text in its state makes the text again each time it hears something.
    @Test("Text that's made anew each time isn't reported again unless it goes somewhere else", arguments: Unlike.allCases)
    func madeAnew(with difference: Unlike) async {
        let model = Model()
        model.height = 100
        let stage = Stage {
            TextFlow(text(with: difference)) { TextFlowFrame().frame(height: model.height) }
                // It stops counting at 50, or the test would never end if this went wrong.
                .onFlowChange { if model.reports.count < 50 { model.reports.append($0.oversetRange) } }
                .overlay { Text("\(model.reports.count)") }
        }
        await stage.update()
        #expect(!text(with: difference).isEqual(to: text(with: difference)) && model.reports.count == 1)
        model.height = 60
        await stage.update()
        #expect(model.reports.count == 2)
    }

    private func text(with difference: Unlike) -> NSAttributedString {
        let text = NSMutableAttributedString(attributedString: text), start = NSRange(location: 0, length: 1)
        switch difference {
        case .color: text.addAttribute(.foregroundColor, value: UIColor { _ in .red }, range: start)
        case .picture: text.insert(NSAttributedString(attachment: NSTextAttachment()), at: 0)
        case .style:
            let style = NSMutableParagraphStyle()
            style.lineSpacing = .nan
            text.addAttribute(.paragraphStyle, value: style, range: start)
        }
        return text
    }

    @Test("Text that doesn't fit is reported until there's room for it, and what's left over comes with the report")
    func overset() async throws {
        let model = Model()
        model.height = 40
        model.words = AttributedString(Sample.paragraphs(3))
        var flows: [StoryFlow] = []
        let stage = Stage {
            TextFlow(model.words) { TextFlowFrame().frame(height: model.height) }.onFlowChange {
                // By now the app has something else to say.
                model.words = AttributedString("Short")
                flows.append($0)
            }
        }
        let overset = try #require(flows.first?.oversetRange), words = Sample.paragraphs(3) as NSString
        #expect(overset.location > 0 && NSMaxRange(overset) == words.length)
        #expect(flows.first?.oversetText?.string == words.substring(with: overset))
        await stage.update()
        #expect(flows.count == 2 && flows.last?.isOverset == false && flows.last?.oversetText == nil)
    }

    @Test("When a picture moves, lines that it isn't near are left as they were, even if the text is made anew every time")
    func keepsWhatItCan() async throws {
        let model = Model(), paragraphs = Sample.paragraphs(5)
        var flows: [StoryFlow] = []
        let stage = Stage {
            let style = AttributeContainer().font(Font.caption.italic()).foregroundColor(Color.primary.opacity(0.9))
            TextFlow(AttributedString(paragraphs, attributes: style)) {
                ZStack(alignment: .topLeading) {
                    TextFlowFrame()
                    Color.red.frame(width: 80, height: 40).textFlowsAround(outset: 0).offset(x: model.x, y: 200)
                }
            }
            .onFlowChange { flows.append($0) }
        }
        model.x = 40
        await stage.update()
        try #require(flows.count == 2)
        // A paragraph is set as a whole, so that's how far the picture's influence goes.
        let pairs = zip(flows[0].lines, flows[1].lines).filter { $0.0.rect.maxY <= 120 }
        #expect(pairs.count > 5 && pairs.allSatisfy { $0.fragment === $1.fragment })
        #expect(flows[0].lines.map(\.text) != flows[1].lines.map(\.text))
    }

    @Test("When something moves, the text near it is drawn again where it is now, and the rest is still there")
    func drawnAgain() async {
        let model = Model()
        let stage = Stage {
            TextFlow(text) {
                ZStack(alignment: .topLeading) {
                    TextFlowFrame()
                    Color.clear.frame(width: 80, height: 40).textFlowsAround(outset: 0).offset(x: model.x, y: 200)
                }
            }
            .background(.white)
        }
        await stage.update()
        let above = CGRect(x: 0, y: 0, width: 600, height: 190), before = stage.photograph()
        let old = CGRect(x: 2, y: 202, width: 76, height: 36), new = old.offsetBy(dx: 300, dy: 0)
        #expect(before.inkedPixels(in: old) == 0 && before.inkedPixels(in: new) > 100)
        model.x = 300
        await stage.update()
        let after = stage.photograph()
        #expect(after.inkedPixels(in: new) == 0 && after.inkedPixels(in: old) > 100)
        #expect(before.inkedPixels(in: above) > 1000)
        #expect(after.inkedPixels(in: above) == before.inkedPixels(in: above))
    }

    /// What a flow can find in its environment.
    enum Surroundings: CaseIterable {
        case plain, dark, largeType, titleFont, spacedOut, centered, trailing, rightToLeft, trailingRightToLeft
    }

    private func photograph(_ surroundings: Surroundings, @ViewBuilder _ content: @escaping () -> some View) -> Photograph {
        let isDark = surroundings == .dark, isMirrored = [.rightToLeft, .trailingRightToLeft].contains(surroundings)
        let (alignment, corner): (TextAlignment, Alignment) = switch surroundings {
        case .centered: (.center, .top)
        case .trailing, .trailingRightToLeft: (.trailing, .topTrailing)
        default: (.leading, .topLeading)
        }
        let stage = Stage {
            content()
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: corner)
                .background(isDark ? .black : .white)
                .font(surroundings == .titleFont ? .title : nil)
                .multilineTextAlignment(alignment)
                .lineSpacing(surroundings == .spacedOut ? 9 : 0)
                .environment(\.layoutDirection, isMirrored ? .rightToLeft : .leftToRight)
                .environment(\.colorScheme, isDark ? .dark : .light)
                .environment(\.dynamicTypeSize, surroundings == .largeType ? .accessibility2 : .large)
        }
        // Inverted in the dark, so that light text on black is dark on white and counts as ink.
        return isDark ? Photograph(stage.photograph().inverted) : stage.photograph()
    }

    /// Not to the pixel, because the same letters aren't always at the same place between two of them.
    private func isAlmost(_ lines: [CGRect], _ expected: [CGRect]) -> Bool {
        lines.count == expected.count && zip(lines, expected).allSatisfy { line, expected in
            [line.minX - expected.minX, line.maxX - expected.maxX, line.minY - expected.minY, line.maxY - expected.maxY]
                .allSatisfy { abs($0) <= 2 }
        }
    }

    @Test("Text looks as it would in a Text, whatever its style and wherever it is", arguments: [
        AttributeContainer(), AttributeContainer().font(Font.title2.bold()), AttributeContainer().kern(3),
        AttributeContainer().tracking(3), AttributeContainer().baselineOffset(6),
        AttributeContainer().inlinePresentationIntent([.stronglyEmphasized, .emphasized]),
        AttributeContainer().inlinePresentationIntent(.code).foregroundColor(Color.primary.opacity(0.9)),
    ], Surroundings.allCases)
    func looks(_ style: AttributeContainer, _ surroundings: Surroundings) throws {
        // The style is on part of a line, and then on whole ones, so that any difference in their height adds up. Text that's
        // raised is only part of a line, because TextKit doesn't make as much room for a whole one as SwiftUI does.
        var words = AttributedString("Hamburgefonstiv\nthe second!\nthe third!\nthe fourth!\nand the last")
        let styled = style.swiftUI.baselineOffset == nil ? "fonstiv\nthe second!\nthe third!\nthe fourth!" : "fonstiv"
        words[try #require(words.range(of: styled))].mergeAttributes(style)
        let flow = photograph(surroundings) { TextFlow(words) { TextFlowFrame() } }.lines(of: \.ink)
        let text = photograph(surroundings) { Text(words) }.lines(of: \.ink)
        #expect(text.count == 5 && isAlmost(flow, text), "\(flow), but \(text) in a Text")
    }

    @Test("Which side text starts at is up to the layout, but each sentence is read in the direction of its language",
          arguments: [Surroundings.plain, .rightToLeft])
    func languages(_ surroundings: Surroundings) throws {
        // The mark at the end isn't ink because it's red, so if it were at the wrong end of the words, they'd be further along.
        for sentence in ["Words!", "מילים!"] {
            var words = AttributedString(sentence)
            words[try #require(words.range(of: "!"))].swiftUI.foregroundColor = .red
            let flow = photograph(surroundings) { TextFlow(words) { TextFlowFrame() } }.lines(of: \.ink)
            let text = photograph(surroundings) { Text(words) }.lines(of: \.ink)
            #expect(text.count == 1 && isAlmost(flow, text), "\(flow), but \(text) in a Text")
        }
    }

    @Test("Words that are red in SwiftUI are drawn in red, and the others aren't")
    func red() throws {
        var words = AttributedString("Not this, this and not that")
        words[try #require(words.range(of: "this and"))].swiftUI.foregroundColor = .red
        let flow = photograph(.plain) { TextFlow(words) { TextFlowFrame() } }.lines(of: \.red)
        let text = photograph(.plain) { Text(words) }.lines(of: \.red)
        #expect(text.count == 1 && isAlmost(flow, text), "\(flow), but \(text) in a Text")
    }

    private nonisolated static let colors: [AttributeContainer] = {
        var colors: [Color] = [
            .primary, .secondary, .primary.opacity(0.5), .red.opacity(0.5),
            Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? .yellow : .brown }),
        ]
        // On iOS 18.0 a Text has the accent color as it is in the light even where it's dark, so there's nothing to compare.
        if #available(iOS 26, *) { colors.append(.accentColor) }
        return colors.map { AttributeContainer().foregroundColor($0) }
            + [AttributeContainer([.foregroundColor: UIColor.systemRed])]
    }()

    @Test("Colors are what they'd be in a Text, in the light, once it has got dark, and with more contrast",
          arguments: colors)
    func colors(_ style: AttributeContainer) async {
        let model = Model(), words = AttributedString("\u{2588}\u{2588}", attributes: style)
        let stage = Stage(size: CGSize(width: 100, height: 100)) {
            VStack(spacing: 0) {
                Text(words).frame(width: 100, height: 50, alignment: .topLeading)
                TextFlow(words) { TextFlowFrame() }
            }
            .background(model.isDark ? .black : .white)
            .environment(\.colorScheme, model.isDark ? .dark : .light)
        }
        for (isDark, contrast) in [(false, UIAccessibilityContrast.normal), (true, .normal), (true, .high)] {
            model.isDark = isDark
            stage.window.traitOverrides.accessibilityContrast = contrast
            await stage.update()
            let picture = stage.photograph(), text = picture.color(x: 10, y: 10), flow = picture.color(x: 10, y: 60)
            #expect(text != picture.color(x: 90, y: 10), "There's no text where it's looked for.")
            #expect(zip(flow, text).allSatisfy { abs($0 - $1) <= 2 },
                    "\(flow), but \(text) in a Text, \(isDark ? "dark" : "light"), contrast \(contrast.rawValue)")
        }
    }

    @available(iOS 26, *)
    @Test("A paragraph with an alignment of its own still has the environment's line spacing")
    func ownAlignment() {
        func lines(_ alignment: AttributedString.TextAlignment?) -> [CGRect] {
            var flow: StoryFlow?, words = AttributedString("One\nTwo")
            words.swiftUI.alignment = alignment
            _ = Stage { TextFlow(words) { TextFlowFrame() }.onFlowChange { flow = $0 }.lineSpacing(20) }
            return flow?.lines.map(\.rect) ?? []
        }
        let plain = lines(nil), left = lines(.left), right = lines(.right)
        #expect(left.map(\.minX) == [0, 0] && right.allSatisfy { abs($0.maxX - 600) < 0.1 }, "\(right)")
        #expect(left == plain && right.map(\.minY) == plain.map(\.minY) && plain[1].minY > 40, "\(right), but \(plain) without")
    }

    @Test("Text is set again when it changes, or the font it's in, or the size people read at")
    func follows() async throws {
        let model = Model()
        var flow: StoryFlow?
        let stage = Stage {
            TextFlow(model.words) { TextFlowFrame() }
                .onFlowChange { flow = $0 }
                .font(model.font)
                .environment(\.dynamicTypeSize, model.typeSize)
        }
        var heights: [CGFloat] = []
        func look() throws { heights.append(try #require(flow?.lines.first).rect.height) }
        try look()
        model.typeSize = .accessibility1
        await stage.update()
        try look()
        model.font = .largeTitle
        await stage.update()
        try look()
        #expect(heights == heights.sorted() && Set(heights).count == 3)
        model.words = AttributedString("Other words")
        await stage.update()
        #expect(flow?.frames.map(\.text) == ["Other words"])
    }

    @Test("A flow inside another keeps its frames to itself, but both run around its pictures")
    func nested() throws {
        var outer: StoryFlow?, inner: StoryFlow?
        _ = Stage {
            TextFlow(text) {
                HStack(spacing: 0) {
                    TextFlowFrame()
                    TextFlow(text) {
                        TextFlowFrame().overlay(alignment: .leading) {
                            Color.red.frame(width: 120, height: 60).textFlowsAround(outset: 0).offset(x: -60)
                        }
                    }
                    .onFlowChange { inner = $0 }
                }
            }
            .onFlowChange { outer = $0 }
        }
        let left = try #require(outer), right = try #require(inner)
        #expect(widths(left) == [300] && widths(right) == [300])
        let level = 175.0...225.0
        #expect(left.lines.filter { level.contains($0.rect.midY) }.allSatisfy { $0.rect.maxX <= 240 })
        #expect(right.lines.filter { level.contains($0.rect.midY) }.allSatisfy { $0.rect.minX >= 60 })
    }

    @Test("Nothing to say, or nowhere to say it, does no harm")
    func empty() {
        var flows: [StoryFlow] = []
        for (words, size) in [("", 100.0), ("Some words", 0)] {
            _ = Stage {
                TextFlow(NSAttributedString(string: words)) { TextFlowFrame().frame(width: size, height: size) }
                    .onFlowChange { flows.append($0) }
            }
        }
        _ = Stage { TextFlow(text) { EmptyView() }.onFlowChange { flows.append($0) } }
        #expect(flows.flatMap(\.lines).isEmpty)
    }
}

@Observable @MainActor private final class Model {
    var x: CGFloat = 0
    var height: CGFloat = 0
    var words = AttributedString("Some words")
    var font: Font?
    var typeSize = DynamicTypeSize.large
    var isDark = false
    var reports: [NSRange?] = []
}

private extension Photograph {
    var inverted: UIImage {
        let filter = CIFilter(name: "CIColorInvert", parameters: [kCIInputImageKey: CIImage(cgImage: image)])!
        return UIImage(cgImage: CIContext().createCGImage(filter.outputImage!, from: filter.outputImage!.extent)!)
    }
}
