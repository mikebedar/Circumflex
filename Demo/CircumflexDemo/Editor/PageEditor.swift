import Combine
import Circumflex
import SwiftUI

/// A page on a pasteboard, with the tools to work on it.
struct PageEditor: View {
    @Bindable var document: PageDocument
    @Binding var showsInspector: Bool
    /// How much of the window the inspector covers from below. It's a sheet on a phone.
    let sheetHeight: CGFloat
    @State private var canUndo = false
    @State private var canRedo = false
    @State private var isChoosingPicture = false
    @Environment(\.undoManager) private var undoManager
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var isReadAloud

    var body: some View {
        PageOnPaper(document: document)
            .dropsPictures(on: document)
            .choosesPicture(isPresented: $isChoosingPicture, for: document)
            .padding(isCompact ? 16 : 28)
            .overlay(alignment: .bottom) { ToolHint(document: document) }
            // The page moves out of the sheet's way.
            .padding(.bottom, sheetHeight)
            .safeAreaInset(edge: .bottom) { storyPanel }
            .animation(.smooth, value: sheetHeight)
            .background {
                Color(.systemGray5)
                    .ignoresSafeArea()
                    // As on an empty part of the page.
                    .onTapGesture { if document.tool == .items { document.selection = nil } }
            }
            // A page that's opened after someone has typed on another one can be told of a keyboard that isn't there any more.
            .ignoresSafeArea(sheetHeight > 0 ? .all : document.isEditingText ? [] : .keyboard, edges: .bottom)
            .toolbar { isCompact ? nil : regularTools }
            .toolbar { isCompact ? compactTools : nil }
            .onChange(of: document.selection) { _, selection in
                document.isEditingText = false
                // What's been taken hold of stays in the hand.
                if selection != nil { document.isMoving = false }
            }
            .onAppear { document.isMoving = document.motion != nil && LaunchOptions.animates && !reduceMotion && !isReadAloud }
            .onDisappear { document.isMoving = false }
            .task(id: document.isMoving) { await document.keepMoving() }
            .onChange(of: undoManager, initial: true) { document.undoManager = undoManager }
            .onReceive(undoChanges) { _ in
                canUndo = undoManager?.canUndo ?? false
                canRedo = undoManager?.canRedo ?? false
            }
            // What's undone on another page would be undone out of sight. The canvas takes its own steps with it.
            .onDisappear { undoManager?.removeAllActions(withTarget: document) }
    }

    private var isCompact: Bool { sizeClass == .compact }

    @ViewBuilder private var storyPanel: some View {
        if isCompact, document.isEditingText, let story = document.selectedStory {
            StoryEditor(document: document, story: story.id)
                .id(story.id)
                .frame(maxHeight: verticalSizeClass == .compact ? 100 : 180)
                .background(.regularMaterial, in: .rect(cornerRadius: 28))
                .padding(8)
        }
    }

    @ToolbarContentBuilder private var regularTools: some ToolbarContent {
        ToolbarItem(placement: .principal) { ToolPicker(tool: $document.tool) }
        ToolbarItemGroup(placement: .topBarTrailing) {
            moveButton
            undoButton
            redoButton
            addMenu
            Menu("Guides", systemImage: "squareshape.split.3x3") { GuideToggles(guides: $document.guides) }
                .menuActionDismissBehavior(.disabled)
                .accessibilityIdentifier("guides")
            inspectorButton
        }
    }

    @ToolbarContentBuilder private var compactTools: some ToolbarContent {
        ToolbarItemGroup(placement: .topBarTrailing) {
            moveButton
            addMenu
            inspectorButton
        }
        let tools = ToolbarItem(placement: .bottomBar) { ToolPicker(tool: $document.tool) }
        // They have a background of their own.
        if #available(iOS 26, *) { tools.sharedBackgroundVisibility(.hidden) } else { tools }
        ToolbarItemGroup(placement: .bottomBar) {
            Spacer()
            undoButton
            redoButton
        }
    }

    @ViewBuilder private var moveButton: some View {
        if document.motion != nil {
            Button(document.isMoving ? "Pause" : "Play", systemImage: document.isMoving ? "pause" : "play") {
                document.selection = nil
                document.isMoving.toggle()
            }
            .accessibilityIdentifier("move")
        }
    }

    private var undoButton: some View {
        Button("Undo", systemImage: "arrow.uturn.backward") { undoManager?.undo() }
            .disabled(!canUndo)
            .accessibilityIdentifier("undo")
    }

    private var redoButton: some View {
        Button("Redo", systemImage: "arrow.uturn.forward") { undoManager?.redo() }
            .disabled(!canRedo)
            .accessibilityIdentifier("redo")
    }

    private var addMenu: some View {
        Menu("Add", systemImage: "plus") {
            Button("Text Frame", systemImage: "text.badge.plus", action: document.addTextFrame)
                .accessibilityIdentifier("add-text-frame")
            Button("Pear", systemImage: "photo.badge.plus") { document.addPicture(Pear.image, clippingPath: .alphaChannel()) }
                .accessibilityIdentifier("add-pear")
            Button("Jar on White", systemImage: "photo.badge.plus") {
                document.addPicture(Amphora.onWhite, clippingPath: .nonWhiteAreas())
            }
            .accessibilityIdentifier("add-jar")
            Button("From Photos…", systemImage: "photo.on.rectangle") { isChoosingPicture = true }
                .accessibilityIdentifier("add-from-photos")
        }
        .accessibilityIdentifier("add")
    }

    private var inspectorButton: some View {
        Button("Inspector", systemImage: "slider.horizontal.3") { showsInspector.toggle() }
            .accessibilityIdentifier("show-inspector")
    }

    private let undoChanges = Publishers.MergeMany([
        .NSUndoManagerDidCloseUndoGroup, .NSUndoManagerDidUndoChange, .NSUndoManagerDidRedoChange,
    ].map { NotificationCenter.default.publisher(for: $0) })
}

/// The canvas, with the paper under it.
///
/// It's a view of its own because the page changes with every move of a finger, and all the time when something on it moves by
/// itself. Everything in a body that reads the page is made again each time, and a toolbar takes far longer than the canvas.
private struct PageOnPaper: View {
    @Bindable var document: PageDocument

    var body: some View {
        LayoutCanvas(page: $document.page, selection: $document.selection, tool: document.tool)
            .guides(document.guides)
            .animatesChanges(document.animatesChanges ? .smooth : nil)
            .onFlowChange { document.note($0) }
            .background { Paper(size: document.page.size, picture: document.paper) }
    }
}

/// The sheet the page is printed on.
///
/// It's a page as well, with nothing but the paper on it. So it fits the space it's given in the same way, and the two line up
/// on every frame of an animation too, when a keyboard comes up for instance.
private struct Paper: View {
    let size: CGSize
    let picture: UIImage?

    var body: some View {
        LayoutCanvas(page: .constant(PageLayout(size: size, items: [
            // White, unless there's something else to print on.
            .picture(id: "paper", image: picture ?? .plain(.white), frame: CGRect(origin: .zero, size: size), scaling: .stretch),
        ])))
        .disabled(true)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .shadow(color: .black.opacity(0.2), radius: 10, y: 3)
    }
}

private struct ToolPicker: View {
    @Binding var tool: LayoutCanvasView.Tool

    var body: some View {
        Picker("Tool", selection: $tool) {
            Label("Arrange", systemImage: "cursorarrow").tag(LayoutCanvasView.Tool.items)
            Label("Link", systemImage: "link").tag(LayoutCanvasView.Tool.link)
            Label("Unlink", systemImage: "personalhotspot.slash").tag(LayoutCanvasView.Tool.unlink)
            Label("Draw Path", systemImage: "beziercurve").tag(LayoutCanvasView.Tool.clippingPath)
        }
        .pickerStyle(.segmented)
        .labelStyle(.iconOnly)
        .fixedSize()
        .accessibilityIdentifier("tools")
    }
}

/// Says what to do with the tool that's in hand, and how to put it down.
private struct ToolHint: View {
    let document: PageDocument

    var body: some View {
        if document.tool != .items {
            HStack(spacing: 12) {
                if let text { Text(text).font(.callout) }
                Button("Done") { document.tool = .items }.font(.callout.bold()).accessibilityIdentifier("tool-done")
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(.regularMaterial, in: .capsule)
            .padding()
        }
    }

    /// Once a picture is chosen, the canvas itself says beside it how to draw.
    private var text: String? {
        switch document.tool {
        case .items: nil
        case .link: "Tap a text frame, then the empty one it should carry on in."
        case .unlink: "Tap a text frame to stop it carrying on in the next one."
        case .clippingPath: document.selectedItem?.picture == nil ? "Tap a picture, then draw around it." : nil
        }
    }
}
