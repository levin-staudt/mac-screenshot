import SwiftUI

struct SettingsView: View {
    let keys: HotKeys
    let services: AppServices
    @AppStorage("directEdit") private var directEdit = false
    @AppStorage("autoCopy") private var autoCopy = false
    @AppStorage("duration") private var duration = 8

    var body: some View {
        Form {
            GeneralSection(services: services)
            ShortcutSettings(keys: keys)
            Section {
                Toggle("Direkt im Editor öffnen", isOn: $directEdit)
                Toggle("Original automatisch kopieren", isOn: $autoCopy)
                Picker("Vorschau", selection: $duration) {
                    ForEach([4, 8, 15], id: \.self) { Text("\($0) Sekunden").tag($0) }
                    Text("Unbegrenzt").tag(0)
                }
                .disabled(directEdit)
            } header: {
                Text("Nach der Aufnahme")
            } footer: {
                if !directEdit {
                    Text("Solange die Vorschau sichtbar ist, kopiert ⌘C die Aufnahme und ⌘S speichert sie in „Downloads“. Beide Kürzel schließen die Vorschau.")
                }
            }
            .toggleStyle(.switch)
            UpdatesSection(services: services)
        }
        .formStyle(.grouped)
        .frame(width: 480, height: min(710, (NSScreen.main?.visibleFrame.height ?? 800) - 70))
    }
}
