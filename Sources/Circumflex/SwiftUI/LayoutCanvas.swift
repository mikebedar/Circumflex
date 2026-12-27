import SwiftUI

/// A page you can see, and rearrange with your fingers.
///
/// It's a ``LayoutCanvasView`` for SwiftUI. What people do to the page by touch goes out through the binding while they're
/// doing it, and whatever else changes the page comes in the same way:
///
///     LayoutCanvas(page: $page, selection: $selection, tool: tool)
///         .guides([.frames, .links])
///         .onFlowChange { isOverset = $0.stories.contains(where: \.isOverset) }
///         .padding(24)
///
/// It takes all the space it's offered and draws the page as large as fits, in the middle. Leave some padding around it, so
/// that the handles of an item at the edge of the page have somewhere to go. Undo and redo go through the undo manager in
/// the environment. Turn editing off with SwiftUI's own `disabled(_:)`.
///
/// Whatever comes in through the binding is taken for a change to the same page. When your app goes on to another page, give
/// the canvas another `id(_:)` at the same time, or undo puts things from the last page on the new one. If you animate that,
/// both canvases are there for a while, so bind each to its own page, `$pages[index]` for instance. With one binding for
/// whichever page it's the turn of, the canvas that's leaving shows the next page as well, and undo still works on it.
public struct LayoutCanvas: UIViewRepresentable {
    @Binding private var page: PageLayout
    private let selection: Binding<PageItem.ID?>?
    private let tool: LayoutCanvasView.Tool
    private var guides: LayoutCanvasView.Guides = []
    private var changes: Spring?
    private var onFlowChange: ((PageFlow) -> Void)?

    /// - Parameters:
    ///   - page: The page to show.
    ///   - selection: The item that's selected. Leave it out if you don't need to know, and the canvas looks after it.
    ///   - tool: What a touch on the page does.
    public init(page: Binding<PageLayout>, selection: Binding<PageItem.ID?>? = nil, tool: LayoutCanvasView.Tool = .items) {
        _page = page
        self.selection = selection
        self.tool = tool
    }

    /// Chooses the lines that are drawn over the page to show how it's put together. There are none unless you ask for them.
    public func guides(_ guides: LayoutCanvasView.Guides) -> LayoutCanvas {
        var canvas = self
        canvas.guides = guides
        return canvas
    }

    /// Has the text change little by little, as ``TextFlow/animatesChanges(_:)`` does in a flow: words that are new fade in, words
    /// that end up somewhere else travel there, and words that are gone fade out.
    ///
    /// - Parameter spring: What words travel by, or `nil` for text that changes at once. The longer it takes, the longer it takes
    ///   them to fade as well.
    public func animatesChanges(_ spring: Spring? = .smooth) -> LayoutCanvas {
        var canvas = self
        canvas.changes = spring
        return canvas
    }

    /// Calls `action` with where the text went: once to begin with, and then each time any of it goes somewhere else.
    ///
    /// It's never called in the middle of a view update, so it's safe to keep what it says in your view's state. By the time you
    /// hear of it your page may have changed again, so for text that doesn't fit, take ``StoryFlow/oversetText`` rather than
    /// a range of the page's own text.
    public func onFlowChange(_ action: @escaping (PageFlow) -> Void) -> LayoutCanvas {
        var canvas = self
        canvas.onFlowChange = action
        return canvas
    }

    public func makeCoordinator() -> Coordinator { Coordinator(self) }

    public func makeUIView(context: Context) -> LayoutCanvasView {
        let view = LayoutCanvasView(page: page), coordinator = context.coordinator
        // UIKit keeps the view for as long as there's a finger on it, even if SwiftUI has done with both of them.
        view.onPageChange = { [weak coordinator] in coordinator?.change(to: $0) }
        view.onSelectionChange = { [weak coordinator] in coordinator?.select($0) }
        view.onFlowChange = { [weak coordinator] in coordinator?.report($0) }
        coordinator.isUpdating = true
        coordinator.report(view.flow)
        return view
    }

    public func updateUIView(_ view: LayoutCanvasView, context: Context) {
        let coordinator = context.coordinator
        coordinator.isUpdating = true
        defer { coordinator.isUpdating = false }
        coordinator.take(self)

        // After a touch these are what the view has already, so nothing is set again.
        view.page = page
        if let selection { view.selection = selection.wrappedValue }
        if view.tool != tool { view.tool = tool }
        if view.guides != guides { view.guides = guides }
        view.animatesChanges = changes
        view.isEditable = context.environment.isEnabled
    }

    public func sizeThatFits(_ proposal: ProposedViewSize, uiView: LayoutCanvasView, context: Context) -> CGSize? {
        let size = uiView.intrinsicContentSize
        guard size != .zero else { return proposal.replacingUnspecifiedDimensions(by: .zero) }
        return switch (proposal.width, proposal.height) {
        case (nil, nil): size
        case (let width?, nil): CGSize(width: width, height: width * size.height / size.width)
        case (nil, let height?): CGSize(width: height * size.width / size.height, height: height)
        case (let width?, let height?): CGSize(width: width, height: height)
        }
    }

    /// Passes on to the app what happens on the canvas.
    @MainActor public final class Coordinator {
        /// The canvas as the app last described it.
        private var canvas: LayoutCanvas
        /// The page that the binding had then, or that it has had from the canvas since.
        private var known: PageLayout
        fileprivate var isUpdating = false
        /// What the app hasn't been told yet.
        private var changed: PageLayout?
        private var flow: PageFlow?
        private var reported: Whereabouts?

        fileprivate init(_ canvas: LayoutCanvas) {
            self.canvas = canvas
            known = canvas.page
        }

        fileprivate func take(_ canvas: LayoutCanvas) {
            let page = canvas.page
            if page != known { changed = nil }
            (self.canvas, known) = (canvas, page)
        }

        fileprivate func change(to page: PageLayout) {
            changed = page
            afterUpdate { [self] in
                guard let page = changed, isCurrent else { return }
                changed = nil
                canvas.page = page
                // The binding may not have taken it, or not as it was.
                known = canvas.page
            }
        }

        fileprivate func select(_ id: PageItem.ID?) {
            afterUpdate { [self] in if isCurrent { canvas.selection?.wrappedValue = id } }
        }

        fileprivate func report(_ flow: PageFlow) {
            self.flow = flow
            afterUpdate { [self] in
                guard let flow = self.flow, isCurrent, Whereabouts(flow: flow) != reported else { return }
                reported = Whereabouts(flow: flow)
                canvas.onFlowChange?(flow)
            }
        }

        /// What a touch does is passed on there and then. SwiftUI doesn't let state change while it's updating its views, so what
        /// an update has the canvas do is passed on once that's over, unless there's something newer by then.
        private func afterUpdate(_ action: @escaping @MainActor () -> Void) {
            if isUpdating { Task { action() } } else { action() }
        }

        /// Whether the app still has the page that this canvas shows. When it has gone on to another, a canvas can be on screen
        /// for a while longer, but what's done to it or undone there must no longer make a difference.
        private var isCurrent: Bool {
            let page = canvas.page
            // If the app makes its page anew each time, there may be something in it that's never equal, not even to itself.
            return page == known || page != canvas.page
        }
    }
}
