import AppKit
import UniformTypeIdentifiers

@MainActor
enum Export {
    static func run(_ document: Document, save: Bool, pasteboard: NSPasteboard = .general, done: @escaping (Bool) -> Void) {
        guard !document.busy else { return }
        document.finishTyping?()
        document.busy = true
        document.feedback = nil
        var url: URL?
        if save {
            let panel = NSSavePanel()
            panel.allowedContentTypes = [.png]
            panel.canCreateDirectories = true
            let format = DateFormatter()
            format.dateFormat = "yyyy-MM-dd 'um' HH.mm.ss"
            panel.nameFieldStringValue = "Screenshot \(format.string(from: document.date)).png"
            NSApp.activate()
            guard panel.runModal() == .OK, let file = panel.url else {
                document.busy = false
                done(false)
                return
            }
            url = file
        }
        let composition = document.composition
        let image = document.image
        let revision = document.revision
        let cached = document.cachedPNG
        Task {
            do {
                let data = try await Task.detached(priority: .userInitiated) { [url] in
                    let data = try cached ?? composition.png(image)
                    if let url { try data.write(to: url, options: .atomic) }
                    return data
                }.value
                document.cachePNG(data, revision: revision)
                if !save {
                    pasteboard.clearContents()
                    guard pasteboard.setData(data, forType: .png) else { throw RenderError.failed }
                }
                document.busy = false
                document.feedback = save ? "Gespeichert" : "Kopiert"
                done(true)
                try? await Task.sleep(for: .seconds(1.6))
                document.feedback = nil
            } catch {
                document.busy = false
                done(false)
                showError(error)
            }
        }
    }
}
