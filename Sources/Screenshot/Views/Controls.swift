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

struct ActionButton: View {
    let title: String
    let symbol: String
    var primary = false
    var action: () -> Void
    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: symbol).font(.system(size: 13, weight: .medium))
                Text(title).font(.system(size: 13, weight: .semibold))
            }
            .padding(.horizontal, 12).frame(height: 32)
            .foregroundStyle(primary ? Color.white : .primary)
            .background(primary ? Color.accentColor : Color.primary.opacity(0.075), in: .rect(cornerRadius: 9))
            .brightness(hovered ? 0.06 : 0)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
    }
}

struct Surface<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        content
            .background(.regularMaterial)
            .clipShape(.rect(cornerRadius: 19))
            .overlay(RoundedRectangle(cornerRadius: 19).strokeBorder(.primary.opacity(0.13)))
    }
}
