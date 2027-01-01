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

/// Thin bar showing the balance against the alert threshold. The full width is twice the
/// threshold and the tick sits at the threshold, so the bar crosses the tick exactly when the
/// account is alerted. Purely visual; the status pill carries the same information in text.
struct ThresholdRail: View {
    let balance: Decimal
    let threshold: Decimal
    let isBelow: Bool

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let balanceValue = Money.doubleValue(balance)
            let thresholdValue = Money.doubleValue(threshold)
            let hasThreshold = thresholdValue > 0
            let rawFraction = hasThreshold ? balanceValue / (thresholdValue * 2) : (balanceValue > 0 ? 1 : 0)
            let fraction = CGFloat(min(max(rawFraction, 0), 1))

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.primary.opacity(0.10))
                    .frame(height: 4)
                Capsule()
                    .fill(isBelow ? Theme.danger : Theme.accent)
                    .frame(width: width * fraction, height: 4)
                if hasThreshold {
                    RoundedRectangle(cornerRadius: 1)
                        .fill(Color.primary.opacity(0.35))
                        .frame(width: 2, height: 10)
                        .offset(x: width * 0.5 - 1)
                }
            }
            .frame(height: 10)
        }
        .frame(height: 10)
        .accessibilityHidden(true)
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
