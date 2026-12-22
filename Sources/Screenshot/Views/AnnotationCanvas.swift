import SwiftUI

struct AnnotationCanvas: NSViewRepresentable {
    let document: Document
    let scale: CGFloat
    let revision: UInt64
    let tool: Tool
    let selected: Int?

    func makeNSView(context: Context) -> DrawingView {
        let view = DrawingView(frame: .zero)
        view.document = document
        view.wantsLayer = true
        document.finishTyping = { [weak view] in view?.endTyping() }
        return view
    }

    func updateNSView(_ view: DrawingView, context: Context) {
        view.refresh(scale: scale, revision: revision, tool: tool, selected: selected)
    }
}

final class DrawingView: NSView, NSTextFieldDelegate {
    var document: Document!
    var scale: CGFloat = 1
    private var revision: UInt64?
    private var markBounds = [CGRect]()
    private var selection: Int?
    private var cursorTool: Tool?
    private var dragOffset = CGPoint.zero
    private var draft: Annotation?
    private var dragStart: CGPoint?
    private var moving: Int?
    private var input: NSTextField?
    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    private var crop: CGRect { document.composition.crop }

    func refresh(scale: CGFloat, revision: UInt64, tool: Tool, selected: Int?) {
        if self.revision != revision || self.scale != scale || selection != selected {
            if self.revision != revision {
                markBounds = document.composition.marks.map(\.paintedBounds)
                self.revision = revision
            }
            self.scale = scale
            selection = selected
            needsDisplay = true
        }
        if cursorTool != tool {
            cursorTool = tool
            window?.invalidateCursorRects(for: self)
        }
    }

    override func resetCursorRects() {
        let cursor: NSCursor = switch document.tool {
        case .select: .arrow
        case .text: .iBeam
        default: .crosshair
        }
        addCursorRect(visibleRect, cursor: cursor)
    }

    private func pixel(_ event: NSEvent) -> CGPoint {
        let p = convert(event.locationInWindow, from: nil)
        return crop.clamp(CGPoint(x: p.x/scale + crop.minX, y: p.y/scale + crop.minY))
    }

    override func mouseDown(with event: NSEvent) {
        endTyping()
        window?.makeFirstResponder(self)
        let point = pixel(event)
        let mark = document.newMark(at: point)
        document.selected = nil
        switch document.tool {
        case .select:
            let marks = document.composition.marks
            moving = marks.lastIndex { $0.contains(point, tolerance: 6/scale) }
            document.selected = moving
            if let moving {
                draft = marks[moving]
                if event.clickCount == 2, marks[moving].tool == .text {
                    beginTyping(marks[moving])
                } else {
                    dragStart = point
                }
            }
        case .step: document.commit(mark)
        case .text: beginTyping(mark)
        default:
            dragStart = point
            draft = mark
        }
        needsDisplay = true
    }

    private func invalidate(_ pixels: CGRect) {
        let local = pixels.offsetBy(dx: -crop.minX, dy: -crop.minY)
            .applying(.init(scaleX: scale,y: scale))
        setNeedsDisplay(local.insetBy(dx: -7,dy: -7).integral)
    }

    override func mouseDragged(with event: NSEvent) {
        guard let dragStart else { return }
        let p = pixel(event)
        if let moving {
            guard document.composition.marks.indices.contains(moving) else { clearDraft(); return }
            let rect = markBounds.indices.contains(moving) ? markBounds[moving] : document.composition.marks[moving].paintedBounds
            invalidate(rect.offsetBy(dx: dragOffset.x, dy: dragOffset.y))
            dragOffset = CGPoint(x: p.x-dragStart.x,y: p.y-dragStart.y)
            invalidate(rect.offsetBy(dx: dragOffset.x, dy: dragOffset.y))
        } else if draft?.tool == .pen {
            guard let last = draft?.end, let width = draft?.width else { return }
            if event.type != .leftMouseUp && hypot(p.x-last.x,p.y-last.y)*scale < 0.6 { return }
            draft?.extend(to: p, constrained: false)
            invalidate(CGRect(between: last, and: p).insetBy(dx: -width, dy: -width))
        } else if let old = draft?.paintedBounds {
            draft?.extend(to: p, constrained: event.modifierFlags.contains(.shift))
            if draft?.tool == .crop { needsDisplay = true }
            else if let new = draft?.paintedBounds { invalidate(old.union(new)) }
        }
    }

    override func mouseUp(with event: NSEvent) {
        guard dragStart != nil else { return }
        mouseDragged(with: event)
        if var draft {
            if let moving {
                if hypot(dragOffset.x, dragOffset.y)*scale > 1 {
                    draft.move(dx: dragOffset.x, dy: dragOffset.y)
                    document.commit(draft, replacing: moving)
                }
            } else if draft.isVisibleStroke(at: scale) {
                document.commit(draft)
            }
        }
        clearDraft()
    }

    private func clearDraft() {
        draft = nil
        dragStart = nil
        dragOffset = .zero
        moving = nil
        needsDisplay = true
    }

    override func cancelOperation(_ sender: Any?) {
        if draft != nil { clearDraft() }
        else { document.selected = nil }
    }

    private func beginTyping(_ mark: Annotation) {
        draft = mark
        let x = (mark.start.x - crop.minX)*scale
        let y = (mark.start.y - crop.minY)*scale
        let field = NSTextField(string: mark.text)
        field.font = NSFont.systemFont(ofSize: mark.fontSize*scale, weight: .bold)
        field.textColor = NSColor(cgColor: mark.ink.color)
        field.backgroundColor = mark.ink == .black ? .white : NSColor.black.withAlphaComponent(0.7)
        field.isBordered = false
        field.focusRingType = .none
        field.usesSingleLineMode = true
        field.frame = CGRect(x: x, y: y, width: max(40,bounds.width-x), height: max(18,mark.fontSize*scale*1.35))
        field.delegate = self
        input = field
        addSubview(field)
        window?.makeFirstResponder(field)
    }

    func controlTextDidEndEditing(_ obj: Notification) {
        let movement = obj.userInfo?["NSTextMovement"] as? Int
        endTyping(cancel: movement == NSTextMovement.cancel.rawValue)
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        guard selector == #selector(NSResponder.cancelOperation(_:)) else { return false }
        endTyping(cancel: true)
        return true
    }

    func endTyping(cancel: Bool = false) {
        guard let field = input, var mark = draft else { return }
        input = nil
        field.delegate = nil
        let value = field.stringValue
        field.removeFromSuperview()
        if !cancel && !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && value != mark.text {
            mark.text = value
            document.commit(mark, replacing: moving)
        }
        clearDraft()
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.scaleBy(x: scale, y: scale)
        ctx.translateBy(x: -crop.minX, y: -crop.minY)
        let marks = document.composition.marks
        let dirty = dirtyRect.applying(.init(scaleX: 1/scale,y: 1/scale))
            .offsetBy(dx: crop.minX,dy: crop.minY)
        let currentBounds = revision == document.revision && markBounds.count == marks.count
        for (index,mark) in marks.enumerated() where index != moving {
            if currentBounds && !markBounds[index].intersects(dirty) { continue }
            mark.draw(in: ctx)
        }
        ctx.translateBy(x: dragOffset.x, y: dragOffset.y)
        if let draft, input == nil {
            if draft.tool == .crop {
                ctx.addRect(crop); ctx.addRect(draft.bounds)
                ctx.setFillColor(CGColor(gray: 0, alpha: 0.5))
                ctx.fillPath(using: .evenOdd)
                outline(draft.bounds, ctx)
            } else {
                draft.draw(in: ctx)
            }
        }
        if let index = document.selected, marks.indices.contains(index), input == nil {
            let mark = draft ?? marks[index]
            let d = 4/scale + mark.width/2
            let rect = mark.tool == .pen && markBounds.indices.contains(index)
                ? markBounds[index].insetBy(dx: mark.width, dy: mark.width) : mark.bounds
            outline(rect.insetBy(dx: -d, dy: -d), ctx)
        }
    }

    private func outline(_ rect: CGRect, _ ctx: CGContext) {
        ctx.setLineWidth(1.5/scale)
        ctx.setStrokeColor(CGColor(gray: 1, alpha: 1))
        ctx.stroke(rect)
        ctx.setStrokeColor(NSColor.systemBlue.cgColor)
        ctx.setLineDash(phase: 0, lengths: [5/scale, 4/scale])
        ctx.stroke(rect)
    }
}
