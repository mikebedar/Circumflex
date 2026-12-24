import UIKit

/// What people do to the page. Places are in the view's coordinates, unless it says otherwise.
extension LayoutCanvasView {
    // MARK: Following fingers

    @objc func followFingers() {
        switch fingers.state {
        case .began:
            takeHold(at: fingers.starts, from: fingers.bases)
            move(to: fingers.places)
        case .changed: move(to: fingers.places)
        case .ended: letGo()
        case .cancelled: leaveOff()
        default: break
        }
    }

    @objc func followTap() { tap(at: taps.location(in: self)) }

    /// What a finger or two would take hold of, if anything.
    func grip(at fingers: [CGPoint]) -> (item: PageItem, part: Hold.Part)? {
        guard isEditable, tool == .items, hold == nil, let finger = fingers.first else { return nil }
        if fingers.count > 1 {
            // Two fingers stretch the selected item. Anywhere else they're left to a scroll view, which may want to zoom.
            guard let selected = selection.flatMap({ page[$0] }),
                  fingers.contains(where: { handle(at: $0) != nil || item(at: $0)?.id == selected.id }) else { return nil }
            return (selected, .whole)
        }
        if let handles, let handle = handle(at: finger) { return (handles.item, .handle(handle)) }
        return item(at: finger).map { ($0, .whole) }
    }

    /// The item that a finger is on: what's in front there, or what's selected if that's behind something at least as large.
    ///
    /// Something that's covered could never be moved otherwise. But a picture on a frame full of text is what someone means to
    /// drag when they put a finger on it, even while the frame is selected.
    private func item(at place: CGPoint) -> PageItem? {
        guard let fit else { return nil }
        func item(where isWanted: (PageItem) -> Bool) -> PageItem? {
            page.item(at: fit.onPage(place), fingertip: fit.fingertip, where: isWanted).flatMap { page[$0] }
        }
        let front = item { _ in true }, selected = item { $0.id == selection }
        guard let front, let selected else { return front }
        return front.area < selected.area ? front : selected
    }

    /// Takes hold of what's under a finger or two, and selects it. They're followed from `bases`.
    func takeHold(at fingers: [CGPoint], from bases: [CGPoint]? = nil) {
        guard let fit, let (item, part) = grip(at: fingers) else { return }
        select(item.id)
        turnPlace = handles?.handles.turnPlace
        before = page
        hold = Hold(item, by: part, on: page, fingers: (bases ?? fingers).map(fit.onPage), point: fit.point)
        becomeFirstResponder()
    }

    func move(to fingers: [CGPoint]) {
        guard let fit, var hold = self.hold else { return }
        let settled = hold.lines
        hold.move(fingers.map(fit.onPage))
        self.hold = hold
        var moved = page
        moved[hold.item.id]?.frame = hold.item.frame
        moved[hold.item.id]?.rotation = hold.item.rotation
        put(moved)
        setNeedsLayout()
        if let finger = fingers.first, !Set(hold.lines).isSubset(of: settled) { alignmentFeedback.alignmentOccurred(at: finger) }
    }

    func letGo() {
        guard hold != nil else { return }
        finishChange()
        hold = nil
        turnPlace = nil
        setNeedsLayout()
    }

    /// Leaves off what someone is in the middle of doing to an item, and puts that back as it was.
    func leaveOff() {
        guard let (before, after) = takeUnfinished() else { return }
        drop()
        var restored = page
        restored.takeBack(after, to: before)
        put(restored)
    }

    /// Lets go of what fingers have hold of. Whatever they do until they're lifted makes no difference from now on.
    func drop() {
        guard hold != nil else { return }
        hold = nil
        turnPlace = nil
        fingers.isEnabled = false
        fingers.isEnabled = isEditable
        setNeedsLayout()
    }

    /// Makes an end of whatever someone was in the middle of, because touches mean something else now.
    ///
    /// An item goes back to where it was, but as much of an outline as has been drawn is kept.
    func startAfresh() {
        if hold == nil { finishChange() } else { leaveOff() }
        source = nil
        for gesture in [fingers, taps] { gesture.isEnabled = isEditable }
        setNeedsLayout()
    }

    // MARK: Handles

    /// The selected item and where its handles are, while there's any use for them.
    var handles: (item: PageItem, handles: HandleLayout)? {
        guard isEditable, tool == .items, let fit, let item = selection.flatMap({ page[$0] }), item.canBeShown else { return nil }
        func layout(_ place: HandleLayout.TurnPlace) -> HandleLayout {
            HandleLayout(size: item.box.size, point: fit.point, turnPlace: place)
        }
        let toView = item.placement.toPage.concatenating(fit.transform), inView = bounds.insetBy(dx: 8 / zoom, dy: 8 / zoom)
        return (item, layout(turnPlace ?? HandleLayout.TurnPlace.allCases.first {
            inView.contains(layout($0).position(of: .turn).applying(toView))
        } ?? .inside))
    }

    func handle(at place: CGPoint) -> Handle? {
        guard let fit, let (item, handles) = handles else { return nil }
        return handles.handle(at: fit.onPage(place).applying(item.placement.fromPage))
    }

    func position(of handle: Handle) -> CGPoint? {
        handles.map { $0.handles.position(of: handle).applying($0.item.placement.toPage).applying(pageTransform) }
    }

    /// Which way a handle goes: an angle clockwise from the top of the screen.
    func direction(of handle: Handle) -> CGFloat? {
        let way = handle == .turn ? CGVector(dx: 1, dy: 0) : handle.edges
        return handles.map { atan2(way.dx, -way.dy) + $0.item.rotation }
    }

    /// Handles can stick out of the view, and can still be taken hold of there.
    public override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        super.point(inside: point, with: event) || handle(at: point) != nil
    }

    // MARK: Choosing

    func tap(at place: CGPoint) {
        guard isEditable, let fit, handle(at: place) == nil else { return }
        let tapped = page.item(at: fit.onPage(place), fingertip: fit.fingertip) { item in
            switch tool {
            case .items: true
            case .link, .unlink: item.textFrame != nil
            case .clippingPath: item.picture != nil
            }
        }
        // With an outline open, a tap on another picture goes on to that one. A tap beside it doesn't put it away.
        guard editor == nil || (tapped != nil && tapped != selection) else { return }
        becomeFirstResponder()
        choose(tapped)
    }

    /// Does to an item what a tap on it does with the tool that's in use. `nil` is a bare part of the page.
    func choose(_ id: PageItem.ID?) {
        switch tool {
        case .items: select(id)
        case .clippingPath: if id.map({ page[$0]?.picture != nil }) ?? true { select(id) }
        case .link: link(id)
        case .unlink: if let id { unlink(id) }
        }
    }

    /// Whether an item is the one that something is about to be done to.
    func isChosen(_ id: PageItem.ID) -> Bool { isEditable && id == (tool == .link ? source : selection) }

    private func select(_ id: PageItem.ID?) {
        guard selection != id else { return }
        selection = id
        onSelectionChange?(id)
    }

    /// Links the frame that was chosen before to this one, or chooses this one if none was.
    private func link(_ id: PageItem.ID?) {
        guard let id, id != source else { return source = nil }
        guard let source, page[source] != nil else {
            return page[id]?.textFrame == nil ? refuse(id, String(localized: "That isn't a text frame")) : (self.source = id)
        }
        var linked = page
        do { try linked.link(source, to: id) } catch { return refuse(id, String(localized: "These frames can't be linked")) }
        self.source = nil
        change { $0 = linked }
    }

    private func unlink(_ id: PageItem.ID) {
        var unlinked = page
        unlinked.unlink(after: id)
        unlinked == page ? refuse(id, String(localized: "Nothing is linked after this frame")) : change { $0 = unlinked }
    }

    private func refuse(_ id: PageItem.ID, _ reason: String) {
        layoutIfNeeded()
        guard let item = page[id], let fit else { return }
        overlay.refuse(item)
        if !UIAccessibility.isReduceMotionEnabled { pageView[id]?.shake(by: 8 * fit.point) }
        errorFeedback.notificationOccurred(.error)
        UIAccessibility.post(notification: .announcement, argument: reason)
    }

    // MARK: Changing the page

    /// Changes the page in one step, which can be undone.
    func change(_ change: (inout PageLayout) -> Void) {
        leaveOff()
        // An app that hears of this may answer by opening another page. The step doesn't belong there.
        let before = page, steps = steps
        var after = page
        change(&after)
        put(after)
        if let undoManager { steps.add(after, from: before, on: self, to: undoManager) }
    }

    /// Moves an item, by a distance on the page.
    func move(_ id: PageItem.ID, by offset: CGVector) {
        change {
            $0[id]?.frame.origin.x += offset.dx
            $0[id]?.frame.origin.y += offset.dy
        }
    }

    /// Moves an item's right and bottom edges, by a distance on the page.
    func resize(_ id: PageItem.ID, by offset: CGVector) {
        change { page in
            guard let item = page[id] else { return }
            let corner = CGPoint(x: item.box.maxX + offset.dx, y: item.box.maxY + offset.dy).applying(item.placement.toPage)
            page[id] = item.resized(by: .bottomRight, to: corner, smallest: Hold.smallest)
        }
    }

    /// Cuts a picture to an outline someone is drawing. One with nothing in it shows all of the picture again.
    func clip(_ id: PageItem.ID, to path: UnitPath, isFinished: Bool) {
        if before == nil { before = page }
        var clipped = page
        clipped[id]?.picture?.clippingPath = path.elements.isEmpty ? nil : .path(path)
        put(clipped)
        if isFinished { finishChange() }
    }

    private func put(_ changed: PageLayout) {
        guard changed != page else { return }
        page = changed
        onPageChange?(page)
    }

    /// Makes one step of undo of everything that's been done to an item since someone began to change it.
    func finishChange() {
        guard let (before, after) = takeUnfinished(), let undoManager else { return }
        steps.add(after, from: before, on: self, to: undoManager)
    }

    /// What someone is in the middle of changing: the page before it, and that page with the item as it is now. Anything else
    /// that an app has changed meanwhile isn't part of it. From here on they aren't in the middle of it any more.
    private func takeUnfinished() -> (before: PageLayout, after: PageLayout)? {
        guard let before, let id = hold?.item.id ?? edited else { return nil }
        self.before = nil
        var after = before
        if let item = page[id] { after[id] = item }
        return (before, after)
    }

    /// Undoes one change to the page, and returns the page as it was until now and as it is without the change.
    func takeBack(_ after: PageLayout, to before: PageLayout) -> (page: PageLayout, restored: PageLayout) {
        leaveOff()
        let page = page
        var restored = page
        restored.takeBack(after, to: before)
        put(restored)
        return (page, restored)
    }

    // MARK: Keys

    public override var canBecomeFirstResponder: Bool { isEditable }

    public override var keyCommands: [UIKeyCommand]? {
        guard isEditable else { return nil }
        var keys: [UIKeyCommand] = []
        if selection != nil || source != nil {
            keys.append(UIKeyCommand(input: UIKeyCommand.inputEscape, modifierFlags: [], action: #selector(escape)))
        }
        if tool == .items, selection != nil {
            for arrow in [UIKeyCommand.inputUpArrow, UIKeyCommand.inputDownArrow,
                          UIKeyCommand.inputLeftArrow, UIKeyCommand.inputRightArrow] {
                for modifiers in [[], .shift] as [UIKeyModifierFlags] {
                    keys.append(UIKeyCommand(input: arrow, modifierFlags: modifiers, action: #selector(nudge)))
                }
            }
            for delete in ["\u{8}", UIKeyCommand.inputDelete] {
                keys.append(UIKeyCommand(input: delete, modifierFlags: [], action: #selector(removeSelection)))
            }
        }
        for key in keys { key.wantsPriorityOverSystemBehavior = true }
        return keys
    }

    @objc func escape() {
        if before != nil { leaveOff() } else if source != nil { source = nil } else { select(nil) }
    }

    @objc func nudge(_ key: UIKeyCommand) {
        guard let selection, hold == nil else { return }
        let step: CGFloat = key.modifierFlags.contains(.shift) ? 10 : 1
        switch key.input {
        case UIKeyCommand.inputUpArrow: move(selection, by: CGVector(dx: 0, dy: -step))
        case UIKeyCommand.inputDownArrow: move(selection, by: CGVector(dx: 0, dy: step))
        case UIKeyCommand.inputLeftArrow: move(selection, by: CGVector(dx: -step, dy: 0))
        case UIKeyCommand.inputRightArrow: move(selection, by: CGVector(dx: step, dy: 0))
        default: break
        }
    }

    @objc func removeSelection() {
        guard let selection, hold == nil else { return }
        change { $0.remove(selection) }
        select(nil)
    }
}

private extension PageItem {
    var area: CGFloat { box.width * box.height }
}

private extension PageFit {
    /// How wide a fingertip is on the page.
    var fingertip: CGFloat { 44 * point }

    /// Where on the page a place in the canvas is.
    func onPage(_ place: CGPoint) -> CGPoint { place.applying(transform.inverted()) }
}
