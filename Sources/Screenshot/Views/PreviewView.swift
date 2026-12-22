import SwiftUI

struct PreviewView: View {
    let document: Document
    let edit: () -> Void
    let save: () -> Void
    let copy: () -> Void
    let close: () -> Void
    let hover: (Bool) -> Void

    var body: some View {
        Surface {
            VStack(spacing: 10) {
                ZStack(alignment: .topTrailing) {
                    Button(action: edit) {
                        Image(decorative: document.image, scale: document.unit)
                            .resizable().interpolation(.medium).scaledToFit()
                            .frame(width: 284, height: 150)
                            .background(.quaternary.opacity(0.5))
                            .clipShape(.rect(cornerRadius: 18, style: .continuous))
                            .contentShape(.rect)
                    }.buttonStyle(.plain).help("Im Editor öffnen")
                    IconButton(symbol: "xmark", label: "Ausblenden", size: 24, action: close)
                        .background(.regularMaterial, in: .circle)
                        .padding(7)
                }
                HStack(spacing: 5) {
                    Button(action: edit) {
                        PanelTitle(symbol: "pencil.and.outline", tint: .blue, title: "Bearbeiten",
                                   detail: document.dimensions)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("Im Editor öffnen")
                    Spacer()
                    if document.busy {
                        ProgressView().controlSize(.small)
                    } else if document.feedback != nil {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                    }
                    IconButton(symbol: "doc.on.doc", label: "Kopieren (⌘C)", size: 32, action: copy)
                    IconButton(symbol: "square.and.arrow.down", label: "Speichern unter … (⌘S direkt in Downloads)", size: 32, action: save)
                }.disabled(document.busy).padding(.horizontal, 2)
            }.padding(12)
        }
        .onHover(perform: hover)
    }
}
