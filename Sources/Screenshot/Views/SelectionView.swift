import AppKit

final class OverlayPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

final class SelectionView: NSView {
    let mode: Mode
    private let targets: [CGRect]
    private let pixels: CGSize
    private let shades = (0..<4).map { _ in CALayer() }
    private let outline = CALayer()
    private let horizontal = CALayer()
    private let vertical = CALayer()
    private let badge = CALayer()
    private let label = CATextLayer()
    private let font = NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .medium)
    var done: ((CGRect?, Int?) -> Void)?
    private var anchor: CGPoint?
    private var pointer = CGPoint.zero
    private var hovered: Int?
    private var sx: CGFloat { pixels.width/bounds.width }
    private var sy: CGFloat { pixels.height/bounds.height }
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    init(frame: CGRect, mode: Mode, image: CGImage, targets: [CGRect]) {
        self.mode = mode
        self.targets = targets
        pixels = CGSize(width: image.width, height: image.height)
        super.init(frame: frame)
        // The captured frame stays fixed. Only geometry and the small badge change.
        let root = CALayer()
        root.frame = bounds
        root.contents = image
        root.masksToBounds = true
        layer = root
        wantsLayer = true
        for shade in shades {
            shade.backgroundColor = CGColor(gray: 0, alpha: 0.38)
            root.addSublayer(shade)
        }
        outline.borderColor = CGColor(gray: 1, alpha: 1)
        outline.borderWidth = 1.5
        if mode == .window { outline.backgroundColor = NSColor.systemBlue.withAlphaComponent(0.18).cgColor }
        root.addSublayer(outline)
        for cross in [horizontal,vertical] {
            cross.backgroundColor = CGColor(gray: 1, alpha: 0.7)
            root.addSublayer(cross)
        }
        badge.backgroundColor = CGColor(gray: 0, alpha: 0.84)
        badge.cornerRadius = 9
        label.font = font
        label.fontSize = font.pointSize
        label.foregroundColor = CGColor(gray: 1, alpha: 1)
        label.alignmentMode = .center
        badge.addSublayer(label)
        root.addSublayer(badge)
    }

    required init?(coder: NSCoder) { fatalError("Use init(frame:mode:image:targets:)") }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: mode == .area ? .crosshair : .pointingHand)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: bounds, options: [.activeAlways,.mouseMoved,.mouseEnteredAndExited,.inVisibleRect], owner: self))
    }

    func updatePointer(_ event: NSEvent? = nil) {
        guard let window else { return }
        let p = convert(event?.locationInWindow ?? window.mouseLocationOutsideOfEventStream, from: nil)
        pointer = CGPoint(x: p.x, y: bounds.height-p.y)
        let inside = bounds.contains(pointer)
        if mode == .window { hovered = inside ? targets.firstIndex { $0.contains(pointer) } : nil }

        let rect = anchor.map { CGRect(between: $0, and: bounds.clamp(pointer)) } ?? hovered.map { targets[$0] }
        let scale = window.backingScaleFactor
        let one = 1/scale
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        // Layer coordinates are bottom-up. Selection and capture coordinates are top-down.
        let box = rect.map { r in
            CGRect(x: r.minX, y: bounds.height-r.maxY, width: r.width, height: r.height)
                .applying(.init(scaleX: scale, y: scale)).integral.applying(.init(scaleX: one, y: one))
        }
        let hole = box?.intersection(bounds) ?? .zero
        if !hole.isNull && !hole.isEmpty {
            shades[0].frame = CGRect(x: 0,y: 0,width: bounds.width,height: hole.minY)
            shades[1].frame = CGRect(x: 0,y: hole.maxY,width: bounds.width,height: bounds.height-hole.maxY)
            shades[2].frame = CGRect(x: 0,y: hole.minY,width: hole.minX,height: hole.height)
            shades[3].frame = CGRect(x: hole.maxX,y: hole.minY,width: bounds.width-hole.maxX,height: hole.height)
            outline.frame = box ?? .zero
        } else {
            shades[0].frame = bounds
            for shade in shades.dropFirst() { shade.frame = .zero }
            outline.frame = .zero
        }
        let crosshair = inside && mode == .area && rect == nil
        horizontal.isHidden = !crosshair
        vertical.isHidden = !crosshair
        if crosshair {
            horizontal.frame = CGRect(x: 0,y: floor(p.y*scale)*one,width: bounds.width,height: one)
            vertical.frame = CGRect(x: floor(p.x*scale)*one,y: 0,width: one,height: bounds.height)
        }
        badge.isHidden = !inside && anchor == nil
        guard !badge.isHidden else { return }
        let title: String
        if let rect, mode == .area {
            let px = pixelRect(rect)
            title = "\(Int(px.width)) × \(Int(px.height)) px"
        } else {
            title = (mode == .area ? "Bereich aufziehen" : "Fenster anklicken") + "    ·    Esc zum Abbrechen"
        }
        if label.string as? String != title {
            let width = ceil((title as NSString).size(withAttributes: [.font: font]).width) + 24
            badge.bounds = CGRect(x: 0,y: 0,width: width,height: 31)
            label.frame = badge.bounds.insetBy(dx: 4, dy: 7)
            label.contentsScale = scale
            label.string = title
        }
        let x = min(max(p.x+8,5),bounds.width-badge.bounds.width-5)
        let y = min(max(p.y-46,5),bounds.height-badge.bounds.height-5)
        badge.frame.origin = CGPoint(x: x.rounded(),y: y.rounded())
    }

    override func mouseMoved(with event: NSEvent) { updatePointer(event) }
    override func mouseEntered(with event: NSEvent) { updatePointer(event) }
    override func mouseExited(with event: NSEvent) { updatePointer(event) }
    override func mouseDragged(with event: NSEvent) { updatePointer(event) }
    override func mouseDown(with event: NSEvent) {
        updatePointer(event)
        if mode == .area { anchor = pointer }
    }
    override func mouseUp(with event: NSEvent) {
        updatePointer(event)
        if mode == .window {
            if let hovered { done?(nil,hovered) }
        } else if let anchor {
            let pixels = pixelRect(CGRect(between: anchor, and: bounds.clamp(pointer)))
            if pixels.width >= 2 && pixels.height >= 2 { done?(pixels,nil) }
            else { self.anchor = nil; updatePointer(event) }
        }
    }
    override func rightMouseDown(with event: NSEvent) { done?(nil,nil) }
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { done?(nil,nil) }
    }

    private func pixelRect(_ rect: CGRect) -> CGRect {
        rect.applying(.init(scaleX: sx, y: sy)).integral
    }
}
