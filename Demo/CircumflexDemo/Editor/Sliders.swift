import Circumflex
import SwiftUI

/// A number with a slider to change it.
struct LabeledSlider: View {
    private let title: String
    @Binding private var value: CGFloat
    private let range: ClosedRange<CGFloat>
    private let step: CGFloat
    private let note: String?
    private let onEditingChanged: (Bool) -> Void

    /// - Parameter note: What to show for the value, if it isn't so many points.
    init(_ title: String, value: Binding<CGFloat>, in range: ClosedRange<CGFloat>, step: CGFloat = 1, note: String? = nil,
         onEditingChanged: @escaping (Bool) -> Void) {
        self.title = title
        _value = value
        self.range = range
        self.step = step
        self.note = note
        self.onEditingChanged = onEditingChanged
    }

    var body: some View {
        VStack(spacing: 2) {
            LabeledContent(title) { Text(note ?? "\(number) pt").monospacedDigit() }
                .accessibilityHidden(true)
            // Rounded here and not by the slider, which would draw a mark for every step.
            Slider(value: Binding { value } set: { value = ($0 / step).rounded() * step }, in: range) {
                Text(title)
            } onEditingChanged: {
                onEditingChanged($0)
            }
            .accessibilityValue(note ?? "\(number) points")
            .accessibilityIdentifier(title.lowercased())
        }
    }

    private var number: String { Double(value).formatted(.number.precision(.fractionLength(0...1))) }
}

/// A distance for all four edges at once, or for each on its own.
struct EdgeSliders: View {
    private let title: String
    @Binding private var edges: Edges
    private let range: ClosedRange<CGFloat>
    private let onEditingChanged: (Bool) -> Void
    @State private var showsEach = false

    init(_ title: String, edges: Binding<Edges>, in range: ClosedRange<CGFloat>, onEditingChanged: @escaping (Bool) -> Void) {
        self.title = title
        _edges = edges
        self.range = range
        self.onEditingChanged = onEditingChanged
    }

    var body: some View {
        LabeledSlider(title, value: $edges.all, in: range, note: edges.isUniform ? nil : "Varies",
                      onEditingChanged: onEditingChanged)
        DisclosureGroup(isExpanded: $showsEach) {
            LabeledSlider("Top", value: $edges.top, in: range, onEditingChanged: onEditingChanged)
            LabeledSlider("Left", value: $edges.left, in: range, onEditingChanged: onEditingChanged)
            LabeledSlider("Bottom", value: $edges.bottom, in: range, onEditingChanged: onEditingChanged)
            LabeledSlider("Right", value: $edges.right, in: range, onEditingChanged: onEditingChanged)
        } label: {
            Text("Each edge").accessibilityIdentifier("each-edge")
        }
    }
}

private extension Edges {
    /// The widest of them. Setting it sets them all.
    var all: CGFloat {
        get { max(top, left, bottom, right) }
        set { self = Edges(newValue) }
    }
}
