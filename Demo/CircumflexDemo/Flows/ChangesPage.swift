import Circumflex
import SwiftUI

/// The first official message that crossed the Atlantic by wire, coming in a word at a time. New words fade in, and those before
/// them stay where they are. Drag the piece of cable, or choose another number of columns, and words travel to their new places.
/// The type only gets smaller if there's no room for the whole message.
struct ChangesPage: View {
    @State private var words = 0
    /// How many times it's been sent.
    @State private var times = 1
    @State private var columns = 1
    @State private var place = CGSize.zero
    @GestureState private var drag = CGSize.zero
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Valentia to Trinity Bay, August 16, 1858")
                .font(.custom("GillSans-SemiBold", size: 12, relativeTo: .footnote))
                .foregroundStyle(Color(.clay))
                .accessibilityAddTraits(.isHeader)
            TextFlow(message, wrapping: TextWrapping(hangsPunctuation: true)) {
                TextFlowFrame(columns: columns, gutter: isCompact ? 20 : 36)
                Image(uiImage: Cable.image)
                    .resizable()
                    .scaledToFit()
                    .frame(width: isCompact ? 104 : 190)
                    .textFlowsAround(Circle(), outset: isCompact ? 10 : 18, minimumTextWidth: isCompact ? 90 : 150)
                    .offset(x: place.width + drag.width, y: place.height + drag.height)
                    .gesture(DragGesture().updating($drag) { value, drag, _ in drag = value.translation }.onEnded {
                        place.width += $0.translation.width
                        place.height += $0.translation.height
                    })
                    .accessibilityLabel(Cable.image.accessibilityLabel ?? "")
                    .accessibilityIdentifier("cable")
            }
            .animatesChanges()
            .scalesText(0.3...1)
            Text("The Queen’s message to the President took sixteen hours to get across. Here it takes half a minute.")
                .font(.custom("Baskerville-Italic", size: 15, relativeTo: .footnote))
                .foregroundStyle(.secondary)
        }
        .padding(isCompact ? 20 : 56)
        .background(Color(.systemBackground), ignoresSafeAreaEdges: .all)
        .task(id: times) {
            words = 0
            while words < Self.message.count {
                if LaunchOptions.animates { try? await Task.sleep(for: .milliseconds(.random(in: 80...520))) }
                guard !Task.isCancelled else { return }
                words += 1
            }
        }
        .toolbar {
            ToolbarItem(placement: .principal) {
                Picker("Columns", selection: $columns) {
                    ForEach(1..<(isCompact ? 3 : 4), id: \.self) { Text("^[\($0) Column](inflect: true)").tag($0) }
                }
                .pickerStyle(.segmented)
                .fixedSize()
                .accessibilityIdentifier("columns")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Send Again", systemImage: "arrow.counterclockwise") { times += 1 }
                    .accessibilityIdentifier("send-again")
            }
        }
    }

    private var isCompact: Bool { sizeClass == .compact }

    /// As much of the message as there is so far, in type that follows the size people have chosen in Settings.
    private var message: AttributedString {
        let size = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(dynamicTypeSize))
        let font = UIFontMetrics(forTextStyle: .title1).scaledFont(for: Typeface.serif(isCompact ? 22 : 34), compatibleWith: size)
        let style = NSMutableParagraphStyle()
        style.lineSpacing = font.pointSize * 0.12
        style.paragraphSpacing = font.pointSize * 0.5
        let look = AttributeContainer([.font: font, .paragraphStyle: style])
        return AttributedString(Self.message.prefix(words).joined(), attributes: look)
    }

    /// Its words, each with the space or the new line after it. They're those on the tape that the Royal Collection has.
    private static let message = """
        The Queen desires to congratulate the President upon the successful completion of this great international work, in which \
        the Queen has taken the deepest interest.
        The Queen is convinced that the President will join her in fervently hoping that the electric cable, which now connects \
        Great Britain with the United States, will prove an additional link between the nations, whose friendship is founded \
        upon their common interest and reciprocal esteem.
        The Queen has much pleasure in thus communicating with the President, and renewing to him her wishes for the prosperity \
        of the United States.
        """.split(after: \.isWhitespace)
}

private extension String {
    /// The parts that end with a character like this.
    func split(after isEnd: (Character) -> Bool) -> [Substring] {
        var parts: [Substring] = [], rest = self[...]
        while let end = rest.firstIndex(where: isEnd) {
            parts.append(rest[...end])
            rest = rest[index(after: end)...]
        }
        return rest.isEmpty ? parts : parts + [rest]
    }
}
