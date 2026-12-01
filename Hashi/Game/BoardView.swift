import SwiftUI

/// The board: bridges as ink strokes, islands as paper discs.
///
/// Layers, bottom to top:
/// 1. bridge Canvas: corridor glows, placed bridges, the drag ghost
/// 2. island discs (real views, so they are accessibility elements and
///    animation anchors)
/// 3. one gesture overlay owning the drag and tap logic
///
/// The water underneath belongs to `SeaBackground`, which covers the whole
/// screen. This view used to paint its own, which meant the texture stopped
/// abruptly at the board's square frame.
///
/// Input goes through the `onTapIsland`/`onCycleEdge` callbacks rather than
/// straight into the game, so a tutorial can intercept moves (a lesson that
/// can be walked out from under is Kakuro's hardest-won UI lesson).
struct BoardView: View {
    let game: HashiGame
    var rippleDistances: [Int: Int]? = nil
    var highlightedIslands: Set<Int> = []
    var highlightedEdges: Set<Int> = []
    var warningIslands: Set<Int> = []
    /// Apple TV: the board takes focus when it appears (a game). Lessons lead
    /// with their text, so their boards leave focus to the screen.
    var claimsFocus = false
    /// Apple TV: false takes the islands out of the focus chain, so a lesson
    /// can park focus on its Next button while it talks.
    var isInteractive = true
    /// Apple TV: the island focus should jump to when this changes (the one a
    /// lesson is pointing at). Elsewhere it is ignored.
    var focusTarget: Int? = nil
    var onTapIsland: (Int) -> Void
    var onCycleEdge: (Int) -> Void
    /// Puts down or lifts a "no bridge here" mark (1.3): a long press on a
    /// corridor, Shift+arrow from a picked-up island, or a VoiceOver action.
    /// Nil (lessons) offers none.
    var onMarkEdge: ((Int) -> Void)? = nil
    /// ⌘Z and ⇧⌘H from an iPad keyboard; returns whether it acted. Nil
    /// (lessons) takes none.
    var onCommand: ((BoardKey) -> Bool)? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var dragOrigin: Int?
    /// When the current press began, to tell a long press from a tap.
    @State private var pressStart: Date?
    @State private var ghostEdge: Int?
    @State private var rejectedIsland: Int?
    @State private var entranceDone = false
    /// Keyboard and remote cursor: the island the arrows are on. Separate from
    /// `game.selected`, which means "picked up, arrows now draw bridges".
    @State private var cursor: Int?
    /// Pointer hover on the Mac, and the gaze highlight's twin for drawing.
    @State private var hovered: Int?
    #if os(tvOS)
    @FocusState private var focusedIsland: Int?
    #endif

    var body: some View {
        GeometryReader { proxy in
            let layout = BoardLayout(
                puzzle: game.puzzle,
                available: proxy.size,
                cellCap: Metrics.cellCap(regularWidth: horizontalSizeClass == .regular))
            ZStack {
                bridgeCanvas(layout)
                islands(layout)
            }
            #if os(tvOS)
            // No pointer and no drag on a television: each island is a focus
            // stop (see `islands`), and the remote does the rest.
            .focusSection()
            #else
            .contentShape(Rectangle())
            .gesture(boardGesture(layout))
            #endif
            #if os(macOS) || os(iOS)
            .onContinuousHover { phase in
                switch phase {
                case .active(let point): hovered = layout.island(at: point, in: game.puzzle)
                case .ended: hovered = nil
                }
            }
            .boardKeys(enabled: isInteractive) { key in handle(key) }
            #endif
        }
        .onAppear {
            #if os(tvOS)
            if claimsFocus && isInteractive {
                focusedIsland = focusTarget ?? game.selected ?? game.puzzle.islands.first?.id
            }
            #endif
            if reduceMotion {
                entranceDone = true
            } else {
                withAnimation(Motion.boardEntrance) { entranceDone = true }
            }
        }
    }

    // MARK: - Bridges

    private func bridgeCanvas(_ layout: BoardLayout) -> some View {
        Canvas { context, _ in
            // Corridor glow for the selected island's open corridors.
            if let selected = game.selected {
                for edgeID in game.openCorridors(from: selected) {
                    let (a, b) = layout.rimPoints(for: game.puzzle.edges[edgeID], in: game.puzzle)
                    var path = Path()
                    path.move(to: a)
                    path.addLine(to: b)
                    context.stroke(path, with: .color(Theme.bridgeWash),
                                   style: StrokeStyle(lineWidth: layout.pitch * 0.42,
                                                      lineCap: .round))
                }
            }
            // Hint highlight on specific corridors.
            for edgeID in highlightedEdges {
                let (a, b) = layout.rimPoints(for: game.puzzle.edges[edgeID], in: game.puzzle)
                var path = Path()
                path.move(to: a)
                path.addLine(to: b)
                context.stroke(path, with: .color(Theme.bridgeWash),
                               style: StrokeStyle(lineWidth: layout.pitch * 0.42, lineCap: .round))
            }
            // Placed bridges. Those drawn inside a trial are ochre and dashed.
            let tentative = game.tentativeEdges
            for edge in game.puzzle.edges {
                let count = game.board.bridges[edge.id]
                guard count > 0 else { continue }
                let fading = ghostEdge == edge.id && count == 2   // next cycle clears
                let trying = tentative.contains(edge.id)
                drawBridge(edge, count: count, layout: layout, context: context,
                           color: trying ? Theme.trial : Theme.bridge, opacity: fading ? 0.35 : 1,
                           dashed: trying)
            }
            // "No bridge here" marks: a small cross in the empty corridor.
            let tentativeMarks = game.tentativeMarks
            for edgeID in game.board.marks where game.board.bridges[edgeID] == 0 {
                drawMark(game.puzzle.edges[edgeID], layout: layout, context: context,
                         color: tentativeMarks.contains(edgeID) ? Theme.trial : Theme.inkSoft)
            }
            // Ghost preview of the drag result.
            if let ghostEdge, game.board.bridges[ghostEdge] < 2 {
                let edge = game.puzzle.edges[ghostEdge]
                let next = game.board.bridges[ghostEdge] + 1
                drawBridge(edge, count: next, layout: layout, context: context,
                           color: game.isTrying ? Theme.trial.opacity(0.4) : Theme.bridgeGhost,
                           opacity: 1)
            }
        }
        .allowsHitTesting(false)
        .animation(Motion.selection, value: game.selected)
    }

    private func drawMark(_ edge: Edge, layout: BoardLayout, context: GraphicsContext,
                          color: Color) {
        let (a, b) = layout.rimPoints(for: edge, in: game.puzzle)
        let mid = CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
        let arm = max(4, layout.pitch * 0.12)
        var path = Path()
        path.move(to: CGPoint(x: mid.x - arm, y: mid.y - arm))
        path.addLine(to: CGPoint(x: mid.x + arm, y: mid.y + arm))
        path.move(to: CGPoint(x: mid.x - arm, y: mid.y + arm))
        path.addLine(to: CGPoint(x: mid.x + arm, y: mid.y - arm))
        context.stroke(path, with: .color(color),
                       style: StrokeStyle(lineWidth: max(2, layout.pitch * 0.045), lineCap: .round))
    }

    private func drawBridge(_ edge: Edge, count: Int, layout: BoardLayout,
                            context: GraphicsContext, color: Color, opacity: Double,
                            dashed: Bool = false) {
        let (a, b) = layout.rimPoints(for: edge, in: game.puzzle)
        let width = max(2.5, layout.pitch * 0.055)
        let separation = max(3.0, layout.pitch * 0.085)
        let angle = atan2(b.y - a.y, b.x - a.x)
        let normal = CGPoint(x: -sin(angle), y: cos(angle))
        let offsets: [CGFloat] = count == 2 ? [-separation / 2, separation / 2] : [0]
        for offset in offsets {
            var path = Path()
            path.move(to: CGPoint(x: a.x + normal.x * offset, y: a.y + normal.y * offset))
            path.addLine(to: CGPoint(x: b.x + normal.x * offset, y: b.y + normal.y * offset))
            let dash: [CGFloat] = dashed ? [width * 2.6, width * 1.8] : []
            context.stroke(path, with: .color(color.opacity(opacity)),
                           style: StrokeStyle(lineWidth: width, lineCap: dashed ? .butt : .round,
                                              dash: dash))
        }
    }

    // MARK: - Islands

    private func islands(_ layout: BoardLayout) -> some View {
        ForEach(game.puzzle.islands) { island in
            IslandView(
                island: island,
                game: game,
                radius: layout.islandRadius,
                isSelected: game.selected == island.id,
                isCursor: cursorShown(island.id),
                isHighlighted: highlightedIslands.contains(island.id),
                isWarning: warningIslands.contains(island.id),
                isRejected: rejectedIsland == island.id,
                rippleHop: rippleDistances?[island.id],
                entranceDelay: entranceDelay(island, layout: layout),
                entranceDone: entranceDone,
                onAssistiveMark: onMarkEdge.map { mark in
                    { edge in
                        mark(edge)
                        BoardSpeech.announce(game.isMarked(edge) ? "Marked: no bridge here" : "Mark removed")
                    }
                },
                onAssistiveEdge: { edge in
                    // Through `onCycleEdge`, so a lesson can still refuse it;
                    // the announcement reads the board afterwards.
                    let before = game.board.bridges[edge]
                    onCycleEdge(edge)
                    BoardSpeech.announce(BoardSpeech.edgeChanged(
                        game.puzzle.edges[edge], before: before, game: game))
                }
            )
            #if os(tvOS)
            // Focus is the cursor. While an island is picked up, it is the
            // only focus stop on the board, so an arrow cannot walk off it:
            // it draws a bridge instead (`onMoveCommand`).
            .focusable(isInteractive && (game.selected == nil || game.selected == island.id))
            .focused($focusedIsland, equals: island.id)
            .onTapGesture { onTapIsland(island.id) }
            .onMoveCommand(perform: game.selected == island.id ? { direction in
                draw(from: island.id, toward: Direction(direction))
            } : nil)
            .onExitCommand(perform: game.selected == island.id ? { game.selected = nil } : nil)
            #elseif os(visionOS)
            // Eyes target, hands confirm: every island gets the system hover
            // highlight, and a hit area of at least 60pt around the disc,
            // the same one `BoardLayout.island(at:)` tests a pinch against.
            .frame(minWidth: Metrics.islandHitTarget, minHeight: Metrics.islandHitTarget)
            .contentShape(.hoverEffect, Circle())
            .hoverEffect(.highlight)
            #endif
            .position(layout.point(for: island.position))
        }
        #if os(tvOS)
        .onChange(of: focusedIsland) { _, island in cursor = island }
        .onChange(of: isInteractive) { _, interactive in
            // Focus moves only once the islands can take it again.
            if interactive {
                focusedIsland = focusTarget ?? game.selected ?? game.puzzle.islands.first?.id
            }
        }
        .onChange(of: focusTarget) { _, target in
            if isInteractive, let target { focusedIsland = target }
        }
        #endif
    }

    // MARK: - Keyboard and remote

    private func cursorShown(_ island: Int) -> Bool {
        #if os(tvOS)
        focusedIsland == island && game.selected != island
        #else
        (cursor == island || hovered == island) && game.selected != island
        #endif
    }

    /// Draws (or cycles) the bridge from `island` toward `direction`, or
    /// shakes the island when there is no corridor or it is blocked.
    private func draw(from island: Int, toward direction: Direction) {
        if let edge = game.dragTarget(from: island, direction: direction) {
            onCycleEdge(edge)
        } else {
            reject(island)
        }
    }

    #if os(macOS) || os(iOS)
    /// Arrows move the cursor; Space or Return picks the island up, after
    /// which arrows draw bridges from it; Escape puts it down.
    private func handle(_ key: BoardKey) -> Bool {
        guard game.phase == .playing else { return false }
        switch key {
        case .mark(let direction):
            guard let picked = game.selected, let onMarkEdge,
                  let edge = game.puzzle.edge(from: picked, direction: direction),
                  game.board.bridges[edge] == 0 else { return false }
            onMarkEdge(edge)
        case .arrow(let direction):
            if let picked = game.selected {
                draw(from: picked, toward: direction)
            } else {
                let from = cursor ?? hovered
                cursor = from.flatMap { game.puzzle.neighbour(of: $0, toward: direction) }
                    ?? from ?? game.puzzle.islands.first?.id
            }
        case .pick:
            guard let island = game.selected ?? cursor ?? hovered else { return false }
            onTapIsland(island)
            cursor = island
        case .drop:
            guard game.selected != nil else { return false }
            game.selected = nil
        // iPhone and iPad only; the Mac's menu bar has these.
        case .undo, .hint:
            return onCommand?(key) ?? false
        }
        return true
    }
    #endif

    private func entranceDelay(_ island: Island, layout: BoardLayout) -> TimeInterval {
        guard !reduceMotion else { return 0 }
        // Measured against the laid-out box, not the puzzle's grid, so the
        // wave still starts where the board visually centres.
        let centerRow = Double(layout.firstRow) + Double(layout.rows) / 2
        let centerCol = Double(layout.firstCol) + Double(layout.cols) / 2
        let distance = abs(Double(island.position.row) - centerRow)
            + abs(Double(island.position.col) - centerCol)
        return distance * Motion.boardEntranceStagger
    }

    // MARK: - Gesture

    #if !os(tvOS)
    private func boardGesture(_ layout: BoardLayout) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                if pressStart == nil { pressStart = .now }
                if dragOrigin == nil {
                    dragOrigin = layout.island(at: value.startLocation, in: game.puzzle)
                }
                guard let origin = dragOrigin else { return }
                let dx = value.translation.width
                let dy = value.translation.height
                guard hypot(dx, dy) >= 12 else {
                    ghostEdge = nil
                    return
                }
                // A real drag selects its origin (shows the corridor glow);
                // a plain tap leaves selection to `onTapIsland`, so tapping
                // doesn't pre-select and then instantly toggle back off.
                if game.selected != origin {
                    game.selected = origin
                }
                let direction: Direction = abs(dx) > abs(dy)
                    ? (dx > 0 ? .right : .left)
                    : (dy > 0 ? .down : .up)
                let target = game.dragTarget(from: origin, direction: direction)
                if target == nil && ghostEdge != nil {
                    ghostEdge = nil
                }
                ghostEdge = target
            }
            .onEnded { value in
                let held = pressStart.map { Date.now.timeIntervalSince($0) } ?? 0
                defer {
                    dragOrigin = nil
                    ghostEdge = nil
                    pressStart = nil
                }
                let dx = value.translation.width
                let dy = value.translation.height
                let dragged = hypot(dx, dy) >= 12

                if let origin = dragOrigin, dragged {
                    if let edge = ghostEdge {
                        onCycleEdge(edge)
                    } else {
                        reject(origin)
                    }
                    return
                }
                // Tap: island first, then corridor.
                if let island = layout.island(at: value.location, in: game.puzzle) {
                    onTapIsland(island)
                } else if let edge = layout.edge(at: value.location, in: game.puzzle) {
                    // A long press on an empty corridor marks it "no bridge".
                    if held >= Self.markPress, let onMarkEdge, game.board.bridges[edge] == 0 {
                        onMarkEdge(edge)
                        return
                    }
                    if game.board.bridges[edge] == 0
                        && game.board.isBlocked(edge: edge, puzzle: game.puzzle) {
                        reject(game.puzzle.edges[edge].a)
                    } else {
                        onCycleEdge(edge)
                    }
                } else {
                    game.selected = nil
                }
            }
    }

    /// How long a press on a corridor must last to mark it.
    static let markPress: TimeInterval = 0.45
    #endif

    private func reject(_ island: Int) {
        Haptics.error()
        rejectedIsland = island
        withAnimation(Motion.reject) {
            rejectedIsland = nil
        }
    }
}

/// One island disc: paper circle, capacity ring, numeral.
private struct IslandView: View {
    let island: Island
    let game: HashiGame
    let radius: CGFloat
    let isSelected: Bool
    /// The keyboard or remote cursor (or the Mac pointer) is on this island.
    var isCursor: Bool = false
    let isHighlighted: Bool
    let isWarning: Bool
    let isRejected: Bool
    let rippleHop: Int?
    let entranceDelay: TimeInterval
    let entranceDone: Bool
    var onAssistiveMark: ((Int) -> Void)? = nil
    var onAssistiveEdge: (Int) -> Void = { _ in }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var settled = false
    @State private var rippling = false

    private var count: Int { game.bridgeCount(at: island.id) }
    private var satisfied: Bool { game.isSatisfied(island.id) }
    private var overfilled: Bool { game.isOverfilled(island.id) }

    private var displayedNumber: Int {
        // Expert mode shows remaining capacity; never negative (overfill shows
        // the clue with the error tint instead of a confusing minus).
        if game.showRemainingCapacity && !overfilled {
            return max(0, game.remaining(at: island.id))
        }
        return island.clue
    }

    private var ringColor: Color {
        if overfilled || isWarning { return Theme.vermillionOnIsland }
        if rippling { return Theme.foamOnIsland }
        if satisfied { return Theme.foamOnIsland }
        return Theme.bridge
    }

    var body: some View {
        ZStack {
            Circle()
                .fill(Theme.island)
                .shadow(color: .black.opacity(0.10), radius: radius * 0.12, y: radius * 0.06)
            Circle()
                .stroke(Theme.islandRim, lineWidth: 1.5)
            // Capacity ring: fills clockwise as bridges attach.
            Circle()
                .trim(from: 0, to: min(1, CGFloat(count) / CGFloat(island.clue)))
                .stroke(ringColor, style: StrokeStyle(lineWidth: max(2.5, radius * 0.14),
                                                      lineCap: .round))
                .rotationEffect(.degrees(-90))
                .padding(max(1.5, radius * 0.08))
            if isSelected || isHighlighted {
                Circle()
                    .stroke(Theme.bridge, lineWidth: Metrics.selectionRing)
                    .padding(-max(2.5, radius * 0.16))
            } else if isCursor {
                // Lighter than the selection: "here", not "picked up".
                Circle()
                    .stroke(Theme.bridge.opacity(0.55),
                            style: StrokeStyle(lineWidth: Metrics.selectionRing, dash: [4, 3]))
                    .padding(-max(2.5, radius * 0.16))
            }
            Text("\(displayedNumber)")
                .font(Theme.islandFont(size: radius * 1.05))
                .foregroundStyle(overfilled ? Theme.vermillionOnIsland : Theme.inkOnIsland)
        }
        .frame(width: radius * 2, height: radius * 2)
        .scaleEffect(settleScale * (isCursor && Metrics.liftsCursor ? 1.12 : 1))
        .animation(Motion.selection, value: isCursor)
        .offset(x: isRejected && !reduceMotion ? 4 : 0)
        .opacity(entranceDone ? (satisfied && !isSelected ? 0.82 : 1) : 0)
        .offset(y: entranceDone ? 0 : 10)
        .animation(Motion.boardEntrance.delay(entranceDelay), value: entranceDone)
        .animation(Motion.islandSettle, value: satisfied)
        .animation(Motion.selection, value: isSelected)
        .onChange(of: satisfied) { _, now in
            guard now, !reduceMotion else { return }
            settled = true
            withAnimation(Motion.islandSettle) { settled = false }
        }
        .onChange(of: rippleHop) { _, hop in
            guard let hop else { rippling = false; return }
            let delay = reduceMotion ? 0 : Double(hop) * Motion.rippleStagger
            withAnimation(Motion.ripple.delay(delay)) { rippling = true }
        }
        .accessibilityElement()
        .accessibilityLabel("Island \(island.clue), row \(island.position.row + 1), column \(island.position.col + 1)")
        .accessibilityValue(accessibilityValue)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityActions {
            ForEach(game.puzzle.edgesAt[island.id], id: \.self) { edge in
                if let name = BoardSpeech.actionName(edge: game.puzzle.edges[edge], from: island, game: game) {
                    Button(name) { onAssistiveEdge(edge) }
                }
                if let onAssistiveMark,
                   let name = BoardSpeech.markActionName(edge: game.puzzle.edges[edge], from: island, game: game) {
                    Button(name) { onAssistiveMark(edge) }
                }
            }
        }
    }

    private var settleScale: CGFloat {
        settled ? 1.06 : 1
    }

    private var accessibilityValue: String {
        var value = overfilled ? "\(count) bridges, which is too many"
            : satisfied ? "complete" : "\(count) of \(island.clue) bridges"
        // Where the corridors lead, so the actions make sense on their own.
        let neighbours = game.puzzle.edgesAt[island.id].map { edge -> String in
            let other = game.puzzle.islands[game.puzzle.edges[edge].other(island.id)]
            let n = game.board.bridges[edge]
            let link = n == 0 ? (game.isMarked(edge) ? "marked no bridge" : "no bridge")
                : n == 1 ? "1 bridge" : "2 bridges"
            return "\(link) to the \(other.clue) \(BoardSpeech.side(of: other, from: island))"
        }
        if !neighbours.isEmpty { value += "; " + neighbours.joined(separator: ", ") }
        return value
    }
}
