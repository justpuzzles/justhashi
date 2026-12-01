import Foundation
import Testing
@testable import Hashi

/// 1.3: trial mode and "no bridge here" marks.
@Suite("Trial mode and marks")
@MainActor
struct TrialModeTests {
    private func game(_ puzzle: HashiPuzzle = Fixtures.square) -> HashiGame {
        HashiGame(puzzle: GeneratedHashiPuzzle(puzzle: puzzle, difficulty: .easy, techniqueProfile: [:]),
                  requestedDifficulty: .easy)
    }

    // MARK: - Trial

    @Test func discardPutsTheBoardBackAndForgetsTheTrialsMoves() {
        let game = game()
        game.cycleBridge(edge: 0)
        let before = game.board
        game.beginTrial()
        game.cycleBridge(edge: 1)
        game.cycleBridge(edge: 1)
        game.toggleMark(edge: 2)
        #expect(game.tentativeEdges == [1])
        #expect(game.tentativeMarks == [2])
        game.discardTrial()
        #expect(game.board == before)
        #expect(!game.isTrying)
        // The move made before the trial is still the one Undo takes back.
        game.undo()
        #expect(game.board == HashiBoardState(edgeCount: Fixtures.square.edges.count))
    }

    @Test func keepTurnsTheGuessIntoOrdinaryUndoableMoves() {
        let game = game()
        game.beginTrial()
        game.cycleBridge(edge: 1)
        game.keepTrial()
        #expect(!game.isTrying)
        #expect(game.tentativeEdges.isEmpty)
        #expect(game.board.bridges[1] == 1)
        #expect(game.canUndo)
        game.undo()
        #expect(game.board.bridges[1] == 0)
    }

    @Test func undoStopsAtTheStartOfTheTrial() {
        let game = game()
        game.cycleBridge(edge: 0)
        game.beginTrial()
        #expect(!game.canUndo)
        game.undo()
        #expect(game.board.bridges[0] == 1)
        game.cycleBridge(edge: 1)
        #expect(game.canUndo)
        game.undo()
        #expect(game.board.bridges[1] == 0)
        #expect(!game.canUndo)
    }

    @Test func aTrialThatSolvesThePuzzleIsKept() {
        let game = game()
        game.beginTrial()
        for edge in Fixtures.square.edges where Fixtures.square.solution[edge.id] > 0 {
            game.cycleBridge(edge: edge.id)
        }
        #expect(game.phase == .won)
        #expect(!game.isTrying)
    }

    @Test func anOpenTrialSurvivesASave() throws {
        let game = game()
        game.cycleBridge(edge: 0)
        game.beginTrial()
        game.cycleBridge(edge: 1)
        game.toggleMark(edge: 2)
        let data = try JSONEncoder().encode(game.snapshot)
        let resumed = HashiGame(snapshot: try JSONDecoder().decode(HashiGame.Snapshot.self, from: data))
        #expect(resumed.isTrying)
        #expect(resumed.tentativeEdges == [1])
        #expect(resumed.board.marks == [2])
        resumed.discardTrial()
        #expect(resumed.board.bridges[0] == 1 && resumed.board.bridges[1] == 0)
        #expect(resumed.board.marks.isEmpty)
    }

    /// A 1.2 save has neither `marks` nor `trial`.
    @Test func boardsSavedBefore13StillDecode() throws {
        let json = #"{"bridges":[1,0,2,0]}"#
        let board = try JSONDecoder().decode(HashiBoardState.self, from: Data(json.utf8))
        #expect(board.bridges == [1, 0, 2, 0])
        #expect(board.marks.isEmpty)
    }

    @Test func trialModeIsPaidAndMarksAreNot() {
        #expect(!FeatureGate.isTrialAvailable(unlocked: false))
        #expect(FeatureGate.isTrialAvailable(unlocked: true))
        // Marks have no gate at all: a free game takes them.
        let game = game()
        #expect(game.toggleMark(edge: 0))
    }

    // MARK: - Marks

    @Test func aMarkGoesOnlyOnAnEmptyCorridorAndUndoes() {
        let game = game()
        #expect(game.toggleMark(edge: 0))
        #expect(game.isMarked(0))
        game.undo()
        #expect(!game.isMarked(0))
        game.cycleBridge(edge: 1)
        #expect(!game.toggleMark(edge: 1))
        #expect(!game.isMarked(1))
    }

    @Test func aBridgeDrawnOnAMarkLiftsItInOneStep() {
        let game = game()
        game.toggleMark(edge: 0)
        game.cycleBridge(edge: 0)
        #expect(game.board.bridges[0] == 1)
        #expect(!game.isMarked(0))
        // One undo takes back the bridge and puts the mark back.
        game.undo()
        #expect(game.board.bridges[0] == 0)
        #expect(game.isMarked(0))
    }

    @Test func marksNeverDecideAWin() {
        let game = game()
        game.toggleMark(edge: 0)
        var board = game.board
        board.bridges = Fixtures.square.solution
        #expect(board.isSolved(for: Fixtures.square))
    }

    @Test func shiftArrowIsAMark() {
        #expect(BoardKey.from(keyCode: 126, characters: "", hasModifier: false, shift: true) == .mark(.up))
        #expect(BoardKey.from(keyCode: 123, characters: "", hasModifier: false, shift: true) == .mark(.left))
        #expect(BoardKey.from(keyCode: 126, characters: "", hasModifier: false) == .arrow(.up))
    }
}
