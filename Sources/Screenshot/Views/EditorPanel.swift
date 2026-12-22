import SwiftUI

final class EditorPanel: NSPanel {
    let document: Document
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    init(_ document: Document, screen: NSScreen) {
        self.document = document
        let area = screen.visibleFrame
        let width = min(max(820,area.width * 0.81), min(1500,area.width - 32))
        let height = min(max(540,area.height * 0.85), area.height - 32)
        let rect = CGRect(x: area.midX-width/2, y: area.midY-height/2, width: width, height: height)
        super.init(contentRect: rect.integral, styleMask: [.borderless,.resizable], backing: .buffered, defer: false)
        title = "Mac Screenshot"
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        level = .floating
        collectionBehavior = [.fullScreenAuxiliary, .moveToActiveSpace]
        minSize = NSSize(width: 740,height: 420)
        let view = EditorView(document: document, close: { [weak self] in self?.close() },
                              copy: { [weak self] in self?.export(false) },
                              save: { [weak self] in self?.export(true) })
        let host = NSHostingView(rootView: view)
        host.sizingOptions = []
        contentView = host
    }

    override func close() {
        document.finishTyping?()
        super.close()
    }

    private func export(_ save: Bool) {
        Export.run(document, to: save ? .saveAs : .clipboard) { _ in }
    }

    override func sendEvent(_ event: NSEvent) {
        guard event.type == .keyDown else { super.sendEvent(event); return }
        if NSEvent.pressedMouseButtons & 1 != 0, let canvas = firstResponder as? DrawingView {
            if event.keyCode == 53 { canvas.cancelOperation(nil) }
            return
        }
        let key = event.charactersIgnoringModifiers?.lowercased()
        let flags = event.modifierFlags
        let typing = firstResponder is NSTextView
        if flags.contains(.command) {
            switch key {
            case "w": close(); return
            case "s": export(true); return
            case "c" where !typing: export(false); return
            case "z" where !typing: flags.contains(.shift) ? document.redo() : document.undo(); return
            case "+", "=": document.adjustZoom(1.25); return
            case "-": document.adjustZoom(0.8); return
            case "0": document.adjustZoom(nil); return
            case "q": NSApp.terminate(nil); return
            default: break
            }
        } else if !typing && flags.intersection([.option,.control]).isEmpty {
            switch event.keyCode {
            case 53:
                if document.selected != nil { document.selected = nil } else { close() }
                return
            case 51,117: document.deleteSelection(); return
            default:
                if let key, let tool = Tool(rawValue: key) { document.choose(tool); return }
            }
        }
        super.sendEvent(event)
    }
}
