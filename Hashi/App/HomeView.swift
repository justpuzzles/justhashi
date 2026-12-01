import SwiftUI

struct HomeView: View {
    @Binding var path: [Route]
    @Environment(ProgressStore.self) private var progress
    @Environment(PuzzleCache.self) private var cache
    @Environment(EntitlementStore.self) private var entitlements
    @Environment(PaywallPresenter.self) private var paywall
    @Environment(TodayClock.self) private var clock

    @State private var size: BoardSize = .small
    @State private var difficulty: Difficulty = .easy
    /// Restoring the pickers fires their gates; the flag keeps restoration
    /// from being mistaken for a player action.
    @State private var isRestoring = true
    /// Play while a standard game is saved asks first: the new board takes
    /// that slot as soon as the player draws a bridge on it.
    @State private var confirmingNewGame = false
    /// Today's Daily over an unfinished one from an earlier day.
    @State private var confirmingDaily: DailyReplacement?

    /// From the app's `TodayClock`, which follows midnight, time-zone changes
    /// and the app coming back to the front (1.1 kept its own copy here).
    private var today: DayKey { clock.today }

    var body: some View {
        ZStack {
            SeaBackground()
            // The content is short; on a large screen it centres rather than
            // clinging to the top, and still scrolls when Dynamic Type grows it
            // past the screen.
            ScrollView {
                VStack(spacing: 18) {
                    wordmark
                        .padding(.top, 24)
                        .padding(.bottom, 6)

                    DailyCard(today: today) {
                        openDaily(today)
                    }

                    if let saved = progress.savedGame(.standard) {
                        continueCard(.standard, saved)
                    }
                    // Today's Daily resumes from the Daily card. An unfinished
                    // Daily from an earlier day has nowhere else to go.
                    if let saved = progress.savedGame(.daily), let day = saved.dailyKey,
                       day != today, !progress.hasCompletedDaily(day) {
                        continueCard(.daily, saved)
                    }

                    newGameCard

                    row("Past dailies", symbol: "calendar") { path.append(.dailyArchive) }
                    row("Learn", symbol: "book") { path.append(.learn) }
                    row("Practice", symbol: "repeat") { path.append(.practiceMenu) }
                    row("Stats", symbol: "chart.bar") { path.append(.stats) }
                    row("Settings", symbol: "gearshape") { path.append(.settings) }
                }
                .frame(maxWidth: Metrics.column)
                .padding(.horizontal, 20)
                .padding(.bottom, 32)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .dailyReplacementDialog($confirmingDaily) { path.append(.daily($0)) }
        .confirmationDialog("Start a new game?", isPresented: $confirmingNewGame,
                            titleVisibility: .visible) {
            Button("New game", role: .destructive) { startNewGame() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Your game in progress is replaced once you draw a bridge on the new board.")
        }
        .onAppear {
            if isRestoring {
                if let last = progress.lastPlayed {
                    // Still respect the gate, quietly — no sheet. At launch
                    // `isUnlocked` already reflects the cached flag, which
                    // `EntitlementStore.init` reads synchronously before any
                    // await precisely so a paying customer whose last game was
                    // large is not shown a paywall on frame one. A player who
                    // no longer owns large simply keeps the default size.
                    if FeatureGate.isSizeAvailable(last.size, unlocked: entitlements.isUnlocked) {
                        size = last.size
                    }
                    difficulty = last.difficulty
                }
                isRestoring = false
            }
            cache.warm(.standard(size, difficulty))
        }
        .onChange(of: size) { previous, selected in
            guard !isRestoring else { return }
            // Snap back rather than hide the segment — a hidden feature can't
            // be sold. The warm must stay below this guard: building a large
            // board costs real CPU for a puzzle they can't open.
            guard FeatureGate.isSizeAvailable(selected, unlocked: entitlements.isUnlocked) else {
                size = previous
                paywall.present(.largeBoards)
                return
            }
            cache.warm(.standard(size, difficulty))
        }
        .onChange(of: difficulty) { warmIfSettled() }
    }

    /// Opens a Daily: the saved one if the daily slot holds this day, a fresh
    /// board otherwise, after asking when that would replace another
    /// unfinished Daily.
    private func openDaily(_ day: DayKey) {
        switch progress.openDaily(day) {
        case .resume: path.append(.resume(.daily))
        case .fresh: path.append(.daily(day))
        case .replacing(let earlier): confirmingDaily = DailyReplacement(day: day, earlier: earlier)
        }
    }

    private func startNewGame() {
        path.append(.game(size: size, difficulty: difficulty))
    }

    private func warmIfSettled() {
        guard !isRestoring else { return }
        cache.warm(.standard(size, difficulty))
    }

    /// The lockup: "Just Hashi" with a bridge stroke through the wordmark —
    /// the game's signature drawn in its own ink.
    private var wordmark: some View {
        ViewThatFits {
            ForEach(Metrics.wordmark, id: \.self) { size in
                // One element per candidate, not around the ViewThatFits: there
                // the lockup's "JUST" still reached the audit as its own
                // element, which then failed contrast on the iPad at 15:1.
                wordmarkLockup(size: size)
                    .accessibilityElement()
                    .accessibilityLabel("Just Hashi")
                    .accessibilityAddTraits(.isHeader)
            }
        }
    }

    private func wordmarkLockup(size: CGFloat) -> some View {
        VStack(spacing: size * 0.14) {
            Text("JUST")
                // Semibold at 0.18 tracking read as a pale smear to the iPad
                // audit (contrast failed at a measured 15:1): the letters were
                // further apart than they were wide. Bold, tracked a little less.
                .font(.system(size: size * 0.32, weight: .bold, design: .rounded))
                .kerning(size * 0.1)
                // Ink, not inkSoft: small caps over the moving sea failed 4.5:1.
                .foregroundStyle(Theme.ink)
            Text("Hashi")
                .font(.system(size: size, weight: .bold, design: .rounded))
                .foregroundStyle(Theme.ink)
            // The signature drawn in the game's own language: two islands,
            // one double bridge.
            HStack(spacing: size * 0.1) {
                islandDot(size)
                VStack(spacing: size * 0.08) {
                    Capsule().fill(Theme.bridge).frame(height: size * 0.05)
                    Capsule().fill(Theme.bridge).frame(height: size * 0.05)
                }
                .frame(width: size * 1.1)
                islandDot(size)
            }
        }
    }

    private func islandDot(_ size: CGFloat) -> some View {
        Circle()
            .fill(Theme.island)
            .overlay(Circle().stroke(Theme.islandRim, lineWidth: max(1.5, size * 0.035)))
            .frame(width: size * 0.3, height: size * 0.3)
    }

    private func continueCard(_ slot: GameSlot, _ saved: HashiGame.Snapshot) -> some View {
        Button {
            path.append(.resume(slot))
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(slot == .daily ? "Continue daily" : "Continue")
                        .font(.headline)
                        .foregroundStyle(Theme.ink)
                    HStack(spacing: 6) {
                        if let day = saved.dailyKey {
                            Text(day.date().formatted(.dateTime.month(.abbreviated).day()) + " ·")
                                .font(.footnote)
                                .foregroundStyle(Theme.inkSoft)
                        }
                        Text(TimeFormatting.clock(saved.elapsed))
                            .numberFont(14)
                            .foregroundStyle(Theme.inkSoft)
                            .accessibilityLabel(TimeFormatting.spoken(saved.elapsed))
                    }
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: Metrics.glyph, weight: .semibold))
                    .foregroundStyle(Theme.inkSoft)
            }
            .padding(18)
            .background(RoundedRectangle(cornerRadius: 16).fill(Theme.surface))
        }
        .buttonStyle(.hashi)
    }

    private var newGameCard: some View {
        VStack(spacing: 14) {
            // A Grid, so both rows share one label column and the two
            // segmented controls start at the same x (Kakuro). iOS drops a
            // segmented picker's title; the Mac draws it as a leading label,
            // which staggered the controls, and a television showed none. Each
            // row has a "Medium" meaning something else, so the labels earn
            // their space everywhere.
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
                GridRow {
                    rowLabel("Size")
                    Picker("Size", selection: $size) {
                        ForEach(BoardSize.allCases) { Text($0.label).tag($0) }
                    }
                    .newGamePicker()
                }
                GridRow {
                    rowLabel("Difficulty")
                    Picker("Difficulty", selection: $difficulty) {
                        ForEach(Difficulty.allCases) { Text($0.label).tag($0) }
                    }
                    .newGamePicker()
                }
            }
            Button {
                if progress.savedGame(.standard) != nil {
                    confirmingNewGame = true
                } else {
                    startNewGame()
                }
            } label: {
                Text("Play")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Theme.onBridge)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Theme.bridge))
            }
            .buttonStyle(.hashi)
        }
        .padding(18)
        .background(RoundedRectangle(cornerRadius: 16).fill(Theme.surface))
    }

    private func rowLabel(_ text: String) -> some View {
        Text(text)
            .font(.subheadline.weight(.medium))
            .foregroundStyle(Theme.inkSoft)
            // Not hidden. On iOS the segmented picker drops its title, so
            // VoiceOver read "Small, Medium, Large" with nothing saying which
            // row it was, and the audit flagged the visible word as text it
            // could not reach ("Potentially inaccessible text", iPhone).
    }

    private func row(_ title: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: symbol)
                    .scaledFont(17, weight: .medium)
                    .foregroundStyle(Theme.bridge)
                    .frame(width: Metrics.scaled(26))
                Text(title)
                    .font(.body.weight(.medium))
                    .foregroundStyle(Theme.ink)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: Metrics.glyph, weight: .semibold))
                    .foregroundStyle(Theme.inkSoft)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
            .background(RoundedRectangle(cornerRadius: 16).fill(Theme.surface))
        }
        .buttonStyle(.hashi)
    }
}

private extension View {
    /// A segmented picker in the new-game grid.
    func newGamePicker() -> some View {
        pickerStyle(.segmented)
            .labelsHidden()
            // Fill the column so both controls end where Play does: the Mac
            // sizes a segmented picker to its content.
            .frame(maxWidth: Metrics.stretchesSegments ? .infinity : nil)
            // A Grid hands its column all the width going and a segmented
            // picker takes it, so on tvOS the segments spread to 300pt each.
            // fixedSize is what stops that; capping maxWidth does not.
            .fixedSize(horizontal: !Metrics.stretchesSegments, vertical: false)
    }
}

/// The daily puzzle card: date, size/difficulty, streak flame, done state.
struct DailyCard: View {
    let today: DayKey
    let onPlay: () -> Void
    @Environment(ProgressStore.self) private var progress

    private var spec: (size: BoardSize, difficulty: Difficulty) {
        DailySeed.spec(for: today)
    }

    var body: some View {
        Button(action: onPlay) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Daily")
                        .font(.headline)
                        .foregroundStyle(Theme.ink)
                    Text("\(spec.size.label) · \(spec.difficulty.label)")
                        .font(.footnote)
                        .foregroundStyle(Theme.inkSoft)
                }
                Spacer()
                if let time = progress.dailyTime(today) {
                    doneSeal(time)
                } else {
                    streakBadge
                }
            }
            .padding(18)
            .background(RoundedRectangle(cornerRadius: 16).fill(Theme.surface))
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(Theme.bridge.opacity(0.35), lineWidth: 1.5)
            )
        }
        .buttonStyle(.hashi)
        .accessibilityLabel(accessibilityText)
    }

    @ViewBuilder
    private var streakBadge: some View {
        let streak = progress.displayStreak(today: today)
        if streak > 0 {
            HStack(spacing: 5) {
                Image(systemName: "flame.fill")
                    .foregroundStyle(Theme.vermillion)
                Text("\(streak)")
                    .numberFont(17)
                    .foregroundStyle(Theme.ink)
            }
        } else {
            Image(systemName: "chevron.right")
                .font(.system(size: Metrics.glyph, weight: .semibold))
                .foregroundStyle(Theme.inkSoft)
        }
    }

    private func doneSeal(_ time: TimeInterval) -> some View {
        HStack(spacing: 8) {
            Text(TimeFormatting.clock(time))
                .numberFont(15)
                .foregroundStyle(Theme.inkSoft)
            ZStack {
                RoundedRectangle(cornerRadius: 5)
                    .fill(Theme.vermillion)
                Text("橋")
                    .font(.system(size: Metrics.scaled(16), weight: .bold))
                    .foregroundStyle(Theme.island)
            }
            .frame(width: Metrics.scaled(28), height: Metrics.scaled(28))
            .rotationEffect(.degrees(-8))
        }
    }

    private var accessibilityText: String {
        if let time = progress.dailyTime(today) {
            return "Daily puzzle, completed in \(TimeFormatting.spoken(time))"
        }
        let streak = progress.displayStreak(today: today)
        return streak > 0
            ? "Daily puzzle, \(spec.size.label) \(spec.difficulty.label), \(streak) day streak"
            : "Daily puzzle, \(spec.size.label) \(spec.difficulty.label)"
    }
}
