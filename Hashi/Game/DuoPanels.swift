import SwiftUI

// The pieces a regular-width screen has room for (an iPad, an iPhone Duo
// open): how far the bridges have come, the quiet session card beside the
// board, and Undo/Hint as wide tiles on the bottom edge.

/// "18 of 26 bridges", and how many islands are complete. The total is the
/// clues' sum halved, which the board already shows, so it spoils nothing.
struct BridgeProgressCard: View {
    let game: HashiGame

    var body: some View {
        let drawn = game.board.bridges.reduce(0, +)
        let total = game.puzzle.solution.reduce(0, +)
        let islands = game.puzzle.islands.count
        let complete = (0..<islands).filter { game.isSatisfied($0) }.count
        VStack(alignment: .leading, spacing: 4) {
            Text("\(drawn) of \(total) bridges")
                .font(.headline)
                .foregroundStyle(Theme.ink)
                .monospacedDigit()
            Text(complete == 0
                 ? "Drag from an island toward a neighbor to lay a bridge."
                 : "\(complete) of \(islands) islands have all their bridges.")
                .font(.subheadline)
                .foregroundStyle(Theme.inkSoft)
                .lineLimit(2, reservesSpace: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        // Opaque: through 0.7 the wave lines showed behind the text, and the
        // audit, which reads pixels, failed it on contrast (measured 6.1:1).
        .background(RoundedRectangle(cornerRadius: 16).fill(Theme.surface))
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
        .accessibilityElement(children: .combine)
    }
}

/// The quiet card beside the board: the best time at this size and
/// difficulty, the daily streak, the next lesson.
struct HashiSessionCard: View {
    let boardSize: BoardSize
    let difficulty: Difficulty

    @Environment(ProgressStore.self) private var progress
    @Environment(MasteryTracker.self) private var mastery
    @Environment(TodayClock.self) private var clock

    var body: some View {
        let best = progress.bestTime(size: boardSize, difficulty: difficulty)
        let streak = progress.displayStreak(today: clock.today)
        let next = Technique.allCases.first { !mastery.record(for: $0).lessonCompleted }
        VStack(spacing: 0) {
            // The header names the size and difficulty this best belongs to.
            row("Best time", best.map(TimeFormatting.clock) ?? "none yet")
            Theme.hairline.frame(height: 1)
            row("Daily streak", streak == 1 ? "1 day" : "\(streak) days")
            if let next {
                Theme.hairline.frame(height: 1)
                row("Next lesson", next.displayName)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 2)
        // A ground of its own, for the same reason as the progress card: text
        // straight on the waves reads as low contrast to the audit.
        .background(RoundedRectangle(cornerRadius: 16).fill(Theme.surface))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Theme.hairline, lineWidth: 1))
        .padding(.horizontal, 16)
        .accessibilityElement(children: .combine)
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label).foregroundStyle(Theme.inkSoft)
            Spacer(minLength: 12)
            Text(value).fontWeight(.semibold).foregroundStyle(Theme.ink).monospacedDigit()
                .multilineTextAlignment(.trailing)
        }
        .font(.subheadline)
        .padding(.vertical, 11)
    }
}

/// Undo or Hint as a wide tile: icon over word, 66pt tall.
struct HashiToolTile: View {
    let title: String
    let systemImage: String
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: systemImage).font(.title3)
            Text(title).font(.caption.weight(.medium))
        }
        .foregroundStyle(isEnabled ? Theme.ink : Theme.inkSoft)
        .frame(maxWidth: .infinity, minHeight: 66)
        .background(RoundedRectangle(cornerRadius: 16).fill(Theme.surface.opacity(0.85)))
        .contentShape(Rectangle())
    }
}
