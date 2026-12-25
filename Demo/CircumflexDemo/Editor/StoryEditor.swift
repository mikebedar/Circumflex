import Circumflex
import SwiftUI

/// The text of a story to read and type, in one size and with nothing around it, while the page beside it keeps up.
struct StoryEditor: View {
    let document: PageDocument
    let story: PageStory.ID
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    var body: some View {
        // On a phone that's on its side there's no height to spare for the bar.
        let isFlat = verticalSizeClass == .compact
        let layout = isFlat ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 0))
        layout {
            StoryTextView(text: document.page[story: story].text.string) { range, string in
                document.edited[story: story].replaceCharacters(in: range, with: string, style: Self.style)
            } onEditingChanged: {
                document.changeContinuously($0)
            }
            HStack {
                FitLabel(oversetWords: document.oversetWords[story]).font(.callout)
                Spacer(minLength: 20)
                Button("Done") { document.isEditingText = false }
                    .bold()
                    .accessibilityIdentifier("story-done")
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(.regularMaterial, in: .capsule)
            .padding(12)
            .fixedSize(horizontal: isFlat, vertical: false)
        }
    }

    /// How the page's text looks when it's all been deleted and there's nothing to go by.
    private static let style = NSAttributedString.body(" ").attributes(at: 0, effectiveRange: nil)
}

/// Says whether all of a story fits in its frames.
struct FitLabel: View {
    let oversetWords: Int?

    var body: some View {
        if let oversetWords {
            Label("^[\(oversetWords) word](inflect: true) over", systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(.red)
        } else {
            Label("All of it fits", systemImage: "checkmark.circle").foregroundStyle(.secondary)
        }
    }
}

/// A text view that says exactly what was typed over what, so that the rest of the text can keep its style.
private struct StoryTextView: UIViewRepresentable {
    let text: String
    let onEdit: (NSRange, String) -> Void
    let onEditingChanged: (Bool) -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> UITextView {
        let view = UITextView()
        view.adjustsFontForContentSizeCategory = true
        view.backgroundColor = .clear
        view.textContainerInset = UIEdgeInsets(top: 12, left: 12, bottom: 12, right: 12)
        view.alwaysBounceVertical = true
        view.keyboardDismissMode = .interactive
        view.accessibilityIdentifier = "story-text"
        view.accessibilityLabel = "Text of the story"
        show(text, in: view)
        view.delegate = context.coordinator
        view.textStorage.delegate = context.coordinator
        return view
    }

    func updateUIView(_ view: UITextView, context: Context) {
        context.coordinator.onEdit = onEdit
        context.coordinator.onEditingChanged = onEditingChanged
        // The text only differs when something else changed it, such as undo.
        guard view.text != text else { return }
        context.coordinator.isUpdating = true
        show(text, in: view)
        context.coordinator.isUpdating = false
    }

    /// Paragraphs have a little space between them here, whatever they have on the page.
    private func show(_ text: String, in view: UITextView) {
        let style = NSMutableParagraphStyle()
        style.paragraphSpacing = 10
        let attributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.preferredFont(forTextStyle: .body), .foregroundColor: UIColor.label, .paragraphStyle: style,
        ]
        view.attributedText = NSAttributedString(string: text, attributes: attributes)
        view.typingAttributes = attributes
    }

    final class Coordinator: NSObject, UITextViewDelegate, NSTextStorageDelegate {
        var onEdit: ((NSRange, String) -> Void)?
        var onEditingChanged: ((Bool) -> Void)?
        var isUpdating = false

        func textStorage(_ storage: NSTextStorage, didProcessEditing actions: NSTextStorage.EditActions, range: NSRange,
                         changeInLength change: Int) {
            guard !isUpdating, actions.contains(.editedCharacters) else { return }
            let typed = (storage.string as NSString).substring(with: range)
            onEdit?(NSRange(location: range.location, length: range.length - change), typed)
        }

        func textViewDidBeginEditing(_ view: UITextView) { onEditingChanged?(true) }
        func textViewDidEndEditing(_ view: UITextView) { onEditingChanged?(false) }
    }
}
