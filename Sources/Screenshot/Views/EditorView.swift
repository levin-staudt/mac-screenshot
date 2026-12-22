import SwiftUI

struct EditorView: View {
    let document: Document
    let close: () -> Void
    let copy: () -> Void
    let save: () -> Void
    @Environment(\.colorScheme) var scheme
    @State private var palette = false

    var body: some View {
        Surface {
            VStack(spacing: 0) {
                header
                Divider()
                tools
                workspace
                status
            }
        }
        .frame(minWidth: 740, minHeight: 420)
    }

    private var header: some View {
        HStack(spacing: 9) {
            IconButton(symbol: "xmark", label: "Schließen (Esc)", size: 26, action: close)
                .background(.primary.opacity(0.07), in: .circle)
            VStack(alignment: .leading, spacing: 1) {
                Text("Mac Screenshot").font(.system(size: 14, weight: .semibold))
                Text(document.dimensions).font(.system(size: 11)).monospacedDigit().foregroundStyle(.secondary)
            }
            Spacer()
            if document.busy {
                ProgressView().controlSize(.small)
            } else if let feedback = document.feedback {
                Label(feedback, systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green).fontWeight(.medium)
            }
            Spacer()
            HStack(spacing: 2) {
                IconButton(symbol: "arrow.uturn.backward", label: "Rückgängig (⌘Z)", action: document.undo)
                    .disabled(!document.canUndo)
                IconButton(symbol: "arrow.uturn.forward", label: "Wiederholen (⇧⌘Z)", action: document.redo)
                    .disabled(!document.canRedo)
            }
            Divider().frame(height: 20).padding(.horizontal, 3)
            ActionButton(title: "Speichern", symbol: "square.and.arrow.down", action: save)
                .help("Als PNG speichern (⌘S)").disabled(document.busy)
            ActionButton(title: "Kopieren", symbol: "doc.on.doc", primary: true, action: copy)
                .help("In die Zwischenablage kopieren (⌘C)").disabled(document.busy)
        }
        .padding(.horizontal, 16).frame(height: 58)
        .background(WindowDrag())
    }

    private var tools: some View {
        HStack(spacing: 4) {
            ForEach(Tool.allCases, id: \.self) { tool in
                if [.pen,.crop].contains(tool) {
                    Divider().frame(height: 21).padding(.horizontal, 6)
                }
                IconButton(symbol: tool.info.icon, label: "\(tool.info.name) (\(tool.rawValue.uppercased()))",
                           active: document.tool == tool, size: 34) { document.choose(tool) }
            }
            Divider().frame(height: 21).padding(.horizontal, 7)
            Button { palette.toggle() } label: {
                HStack(spacing: 5) {
                    Circle().fill(Color(cgColor: document.color.color))
                        .overlay(Circle().strokeBorder(.primary.opacity(0.16))).frame(width: 19,height: 19)
                    Image(systemName: "chevron.down").font(.system(size: 9, weight: .bold)).foregroundStyle(.secondary)
                }.padding(6).contentShape(.rect)
            }
            .buttonStyle(.plain).help("Farbe").disabled(!document.tool.usesColor)
            .popover(isPresented: $palette, arrowEdge: .bottom) {
                HStack(spacing: 8) {
                    ForEach(Ink.allCases, id: \.self) { ink in
                        Button {
                            document.color = ink
                            palette = false
                        } label: {
                            Circle().fill(Color(cgColor: ink.color)).frame(width: 21, height: 21)
                                .overlay(Circle().strokeBorder(.primary.opacity(0.18)))
                                .padding(3).overlay(Circle().strokeBorder(document.color == ink ? Color.primary : .clear, lineWidth: 1.5))
                        }.buttonStyle(.plain)
                    }
                }.padding(13)
            }
            HStack(spacing: 1) {
                ForEach([2.5,4.0,6.0], id: \.self) { width in
                    Button { document.thickness = width } label: {
                        Circle().fill(.primary).frame(width: width*2, height: width*2)
                            .frame(width: 25, height: 25).contentShape(.rect)
                            .background(.primary.opacity(document.thickness == width ? 0.12 : 0), in: .rect(cornerRadius: 6))
                    }.buttonStyle(.plain).help(width == 4 ? "Mittel" : width < 4 ? "Dünn" : "Dick")
                }
            }.disabled(!document.tool.usesWidth)
        }
        .frame(maxWidth: .infinity).frame(height: 54)
    }

    private var workspace: some View {
        GeometryReader { geo in
            let crop = document.composition.crop
            let fit = min((geo.size.width-64)/crop.width, (geo.size.height-64)/crop.height, 1/document.unit)
            let scale = fit * document.zoom
            ScrollView([.horizontal, .vertical]) {
                ZStack(alignment: .topLeading) {
                    Image(decorative: document.image, scale: 1)
                        .resizable().interpolation(.high)
                        .frame(width: CGFloat(document.image.width)*scale, height: CGFloat(document.image.height)*scale)
                        .offset(x: -crop.minX*scale, y: -crop.minY*scale)
                        .frame(width: crop.width*scale, height: crop.height*scale, alignment: .topLeading)
                        .clipped().allowsHitTesting(false)
                    AnnotationCanvas(document: document, scale: scale, revision: document.revision,
                                     tool: document.tool, selected: document.selected)
                        .frame(width: crop.width*scale, height: crop.height*scale)
                }
                .clipped()
                .shadow(color: .black.opacity(0.23),radius: 14,y: 6)
                .padding(32)
                .frame(minWidth: geo.size.width, minHeight: geo.size.height)
            }
            .defaultScrollAnchor(.center)
            .background {
                Canvas { ctx, size in
                    var dots = Path()
                    for x in stride(from: 9.0, to: size.width, by: 18) {
                        for y in stride(from: 9.0, to: size.height, by: 18) {
                            dots.addEllipse(in: CGRect(x: x, y: y, width: 1.4, height: 1.4))
                        }
                    }
                    ctx.fill(dots, with: .color(.primary.opacity(0.105)))
                }
                .background(scheme == .dark ? Color(white: 0.09) : Color(red: 0.905,green: 0.913,blue: 0.93))
            }
        }
        .clipShape(.rect(cornerRadius: 11))
        .overlay(RoundedRectangle(cornerRadius: 11).strokeBorder(.primary.opacity(0.09)))
        .padding(.horizontal, 10)
    }

    private var status: some View {
        HStack(spacing: 9) {
            Text(document.tool.info.name).fontWeight(.semibold)
            Text(document.tool.info.hint).foregroundStyle(.secondary).lineLimit(1)
            Spacer()
            IconButton(symbol: "minus", label: "Verkleinern (⌘−)", size: 25) { document.adjustZoom(1/1.25) }
            Button { document.adjustZoom(nil) } label: {
                Text(document.zoom == 1 ? "Einpassen" : "\(Int((document.zoom*100).rounded())) %")
                    .monospacedDigit().frame(width: 67)
            }.buttonStyle(.plain).help("Einpassen (⌘0)")
            IconButton(symbol: "plus", label: "Vergrößern (⌘+)", size: 25) { document.adjustZoom(1.25) }
        }.font(.system(size: 12)).padding(.horizontal, 18).frame(height: 40)
    }
}

extension Document {
    func adjustZoom(_ factor: CGFloat?) {
        finishTyping?()
        zoom = factor.map { min(8,max(0.25,zoom * $0)) } ?? 1
    }
}

private struct WindowDrag: NSViewRepresentable {
    final class Handle: NSView {
        override func mouseDown(with event: NSEvent) { window?.performDrag(with: event) }
    }
    func makeNSView(context: Context) -> NSView { Handle() }
    func updateNSView(_ nsView: NSView, context: Context) {}
}
