import SwiftUI
@testable import Circumflex

/// As wide as an app says, which can change in an animation.
struct Bar: Shape {
    var width: CGFloat
    var animatableData: CGFloat { get { width } set { width = newValue } }

    func path(in rect: CGRect) -> Path { Path(CGRect(x: 0, y: 0, width: width, height: rect.height)) }
}

/// Tells what a number is on every frame of an animation.
struct AnimatedNumber: View, Animatable {
    var number: CGFloat
    let action: (CGFloat) -> Void
    nonisolated var animatableData: CGFloat { get { number } set { number = newValue } }

    var body: some View { Color.clear.onChange(of: number, initial: true) { action(number) } }
}

/// How wide a ``Bar`` is, and what has been seen of it.
@Observable @MainActor final class Growth {
    var width: CGFloat = 60
    /// Where the text went and how wide the shape was, for every frame that has been drawn.
    @ObservationIgnored private(set) var frames: [(flow: StoryFlow, shown: CGFloat)] = []
    @ObservationIgnored var shown: CGFloat = 0 { didSet { note() } }
    @ObservationIgnored var flow: StoryFlow? { didSet { note() } }

    /// Both are told in the same update, but there's no saying which comes first.
    private func note() {
        DispatchQueue.main.async { if let flow = self.flow { self.frames.append((flow, self.shown)) } }
    }
}

/// Shapes that nobody would want.
enum Nonsense: String, CaseIterable, Shape {
    case empty, line, notANumber, infinite, enormous

    nonisolated func path(in rect: CGRect) -> Path {
        switch self {
        case .empty: Path()
        case .line: Path { $0.addLines([.zero, CGPoint(x: 100, y: 0)]) }
        case .notANumber: Path { $0.addLines([.zero, CGPoint(x: CGFloat.nan, y: 40), CGPoint(x: 100, y: 100)]) }
        case .infinite: Path(CGRect.infinite)
        case .enormous: Path(ellipseIn: CGRect(x: -1e12, y: -1e12, width: 2e12, height: 2e12))
        }
    }
}
