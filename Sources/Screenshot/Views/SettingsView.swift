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
            Section("Nach der Aufnahme") {
                Toggle("Direkt im Editor öffnen", isOn: $directEdit)
                Toggle("Original automatisch kopieren", isOn: $autoCopy)
                Picker("Vorschau", selection: $duration) {
                    ForEach([4, 8, 15], id: \.self) { Text("\($0) Sekunden").tag($0) }
                    Text("Unbegrenzt").tag(0)
                }
                .disabled(directEdit)
            }
            .toggleStyle(.switch)
            UpdatesSection(services: services)
        }
        .formStyle(.grouped)
        .frame(width: 480, height: min(660, (NSScreen.main?.visibleFrame.height ?? 800) - 70))
    }
}
