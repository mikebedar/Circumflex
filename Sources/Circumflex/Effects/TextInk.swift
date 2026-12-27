import SwiftUI

/// What there is to see of a column of text that has effects.
struct TextInk {
    let lines: [LineFlow]
    /// How the app draws words, and the words.
    var drawing: ((WordFlow, inout GraphicsContext) -> Void)?
    var words: [WordFlow] = []
    /// How words get to where they are now, and what remembers that.
    var motion: WordMotion?
    var memory: ColumnMemory?

    /// Whether the same lines look the same, now and until they're at rest. There's no telling what the app draws.
    func isSame(as ink: TextInk) -> Bool {
        guard drawing == nil, ink.drawing == nil, memory === ink.memory, let motion, let other = ink.motion else { return false }
        return motion.isSame(as: other)
    }
}

/// A column of text that has effects.
///
/// Drawing a long text takes a moment, too long to do it for every frame of an animation. So there's one canvas for the lines that
/// stay as they are, and another one, no larger than it has to be, for what's moving.
struct LivelyText: View {
    let ink: TextInk
    let size: CGSize
    /// How much room there is around it for what sticks out.
    let margin: CGFloat
    let traits: (UITraitCollection) -> UITraitCollection
    @Environment(\.textTime) private var given

    var body: some View {
        let ink = ink, motion = ink.motion, end = motion?.end ?? 0
        let column = CGRect(origin: .zero, size: size), isDrawnByApp = ink.drawing != nil
        let moving = (motion?.bounds ?? .null).union(isDrawnByApp ? column : .null)
        ZStack(alignment: .topLeading) {
            if !isDrawnByApp {
                canvas(over: column) { context in
                    ink.hasBeenSeen()
                    context.draw(motion?.resting ?? ink.lines)
                }
            }
            if !moving.isNull {
                TimelineView(Moments(end: Date(timeIntervalSinceReferenceDate: given == nil ? end : 0))) { timeline in
                    let time = given ?? timeline.date.timeIntervalSinceReferenceDate
                    canvas(over: moving) { context in
                        ink.hasBeenSeen()
                        if isDrawnByApp { ink.drawWords(in: context, at: time) } else { ink.drawMotion(in: context, at: time) }
                    }
                }
                .transition(.identity)
            }
        }
        // What's drawn moves by itself. If the app changes things in an animation, the canvases mustn't slide and fade as well.
        .transaction { $0.animation = nil }
    }

    /// A canvas for some part of the column. It's a whole number of points from where the one for all of it is, which is where that
    /// would be without effects as well, so letters look the same in all of them.
    private func canvas(over part: CGRect, _ draw: @escaping (GraphicsContext) -> Void) -> some View {
        let whole = part.origin == .zero ? part : part.integral, area = whole.insetBy(dx: -margin, dy: -margin), traits = traits
        return Canvas { context, _ in
            context.translateBy(x: -area.minX, y: -area.minY)
            traits(.current).performAsCurrent { draw(context) }
        }
        .frame(width: area.width, height: area.height)
        .offset(x: area.minX, y: area.minY)
    }
}

private extension TextInk {
    @MainActor func hasBeenSeen() { memory?.shown = motion }

    /// Has the app draw the words, wherever they are at the moment.
    func drawWords(in context: GraphicsContext, at time: TimeInterval) {
        guard let drawing else { return }
        let looks = motion?.looks(at: time) ?? [:]
        for word in words {
            var own = context
            guard let look = looks[word.range.location] else {
                drawing(word, &own)
                continue
            }
            own.opacity = look.opacity
            own.concatenate(look.transform)
            // The app can give it an opacity of its own.
            own.drawLayer { drawing(word, &$0) }
        }
    }

    /// Draws the lines that aren't at rest.
    func drawMotion(in context: GraphicsContext, at time: TimeInterval) {
        guard let motion else { return }
        guard time < motion.end else { return context.draw(motion.moving) }
        for piece in motion.pieces {
            let look = motion.look(of: piece, at: time)
            guard look.opacity > 0 else { continue }
            var own = context
            own.opacity = look.opacity
            own.concatenate(look.transform)
            piece.line.draw(piece.parts, in: &own)
        }
    }
}

private extension GraphicsContext {
    func draw(_ lines: [LineFlow]) {
        withCGContext { context in
            UIGraphicsPushContext(context)
            for line in lines { line.draw(in: context) }
            UIGraphicsPopContext()
        }
    }
}

/// Every moment until something has ended.
private struct Moments: TimelineSchedule {
    let end: Date

    func entries(from start: Date, mode: Mode) -> UnfoldSequence<Date, (Date?, Bool)> {
        sequence(first: start) { $0 < end ? $0.addingTimeInterval(1 / 60) : nil }
    }
}

extension EnvironmentValues {
    /// The time that words travel and fade by, if it isn't the time of day.
    @Entry var textTime: TimeInterval?
}
