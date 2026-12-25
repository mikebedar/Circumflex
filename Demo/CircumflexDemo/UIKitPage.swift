import Circumflex
import SwiftUI
import UIKit

/// The canvas without any SwiftUI: a view controller with a `LayoutCanvasView`, some paper under it and a few controls.
final class PageViewController: UIViewController {
    private let canvas = LayoutCanvasView(page: NoticePage.layout)
    private let paper = UIView()
    private let status = UILabel()
    private let tools = UISegmentedControl(
        items: ["cursorarrow", "link", "personalhotspot.slash"].compactMap(UIImage.init(systemName:))
    )
    private lazy var undoButton = button("Undo", "arrow.uturn.backward") { [weak self] in self?.undoManager?.undo() }
    private lazy var redoButton = button("Redo", "arrow.uturn.forward") { [weak self] in self?.undoManager?.redo() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemGray5

        paper.backgroundColor = .white
        paper.layer.shadowOpacity = 0.2
        paper.layer.shadowRadius = 10
        paper.layer.shadowOffset = CGSize(width: 0, height: 3)

        canvas.guides = .overset
        canvas.onFlowChange = { [weak self] in self?.show($0) }
        show(canvas.flow)

        tools.selectedSegmentIndex = 0
        tools.accessibilityIdentifier = "tools"
        for (index, name) in ["Arrange", "Link", "Unlink"].enumerated() {
            tools.imageForSegment(at: index)?.accessibilityLabel = name
        }
        tools.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            canvas.tool = [.items, .link, .unlink][tools.selectedSegmentIndex]
        }, for: .valueChanged)

        status.font = .preferredFont(forTextStyle: .footnote)
        status.adjustsFontForContentSizeCategory = true
        status.textColor = .secondaryLabel
        status.numberOfLines = 2
        status.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        status.setContentHuggingPriority(.fittingSizeLevel, for: .horizontal)
        status.accessibilityIdentifier = "status"

        let bar = UIStackView(arrangedSubviews: [tools, status, undoButton, redoButton])
        bar.spacing = 12
        bar.alignment = .center
        for view in [paper, canvas, bar] {
            view.translatesAutoresizingMaskIntoConstraints = false
            self.view.addSubview(view)
        }
        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            canvas.topAnchor.constraint(equalTo: safe.topAnchor, constant: 24),
            canvas.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 24),
            canvas.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -24),
            canvas.bottomAnchor.constraint(equalTo: bar.topAnchor, constant: -16),
            bar.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 24),
            bar.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -24),
            bar.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -12),
            paper.centerXAnchor.constraint(equalTo: canvas.centerXAnchor),
            paper.centerYAnchor.constraint(equalTo: canvas.centerYAnchor),
            paper.widthAnchor.constraint(lessThanOrEqualTo: canvas.widthAnchor),
            paper.heightAnchor.constraint(lessThanOrEqualTo: canvas.heightAnchor),
            paper.widthAnchor.constraint(equalTo: paper.heightAnchor,
                                         multiplier: canvas.page.size.width / canvas.page.size.height),
            paper.widthAnchor.constraint(equalTo: canvas.widthAnchor).with(.defaultHigh),
            paper.heightAnchor.constraint(equalTo: canvas.heightAnchor).with(.defaultHigh),
        ])

        for name in [Notification.Name.NSUndoManagerDidCloseUndoGroup, .NSUndoManagerDidUndoChange, .NSUndoManagerDidRedoChange] {
            NotificationCenter.default.addObserver(self, selector: #selector(updateUndo), name: name, object: nil)
        }
        updateUndo()
    }

    @objc private func updateUndo() {
        undoButton.isEnabled = undoManager?.canUndo ?? false
        redoButton.isEnabled = undoManager?.canRedo ?? false
    }

    private func show(_ flow: PageFlow) {
        let isOverset = flow.stories.contains(where: \.isOverset)
        status.text = isOverset ? "Some of the text doesn’t fit" : "All of the text fits"
    }

    private func button(_ title: String, _ symbol: String, action: @escaping () -> Void) -> UIButton {
        let action = UIAction(image: UIImage(systemName: symbol)) { _ in action() }
        let button = UIButton(configuration: .plain(), primaryAction: action)
        button.accessibilityLabel = title
        button.accessibilityIdentifier = title.lowercased()
        return button
    }
}

private extension NSLayoutConstraint {
    func with(_ priority: UILayoutPriority) -> NSLayoutConstraint {
        self.priority = priority
        return self
    }
}

/// Puts the view controller in the list with the other pages.
struct UIKitPage: View {
    var body: some View {
        Controller()
            .ignoresSafeArea()
    }

    private struct Controller: UIViewControllerRepresentable {
        func makeUIViewController(context: Context) -> PageViewController { PageViewController() }
        func updateUIViewController(_ controller: PageViewController, context: Context) {}
    }
}
