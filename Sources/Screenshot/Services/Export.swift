import AppKit
import UniformTypeIdentifiers

@MainActor
enum Export {
    enum Destination: Sendable {
        case clipboard, saveAs, downloads(URL)
    }

    // Exclusive creation avoids replacing another capture taken in the same second.
    nonisolated static func writeDownload(_ data: Data, in folder: URL, date: Date) throws -> URL {
        let stem = filename(date)
        var number = 1
        while true {
            let suffix = number == 1 ? "" : " (\(number))"
            let url = folder.appending(component: stem + suffix + ".png")
            do {
                try data.write(to: url, options: .withoutOverwriting)
                return url
            } catch CocoaError.fileWriteFileExists {
                number += 1
            }
        }
    }

    nonisolated private static func filename(_ date: Date) -> String {
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.dateFormat = "yyyy-MM-dd 'um' HH.mm.ss"
        return "Screenshot \(format.string(from: date))"
    }

    static func run(_ document: Document, to destination: Destination, pasteboard: NSPasteboard = .general,
                    done: @escaping (Bool) -> Void) {
        guard !document.busy else { return }
        document.finishTyping?()
        document.busy = true
        document.feedback = nil
        let date = document.date
        var url: URL?
        if case .saveAs = destination {
            let panel = NSSavePanel()
            panel.allowedContentTypes = [.png]
            panel.canCreateDirectories = true
            panel.nameFieldStringValue = filename(date) + ".png"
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
                    if case .downloads(let folder) = destination {
                        _ = try writeDownload(data, in: folder, date: date)
                    }
                    return data
                }.value
                document.cachePNG(data, revision: revision)
                if case .clipboard = destination {
                    pasteboard.clearContents()
                    guard pasteboard.setData(data, forType: .png) else { throw RenderError.failed }
                    document.feedback = "Kopiert"
                } else {
                    document.feedback = "Gespeichert"
                }
                document.busy = false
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
