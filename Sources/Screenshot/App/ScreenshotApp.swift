import SwiftUI
import OSLog
import UniformTypeIdentifiers

@main
@MainActor
struct ScreenshotApp {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.setActivationPolicy(.accessory)
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, NSPopoverDelegate {
    private let logger = Logger(subsystem: "dev.levin.screenshot", category: "app")
    private let services = AppServices()
    private var settingsWindow: NSWindow?
    private let capture = Capture()
    private let popover = NSPopover()
    private var outsideClickMonitor: Any?
    private var status: NSStatusItem!
    private var hotKeys: HotKeys!
    private var latest: Document?
    private var preview: NSPanel?
    private var timer: Task<Void,Never>?
    private var hovering = false
    private var queuedAction: PreviewAction?
    private var exportingPreview = false
    private var editors = [EditorPanel]()
    private var importsInProgress = 0

    // Shared menu bar grid: 16 pt canvas, 14 pt optical width, 1.5 pt round strokes.
    private static let menuIcon: NSImage = {
        let image = NSImage(size: NSSize(width: 16, height: 16), flipped: false) { _ in
            let outline = NSBezierPath()
            for x: CGFloat in [-1, 1] {
                for y: CGFloat in [-1, 1] {
                    let corner = NSPoint(x: 8 + x * 6.25, y: 8 + y * 6.25)
                    outline.move(to: NSPoint(x: corner.x - x * 3.25, y: corner.y))
                    outline.appendArc(from: corner, to: NSPoint(x: corner.x, y: 8), radius: 1.75)
                    outline.line(to: NSPoint(x: corner.x, y: corner.y - y * 3.25))
                }
            }
            outline.lineWidth = 1.5
            outline.lineCapStyle = .round
            NSColor.black.setStroke()
            outline.stroke()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Mac Screenshot"
        return image
    }()

    func applicationDidFinishLaunching(_ notification: Notification) {
        UserDefaults.standard.register(defaults: ["duration": 8])
        installMenus()
        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = status.button {
            button.image = Self.menuIcon
            button.toolTip = "Mac Screenshot"
            button.target = self
            button.action = #selector(toggleMenu)
        }
        popover.delegate = self
        popover.behavior = .transient
        popover.animates = false
        capture.complete = { [weak self] document, screen in
            guard let self, let document else { return }
            receive(document, on: screen)
        }
        installHotKeys()
        services.updater.prepareForRestart = { [weak self] in
            guard let self else { throw CocoaError(.userCancelled) }
            try prepareForUpdate()
        }
        services.updater.resumeAfterFailure = { [weak self] in self?.installHotKeys() }
        let count = hotKeys.registered.count
        logger.notice("Registered global shortcuts: \(count)/3")
        Task { @MainActor in
            services.start()
            if !UserDefaults.standard.bool(forKey: "introduced") {
                UserDefaults.standard.set(true, forKey: "introduced")
                if !popover.isShown { toggleMenu() }
            }
        }
    }

    private func installHotKeys() {
        hotKeys = HotKeys { [weak self] mode in self?.start(mode) }
        if settingsWindow != nil {
            settingsWindow?.contentViewController = NSHostingController(
                rootView: SettingsView(keys: hotKeys, services: services))
        }
    }

    private func prepareForUpdate() throws {
        guard editors.isEmpty, !capture.running, importsInProgress == 0,
              latest?.busy != true, NSApp.modalWindow == nil else { throw UpdateError.inUse }
        if latest != nil {
            let alert = NSAlert()
            alert.messageText = "Letzte Aufnahme vor dem Neustart sichern?"
            alert.informativeText = "Beim Neustart geht die letzte Aufnahme im Arbeitsspeicher verloren. Öffne sie zum Speichern oder bestätige, dass du sie nicht mehr brauchst."
            alert.addButton(withTitle: "Aufnahme öffnen")
            alert.addButton(withTitle: "Verwerfen und neu starten")
            alert.addButton(withTitle: "Abbrechen").keyEquivalent = "\u{1b}"
            let result = alert.runModal()
            if result == .alertFirstButtonReturn, let latest { edit(latest, on: .current) }
            guard result == .alertSecondButtonReturn else { throw CocoaError(.userCancelled) }
        }
        popover.close()
        dismissPreview()
        hotKeys.stop()
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        services.updater.restarting ? .terminateCancel : .terminateNow
    }

    func applicationWillTerminate(_ notification: Notification) { hotKeys.stop() }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !popover.isShown { toggleMenu() }
        return true
    }

    private func installMenus() {
        let menu = NSMenu()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Einstellungen …", action: #selector(settings), keyEquivalent: ",").target = self
        appMenu.addItem(withTitle: "Mac Screenshot beenden", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        menu.addItem(withTitle: "Mac Screenshot", action: nil, keyEquivalent: "").submenu = appMenu
        let file = NSMenu()
        file.addItem(withTitle: "Schließen", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        menu.addItem(withTitle: "Ablage", action: nil, keyEquivalent: "").submenu = file
        let item = menu.addItem(withTitle: "Bearbeiten", action: nil, keyEquivalent: "")
        let edit = NSMenu(title: "Bearbeiten")
        for (name, action, key) in [
            ("Ausschneiden", #selector(NSText.cut(_:)), "x"),
            ("Kopieren", #selector(NSText.copy(_:)), "c"),
            ("Einsetzen", #selector(NSText.paste(_:)), "v"),
            ("Alles auswählen", #selector(NSText.selectAll(_:)), "a")
        ] { edit.addItem(withTitle: name, action: action, keyEquivalent: key) }
        item.submenu = edit
        NSApp.mainMenu = menu
    }

    @objc private func settings() {
        dismissPreview()
        popover.close()
        if settingsWindow == nil {
            let view = SettingsView(keys: hotKeys, services: services)
            let controller = NSHostingController(rootView: view)
            controller.sizingOptions = [.preferredContentSize]
            let window = NSWindow(contentViewController: controller)
            window.delegate = self
            window.styleMask = [.titled, .closable]
            window.title = "Mac Screenshot – Einstellungen"
            window.isReleasedWhenClosed = false
            window.center()
            settingsWindow = window
        }
        NSApp.activate()
        // Open above any floating editor, then return to normal when focus changes.
        settingsWindow?.level = editors.isEmpty ? .normal : .floating
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    func windowDidResignKey(_ notification: Notification) {
        if notification.object as? NSWindow === settingsWindow {
            hotKeys.cancel()
            settingsWindow?.level = .normal
        }
    }

    func popoverDidShow(_ notification: Notification) {
        // A status item can show its popover while another app stays active.
        // In that case a click there doesn't cause us to resign active.
        guard outsideClickMonitor == nil else { return }
        outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        ) { [weak self] _ in
            self?.popover.performClose(nil)
        }
    }

    func popoverDidClose(_ notification: Notification) {
        if let outsideClickMonitor {
            NSEvent.removeMonitor(outsideClickMonitor)
            self.outsideClickMonitor = nil
        }
        popover.contentViewController = nil
    }

    @objc private func toggleMenu() {
        guard !services.updater.restarting else { return }
        if popover.isShown { popover.close(); return }
        guard let button = status.button else { return }
        let view = MenuContent(hotKeys: hotKeys, latest: latest, services: services,
            settings: { [weak self] in self?.settings() },
            capture: { [weak self] in self?.start($0) },
            edit: { [weak self] in
                guard let self, let latest else { return }
                edit(latest, on: .current)
            },
            open: { [weak self] in self?.openImage() },
            clear: { [weak self] in
                guard let self else { return }
                dismissPreview()
                editors.first { $0.document === latest }?.close()
                latest = nil
                popover.close()
            })
        popover.contentViewController = NSHostingController(rootView: view)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        if !popover.isShown { logger.error("Could not present status menu") }
    }

    private func start(_ mode: Mode) {
        guard !services.updater.restarting, NSApp.modalWindow == nil else { return }
        popover.close()
        dismissPreview()
        capture.start(mode)
    }

    private func openImage() {
        dismissPreview()
        popover.close()
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        NSApp.activate()
        if panel.runModal() == .OK, let url = panel.url { loadImage(url) }
    }

    func application(_ sender: NSApplication, open urls: [URL]) {
        if let url = urls.first { loadImage(url) }
    }

    private func loadImage(_ url: URL) {
        guard !services.updater.restarting else { return }
        importsInProgress += 1
        Task {
            defer { importsInProgress -= 1 }
            let image = await Task.detached(priority: .userInitiated) { () -> CGImage? in
                guard let source = CGImageSourceCreateWithURL(url as CFURL,nil) else { return nil }
                let options: [CFString:Any] = [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceCreateThumbnailWithTransform: true,
                    kCGImageSourceShouldCacheImmediately: true
                ]
                return CGImageSourceCreateThumbnailAtIndex(source,0,options as CFDictionary)
            }.value
            guard let image else { showError(RenderError.failed); return }
            let doc = Document(image: image, scale: NSScreen.current.backingScaleFactor)
            latest = doc
            edit(doc, on: .current)
        }
    }

    private func receive(_ document: Document, on screen: NSScreen) {
        latest = document
        if UserDefaults.standard.bool(forKey: "directEdit") {
            edit(document, on: screen)
        } else {
            preview(document, on: screen)
        }
        if UserDefaults.standard.bool(forKey: "autoCopy") {
            let panel = preview
            Export.run(document, to: .clipboard) { [weak self] success in
                guard let self, let panel, preview === panel, let action = queuedAction else { return }
                queuedAction = nil
                if action == .copy {
                    if success { dismissPreview() } else { scheduleDismissal() }
                } else {
                    exportPreview(document, to: .downloads(.downloadsDirectory))
                }
            }
        }
    }

    private func edit(_ document: Document, on screen: NSScreen) {
        popover.close()
        dismissPreview()
        let panel: EditorPanel
        if let existing = editors.first(where: { $0.document === document }) {
            panel = existing
        } else {
            panel = EditorPanel(document, screen: screen)
            panel.delegate = self
            editors.append(panel)
        }
        NSApp.activate()
        panel.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        if notification.object as? NSWindow === settingsWindow {
            hotKeys.cancel()
            services.updater.close()
            settingsWindow = nil
            return
        }
        guard let panel = notification.object as? EditorPanel else { return }
        editors.removeAll { $0 === panel }
    }

    private func preview(_ document: Document, on screen: NSScreen) {
        dismissPreview()
        let view = PreviewView(document: document,
            edit: { [weak self] in self?.edit(document, on: screen) },
            save: { [weak self] in self?.exportPreview(document, to: .saveAs) },
            copy: { [weak self] in self?.exportPreview(document, to: .clipboard) },
            close: { [weak self] in self?.dismissPreview() },
            hover: { [weak self] value in
                self?.hovering = value
                self?.scheduleDismissal()
            })
        let host = NSHostingView(rootView: view)
        let size = host.fittingSize
        let area = screen.visibleFrame
        let frame = CGRect(x: area.maxX-size.width-20, y: area.minY+20, width: size.width, height: size.height)
        let panel = NSPanel(contentRect: frame, styleMask: [.borderless,.nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary]
        panel.contentView = host
        preview = panel
        panel.orderFrontRegardless()
        bindPreview(document)
        scheduleDismissal()
    }

    private func bindPreview(_ document: Document) {
        hotKeys.beginPreview { [weak self] action in
            guard let self, preview?.isVisible == true, !exportingPreview else { return }
            if document.busy {
                // Auto-copy may still be encoding a large capture. Finish it once.
                queuedAction = queuedAction ?? action
                timer?.cancel()
                return
            }
            exportPreview(document, to: action == .copy ? .clipboard : .downloads(.downloadsDirectory))
        }
    }

    private func exportPreview(_ document: Document, to destination: Export.Destination) {
        guard let panel = preview, !document.busy, !exportingPreview else { return }
        timer?.cancel()
        exportingPreview = true
        hotKeys.endPreview()
        if case .saveAs = destination { panel.orderOut(nil) }
        Export.run(document, to: destination) { [weak self] success in
            guard let self, panel === preview else { return }
            if success { dismissPreview() }
            else {
                exportingPreview = false
                panel.orderFrontRegardless()
                bindPreview(document)
                scheduleDismissal()
            }
        }
    }

    private func scheduleDismissal() {
        timer?.cancel()
        let duration = UserDefaults.standard.integer(forKey: "duration")
        guard preview != nil, !exportingPreview, queuedAction == nil, !hovering, duration > 0 else { return }
        timer = Task { [weak self] in
            try? await Task.sleep(for: .seconds(duration))
            if !Task.isCancelled { self?.dismissPreview() }
        }
    }

    private func dismissPreview() {
        timer?.cancel()
        hotKeys.endPreview()
        queuedAction = nil
        exportingPreview = false
        preview?.orderOut(nil)
        preview = nil
        hovering = false
    }
}
