import SwiftUI

struct ShortcutSettings: View {
    let keys: HotKeys

    var body: some View {
        Section {
            ForEach(Mode.allCases, id: \.self) { mode in
                let shortcut = keys.shortcuts[mode]
                let listening = keys.recording == mode
                let conflict = shortcut != nil && !keys.registered.contains(mode)
                LabeledContent(mode.title) {
                    Button(listening ? "Drücken …" : shortcut?.label ?? "Ohne") {
                        keys.listen(mode)
                    }
                    .foregroundStyle(listening ? Color.accentColor : conflict ? .red : .primary)
                    .help(conflict ? "Kürzel ist belegt" : "Klicken und Tastenkürzel drücken")
                    .accessibilityLabel("Tastenkürzel für \(mode.title)")
                    .accessibilityValue(shortcut?.label ?? "Ohne")
                    IconButton(symbol: "arrow.counterclockwise", label: "Standard für \(mode.title) wiederherstellen", size: 23) {
                        keys.assign(.standard(mode), to: mode)
                    }.disabled(shortcut == .standard(mode) && !conflict)
                }
            }
        } header: {
            Text("Tastenkürzel")
        } footer: {
            Text(keys.message ?? (keys.recording == nil
                ? "Kürzel anklicken und neue Kombination drücken."
                : "Esc bricht ab. Mit ⌫ deaktivierst du das Kürzel."))
                .foregroundStyle(keys.message == nil ? Color.secondary : .red)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
