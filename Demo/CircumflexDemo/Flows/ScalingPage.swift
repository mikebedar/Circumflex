import Circumflex
import SwiftUI

/// A sonnet by Elizabeth Barrett Browning in a heart that's always full, however many of the ways to love are counted. The type is
/// as large as it can be, and the words travel to where they are then.
struct ScalingPage: View {
    @State private var ways = 3
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    var body: some View {
        let layout = verticalSizeClass == .compact ? AnyLayout(HStackLayout(spacing: 48)) : AnyLayout(VStackLayout(spacing: 28))
        layout {
            TextFlow(sonnet) {
                TextFlowFrame(shape: Heart().inset(by: isSmall ? 10 : 22))
            }
            .scalesText(0.2...4)
            .animatesChanges(.smooth(duration: 0.9))
            .background { Heart().fill(Color(.clay).gradient) }
            .aspectRatio(1.08, contentMode: .fit)
            .accessibilityIdentifier("heart")

            VStack(spacing: 28) {
                Stepper(value: $ways, in: 0...Self.ways.count) {
                    Text(ways == 0 ? "How many ways?" : "^[\(ways) way](inflect: true)")
                        .font(.custom("Baskerville-Italic", size: 24, relativeTo: .title2))
                        .contentTransition(.numericText(value: Double(ways)))
                }
                .fixedSize()
                .accessibilityIdentifier("ways")
                Text("Elizabeth Barrett Browning, Sonnets from the Portuguese, 1850")
                    .font(.custom("Baskerville-Italic", size: 13, relativeTo: .footnote))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(isSmall ? 16 : 48)
        .background(Color(.systemBackground), ignoresSafeAreaEdges: .all)
    }

    private var isSmall: Bool { sizeClass == .compact || verticalSizeClass == .compact }

    /// The question, and as many of the answers as are counted.
    private var sonnet: AttributedString {
        let style = NSMutableParagraphStyle()
        style.alignment = .center
        style.lineHeightMultiple = 0.86
        // A line doesn't start with a dash.
        let text = ([Self.question] + Self.ways.prefix(ways)).joined(separator: " ").uppercased()
            .replacingOccurrences(of: "—", with: "\u{2060}—")
        return AttributedString(text, attributes: AttributeContainer([
            .font: Typeface.label(40), .foregroundColor: UIColor(red: 1, green: 0.95, blue: 0.90, alpha: 1), .paragraphStyle: style,
        ]))
    }

    private static let question = "How do I love thee? Let me count the ways."
    private static let ways = """
        I love thee to the depth and breadth and height my soul can reach, when feeling out of sight for the ends of Being and \
        ideal Grace.
        I love thee to the level of everyday’s most quiet need, by sun and candlelight.
        I love thee freely, as men strive for Right;
        I love thee purely, as they turn from Praise.
        I love thee with the passion put to use in my old griefs, and with my childhood’s faith.
        I love thee with a love I seemed to lose with my lost saints,—
        I love thee with the breath, smiles, tears, of all my life!—
        and, if God choose, I shall but love thee better after death.
        """.split(separator: "\n").map(String.init)
}

/// A heart that fills its box.
nonisolated private struct Heart: InsettableShape {
    var inset: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * rect.width, y: rect.minY + y * rect.height) }
        var path = Path()
        path.move(to: p(0.5, 1))
        path.addCurve(to: p(0, 0.31), control1: p(0.38, 0.86), control2: p(0, 0.62))
        path.addCurve(to: p(0.27, 0), control1: p(0, 0.12), control2: p(0.12, 0))
        path.addCurve(to: p(0.5, 0.18), control1: p(0.38, 0), control2: p(0.46, 0.07))
        path.addCurve(to: p(0.73, 0), control1: p(0.54, 0.07), control2: p(0.62, 0))
        path.addCurve(to: p(1, 0.31), control1: p(0.88, 0), control2: p(1, 0.12))
        path.addCurve(to: p(0.5, 1), control1: p(1, 0.62), control2: p(0.62, 0.86))
        path.closeSubpath()
        return inset == 0 ? path : path.subtracting(path.strokedPath(StrokeStyle(lineWidth: 2 * inset, lineJoin: .round)))
    }

    func inset(by amount: CGFloat) -> Heart { Heart(inset: inset + amount) }
}
