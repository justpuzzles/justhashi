import Foundation

/// Trial mode (1.3): "what if this bridge goes here?" played out in its own
/// colour, then kept or thrown away in one step.
///
/// The session remembers the board as it was when the trial began and how
/// deep the undo stack was. Everything drawn after that is tentative: Keep
/// forgets the session (the moves stay, ordinary and undoable), Discard puts
/// the remembered board back and drops the undo entries made since. Undo
/// cannot reach past the start while a trial is open, so the two never
/// disagree.
///
/// Generic over the board, and Foundation-only, because every grid game in
/// the family wants the same thing (Nurikabe's 仮置き is the top request in
/// Japan). Candidate for PuzzleKit once a second game adopts it.
nonisolated struct TrialSession<Board: Codable & Sendable & Equatable>: Codable, Sendable, Equatable {
    /// The board when the trial began.
    let base: Board
    /// The undo stack's depth when the trial began.
    let undoDepth: Int

    /// Whether an undo stack of this depth may pop: only entries made inside
    /// the trial can be undone while it is open.
    func canUndo(stackDepth: Int) -> Bool {
        stackDepth > undoDepth
    }
}

extension TrialSession where Board == HashiBoardState {
    /// Corridors whose bridges differ from where the trial began: the ones
    /// drawn in the trial colour.
    nonisolated func tentativeEdges(in board: HashiBoardState) -> Set<Int> {
        var edges: Set<Int> = []
        for edge in board.bridges.indices where board.bridges[edge] != base.bridges[edge] {
            edges.insert(edge)
        }
        return edges
    }

    /// Marks put down or lifted inside the trial.
    nonisolated func tentativeMarks(in board: HashiBoardState) -> Set<Int> {
        board.marks.symmetricDifference(base.marks)
    }
}
