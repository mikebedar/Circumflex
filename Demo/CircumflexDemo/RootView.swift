import Circumflex
import SwiftUI

/// The list of pages, the one that's open, and the inspector for what's on it.
struct RootView: View {
    @State private var page: DemoPage? = LaunchOptions.page
    @State private var documents = PageDocuments()
    @State private var visibility = NavigationSplitViewVisibility.detailOnly
    @State private var compactColumn = NavigationSplitViewColumn.detail
    /// It's opened by the button for it, and not by the app the first time it starts. iPadOS 26.5 and 27 don't always tell the
    /// page how much room it takes then, and it covers that button. If it's left open, they open it again the next time, and
    /// that works.
    @State private var showsInspector = false
    /// How high the inspector is when it's a sheet.
    @State private var sheetHeight: CGFloat = 0
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        NavigationSplitView(columnVisibility: $visibility, preferredCompactColumn: $compactColumn) {
            List(selection: $page) {
                Section("Gallery") { ForEach(DemoPage.gallery, content: row) }
                Section("LayoutCanvas") { ForEach(DemoPage.canvasPages, content: row) }
                Section("TextFlow") { ForEach(DemoPage.flows, content: row) }
                Section("UIKit") { row(.uiKit) }
            }
            .navigationTitle("Circumflex")
        } detail: {
            Group {
                switch page {
                case .swiftUI: SwiftUIPage()
                case .changes: ChangesPage()
                case .scaling: ScalingPage()
                case .words: WordsPage()
                case .uiKit: UIKitPage()
                case let page?:
                    PageEditor(document: documents[page], showsInspector: $showsInspector,
                               sheetHeight: hasSheet ? sheetHeight : 0)
                        .id(page)
                case nil: ContentUnavailableView("Choose a Page", systemImage: "doc.richtext")
                }
            }
            // One for all of the pages. If each brought its own, a small window on an iPad would lose it on the way to the
            // next page.
            .navigationTitle(page?.title ?? "")
            .navigationBarTitleDisplayMode(.inline)
        }
        .navigationSplitViewStyle(.prominentDetail)
        // Attached to the page that it belongs to, it leaves no way to open the list of pages on iPadOS 26.5.
        .inspector(isPresented: inspectorIsPresented) {
            // The sizes go on something that's there without a page as well. Otherwise a sheet that comes up along with a page
            // knows of none, and covers it.
            ZStack { if let document { Inspector(document: document).id(page) } }
                .inspectorColumnWidth(min: 280, ideal: 320, max: 400)
                .onGeometryChange(for: CGFloat.self) { $0.size.height + $0.safeAreaInsets.bottom } action: { sheetHeight = $0 }
                .presentationDetents([.fraction(0.38), .large])
                .presentationBackgroundInteraction(.enabled)
                // Reaching for a setting further down doesn't pull the sheet up over the page.
                .presentationContentInteraction(.scrolls)
                // Otherwise it fills the screen of a phone that's on its side, with no way to close it.
                .presentationCompactAdaptation(.sheet)
        }
        // The list lies over the page, so it makes way as soon as one is chosen.
        .onChange(of: page) { withAnimation { visibility = .detailOnly } }
    }

    /// What's being worked on, if the page is one on a canvas.
    private var document: PageDocument? {
        switch page {
        case .swiftUI, .changes, .scaling, .words, .uiKit, nil: nil
        case let page?: documents[page]
        }
    }

    /// On a phone the inspector makes way for a story's text. As a sheet it would grow to its full height along with the
    /// keyboard, and hide what the typing does to the page.
    private var inspectorIsPresented: Binding<Bool> {
        let makesWay = document.map { sizeClass == .compact && $0.isEditingText } ?? true
        return Binding { showsInspector && !makesWay } set: { if !makesWay { showsInspector = $0 } }
    }

    private var hasSheet: Bool { sizeClass == .compact && inspectorIsPresented.wrappedValue }

    private func row(_ page: DemoPage) -> some View {
        NavigationLink(value: page) {
            Label {
                VStack(alignment: .leading, spacing: 2) {
                    Text(page.title)
                    Text(page.summary).font(.caption).foregroundStyle(.secondary)
                }
            } icon: {
                Image(systemName: page.symbol)
            }
        }
        .accessibilityIdentifier("page-\(page.rawValue)")
    }
}

/// The pages that have been opened. They keep what was done to them for as long as the app is running.
private final class PageDocuments {
    private var opened: [DemoPage: PageDocument] = [:]

    subscript(page: DemoPage) -> PageDocument {
        if let document = opened[page] { return document }
        let document = PageDocument(page.layout ?? PageLayout(size: .zero), guides: page.guides, paper: page.paper,
                                    motion: page.motion, animatesChanges: page.animatesChanges)
        opened[page] = document
        return document
    }
}
