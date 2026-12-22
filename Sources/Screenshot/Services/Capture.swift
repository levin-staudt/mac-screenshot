import AppKit
@preconcurrency import ScreenCaptureKit

enum Mode: Int, CaseIterable {
    case area = 1, window, display
    var title: String {
        switch self {
        case .area: "Bereich aufnehmen"
        case .window: "Fenster aufnehmen"
        case .display: "Bildschirm aufnehmen"
        }
    }
    var symbol: String {
        switch self {
        case .area: "rectangle.dashed"
        case .window: "macwindow"
        case .display: "display"
        }
    }
}

extension NSScreen {
    var displayID: CGDirectDisplayID {
        (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
    }
    static var current: NSScreen {
        screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? main ?? screens[0]
    }
}

@MainActor
final class Capture {
    var complete: ((Document?, NSScreen) -> Void)?
    private var panels = [NSPanel]()
    private(set) var running = false
    private var filters: [CGDirectDisplayID: SCContentFilter] = [:]

    init() {
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(resetDisplays),
                                                         name: NSWorkspace.didWakeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(resetDisplays),
                                               name: NSApplication.didChangeScreenParametersNotification, object: nil)
    }

    @objc private func resetDisplays() {
        filters.removeAll()
        if let screen = panels.first?.screen ?? NSScreen.main, !panels.isEmpty {
            dismiss()
            finish(nil, on: screen)
        }
    }

    func start(_ mode: Mode) {
        guard !running else { return }
        running = true
        let target = NSScreen.current
        Task {
            do {
                guard CGPreflightScreenCaptureAccess() || CGRequestScreenCaptureAccess() else {
                    permissionAlert()
                    finish(nil, on: target)
                    return
                }
                let screens = mode == .display ? [target] : NSScreen.screens
                let (snapshots, windows) = try await frames(screens, mode: mode)
                guard let first = snapshots.first else { throw RenderError.failed }
                if mode == .display {
                    finish(Document(image: first.1, scale: target.backingScaleFactor), on: target)
                    return
                }
                // Prepare the complete first frame on every display before ordering any panel in.
                panels = snapshots.map { selectionPanel(mode, $0.1, $0.0, windows) }
                for panel in panels { panel.orderFrontRegardless() }
                (panels.first { $0.screen == target } ?? panels.first)?.makeKey()
            } catch {
                finish(nil, on: target)
                showError(error)
            }
        }
    }

    private typealias Frame = (NSScreen, CGImage)

    private func frames(_ screens: [NSScreen], mode: Mode) async throws -> ([Frame], [SCWindow]) {
        // Reuse only the display configuration, never the pixels or window list.
        if mode != .window, screens.allSatisfy({ filters[$0.displayID] != nil }) {
            do {
                return (try await snapshots(screens, using: filters), [])
            } catch {
                filters.removeAll()
            }
        }
        let content = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true)
        let own = content.applications.filter { $0.processID == ProcessInfo.processInfo.processIdentifier }
        var fresh: [CGDirectDisplayID: SCContentFilter] = [:]
        for display in content.displays {
            let filter = SCContentFilter(display: display, excludingApplications: own, exceptingWindows: [])
            filter.includeMenuBar = true
            fresh[display.displayID] = filter
        }
        filters = own.isEmpty ? [:] : fresh
        let windows = mode == .window ? orderedWindows(content) : []
        return (try await snapshots(screens, using: fresh), windows)
    }

    private func snapshots(_ screens: [NSScreen], using filters: [CGDirectDisplayID: SCContentFilter]) async throws -> [Frame] {
        let requests = screens.compactMap { screen -> (NSScreen, Task<CGImage, Error>)? in
            guard let filter = filters[screen.displayID] else { return nil }
            return (screen, Task { try await Self.snapshot(filter) })
        }
        var frames: [Frame] = []
        for (screen, request) in requests {
            frames.append((screen, try await request.value))
        }
        return frames
    }

    // WindowServer supplies front-to-back order for overlapping windows.
    private func orderedWindows(_ content: SCShareableContent) -> [SCWindow] {
        let eligible = content.windows.filter {
            $0.windowLayer == 0 && $0.isOnScreen && $0.frame.width > 5 && $0.frame.height > 5 &&
            $0.owningApplication?.processID != ProcessInfo.processInfo.processIdentifier
        }
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly,.excludeDesktopElements], kCGNullWindowID)
                as? [[String:Any]] else { return eligible }
        let byID = Dictionary(grouping: eligible, by: \.windowID)
        let sorted = list.compactMap { info -> SCWindow? in
            guard let id = info[kCGWindowNumber as String] as? CGWindowID else { return nil }
            return byID[id]?.first
        }
        return sorted.isEmpty ? eligible : sorted
    }

    private static func snapshot(_ filter: SCContentFilter) async throws -> CGImage {
        let config = SCStreamConfiguration()
        config.showsCursor = false
        config.ignoreShadowsSingleWindow = true
        config.width = Int((filter.contentRect.width * CGFloat(filter.pointPixelScale)).rounded())
        config.height = Int((filter.contentRect.height * CGFloat(filter.pointPixelScale)).rounded())
        return try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
    }

    private func selectionPanel(_ mode: Mode, _ image: CGImage, _ screen: NSScreen, _ windows: [SCWindow]) -> OverlayPanel {
        let panel = OverlayPanel(contentRect: screen.frame, styleMask: [.borderless,.nonactivatingPanel], backing: .buffered, defer: false)
        panel.animationBehavior = .none
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .screenSaver
        panel.collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary]
        panel.acceptsMouseMovedEvents = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        let origin = CGDisplayBounds(screen.displayID).origin
        let targets = windows.map { $0.frame.offsetBy(dx: -origin.x, dy: -origin.y) }
        let view = SelectionView(frame: CGRect(origin: .zero, size: screen.frame.size),
                                 mode: mode, image: image, targets: targets)
        view.done = { [weak self] rect, index in
            guard let self else { return }
            dismiss()
            if let index {
                let filter = SCContentFilter(desktopIndependentWindow: windows[index])
                Task {
                    do {
                        let result = try await Self.snapshot(filter)
                        finish(Document(image: result, scale: CGFloat(filter.pointPixelScale)), on: screen)
                    } catch {
                        finish(nil, on: screen)
                        showError(error)
                    }
                }
            } else if let rect, let part = Self.area(from: image, rect: rect) {
                finish(Document(image: part, scale: screen.backingScaleFactor), on: screen)
            } else {
                finish(nil, on: screen)
            }
        }
        panel.contentView = view
        panel.makeFirstResponder(view)
        view.updatePointer()
        panel.displayIfNeeded()
        return panel
    }

    // A subimage retains its entire source. Detach small selections so that the
    // display surface can be released as soon as the selection panels disappear.
    nonisolated static func area(from image: CGImage, rect: CGRect) -> CGImage? {
        guard let part = image.cropping(to: rect) else { return nil }
        guard part.width * part.height < image.width * image.height / 2,
              let space = image.colorSpace,
              let ctx = CGContext(data: nil, width: part.width, height: part.height,
                                  bitsPerComponent: image.bitsPerComponent, bytesPerRow: 0,
                                  space: space, bitmapInfo: image.bitmapInfo.rawValue) else { return part }
        ctx.setBlendMode(.copy)
        ctx.draw(part, in: CGRect(x: 0,y: 0,width: part.width,height: part.height))
        return ctx.makeImage() ?? part
    }

    private func dismiss() {
        for panel in panels { panel.orderOut(nil); panel.contentView = nil }
        panels.removeAll()
    }

    private func finish(_ document: Document?, on screen: NSScreen) {
        running = false
        complete?(document,screen)
    }

    private func permissionAlert() {
        NSApp.activate()
        let alert = NSAlert()
        alert.messageText = "Bildschirmaufnahme erlauben"
        alert.informativeText = "Aktiviere „Mac Screenshot“ unter Datenschutz & Sicherheit → Bildschirm- & Systemaudioaufnahme. Falls macOS danach fragt, starte die App neu."
        alert.addButton(withTitle: "Einstellungen öffnen")
        alert.addButton(withTitle: "Später")
        if alert.runModal() == .alertFirstButtonReturn {
            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!)
        }
    }
}

@MainActor
func showError(_ error: Error) {
    NSApp.activate()
    NSAlert(error: error).runModal()
}
