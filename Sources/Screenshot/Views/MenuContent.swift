import SwiftUI

struct MenuContent: View {
    let hotKeys: HotKeys
    let latest: Document?
    let services: AppServices
    let settings: () -> Void
    let capture: (Mode) -> Void
    let edit: () -> Void
    let open: () -> Void
    let clear: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            header
            ControlGroupBox {
                ForEach(Mode.allCases, id: \.self) { mode in
                    captureRow(mode)
                }
            }
            ControlGroupBox {
                if let latest {
                    HStack(spacing: 8) {
                        Button(action: edit) {
                            PanelTitle(symbol: "pencil.and.outline", tint: .blue,
                                       title: "Letzte Aufnahme", detail: latest.dimensions)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .buttonStyle(PanelButtonStyle())
                        .help("Im Editor öffnen")
                        IconButton(symbol: "trash", label: "Letzte Aufnahme verwerfen", size: 28, action: clear)
                    }
                    Divider()
                }
                Button(action: open) {
                    HStack {
                        RowLabel(title: "Bild öffnen …", symbol: "photo")
                        Spacer()
                        Image(systemName: "chevron.right").font(.caption.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                }
                .buttonStyle(PanelButtonStyle())
            }
        }
        .padding(12)
        .frame(width: 354)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var header: some View {
        HStack(spacing: 8) {
            Text(services.name).font(.title3.weight(.semibold))
            Spacer()
            if let release = services.updater.checks.available {
                Button(action: settings) {
                    Label("Update \(release.version)", systemImage: "arrow.down.circle.fill")
                        .lineLimit(1)
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.tint)
                .help("Verfügbare Version anzeigen")
            }
            OptionsButton(updater: services.updater, settings: settings)
                .frame(width: 28, height: 28)
                .help("Weitere Optionen")
        }
        .padding(.leading, 6)
        .padding(.trailing, 2)
        .padding(.bottom, 2)
    }

    private func captureRow(_ mode: Mode) -> some View {
        Button { capture(mode) } label: {
            HStack {
                RowLabel(title: mode.title, symbol: mode.symbol)
                Spacer(minLength: 4)
                shortcut(mode)
            }
        }
        .buttonStyle(PanelButtonStyle())
    }

    private func shortcut(_ mode: Mode) -> some View {
        Text(hotKeys.menuLabel(mode))
            .font(.callout.monospacedDigit())
            .foregroundStyle(.secondary)
            .lineLimit(1)
    }
}

private struct PanelButtonStyle: ButtonStyle {
    @State private var hovered = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 7).padding(.vertical, 5)
            .contentShape(Rectangle())
            .background(.primary.opacity(configuration.isPressed ? 0.13 : hovered ? 0.07 : 0),
                        in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .onHover { hovered = $0 }
            .padding(.horizontal, -7).padding(.vertical, -5)
    }
}

// SwiftUI's Menu starts tracking on mouse-down. The first activation of the
// status popover can then cancel tracking. Open the menu on mouse-up instead.
private struct OptionsButton: NSViewRepresentable {
    let updater: UpdateStore
    let settings: () -> Void

    func makeNSView(context: Context) -> NSButton {
        let button = NSButton()
        button.title = ""
        button.image = NSImage(systemSymbolName: "ellipsis.circle", accessibilityDescription: "Weitere Optionen")?
            .withSymbolConfiguration(.init(pointSize: 18, weight: .regular))
        button.isBordered = false
        button.imagePosition = .imageOnly
        button.target = context.coordinator
        button.action = #selector(Coordinator.show(_:))
        button.sendAction(on: .leftMouseUp)
        button.setAccessibilityRole(.menuButton)
        button.setAccessibilityLabel("Weitere Optionen")
        return button
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func updateNSView(_ button: NSButton, context: Context) {
        context.coordinator.options = self
    }

    @MainActor final class Coordinator: NSObject {
        var options: OptionsButton
        init(_ options: OptionsButton) { self.options = options }

        @objc func show(_ button: NSButton) {
            let menu = NSMenu()
            menu.autoenablesItems = false

            let settings = menu.addItem(withTitle: "Einstellungen …", action: #selector(preferences), keyEquivalent: ",")
            settings.target = self
            settings.image = NSImage(systemSymbolName: "gearshape", accessibilityDescription: nil)

            let updates = menu.addItem(withTitle: "Nach Updates suchen …", action: #selector(check), keyEquivalent: "")
            updates.image = NSImage(systemSymbolName: "arrow.triangle.2.circlepath", accessibilityDescription: nil)
            updates.target = self
            updates.isEnabled = !options.updater.busy

            menu.addItem(.separator())
            menu.addItem(withTitle: "Mac Screenshot beenden", action: #selector(NSApplication.terminate(_:)),
                         keyEquivalent: "q").target = NSApp

            let bottom = button.isFlipped ? button.bounds.maxY : button.bounds.minY
            menu.popUp(positioning: nil, at: NSPoint(x: button.bounds.minX, y: bottom), in: button)
        }

        @objc func preferences() { options.settings() }
        @objc func check() {
            options.updater.check()
            options.settings()
        }
    }
}
