import Circumflex
import PhotosUI
import SwiftUI

/// A picture from outside the app: chosen from Photos, or dragged in from another app.
///
/// Photos can lift the subject out of a photograph. Hold it down there and drag it on to the page, and it comes with nothing
/// around it, so its outline can be traced and text runs around it at once.
nonisolated struct OwnPicture: Transferable {
    let image: UIImage

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(importedContentType: .image) { data in
            guard let image = UIImage(data: data),
                  let small = await image.byPreparingThumbnail(ofSize: image.size.fitted(into: 1600))
            else { throw CocoaError(.fileReadCorruptFile) }
            return OwnPicture(image: small)
        }
    }

    /// Whether the picture was kept in a way that has room for see-through parts.
    var canBeSeenThrough: Bool {
        switch image.cgImage?.alphaInfo {
        case nil, .none?, .noneSkipFirst?, .noneSkipLast?: false
        default: true
        }
    }
}

extension View {
    /// Puts pictures that are dropped on the canvas on its page, where they're dropped.
    func dropsPictures(on document: PageDocument) -> some View { modifier(PictureDrop(document: document)) }

    /// Lets someone choose a picture from Photos, and puts it in the middle of the page.
    func choosesPicture(isPresented: Binding<Bool>, for document: PageDocument) -> some View {
        modifier(PictureChoice(document: document, isPresented: isPresented))
    }
}

private struct PictureDrop: ViewModifier {
    let document: PageDocument
    @State private var canvas = CGSize.zero

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGSize.self) { $0.size } action: { canvas = $0 }
            .dropDestination(for: OwnPicture.self) { pictures, place in
                let page = document.page.size, scale = min(canvas.width / page.width, canvas.height / page.height)
                let middle = CGPoint(x: page.width / 2 + (place.x - canvas.width / 2) / scale,
                                     y: page.height / 2 + (place.y - canvas.height / 2) / scale)
                pictures.forEach { document.add($0, at: middle) }
                return !pictures.isEmpty
            }
    }
}

private struct PictureChoice: ViewModifier {
    let document: PageDocument
    @Binding var isPresented: Bool
    @State private var choice: PhotosPickerItem?

    func body(content: Content) -> some View {
        content
            .photosPicker(isPresented: $isPresented, selection: $choice, matching: .images)
            .task(id: choice) {
                guard let choice else { return }
                if let picture = try? await choice.loadTransferable(type: OwnPicture.self) { document.add(picture) }
                self.choice = nil
            }
    }
}

nonisolated private extension CGSize {
    /// The largest size of the same shape with no side longer than `side`, or this one if it's small enough already.
    func fitted(into side: CGFloat) -> CGSize {
        let scale = min(1, side / max(width, height, 1))
        return CGSize(width: width * scale, height: height * scale)
    }
}
