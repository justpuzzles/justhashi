import SwiftUI

// MARK: - Learn menu

/// The curriculum path: rules first, then one lesson per technique in order,
/// with mastery states alongside.
struct LearnMenuView: View {
    @Binding var path: [Route]
    @Environment(MasteryTracker.self) private var mastery
    @Environment(EntitlementStore.self) private var entitlements
    @Environment(PaywallPresenter.self) private var paywall

    var body: some View {
        ZStack {
            SeaBackground()
            ScrollView {
                VStack(spacing: 12) {
                    lessonRow(technique: nil)
                    ForEach(Technique.allCases) { technique in
                        lessonRow(technique: technique)
                    }
                }
                .frame(maxWidth: Metrics.column)
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
                .frame(maxWidth: .infinity)
            }
        }
        .navigationTitle("Learn")
        .navigationTitleDisplay(.large)
    }

    private func lessonRow(technique: Technique?) -> some View {
        let state = technique.map { mastery.state(of: $0) } ?? .learned
        // Two different locks. Mastery-locked rows are genuinely unreachable,
        // so they stay disabled. Paywalled rows stay tappable — a dead row
        // neither teaches nor sells.
        let masteryLocked = technique.map { mastery.state(of: $0) == .locked } ?? false
        let paywalled = !FeatureGate.isLessonAvailable(technique,
                                                       unlocked: entitlements.isUnlocked)
        let dimmed = masteryLocked || paywalled
        return Button {
            if paywalled {
                paywall.present(.advancedLessons)
            } else {
                path.append(.tutorial(technique))
            }
        } label: {
            // Top-aligned: at accessibility text sizes the summary wraps to
            // several lines, and a centred badge drifts far from its title.
            HStack(alignment: .top, spacing: 14) {
                stateBadge(state, isRules: technique == nil, paywalled: paywalled)
                VStack(alignment: .leading, spacing: 3) {
                    Text(TechniqueContent.lessonTitle(for: technique))
                        .font(.body.weight(.medium))
                        .foregroundStyle(Theme.ink)
                    Text(technique.map { TechniqueContent.summary(for: $0) }
                         ?? "The rules, on one small board.")
                        .font(.footnote)
                        .foregroundStyle(Theme.inkSoft)
                        .multilineTextAlignment(.leading)
                }
                Spacer()
                if paywalled {
                    Text("Unlock")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.bridge)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(Theme.bridgeWash))
                        .padding(.top, 2)
                } else {
                    Image(systemName: masteryLocked ? "lock" : "chevron.right")
                        .font(.system(size: Metrics.glyph, weight: .semibold))
                        .foregroundStyle(Theme.inkSoft)
                        .padding(.top, 8)
                }
            }
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 16).fill(Theme.surface))
        }
        .buttonStyle(.hashi)
        .disabled(masteryLocked)
        // The badge is accessibilityHidden, so without this every row reads
        // identically to VoiceOver.
        .accessibilityValue(rowState(state, paywalled: paywalled, masteryLocked: masteryLocked))
    }

    private func rowState(_ state: MasteryTracker.MasteryState,
                          paywalled: Bool, masteryLocked: Bool) -> String {
        if paywalled { return "locked, included in the full game" }
        if masteryLocked { return "locked, finish the earlier lessons first" }
        return state == .learned ? "learned" : "available"
    }

    private func stateBadge(_ state: MasteryTracker.MasteryState,
                            isRules: Bool, paywalled: Bool) -> some View {
        // A paywalled row never shows the green "learned" treatment — a
        // paid-but-previously-learned row would otherwise look complete.
        let learned = state == .learned && !paywalled
        return ZStack {
            Circle()
                .fill(learned ? Theme.foam.opacity(0.2) : Theme.bridgeWash)
            Image(systemName: paywalled ? "lock.fill"
                  : isRules ? "book"
                  : learned ? "checkmark"
                  : state == .locked ? "lock"
                  : "circle.dashed")
                .font(.system(size: Metrics.scaled(14), weight: .semibold))
                .foregroundStyle(learned ? Theme.foam : Theme.bridge)
        }
        .frame(width: Metrics.scaled(34), height: Metrics.scaled(34))
        .accessibilityHidden(true)
    }
}

// MARK: - Practice menu

struct PracticeMenuView: View {
    @Binding var path: [Route]
    @Environment(MasteryTracker.self) private var mastery
    @Environment(EntitlementStore.self) private var entitlements
    @Environment(PaywallPresenter.self) private var paywall

    var body: some View {
        ZStack {
            SeaBackground()
            ScrollView {
                VStack(spacing: 12) {
                    ForEach(Technique.allCases) { technique in
                        let record = mastery.record(for: technique)
                        let masteryLocked = record.state == .locked
                        // Drills are paid wholesale — mastery progress is
                        // itself a paid surface, so a free player sees neither
                        // the counts nor the states.
                        let paywalled = !FeatureGate.isAvailable(.practiceDrills,
                                                                 unlocked: entitlements.isUnlocked)
                        Button {
                            if paywalled {
                                paywall.present(.practiceDrills)
                            } else {
                                path.append(.practice(technique))
                            }
                        } label: {
                            HStack(alignment: .top) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(technique.displayName)
                                        .font(.body.weight(.medium))
                                        .foregroundStyle(Theme.ink)
                                    Text(paywalled ? "Included in the full game"
                                                   : progressLine(record))
                                        .font(.footnote)
                                        .foregroundStyle(Theme.inkSoft)
                                }
                                Spacer()
                                if paywalled {
                                    Text("Unlock")
                                        .font(.footnote.weight(.semibold))
                                        .foregroundStyle(Theme.bridge)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(Capsule().fill(Theme.bridgeWash))
                                } else {
                                    Image(systemName: masteryLocked ? "lock" : "chevron.right")
                                        .font(.system(size: Metrics.glyph, weight: .semibold))
                                        .foregroundStyle(Theme.inkSoft)
                                }
                            }
                            .padding(16)
                            .background(RoundedRectangle(cornerRadius: 16).fill(Theme.surface))
                        }
                        .buttonStyle(.hashi)
                        // Mastery only. A paywalled row must stay tappable.
                        .disabled(masteryLocked)
                    }
                }
                .frame(maxWidth: Metrics.column)
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
                .frame(maxWidth: .infinity)
            }
        }
        .navigationTitle("Practice")
        .navigationTitleDisplay(.large)
    }

    private func progressLine(_ record: MasteryTracker.Record) -> String {
        switch record.state {
        case .locked: "Finish the earlier lessons to unlock."
        case .learned: "Learned · \(record.drillsCompleted) drills"
        default: "\(record.unaidedUses) of \(MasteryTracker.learnedThreshold) toward Learned"
        }
    }
}

// MARK: - Tutorial

struct TutorialView: View {
    let technique: Technique?
    @Environment(MasteryTracker.self) private var mastery
    @Environment(\.dismiss) private var dismiss

    @State private var engine: TutorialEngine?

    var body: some View {
        ZStack {
            SeaBackground(waves: true)
            if let engine {
                TutorialContent(engine: engine) {
                    if let technique = engine.lesson.technique {
                        mastery.recordLessonCompleted(technique)
                    }
                    dismiss()
                }
            }
        }
        .navigationTitle(TechniqueContent.lessonTitle(for: technique))
        .navigationTitleDisplay(.inline)
        .swipeBackDisabled()
        .onAppear {
            guard engine == nil else { return }
            engine = TutorialEngine(lesson: TutorialPuzzles.lesson(for: technique))
        }
    }
}

private struct TutorialContent: View {
    let engine: TutorialEngine
    let onFinished: () -> Void
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    /// Whether the islands take focus: only while the lesson waits for a
    /// bridge. It follows `showsNextButton` a beat late on the way in, so the
    /// Select that pressed Next is spent before an island can receive one
    /// (the step has already picked its island up, and a second Select would
    /// put it down again).
    @State private var boardLive = false
    /// Apple TV: when the islands leave the focus chain, focus has nowhere to
    /// go by itself and the remote goes dead; it is sent to Next.
    @FocusState private var nextFocused: Bool

    var body: some View {
        content
            .onChange(of: engine.finished) { _, finished in
                if finished { onFinished() }
            }
            .task(id: engine.showsNextButton) {
                if engine.showsNextButton {
                    boardLive = false
                    nextFocused = true
                } else {
                    try? await Task.sleep(for: .milliseconds(350))
                    boardLive = true
                }
            }
    }

    private var board: some View {
        BoardView(
            game: engine.game,
            highlightedIslands: engine.highlightedIslands,
            highlightedEdges: engine.highlightedEdges,
            claimsFocus: true,
            // While the lesson talks, focus belongs to Next; when it asks for
            // a bridge, focus lands on the island it is pointing at.
            isInteractive: boardLive,
            focusTarget: boardLive ? engine.highlightedIslands.min() : nil,
            onTapIsland: { engine.handleTapIsland($0) },
            onCycleEdge: { engine.handleCycleEdge($0) }
        )
    }

    #if os(tvOS)
    /// Side by side: a lesson board under a strip of text at the bottom of a
    /// television is small and the text is a squint. The board takes the
    /// height, the lesson reads in a column beside it.
    private var content: some View {
        HStack(alignment: .center, spacing: 60) {
            board
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            VStack(alignment: .leading, spacing: 32) {
                Text(engine.message)
                    .font(.title3)
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .animation(nil, value: engine.stepIndex)
                if engine.showsNextButton {
                    nextButton
                } else {
                    Text(engine.game.selected == nil
                         ? "Select picks up an island."
                         : "Press a direction to draw a bridge, again for a double.\nSelect puts it down.")
                        .font(.callout)
                        .foregroundStyle(Theme.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(40)
            .frame(width: 620, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(Theme.surface))
            .offset(x: engine.wiggle ? 8 : 0)
            .animation(Motion.reject, value: engine.wiggle)
        }
        .padding(.horizontal, 80)
        .padding(.vertical, 40)
    }
    #else
    private var content: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            board
                .frame(maxWidth: Metrics.boardWidth(regularWidth: horizontalSizeClass == .regular),
                       maxHeight: Metrics.boardWidth(regularWidth: horizontalSizeClass == .regular))
                .padding(.horizontal, 8)
            Spacer(minLength: 0)
        }
        .safeAreaInset(edge: .bottom) {
            messageCard
        }
    }
    #endif

    private var nextButton: some View {
        Button {
            engine.next()
        } label: {
            Text(isLastStep ? "Finish" : "Next")
                .font(.body.weight(.semibold))
                .foregroundStyle(Theme.onBridge)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .background(RoundedRectangle(cornerRadius: 12).fill(Theme.bridge))
        }
        .buttonStyle(.hashi)
        .focused($nextFocused)
    }

    private var messageCard: some View {
        VStack(spacing: 12) {
            Text(engine.message)
                .font(.body)
                .foregroundStyle(Theme.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
                .animation(nil, value: engine.stepIndex)
            if engine.showsNextButton {
                nextButton
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Theme.surface)
                .shadow(color: .black.opacity(0.08), radius: 12, y: 4)
        )
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
        .offset(x: engine.wiggle ? 5 : 0)
        .animation(Motion.reject, value: engine.wiggle)
        .frame(maxWidth: Metrics.column)
    }

    private var isLastStep: Bool {
        if case .celebrate = engine.currentStep { return true }
        return false
    }
}

// MARK: - Practice

struct PracticeView: View {
    let technique: Technique
    @Environment(MasteryTracker.self) private var mastery
    @Environment(EntitlementStore.self) private var entitlements
    @Environment(PaywallPresenter.self) private var paywall
    @Environment(\.dismiss) private var dismiss

    @State private var game: HashiGame?
    @State private var usedHint = false
    @State private var hint: Hint?
    @State private var completed = false
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    private let engine = HintEngine()

    private var boardSide: CGFloat {
        Metrics.boardWidth(regularWidth: horizontalSizeClass == .regular)
    }

    var body: some View {
        ZStack {
            SeaBackground(waves: true)
            if !entitlements.isUnlocked {
                LockedFeatureView(feature: .practiceDrills)
            } else if let game {
                #if os(tvOS)
                tvDrill(game)
                #else
                VStack(spacing: 0) {
                    Text(TechniqueContent.summary(for: technique))
                        .font(.footnote)
                        .foregroundStyle(Theme.inkSoft)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 8)
                    Spacer(minLength: 0)
                    BoardView(
                        game: game,
                        highlightedIslands: Set(hint?.highlightIslands ?? []),
                        highlightedEdges: Set(hint?.highlightEdges ?? []),
                        onTapIsland: { game.tapIsland($0) },
                        onCycleEdge: { cycle($0, game: game) }
                    )
                    .frame(maxWidth: boardSide, maxHeight: boardSide)
                    .padding(.horizontal, 8)
                    Spacer(minLength: 0)
                }
                .safeAreaInset(edge: .bottom) {
                    if let hint {
                        HintBanner(hint: hint,
                                   onMore: { escalate(game: game) },
                                   onApply: hint.level == .resolution ? { apply(game: game) } : nil,
                                   onDismiss: { self.hint = nil },
                                   onUnlock: { paywall.present(.teachingHints) },
                                   puzzle: game.puzzle)
                    }
                }
                #endif
            }
        }
        .navigationTitle(technique.displayName)
        .navigationTitleDisplay(.inline)
        .swipeBackDisabled()
        #if !os(tvOS)
        .toolbar {
            ToolbarItem(placement: .primaryTrailing) {
                Button {
                    askForHint()
                } label: {
                    Image(systemName: "lightbulb")
                }
                .accessibilityLabel("Hint")
            }
        }
        #endif
        .task(id: completed) {
            // Guard before generating: a drill search runs the generator with
            // an `accepts:` predicate, and this route is reachable with a stale
            // path after a refund.
            guard entitlements.isUnlocked else { return }
            guard game == nil || completed else { return }
            completed = false
            usedHint = false
            hint = nil
            let seed = UInt64.random(in: 0...UInt64.max)
            let generated = await Task.detached {
                PracticeDrills.drillPuzzle(for: technique, seed: seed)
            }.value
            game = HashiGame(puzzle: generated)
        }
        .onChange(of: game?.phase) { _, phase in
            guard phase == .won else { return }
            mastery.recordDrillCompleted(technique, unaided: !usedHint)
            Haptics.win()
            // Next drill after a beat.
            Task {
                try? await Task.sleep(for: .seconds(1.2))
                completed = true
            }
        }
    }

    private func askForHint() {
        guard let game else { return }
        usedHint = true
        hint = engine.hint(for: game, mastery: mastery)
    }

    #if os(tvOS)
    /// Board at full height, the drill's idea and Hint in a column beside it:
    /// a toolbar is a focus trap on tvOS, and a banner under a full-height
    /// board has nowhere to go.
    private func tvDrill(_ game: HashiGame) -> some View {
        HStack(alignment: .center, spacing: 60) {
            BoardView(
                game: game,
                highlightedIslands: Set(hint?.highlightIslands ?? []),
                highlightedEdges: Set(hint?.highlightEdges ?? []),
                claimsFocus: true,
                onTapIsland: { game.tapIsland($0) },
                onCycleEdge: { cycle($0, game: game) }
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            VStack(alignment: .leading, spacing: 28) {
                Text(TechniqueContent.summary(for: technique))
                    .font(.title3)
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if let hint {
                    HintBanner(hint: hint,
                               onMore: { escalate(game: game) },
                               onApply: hint.level == .resolution ? { apply(game: game) } : nil,
                               onDismiss: { self.hint = nil },
                               onUnlock: { paywall.present(.teachingHints) },
                               puzzle: game.puzzle)
                } else {
                    Button { askForHint() } label: {
                        Label("Hint", systemImage: "lightbulb")
                    }
                    .disabled(game.selected != nil)
                }
                Spacer()
                Text(game.selected == nil
                     ? "Select picks up an island.\nMenu goes back."
                     : "Press a direction to draw a bridge, again for a double.\nSelect or Menu puts it down.")
                    .font(.callout)
                    .foregroundStyle(Theme.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(width: 560, alignment: .leading)
            // Any press right off the board lands here, whatever its height.
            .focusSection()
        }
        .padding(.horizontal, 80)
        .padding(.vertical, 40)
    }
    #endif

    private func cycle(_ edge: Int, game: HashiGame) {
        let outcome = game.cycleBridge(edge: edge)
        switch outcome {
        case .drewSingle: Haptics.bridge()
        case .drewDouble: Haptics.bridgeDouble()
        case .cleared: Haptics.clear()
        case .blocked: Haptics.error()
        }
    }

    private func escalate(game: HashiGame) {
        guard let current = hint else { return }
        hint = engine.escalate(current, for: game, mastery: mastery)
    }

    private func apply(game: HashiGame) {
        guard let current = hint else { return }
        game.apply(current.application)
        hint = nil
    }
}

// MARK: - Hint banner

/// Bottom-inset hint UI: the current text, More to climb the ladder, Apply at
/// the resolution level.
struct HintBanner: View {
    let hint: Hint
    let onMore: () -> Void
    var onApply: (() -> Void)?
    let onDismiss: () -> Void
    /// Defaulted so callers that never show a locked hint compile unchanged.
    var onUnlock: () -> Void = {}
    /// For the spoken positions; nil (no board) speaks the text alone.
    var puzzle: HashiPuzzle? = nil
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                if !hint.isErrorHint && hint.level >= .technique {
                    Text(hint.application.technique.displayName)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.bridge)
                        .textCase(.uppercase)
                }
                Spacer()
                Button(action: onDismiss) {
                    Image(systemName: "xmark")
                        .font(.system(size: Metrics.scaled(12), weight: .bold))
                        .foregroundStyle(Theme.inkSoft)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .bareButton()
                .accessibilityLabel("Dismiss hint")
            }
            Text(hint.text)
                .font(.subheadline)
                .foregroundStyle(Theme.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 10) {
                if hint.isLocked {
                    // A locked hint cannot escalate, so offering "Tell me more"
                    // would be a button that does nothing.
                    bannerButton("Unlock hints", filled: true, action: onUnlock)
                } else {
                    if let onApply {
                        bannerButton("Apply", filled: true, action: onApply)
                    }
                    if hint.level < .resolution {
                        bannerButton("Tell me more", filled: onApply == nil, action: onMore)
                    }
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Theme.surface)
                .shadow(color: .black.opacity(0.08), radius: 12, y: 4)
        )
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
        .frame(maxWidth: Metrics.column)
        .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
        // Every rung: "Tell me more" swaps the text in place, which VoiceOver
        // doesn't notice on its own.
        .onAppear { BoardSpeech.announce(BoardSpeech.spokenHint(hint, puzzle: puzzle)) }
        .onChange(of: hint) { _, hint in
            BoardSpeech.announce(BoardSpeech.spokenHint(hint, puzzle: puzzle))
        }
    }

    private func bannerButton(_ title: String, filled: Bool,
                              action: @escaping () -> Void) -> some View {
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
