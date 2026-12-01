import SwiftUI

/// Shown while a trial is open (1.3): says what the dashed ochre bridges
/// are, and offers the two ways out. Styled as the hint banner's sibling, so
/// it sits in the same slot on every layout.
struct TrialBar: View {
    var onKeep: () -> Void
    var onDiscard: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                // The dashed stroke itself, so the bar names what it explains.
                DashedStroke()
                    .stroke(Theme.trial, style: StrokeStyle(lineWidth: 3, dash: [6, 4]))
                    .frame(width: 30, height: 3)
                    .accessibilityHidden(true)
                Text("Trying an idea")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.trial)
            }
            Text("Dashed bridges are the guess. Follow it; if it breaks, discard it and the board goes back to where you began.")
                .font(.subheadline)
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                button("Discard", filled: false, action: onDiscard)
                button("Keep", filled: true, action: onKeep)
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Theme.surface)
                .shadow(color: .black.opacity(0.08), radius: 12, y: 4)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(Theme.trial.opacity(0.5), lineWidth: 1)
        )
        .padding(.horizontal, 16)
        .frame(maxWidth: Metrics.column)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("trialBar")
    }

    private func button(_ title: String, filled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(filled ? Theme.onBridge : Theme.bridge)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(
                    RoundedRectangle(cornerRadius: 10)
                        .fill(filled ? Theme.bridge : Theme.bridgeWash)
                )
        }
        .buttonStyle(.hashi)
    }
}

/// One horizontal line through the middle of its frame.
private nonisolated struct DashedStroke: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return path
    }
}
