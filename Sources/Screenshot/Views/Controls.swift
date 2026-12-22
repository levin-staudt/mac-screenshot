import SwiftUI

struct IconButton: View {
    let symbol: String
    let label: String
    var active = false
    var size: CGFloat = 30
    var action: () -> Void
    @State private var hovered = false
    @Environment(\.isEnabled) private var enabled

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size * 0.49, weight: .medium))
                .foregroundStyle(active ? Color.white : .primary.opacity(enabled ? 0.86 : 0.28))
                .frame(width: size, height: size)
                .background(active ? Color.accentColor : Color.primary.opacity(hovered && enabled ? 0.1 : 0), in: .rect(cornerRadius: 8))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .accessibilityLabel(label)
        .help(label)
    }
}

struct Surface<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        content
            .background(.regularMaterial)
            .clipShape(.rect(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(.primary.opacity(0.13)))
    }
}
