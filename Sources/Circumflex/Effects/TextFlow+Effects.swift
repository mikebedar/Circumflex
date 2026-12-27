import SwiftUI

extension TextFlow {
    /// Has the text change little by little: words that are new fade in, words that end up somewhere else travel there, and words
    /// that are gone fade out.
    ///
    ///     TextFlow(answer) { TextFlowFrame() }
    ///         .animatesChanges()
    ///
    /// It's for text that comes a few words at a time, for a layout that changes, and for anything else that has lines break in
    /// other places. The text itself is where it belongs at once, so nothing waits for this.
    ///
    /// Lines keep up with what pushes them, and with a frame that gets another size, for as long as the same words are on them.
    /// Words travel within their column: those that end up in another one fade out here and fade in there. Where the frames
    /// themselves are is up to your layout, as with any view, so if they should move as well, change it in an animation.
    ///
    /// For people who have Reduce Motion turned on, nothing travels, and words fade in where they belong.
    ///
    /// - Parameter spring: What words travel by, or `nil` for text that changes at once. The longer it takes, the longer it takes
    ///   them to fade as well.
    public func animatesChanges(_ spring: Spring? = .smooth) -> TextFlow { with(\.changes, spring) }

    /// Has the type be as large as it can be with all of the text there, so that it fills its frames.
    ///
    ///     TextFlow(recap) { TextFlowFrame(shape: Circle()) }
    ///         .scalesText(0.5...3)
    ///
    /// Everything about the text keeps its proportions. A headline stays as much larger than the rest as it is, and the space
    /// between lines, indents, tab stops and pictures in the text get larger and smaller with the letters.
    ///
    /// Every word moves when the size changes. So while the text is being written, a few words at a time, its size stays the
    /// same until something doesn't fit any more, and then it gets as much as an eighth smaller than it would have to. It's
    /// fitted exactly again when more of the text changes, or when the frames get a good deal larger or smaller.
    ///
    /// Frames that are as tall as their text, as they are in a `ScrollView`, always have room for all of it. There it's as large as
    /// it's written. Give the frame a height, or an aspect ratio, to have the text fill it.
    ///
    /// - Parameter scaling: How much smaller and how much larger than it's written the text can be. What doesn't fit even in the
    ///   smallest type is left over.
    public func scalesText(_ scaling: ClosedRange<CGFloat>) -> TextFlow { with(\.scaling, scaling) }

    /// Has your app draw the words: one after another, each in a context of its own.
    ///
    ///     TextFlow(story) { TextFlowFrame() }
    ///         .drawsWords { word, context in
    ///             context.opacity = word.index < spoken ? 1 : 0.3
    ///             word.draw(in: &context)
    ///         }
    ///
    /// The text is laid out as if you hadn't, so it stays where it is whatever you draw. What you don't draw isn't there to see,
    /// but VoiceOver still reads it. Your drawing isn't cut off at the edges of a word or a frame, except when it's further
    /// outside than a line is tall.
    ///
    /// Together with ``animatesChanges(_:)``, you're handed each word where it is on its way, in a context as faint as the word is.
    /// Words that are gone aren't in the text any more, so they aren't handed to you, and vanish at once.
    ///
    /// - Parameter draw: Draws a word. It's called for every word again whenever the view is updated, so for something that goes on
    ///   and on, put the flow into a `TimelineView`.
    public func drawsWords(_ draw: @escaping (WordFlow, inout GraphicsContext) -> Void) -> TextFlow { with(\.drawing, draw) }

    private func with<Value>(_ effect: WritableKeyPath<TextEffects, Value>, _ value: Value) -> TextFlow {
        var flow = self
        flow.effects[keyPath: effect] = value
        return flow
    }
}

/// What a flow does besides showing its text: nothing, unless the app asks for it.
struct TextEffects {
    /// How large the text can be. That's a matter of its layout, and it's drawn like any other.
    var scaling: ClosedRange<CGFloat> = 1...1
    var changes: Spring?
    var drawing: ((WordFlow, inout GraphicsContext) -> Void)?
}

/// What a flow with effects remembers of its text.
@MainActor final class EffectMemory {
    private let finder = WordFinder()
    private var columns: [PageItem.ID: ColumnMemory] = [:]

    /// How each column is drawn, now that its text has been set.
    ///
    /// - Parameters:
    ///   - text: The text as the app has it.
    ///   - style: How it changes, or `nil` if it does that at once.
    ///   - drawing: How the app draws words, if it does.
    func inks(for columns: [(item: PageItem, text: FrameFlow)], of text: NSAttributedString, at time: TimeInterval,
              _ style: WordMotion.Style?, _ drawing: ((WordFlow, inout GraphicsContext) -> Void)?) -> [TextInk] {
        let before = self.columns
        self.columns = [:]
        var next = 0
        let inks = columns.map { item, column in
            var ink = TextInk(lines: column.lines)
            if let drawing {
                (ink.drawing, ink.words) = (drawing, finder.words(on: column.lines, from: next))
                next = ink.words.last.map { $0.index + 1 } ?? next
            }
            if let style {
                // What's in a column that wasn't there is new, unless there hasn't been anything to see of the text at all.
                let isKnown = before.values.contains { $0.shown != nil }
                let memory = before[item.id] ?? ColumnMemory(isKnown ? WordMotion([], of: text, style) : nil)
                self.columns[item.id] = memory
                (ink.memory, ink.motion) = (memory, memory.follow(column.lines, of: text, at: time, style, finder))
            }
            return ink
        }
        finder.forgetUnused()
        return inks
    }
}

/// What there has been to see of a column of text.
@MainActor final class ColumnMemory {
    /// How it was when it was last drawn. What nobody has seen doesn't count, like the steps it takes to find out how tall a
    /// frame is.
    var shown: WordMotion?
    private var motion: WordMotion?

    init(_ shown: WordMotion?) { self.shown = shown }

    /// How its words get to where they are now.
    func follow(_ lines: [LineFlow], of text: NSAttributedString, at time: TimeInterval, _ style: WordMotion.Style,
                _ finder: WordFinder) -> WordMotion {
        if let motion, motion.shows(lines, of: text, style) { return motion }
        let next = shown?.changed(to: lines, of: text, at: time, style, finder) ?? WordMotion(lines, of: text, style)
        motion = next
        return next
    }
}
