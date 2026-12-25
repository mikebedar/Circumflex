import Circumflex
import SwiftUI

/// A page laid out with ordinary stacks. A story flows through the frames in them, around a pear and a badge that you can drag,
/// turn and resize.
struct SwiftUIPage: View {
    @State private var columns = 2
    @State private var isStacked = false
    @State private var pear = Pose()
    @State private var badge = Pose()
    @State private var wordsOver = 0
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Stacks, and the text between them")
                .font(.system(isCompact ? .title2 : .largeTitle, design: .serif, weight: .bold))
                .accessibilityAddTraits(.isHeader)
            TextFlow(story, wrapping: TextWrapping(.optimal, hyphenates: true)) {
                outer {
                    TextFlowFrame(columns: isCompact ? 1 : columns, gutter: 22)
                        .overlay {
                            BadgeView()
                                .frame(width: isCompact ? 72 : 112)
                                .textFlowsAround(Circle(), outset: isCompact ? 7 : 12, minimumTextWidth: isCompact ? 50 : 84)
                                .movable($badge)
                                .accessibilityIdentifier("badge")
                        }
                    inner {
                        Image(uiImage: Pear.image)
                            .resizable()
                            .scaledToFit()
                            .textFlowsAround(outlineOf: Pear.image, outset: isCompact ? 8 : 14,
                                             minimumTextWidth: isCompact ? 50 : 84)
                            .movable($pear)
                            .accessibilityLabel("A pear")
                            .accessibilityIdentifier("pear")
                            // It leans over into the text beside it.
                            .padding(isAcross ? .trailing : .leading, isCompact ? -40 : -80)
                            .frame(minHeight: isAcross ? nil : 360)
                        TextFlowFrame()
                    }
                    .frame(maxWidth: isAcross ? .infinity : 240, maxHeight: .infinity)
                }
            }
            .onFlowChange { wordsOver = $0.oversetText?.string.split(whereSeparator: \.isWhitespace).count ?? 0 }
            Text(wordsOver == 0 ? "All the words fit." : "^[\(wordsOver) more word](inflect: true) than there’s room for.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("words-over")
        }
        .padding(isCompact ? 16 : 32)
        .background(Color(.systemBackground), ignoresSafeAreaEdges: .all)
        .toolbar {
            if !isCompact {
                ToolbarItem(placement: .principal) {
                    Picker("Columns", selection: $columns) {
                        ForEach(1..<4) { Text("^[\($0) Column](inflect: true)").tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .fixedSize()
                    .accessibilityIdentifier("columns")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Rearrange", systemImage: "rectangle.split.1x2") {
                        withAnimation(.smooth(duration: 0.8)) { (isStacked, pear, badge) = (!isStacked, Pose(), Pose()) }
                    }
                    .accessibilityIdentifier("rearrange")
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Put Everything Back", systemImage: "arrow.counterclockwise") {
                    withAnimation(.smooth(duration: 0.6)) { (pear, badge) = (Pose(), Pose()) }
                }
                .disabled(pear == Pose() && badge == Pose())
                .accessibilityIdentifier("put-back")
            }
        }
    }

    private var isCompact: Bool { sizeClass == .compact }

    /// Whether the pear and its frame are next to each other under the first frame, and not one above the other beside it.
    private var isAcross: Bool { isStacked || isCompact }

    private var outer: AnyLayout {
        isAcross ? AnyLayout(VStackLayout(spacing: 20)) : AnyLayout(HStackLayout(alignment: .top, spacing: 24))
    }

    private var inner: AnyLayout {
        isAcross ? AnyLayout(HStackLayout(alignment: .top, spacing: 20)) : AnyLayout(VStackLayout(spacing: 20))
    }

    /// The story, in a serif that follows the size people have chosen in Settings.
    private var story: AttributedString {
        let size = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(dynamicTypeSize))
        let font = UIFont.preferredFont(forTextStyle: isCompact ? .footnote : .body, compatibleWith: size)
        let style = NSMutableParagraphStyle()
        style.alignment = .justified
        style.paragraphSpacing = font.pointSize * 0.5
        style.lineSpacing = 1
        let serif = UIFont(descriptor: font.fontDescriptor.withDesign(.serif) ?? font.fontDescriptor, size: 0)
        return AttributedString(words, attributes: AttributeContainer([.font: serif, .paragraphStyle: style]))
    }

    /// What the story says. A phone has room for about half of it, and none for the buttons that some of it is about.
    private var words: String { Self.opening + (isCompact ? Self.outlines : Self.behavior + Self.outlines + Self.rest) }

    private static let opening = """
        Nothing on this page was put in its place by hand. There’s a stack with a frame for text in it, and next to that another \
        stack that holds a pear and a second frame. SwiftUI works out how big they all are, as it would for anything else, and \
        the story is poured through what’s left.

        """

    private static let behavior = """
        That means it behaves like the rest of an app. Turn the iPad around and the frames change shape, and the words move \
        along to suit. Make the type larger in Settings and it grows here as well. When the evening comes and the screen goes \
        dark, the ink turns white.

        """

    private static let outlines = """
        The pear is an ordinary image with ordinary gestures. The only unusual thing about it is one line of code, which says \
        that text should run around its outline. Wherever it goes, under a finger or in the middle of an animation, the outline \
        goes too, and the text is set again in the same pass as the layout. The words are never in one place and the picture in \
        another.
        It needn’t stay upright, either. Put two fingers on it and twist, or pull them apart, and the outline is turned and \
        stretched exactly as the picture is. Nor need it be one solid piece. Text runs just as happily around a handful of \
        cherries or a pair of spectacles, and into the holes if you let it.
        The badge works in the same way, except that its outline is a shape: a circle here, but it could be anything you can \
        draw with a path. Put it on top of the pear and the text keeps clear of both.
        """

    private static let rest = """

        Frames are filled in the order they’re written in, which is nearly always the order you want. When it isn’t, you number \
        them.
        Now try the buttons at the top. One lot changes the number of columns. The other turns the stacks on their sides, and \
        you can watch each line look for its new place on the way. It isn’t done with pictures: every line is set again for \
        every frame.
        Some of it you can’t see. The story is read out from beginning to end by VoiceOver, whatever you put in the middle of \
        it. Where people read from right to left the stacks run that way too, and so do the columns.
        When there’s more to say than there’s room for, the view that asked for the text is told, so it can offer another page \
        or make the type a little smaller. This one only counts the words left waiting. And when there’s room to spare, the \
        text stops where it stops, and nobody minds.
        """
}

private struct BadgeView: View {
    var body: some View {
        Circle()
            .fill(Color(.clay).gradient)
            .overlay {
                Text("Drag me")
                    .font(.system(.headline, design: .serif))
                    .minimumScaleFactor(0.5)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.white)
                    .padding(8)
            }
    }
}

/// What fingers have done to something.
private struct Pose: Equatable {
    var offset = CGSize.zero
    var angle = Angle.zero
    var scale: CGFloat = 1

    func followed(by next: Pose) -> Pose {
        Pose(offset: CGSize(width: offset.width + next.offset.width, height: offset.height + next.offset.height),
             angle: angle + next.angle, scale: min(max(scale * next.scale, 0.4), 2.5))
    }
}

private struct Movable: ViewModifier {
    @Binding var pose: Pose
    // What the fingers on it are doing now.
    @GestureState private var offset = CGSize.zero
    @GestureState private var angle = Angle.zero
    @GestureState private var scale: CGFloat = 1

    func body(content: Content) -> some View {
        let now = pose.followed(by: Pose(offset: offset, angle: angle, scale: scale))
        content
            .scaleEffect(now.scale)
            .rotationEffect(now.angle)
            .offset(now.offset)
            // One finger drags, and two turn and resize as well. These aren't put together to one gesture, because that only ends
            // when all of its parts have. Two fingers that pull a thing larger without turning it at all would be the last to
            // move it.
            .gesture(drag)
            .simultaneousGesture(turn)
            .simultaneousGesture(resize)
    }

    private var drag: some Gesture {
        DragGesture()
            .updating($offset) { value, offset, _ in offset = value.translation }
            .onEnded { pose = pose.followed(by: Pose(offset: $0.translation)) }
    }

    private var turn: some Gesture {
        RotateGesture(minimumAngleDelta: .zero)
            .updating($angle) { value, angle, _ in angle = value.rotation }
            .onEnded { pose = pose.followed(by: Pose(angle: $0.rotation)) }
    }

    private var resize: some Gesture {
        MagnifyGesture(minimumScaleDelta: 0)
            .updating($scale) { value, scale, _ in scale = value.magnification }
            .onEnded { pose = pose.followed(by: Pose(scale: $0.magnification)) }
    }
}

private extension View {
    /// Lets the view be dragged, turned and resized. What's applied to it before this goes with it.
    func movable(_ pose: Binding<Pose>) -> some View { modifier(Movable(pose: pose)) }
}
