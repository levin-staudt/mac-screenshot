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
                Button { capture(.area) } label: {
                    HStack(spacing: 10) {
                        PanelTitle(symbol: "viewfinder", tint: .orange, title: Mode.area.title,
                                   detail: "Auswahl aufziehen")
                        Spacer(minLength: 4)
                        shortcut(.area)
                    }
                }
                .buttonStyle(PanelButtonStyle())
                Divider()
                captureRow(.window)
                captureRow(.display)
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
                        if latest == nil {
                            PanelTitle(symbol: "photo", tint: .blue, title: "Bild öffnen …",
                                       detail: "Im Editor bearbeiten")
                        } else {
                            RowLabel(title: "Bild öffnen …", symbol: "photo")
                        }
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
            Menu {
                Button("Einstellungen …", systemImage: "gearshape", action: settings)
                    .keyboardShortcut(",")
                Button("Nach Updates suchen …", systemImage: "arrow.triangle.2.circlepath") {
                    services.updater.check()
                    settings()
                }
                .disabled(services.updater.busy)
                Divider()
                Button("Mac Screenshot beenden") { NSApp.terminate(nil) }
                    .keyboardShortcut("q")
            } label: {
                Label("Weitere Optionen", systemImage: "ellipsis.circle")
                    .labelStyle(.iconOnly)
                    .font(.system(size: 18))
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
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
