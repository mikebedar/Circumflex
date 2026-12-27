import Circumflex
import SwiftUI

/// The settings of whatever is selected, or of the page when nothing is. The text of a story is edited here too, so that the
/// page stays in sight.
struct Inspector: View {
    @Bindable var document: PageDocument
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        if document.isEditingText, let story = document.selectedStory {
            StoryEditor(document: document, story: story.id).id(story.id)
        } else {
            Form {
                if let item = document.selectedItem {
                    if item.textFrame != nil {
                        StorySection(document: document, frame: item.id)
                        TextFrameSection(document: document, id: item.id)
                    } else {
                        ClippingPathSection(document: document, id: item.id)
                    }
                    RunaroundSection(document: document, id: item.id)
                    if item.picture != nil { PictureSection(document: document, id: item.id) }
                    ArrangeSection(document: document)
                } else {
                    PageSection(document: document)
                }
            }
            // Clear of the bar that a sheet is pulled up by.
            .contentMargins(.top, sizeClass == .compact ? 28 : nil, for: .scrollContent)
        }
    }
}

private struct StorySection: View {
    @Bindable var document: PageDocument
    let frame: PageItem.ID

    var body: some View {
        Section("Story") {
            if let story = document.page.story(in: frame) {
                Button("Edit Text", systemImage: "character.cursor.ibeam") { document.isEditingText = true }
                    .accessibilityIdentifier("edit-text")
                FitLabel(oversetWords: document.oversetWords[story.id])
                    .accessibilityIdentifier("fit")
                if story.frames.count > 1, let index = story.frames.firstIndex(of: frame) {
                    LabeledContent("Frame", value: "\(index + 1) of \(story.frames.count)")
                }
                Picker("Lines", selection: $document.edited[story: story.id].wrapping.mode) {
                    ForEach(TextWrapping.Mode.allCases, id: \.self) { Text($0.rawValue.capitalized) }
                }
                .accessibilityIdentifier("wrapping")
                Picker("Alignment", selection: $document.edited[story: story.id].alignment) {
                    Label("Left", systemImage: "text.alignleft").tag(NSTextAlignment.left)
                    Label("Center", systemImage: "text.aligncenter").tag(NSTextAlignment.center)
                    Label("Right", systemImage: "text.alignright").tag(NSTextAlignment.right)
                    Label("Justified", systemImage: "text.justify").tag(NSTextAlignment.justified)
                }
                .pickerStyle(.segmented)
                .labelStyle(.iconOnly)
                .accessibilityIdentifier("alignment")
                Toggle("Hyphenate", isOn: $document.edited[story: story.id].wrapping.hyphenates)
                    .accessibilityIdentifier("hyphenate")
                Toggle("Hang punctuation", isOn: $document.edited[story: story.id].wrapping.hangsPunctuation)
                    .accessibilityIdentifier("hang-punctuation")
                if story.alignment == .justified {
                    Toggle("Spread letters", isOn: $document.edited[story: story.id].wrapping.spreadsLetters)
                        .accessibilityIdentifier("spread-letters")
                }
                LabeledSlider("Size", value: $document.edited[story: story.id].pointSize, in: 6...72, step: 0.2,
                              onEditingChanged: document.changeContinuously)
            } else {
                Button("Start a Story Here", systemImage: "text.badge.plus") {
                    document.addStory(to: frame)
                    document.isEditingText = true
                }
                .accessibilityIdentifier("add-story")
            }
        }
    }
}

private struct TextFrameSection: View {
    @Bindable var document: PageDocument
    let id: PageItem.ID

    var body: some View {
        Section("Text Frame") {
            Picker("Shape", selection: $document.edited[textFrame: id].shape) {
                Text("Box").tag(UnitPath.rectangle)
                Text("Ellipse").tag(UnitPath.ellipse)
            }
            .accessibilityIdentifier("frame-shape")
            Stepper(value: $document.edited[textFrame: id].columns, in: 1...6) {
                LabeledContent("Columns", value: document.page[textFrame: id].columns, format: .number)
            }
            // A stepper says its value itself.
            .accessibilityLabel("Columns")
            .accessibilityIdentifier("columns")
            LabeledSlider("Gutter", value: $document.edited[textFrame: id].gutter, in: 0...40,
                          onEditingChanged: document.changeContinuously)
            EdgeSliders("Inset", edges: $document.edited[textFrame: id].insets, in: 0...40,
                        onEditingChanged: document.changeContinuously)
        }
    }
}

private struct ClippingPathSection: View {
    @Bindable var document: PageDocument
    let id: PageItem.ID

    var body: some View {
        Section("Clipping Path") {
            Picker("Shape", selection: clippingPath) {
                ForEach(OutlineSource.allCases) { Text($0.title).tag($0) }
            }
            .accessibilityIdentifier("clipping-path")
            if let threshold = document.page[picture: id].clippingPath?.threshold {
                LabeledSlider("Threshold", value: $document.edited[picture: id].clippingPath.threshold, in: 0.01...0.9,
                              step: 0.01, note: Double(threshold).formatted(.percent.precision(.fractionLength(0))),
                              onEditingChanged: document.changeContinuously)
            }
        }
    }

    /// Choosing to draw a path picks up the tool for it. What's there already stays, to be added to or cut into.
    private var clippingPath: Binding<OutlineSource> {
        Binding { OutlineSource(document.page[picture: id].clippingPath) } set: { source in
            document.tool = source == .drawn ? .clippingPath : .items
            if source != .drawn { document.edited[picture: id].clippingPath = source.path }
        }
    }
}

private struct RunaroundSection: View {
    @Bindable var document: PageDocument
    let id: PageItem.ID

    var body: some View {
        Section {
            Toggle("Text runs around it", isOn: $document.edited[hasRunaround: id])
                .accessibilityIdentifier("runaround")
            if document.page[hasRunaround: id] {
                Picker("Shape", selection: $document.edited[runaround: id].shape) {
                    ForEach(shapes, id: \.self) { Text($0.title) }
                }
                .accessibilityIdentifier("runaround-shape")
                EdgeSliders("Distance", edges: $document.edited[runaround: id].outset, in: 0...60,
                            onEditingChanged: document.changeContinuously)
                Toggle("Keep out of holes", isOn: $document.edited[runaround: id].ignoresHoles)
                    .accessibilityIdentifier("holes")
                Toggle("Inside out", isOn: $document.edited[runaround: id].isInverted)
                    .accessibilityIdentifier("inside-out")
                if !document.page[runaround: id].isInverted {
                    Picker("Text", selection: $document.edited[runaround: id].behavior) {
                        Text("Goes beside it").tag(Runaround.Behavior.beside)
                        Text("Slides aside for it").tag(Runaround.Behavior.slideAside)
                        Text("Makes room for it").tag(Runaround.Behavior.makeRoom)
                        Text("Jumps over it").tag(Runaround.Behavior.jumpOver)
                        Text("Jumps to the next column").tag(Runaround.Behavior.jumpToNextColumn)
                    }
                    .accessibilityIdentifier("runaround-behavior")
                    if [.beside, .slideAside, .makeRoom].contains(document.page[runaround: id].behavior) {
                        Picker("Sides", selection: $document.edited[runaround: id].side) {
                            Text("Both").tag(Runaround.Side.both)
                            Text("Left").tag(Runaround.Side.left)
                            Text("Right").tag(Runaround.Side.right)
                            Text("Wider").tag(Runaround.Side.largest)
                        }
                        .accessibilityIdentifier("runaround-side")
                    }
                }
            }
        } header: {
            Text("Runaround")
        } footer: {
            if document.page[hasRunaround: id] { Text("Only text in frames behind it makes way.") }
        }
    }

    /// What text can run around, and what it runs around now if that's something else.
    private var shapes: [Runaround.Shape] {
        let picture = document.page[id]?.picture, chosen = document.page[runaround: id].shape
        let sources: [OutlineSource] = picture == nil ? [.ellipse] : [.ellipse, .alphaChannel, .nonWhiteAreas]
        // The picture's own outline is there already, as its clipping path.
        let outlines = sources.compactMap(\.path).filter { $0 != picture?.clippingPath }.map(Runaround.Shape.contour)
        let shapes = (picture == nil ? [.box, .lines] : [.box, .clippingPath]) + outlines
        return shapes.contains(chosen) ? shapes : shapes.filter { $0.title != chosen.title } + [chosen]
    }
}

private extension Runaround.Shape {
    var title: String {
        switch self {
        case .box: "Box"
        case .clippingPath: "Clipping path"
        case .lines: "Lines of text"
        case .contour(let path): OutlineSource(path).title
        }
    }
}

private struct PictureSection: View {
    @Bindable var document: PageDocument
    let id: PageItem.ID

    var body: some View {
        Section("Picture") {
            Picker("Scaling", selection: $document.edited[picture: id].scaling) {
                Text("Fit").tag(PageItem.Picture.Scaling.fit)
                Text("Fill").tag(PageItem.Picture.Scaling.fill)
                Text("Stretch").tag(PageItem.Picture.Scaling.stretch)
            }
            .accessibilityIdentifier("scaling")
        }
    }
}

private struct ArrangeSection: View {
    let document: PageDocument

    var body: some View {
        Section("Arrange") {
            Button("Bring to Front", systemImage: "square.3.layers.3d.top.filled", action: document.bringSelectionToFront)
                .accessibilityIdentifier("bring-to-front")
            Button("Send to Back", systemImage: "square.3.layers.3d.bottom.filled", action: document.sendSelectionToBack)
                .accessibilityIdentifier("send-to-back")
            Button("Delete", systemImage: "trash", role: .destructive, action: document.deleteSelection)
                .foregroundStyle(.red)
                .accessibilityIdentifier("delete")
        }
    }
}

private struct PageSection: View {
    @Bindable var document: PageDocument

    var body: some View {
        Section {
            GuideToggles(guides: $document.guides)
        } header: {
            Text("Guides")
        } footer: {
            Text("Tap something on the page to change it.")
        }
    }
}

struct GuideToggles: View {
    @Binding var guides: LayoutCanvasView.Guides

    var body: some View {
        Toggle("Frames", isOn: $guides[.frames]).accessibilityIdentifier("guide-frames")
        Toggle("Clipping paths", isOn: $guides[.clippingPaths]).accessibilityIdentifier("guide-clipping-paths")
        Toggle("Runarounds", isOn: $guides[.runarounds]).accessibilityIdentifier("guide-runarounds")
        Toggle("Links", isOn: $guides[.links]).accessibilityIdentifier("guide-links")
        Toggle("Text that doesn’t fit", isOn: $guides[.overset]).accessibilityIdentifier("guide-overset")
    }
}

private extension LayoutCanvasView.Guides {
    subscript(guide: LayoutCanvasView.Guides) -> Bool {
        get { contains(guide) }
        set { if newValue { insert(guide) } else { remove(guide) } }
    }
}

/// Where an outline comes from, as the choices in a menu.
enum OutlineSource: String, CaseIterable, Identifiable {
    case none, ellipse, alphaChannel, nonWhiteAreas, drawn

    init(_ path: ClippingPath?) {
        self = switch path {
        case nil: .none
        case .ellipse?: .ellipse
        case .alphaChannel?: .alphaChannel
        case .nonWhiteAreas?: .nonWhiteAreas
        case .path?: .drawn
        }
    }

    var id: Self { self }

    var title: String {
        switch self {
        case .none: "None"
        case .ellipse: "Ellipse"
        case .alphaChannel: "Alpha channel"
        case .nonWhiteAreas: "Non-white areas"
        case .drawn: "Drawn by hand"
        }
    }

    var path: ClippingPath? {
        switch self {
        case .none, .drawn: nil
        case .ellipse: .ellipse
        case .alphaChannel: .alphaChannel()
        case .nonWhiteAreas: .nonWhiteAreas()
        }
    }
}

private extension Optional<ClippingPath> {
    /// How much there has to be of the picture in a place for it to count, if its outline is traced.
    var threshold: CGFloat {
        get { self?.threshold ?? 0 }
        set {
            switch self {
            case .alphaChannel(_, let noise, let smoothness):
                self = .alphaChannel(threshold: newValue, noise: noise, smoothness: smoothness)
            case .nonWhiteAreas(_, let noise, let smoothness):
                self = .nonWhiteAreas(threshold: newValue, noise: noise, smoothness: smoothness)
            case .path, nil: break
            }
        }
    }
}

private extension ClippingPath {
    var threshold: CGFloat? {
        switch self {
        case .alphaChannel(let threshold, _, _), .nonWhiteAreas(let threshold, _, _): threshold
        case .path: nil
        }
    }
}
