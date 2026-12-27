import SwiftUI

extension AttributeScopes {
    /// What an `AttributedString` can say about the text of a story: SwiftUI's attributes and UIKit's, Markdown's emphasis,
    /// and how each paragraph wraps.
    ///
    ///     var text = AttributedString("A headline\nAnd what it's about.")
    ///     text.font = .body
    ///     text[text.range(of: "A headline")!].foregroundColor = .red
    ///     text[text.range(of: "A headline")!].textWrapping = .balanced
    ///
    /// Text is measured and drawn with UIKit's attributes, so SwiftUI's are turned into those. Where a piece of text has both,
    /// UIKit's counts. There are two things that SwiftUI doesn't tell:
    /// - The color of an underline or a strikethrough. Here it's always the color of the text.
    /// - Before iOS 26, what a font is. Text styles such as `.body` and `.title` are recognized there, plain, bold, italic or
    ///   both. Text in any other font looks as if it had none, so give it a `UIFont` instead.
    ///
    /// SwiftUI's `alignment` counts in paragraphs that have no paragraph style of UIKit's. Its `lineHeight` doesn't count at
    /// all: indents and the height of lines are up to paragraph styles.
    public struct CircumflexAttributes: AttributeScope {
        public let textWrapping: TextWrappingAttribute
        public let swiftUI: SwiftUIAttributes
        public let uiKit: UIKitAttributes
    }

    public var circumflex: CircumflexAttributes.Type { CircumflexAttributes.self }

    /// How a paragraph wraps, in place of the way the rest of its story does. Setting it on part of a paragraph sets it on
    /// all of it.
    public enum TextWrappingAttribute: CodableAttributedStringKey {
        public typealias Value = TextWrapping
        public static let name = NSAttributedString.Key.textWrapping.rawValue
        public static let runBoundaries: AttributedString.AttributeRunBoundaries? = .paragraph
    }

    /// What's left of ``CircumflexAttributes`` once SwiftUI's attributes have been turned into UIKit's.
    struct TextKitAttributes: AttributeScope {
        let textWrapping: TextWrappingAttribute
        let uiKit: UIKitAttributes
    }
}

extension AttributeDynamicLookup {
    public subscript<T: AttributedStringKey>(dynamicMember keyPath: KeyPath<AttributeScopes.CircumflexAttributes, T>) -> T {
        self[T.self]
    }
}

extension PageStory {
    /// A story whose text is an `AttributedString`. See ``Foundation/AttributeScopes/CircumflexAttributes`` for how to style it.
    ///
    /// SwiftUI's text styles have their standard sizes here, because a page looks the same whatever size people read at.
    public init(id: ID = UUID().uuidString, text: some AttributedStringProtocol, frames: [PageItem.ID],
                wrapping: TextWrapping = .standard, scaling: ClosedRange<CGFloat> = 1...1) {
        let text = NSAttributedString(circumflex: AttributedString(text, including: \.circumflex), defaults: TextDefaults(),
                                      color: UIColor.following)
        self.init(id: id, text: text, frames: frames, wrapping: wrapping, scaling: scaling)
    }

    /// A story with plain text, in the font and size that a `Text` has if you don't say anything about it.
    public init(id: ID = UUID().uuidString, text: String, frames: [PageItem.ID], wrapping: TextWrapping = .standard,
                scaling: ClosedRange<CGFloat> = 1...1) {
        self.init(id: id, text: AttributedString(text), frames: frames, wrapping: wrapping, scaling: scaling)
    }
}

extension NSAttributedString {
    /// An `AttributedString` with everything in ``Foundation/AttributeScopes/CircumflexAttributes`` put in UIKit's terms.
    convenience init(circumflex text: AttributedString, defaults: TextDefaults, color: (Color) -> UIColor) {
        var converted = text
        let plain = defaults.uiFont
        for run in text.runs {
            var style = AttributeContainer()
            style.uiKit.font = run.swiftUI.font.flatMap(defaults.resolve)
            style.uiKit.foregroundColor = run.swiftUI.foregroundColor.map(color)
            style.uiKit.backgroundColor = run.swiftUI.backgroundColor.map(color)
            style.uiKit.underlineStyle = run.swiftUI.underlineStyle.map { NSUnderlineStyle($0) }
            style.uiKit.strikethroughStyle = run.swiftUI.strikethroughStyle.map { NSUnderlineStyle($0) }
            style.uiKit.kern = run.swiftUI.kern
            style.uiKit.tracking = run.swiftUI.tracking
            style.uiKit.baselineOffset = run.swiftUI.baselineOffset
            let font = run.uiKit.font ?? style.uiKit.font ?? plain
            if #available(iOS 26, *), let alignment = run.swiftUI.alignment {
                let side: NSTextAlignment = alignment == .left ? .left : alignment == .right ? .right : .center
                style.merge(AttributeContainer([.paragraphStyle: defaults.paragraphStyle(for: font, side)]))
            }
            if let emphasis = run.inlinePresentationIntent {
                converted[run.range].uiKit.font = font.with(emphasis)
                if emphasis.contains(.strikethrough), style.uiKit.strikethroughStyle == nil {
                    style.uiKit.strikethroughStyle = .single
                }
            }
            converted[run.range].mergeAttributes(style, mergePolicy: .keepCurrent)
        }
        if let styled = try? NSAttributedString(converted, including: AttributeScopes.TextKitAttributes.self) {
            self.init(attributedString: styled)
        } else {
            self.init(string: String(text.characters))
        }
    }
}

/// How text looks where it doesn't say so itself, and what it takes to find the `UIFont` for a SwiftUI font.
///
/// A page looks the same to everyone. A ``TextFlow`` goes by its environment, as a `Text` does.
struct TextDefaults: Equatable {
    /// `nil` for TextKit's own.
    var font: Font?
    var alignment = NSTextAlignment.natural
    var lineSpacing: CGFloat = 0
    var typeSize = DynamicTypeSize.large
    var fontContext = EnvironmentValues().fontResolutionContext
    /// Two colors that between them show whether any others look different now: because it's dark, for more contrast, or in
    /// an app whose accent color has changed.
    var colors: [Color.Resolved] = []

    var uiFont: UIFont {
        guard let font else { return .ofTextWithoutOne }
        return resolve(font) ?? preferred(.body)
    }

    /// SwiftUI's line spacing takes in the space that the font itself asks for between lines. TextKit adds the two.
    func paragraphStyle(for font: UIFont, _ alignment: NSTextAlignment? = nil) -> NSParagraphStyle {
        let style = NSMutableParagraphStyle()
        style.alignment = alignment ?? self.alignment
        style.lineSpacing = max(0, lineSpacing - font.leading)
        return style
    }

    /// Before iOS 26 there's no way to ask what a font is, only whether it's the same as another.
    func resolve(_ font: Font) -> UIFont? {
        if #available(iOS 26, *) { return font.resolve(in: fontContext).ctFont as UIFont }
        return Self.textStyles[font].map { preferred($0.style).with($0.emphasis) }
    }

    private func preferred(_ style: UIFont.TextStyle) -> UIFont {
        let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(typeSize))
        return .preferredFont(forTextStyle: style, compatibleWith: traits)
    }

    private static let textStyles: [Font: (style: UIFont.TextStyle, emphasis: InlinePresentationIntent)] = {
        let styles: [(Font, UIFont.TextStyle)] = [
            (.largeTitle, .largeTitle), (.title, .title1), (.title2, .title2), (.title3, .title3), (.headline, .headline),
            (.subheadline, .subheadline), (.body, .body), (.callout, .callout), (.footnote, .footnote), (.caption, .caption1),
            (.caption2, .caption2),
        ]
        var all: [Font: (UIFont.TextStyle, InlinePresentationIntent)] = [:]
        for (font, style) in styles {
            all[font] = (style, [])
            all[font.bold()] = (style, .stronglyEmphasized)
            all[font.italic()] = (style, .emphasized)
            for both in [font.bold().italic(), font.italic().bold()] { all[both] = (style, [.stronglyEmphasized, .emphasized]) }
        }
        return all
    }()
}

extension TextDefaults {
    /// What a `Text` would go by in this environment. Which side is the leading one is up to the layout, whatever language the
    /// text is in.
    init(_ environment: EnvironmentValues) {
        let isMirrored = environment.layoutDirection == .rightToLeft
        let side: NSTextAlignment = switch environment.multilineTextAlignment {
        case .leading: isMirrored ? .right : .left
        case .center: .center
        case .trailing: isMirrored ? .left : .right
        }
        self.init(font: environment.font ?? .body, alignment: side, lineSpacing: environment.lineSpacing,
                  typeSize: environment.dynamicTypeSize, fontContext: environment.fontResolutionContext,
                  colors: [Color.secondary, .accentColor].map { $0.resolve(in: environment) })
    }
}

private extension UIColor {
    /// A color that's light or dark as its surroundings are.
    ///
    /// On iOS 18.0 `UIColor(_:)` gives nearly every color as it is in light surroundings and leaves it at that, so black text
    /// would stay black in the dark. That's no longer so on iOS 18.6.
    static func following(_ color: Color) -> UIColor {
        if #available(iOS 18.6, *) { return UIColor(color) }
        if color == .accentColor { return .tintColor }
        return UIColor { traits in
            var environment = EnvironmentValues()
            environment.colorScheme = traits.userInterfaceStyle == .dark ? .dark : .light
            return UIColor(cgColor: color.resolve(in: environment).cgColor)
        }
    }
}

private extension UIFont {
    /// The font with Markdown's emphasis added to what it has, as far as there's a font for that.
    func with(_ emphasis: InlinePresentationIntent) -> UIFont {
        let own = fontDescriptor.symbolicTraits, isCode = emphasis.contains(.code) && !own.contains(.traitMonoSpace)
        var font = isCode ? monospaced : self
        if own.contains(.traitBold) || emphasis.contains(.stronglyEmphasized) { font = font.with(.traitBold) }
        if own.contains(.traitItalic) || emphasis.contains(.emphasized) { font = font.with(.traitItalic) }
        return font
    }

    /// For one of the system's fonts it's another design of the same, with the same space between lines.
    private var monospaced: UIFont {
        fontDescriptor.withDesign(.monospaced).map { UIFont(descriptor: $0, size: pointSize) }
            ?? .monospacedSystemFont(ofSize: pointSize, weight: .regular)
    }

    private func with(_ trait: UIFontDescriptor.SymbolicTraits) -> UIFont {
        let own = fontDescriptor.symbolicTraits
        guard !own.contains(trait), let descriptor = fontDescriptor.withSymbolicTraits(own.union(trait)) else { return self }
        return UIFont(descriptor: descriptor, size: pointSize)
    }
}
