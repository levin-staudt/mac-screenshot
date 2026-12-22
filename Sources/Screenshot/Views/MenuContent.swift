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
        VStack(spacing: 0) {
            HStack(spacing: 7) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 34, height: 34)
                Text(services.name).font(.title3.weight(.semibold))
                Spacer()
                IconButton(symbol: "gearshape", label: "Einstellungen", action: settings)
                    .keyboardShortcut(",")
            }.padding(.horizontal, 12).padding(.vertical, 10)
            Divider()
            VStack(spacing: 1) {
                ForEach(Mode.allCases, id: \.self) { mode in
                    MenuRow(title: mode.title, symbol: mode.symbol, shortcut: hotKeys.menuLabel(mode)) {
                        capture(mode)
                    }
                }
            }.padding(7)
            Divider()
            VStack(spacing: 1) {
                if let latest {
                    HStack(spacing: 0) {
                        MenuRow(title: "Letzte Aufnahme", symbol: "clock.arrow.circlepath", shortcut: "", action: edit)
                            .help(latest.dimensions)
                        IconButton(symbol: "trash", label: "Letzte Aufnahme verwerfen", size: 28, action: clear)
                    }
                }
                MenuRow(title: "Bild öffnen …", symbol: "photo", shortcut: "", action: open)
            }.padding(7)
            Divider()
            HStack {
                if let release = services.updates.available {
                    Link(destination: release.page(repository: services.repository)) {
                        Label("Update \(release.version)", systemImage: "arrow.down.circle.fill")
                    }
                } else {
                    Text("Version \(services.updates.current)").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button("Beenden") { NSApp.terminate(nil) }
                    .buttonStyle(.plain).foregroundStyle(.secondary).keyboardShortcut("q")
            }.padding(.horizontal, 17).padding(.vertical, 12)
        }.frame(width: 328).fixedSize(horizontal: false, vertical: true)
    }
}

private struct MenuRow: View {
    let title: String
    let symbol: String
    let shortcut: String
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 11) {
                Image(systemName: symbol).font(.system(size: 15, weight: .medium))
                    .foregroundStyle(hover ? .white : Color.accentColor).frame(width: 21)
                Text(title).font(.system(size: 13, weight: .medium))
                Spacer()
                if !shortcut.isEmpty {
                    Text(shortcut).font(.system(size: 12, weight: .medium))
                        .foregroundStyle(hover ? .white : .secondary)
                        .padding(.horizontal, 6).padding(.vertical, 3)
                        .background(.primary.opacity(0.06), in: .rect(cornerRadius: 5))
                }
            }
            .foregroundStyle(hover ? Color.white : .primary)
            .padding(.horizontal, 10).frame(height: 37)
            .background(hover ? Color.accentColor : .clear, in: .rect(cornerRadius: 8))
            .contentShape(.rect)
        }.buttonStyle(.plain).onHover { hover = $0 }
    }
}
