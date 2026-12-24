import SwiftUI

/// Text that flows through a SwiftUI layout.
///
/// Put a ``TextFlowFrame`` wherever there should be text, among pictures and anything else you like, in stacks, grids or
/// however you'd lay them out. The text fills the first frame, carries on in the next one, and runs around every view that
/// has a ``SwiftUICore/View/textRunaround(_:outset:side:flow:isInverted:ignoresHoles:minimumLineWidth:)``:
///
///     TextFlow(story) {
///         HStack(spacing: 24) {
///             TextFlowFrame(columns: 2)
///             VStack {
///                 Image(uiImage: amphora).resizable().scaledToFit()
///                     .textRunaround(outlineOf: amphora)
///                     .offset(drag)
///                 TextFlowFrame()
///             }
///         }
///     }
///
/// The text is set in the same pass as the layout, so it keeps up with a view that's dragged or animated, and only what
/// the change affects is set again.
///
/// Text without a font or a paragraph style of its own goes by the environment, as in a `Text`: the font with its weight,
/// design and italics, the size people read at, line spacing, alignment, and which side lines start at. Text without a color
/// has the color of labels. SwiftUI keeps `foregroundStyle`, `kerning`, `tracking` and `underline` to itself, and `textCase`
/// would make it another text, so put those in the text.
///
/// The text is drawn over the views in the flow. It can't be selected and links in it do nothing, but a tap on it counts for
/// whatever it's part of: a button, a `NavigationLink`, or a flow or a frame that has a gesture. What the text runs around
/// keeps its own touches, even behind a frame.
///
/// In a `ScrollView` or a `List`, a frame is as tall as its text needs. Put the scroll view around the flow, because nothing
/// inside a flow cuts its text off.
///
/// A flow inside another keeps its frames to itself, but what's in the way of its text is in the way of the other's too.
/// That's how two stories run around one picture.
public struct TextFlow<Content: View>: View {
    private let text: FlowText
    private let wrapping: TextWrapping
    private let content: Content
    private var onFlowChange: ((StoryFlow) -> Void)?
    @State private var memory = FlowMemory()
    @Environment(\.self) private var environment

    /// - Parameters:
    ///   - text: The text, styled as you'd style it for a text view.
    ///   - wrapping: How lines are broken, except in paragraphs that have a wrapping of their own.
    ///   - content: The layout the text flows through.
    public init(_ text: NSAttributedString, wrapping: TextWrapping = .standard, @ViewBuilder content: () -> Content) {
        self.init(.uiKit(NSAttributedString(attributedString: text)), wrapping: wrapping, content: content)
    }

    /// - Parameters:
    ///   - text: The text. See ``Foundation/AttributeScopes/CircumflexAttributes`` for how to style it.
    ///   - wrapping: How lines are broken, except in paragraphs that have a wrapping of their own.
    ///   - content: The layout the text flows through.
    public init(_ text: AttributedString, wrapping: TextWrapping = .standard, @ViewBuilder content: () -> Content) {
        self.init(.swiftUI(text), wrapping: wrapping, content: content)
    }

    private init(_ text: FlowText, wrapping: TextWrapping, content: () -> Content) {
        self.text = text
        self.wrapping = wrapping
        self.content = content()
    }

    /// Calls `action` with where the text went: once to begin with, and then each time any of it goes somewhere else.
    ///
    /// It's called after the views have been updated, so it's safe to keep what it says in your view's state. This is how
    /// to find out that the text doesn't fit. What's left over for another page is in ``StoryFlow/oversetText``. By the time
    /// you hear of it your own text may be another one, so don't go looking for the range in that.
    public func onFlowChange(_ action: @escaping (StoryFlow) -> Void) -> TextFlow {
        var flow = self
        flow.onFlowChange = action
        return flow
    }

    public var body: some View {
        let story = Story("text", text: memory.finished(text, in: environment), frames: [], wrapping: wrapping)
        let text = TextByItself(story, memory.textByItself), memory = memory
        content
            .environment(\.textByItself, text)
            .overlayPreferenceValue(TextFlowPart.Key.self) { parts in
                GeometryReader { geometry in
                    let flow = memory.set(text, in: FlowPlaces(parts, in: geometry, contours: memory.composer.contours))
                    ZStack {
                        ForEach(Array(flow.columns.enumerated()), id: \.element.item.id) { index, column in
                            TextFlowColumn(column: column.text, size: column.item.frame.size)
                                .equatable()
                                .placed(as: column.item)
                                .accessibilitySortPriority(-Double(index))
                        }
                    }
                    // Keeps the columns together, so that VoiceOver reads one after another whatever else is there.
                    .accessibilityElement(children: .contain)
                    .background {
                        let whereabouts = Whereabouts(flow: PageFlow(stories: [flow.story]))
                        Announcement(of: flow.needs.map(\.need)) { for (frame, need) in flow.needs { frame.meet(need) } }
                        Announcement(of: whereabouts) { memory.report(flow.story, whereabouts, to: onFlowChange) }
                        if environment.linesAreFollowed {
                            ForEach(flow.columns, id: \.item.id) { column in
                                Color.clear.textFlowPart(.text(lines: column.text.lines.compactMap(\.words)))
                                    .frame(width: column.item.frame.width, height: column.item.frame.height)
                                    .placed(as: column.item)
                            }
                            // Otherwise SwiftUI would put these on whole pixels, as it does with whatever is turned.
                            .environment(\.displayScale, 0x1p24)
                        }
                    }
                }
                .environment(\.layoutDirection, .leftToRight)
                .allowsHitTesting(false)
            }
            .transformPreference(TextFlowPart.Key.self) { $0.removeAll(where: \.isFrame) }
    }
}

private extension View {
    /// Puts a view that's as large as an item where the item is, on a page the size of what's around it.
    func placed(as item: PageItem) -> some View {
        rotationEffect(.radians(item.rotation)).position(x: item.frame.midX, y: item.frame.midY)
    }
}

/// Does something once to begin with, and then each time a value changes. There's nothing to see.
///
/// `onChange` stops listening when a value has changed twice and nothing new has been drawn yet, which happens when a frame needs
/// a few steps to find its height, or when an app answers a report with another layout. A view with another id is a new view,
/// though, and every one of those appears.
private struct Announcement<Value: Hashable>: View {
    let value: Value
    let action: () -> Void

    init(of value: Value, action: @escaping () -> Void) {
        self.value = value
        self.action = action
    }

    var body: some View { Color.clear.onAppear(perform: action).transition(.identity).id(value) }
}

/// A column of text in a ``TextFlow``: ink to look at, and words for VoiceOver.
private struct TextFlowColumn: View, @preconcurrency Equatable {
    let column: FrameFlow
    let size: CGSize
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    /// Lines that weren't set again are the same objects as before, so a column none of whose lines were isn't drawn again.
    static func == (a: TextFlowColumn, b: TextFlowColumn) -> Bool {
        let old = a.column.lines, new = b.column.lines
        return a.size == b.size && old.count == new.count
            && zip(old, new).allSatisfy { $0.fragment === $1.fragment && $0.rect == $1.rect && $0.baseline == $1.baseline }
    }

    var body: some View {
        let lines = column.lines
        // Punctuation that hangs and letters that lean put ink outside the column.
        let margin = lines.map(\.rect.height).max() ?? 0
        Canvas { context, _ in
            // UIKit's colors don't know what SwiftUI's environment says.
            let traits = UITraitCollection.current.modifyingTraits {
                $0.userInterfaceStyle = colorScheme == .dark ? .dark : .light
                $0.accessibilityContrast = contrast == .increased ? .high : .normal
            }
            context.translateBy(x: margin, y: margin)
            context.withCGContext { context in traits.performAsCurrent { column.draw(in: context) } }
        }
        .padding(-margin)
        .frame(width: size.width, height: size.height)
        .accessibilityElement()
        .accessibilityLabel(column.spokenText)
        .accessibilityAddTraits(.isStaticText)
        .accessibilityHidden(lines.isEmpty)
    }
}

/// The text of a flow, as the app gives it.
private enum FlowText: Equatable {
    case swiftUI(AttributedString)
    case uiKit(NSAttributedString)
}

/// What a flow remembers for as long as it's on screen, so that only what has changed is worked out again.
private final class FlowMemory {
    let composer = PageComposer()
    let textByItself = TextByItself.Composer()
    private var last: (given: FlowText, defaults: TextDefaults, text: NSAttributedString)?
    private var reported: Whereabouts?
    /// How many reports there have been since the app last had time for anything else.
    private var reportsAtOnce = 0

    /// Tells the app where the text went, unless it knows.
    ///
    /// If the app answers every report with a layout that sends the text somewhere else again, there's no end to it, but the app
    /// goes on working.
    @MainActor func report(_ flow: StoryFlow, _ whereabouts: Whereabouts, to action: ((StoryFlow) -> Void)?) {
        guard whereabouts != reported else { return }
        guard reportsAtOnce < 40 else { return DispatchQueue.main.async { self.report(flow, whereabouts, to: action) } }
        if reportsAtOnce == 0 { DispatchQueue.main.async { self.reportsAtOnce = 0 } }
        reportsAtOnce += 1
        reported = whereabouts
        action?(flow)
    }

    /// A flow whose text has been set.
    struct Flow {
        /// Every column, as an item on a page the size of the flow, with the text in it.
        let columns: [(item: PageItem, text: FrameFlow)]
        /// The same as an app hears of it.
        let story: StoryFlow
        /// What the frames need that nobody has told how tall to be.
        let needs: [(frame: FrameMemory, need: FrameNeed)]
    }

    @MainActor func set(_ text: TextByItself, in places: FlowPlaces) -> Flow {
        places.shareTouches()
        var heights = places.frames.map(\.height), needs: [(FrameMemory, FrameNeed)] = [], isAllSet = false
        for (index, frame) in places.frames.enumerated() {
            guard let ownHeight = frame.ownHeight else { continue }
            let columns = frame.part.textFrame.columns, byItself = text.height(in: frame.part.textFrame, width: frame.width)
            let guess = frame.part.memory.last?.height ?? byItself
            let height = isAllSet ? 0 : leastHeight(columns: columns, near: guess) { height in
                let page = places.page(text.story, heights: heights.prefix(index) + [height])
                return composer.compose(page).stories.first?.foot(inLast: columns).map { $0 / frame.scale }
            }
            needs.append((frame.part.memory, FrameNeed(extra: frame.part.extra, byItself: byItself, height: height)))
            // In a frame that's as tall as it likes, columns are as low as they can be, even before it has been laid out again.
            if let height, frame.part.extra != nil, abs(frame.height - ownHeight) < 0.01 { heights[index] = height }
            isAllSet = isAllSet || height.map { $0 <= heights[index] } ?? false
        }
        let page = places.page(text.story, heights: heights), flow = composer.compose(page).stories[0]
        return Flow(columns: Array(zip(page.items, flow.frames)), story: places.story(flow, heights: heights), needs: needs)
    }

    /// The text as it's set: with UIKit's attributes, and with a font, a paragraph style and a color wherever it had none.
    ///
    /// It's the same object for as long as nothing has changed, which the composer can tell at a glance.
    func finished(_ given: FlowText, in environment: EnvironmentValues) -> NSAttributedString {
        let defaults = TextDefaults(environment)
        if let last, last.given == given, last.defaults == defaults { return last.text }
        let styled = switch given {
        case .swiftUI(let text):
            NSAttributedString(circumflex: text, defaults: defaults) { UIColor(cgColor: $0.resolve(in: environment).cgColor) }
        case .uiKit(let text): text
        }
        let font = defaults.uiFont
        let text = NSMutableAttributedString(string: styled.string, attributes: [
            .font: font, .paragraphStyle: defaults.paragraphStyle(for: font), .foregroundColor: UIColor.label,
        ])
        styled.enumerateAttributes(in: NSRange(location: 0, length: styled.length)) { attributes, range, _ in
            if let font = attributes[.font] as? UIFont {
                text.addAttribute(.paragraphStyle, value: defaults.paragraphStyle(for: font), range: range)
            }
            text.addAttributes(attributes, range: range)
        }
        let finished = NSAttributedString(attributedString: text)
        last = (given, defaults, finished)
        return finished
    }
}
