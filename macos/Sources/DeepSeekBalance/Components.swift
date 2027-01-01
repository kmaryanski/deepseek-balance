import SwiftUI

/// Small rounded icon tile used at the start of setting rows and the header.
struct GlyphTile: View {
    let systemName: String
    var color: Color = Theme.accent

    var body: some View {
        RoundedRectangle(cornerRadius: 6, style: .continuous)
            .fill(color.opacity(0.13))
            .frame(width: Theme.tileSize, height: Theme.tileSize)
            .overlay(
                Image(systemName: systemName)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(color)
            )
            .accessibilityHidden(true)
    }
}

/// One settings line: icon tile, title, trailing control.
struct SettingRow<Trailing: View>: View {
    let icon: String
    let title: String
    private let trailing: () -> Trailing

    init(icon: String, title: String, @ViewBuilder trailing: @escaping () -> Trailing) {
        self.icon = icon
        self.title = title
        self.trailing = trailing
    }

    var body: some View {
        HStack(spacing: 8) {
            GlyphTile(systemName: icon)
            Text(title)
                .font(.system(size: 13))
                .lineLimit(1)
            Spacer(minLength: 8)
            trailing()
        }
    }
}

/// Capsule status label: colored dot + text, with a soft tinted background.
struct StatusPill: View {
    let text: String
    let color: Color

    var body: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(color)
                .frame(width: 6, height: 6)
            Text(text)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(color)
                .lineLimit(1)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(Capsule().fill(color.opacity(0.13)))
        .accessibilityElement(children: .combine)
    }
}

/// Inline message strip with an optional trailing action.
struct Banner: View {
    let icon: String
    let text: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(Theme.warning)
            Text(text)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(.link)
                    .font(.system(size: 11, weight: .medium))
            }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 7)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.primary.opacity(0.05)))
    }
}

/// Rounded button matching the fields. Primary actions are filled with the system accent
/// color and white text, like a standard macOS default button; secondary actions (Cancel,
/// Quit, Change API Key) use a neutral light fill and label text.
struct SoftButtonStyle: ButtonStyle {
    var prominent = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(prominent ? Color.white : Color.primary.opacity(0.85))
            .padding(.horizontal, 11)
            .frame(height: 26)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(prominent ? Theme.systemAccent : Color.primary.opacity(0.07))
            )
            .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
            .opacity(configuration.isPressed ? 0.72 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// Soft-filled rounded field background shared by the threshold field and the API key field.
struct FieldBackground: ViewModifier {
    var borderColor: Color = .clear

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 8)
            .frame(height: Theme.fieldHeight)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(Color.primary.opacity(0.06))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .strokeBorder(borderColor, lineWidth: 1)
            )
    }
}

extension View {
    func fieldBackground(borderColor: Color = .clear) -> some View {
        modifier(FieldBackground(borderColor: borderColor))
    }
}
