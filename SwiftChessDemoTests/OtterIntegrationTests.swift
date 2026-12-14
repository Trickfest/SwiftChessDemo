//
// SwiftChessDemo provides an iOS SwiftUI chess demo built with SwiftChessTools and embedded engines.
//
// See THIRD_PARTY.md for dependency attribution and license details.
//
// Licensed under the MIT License.
// You may obtain a copy of the License in the LICENSE file
// See the LICENSE file for more information.
//

import ChessCore
import ChessUI
import OtterEmbedded
import XCTest
@testable import SwiftChessDemo

@MainActor
final class OtterIntegrationTests: XCTestCase {
    func testModelSettingsAndDeterministicSelection() async throws {
        let engine = OtterEngine()
        let defaults = OtterSettings()
        let request = try defaults.request(initialFEN: Position.standardStartingFEN, moves: ["e2e4"])
        XCTAssertEqual(request.activeRating, .r1600)
        XCTAssertEqual(request.opponentRating, .r1600)
        XCTAssertTrue(request.useHistory)
        XCTAssertEqual(request.clock, .rapid)
        let prediction = try await engine.predict(request)
        let likely = try XCTUnwrap(prediction.moves.first)
        var settings = OtterSettings(activeRating: .below1100, opponentRating: .atLeast2000,
                                     temperature: 0, useHistory: false, timeControl: .bullet, remainingPercent: 15)
        XCTAssertEqual(try settings.choose(from: prediction), likely)
        let adjusted = try settings.request(initialFEN: request.initialFEN, moves: request.moves)
        XCTAssertEqual(adjusted.moves, ["e2e4"])
        XCTAssertEqual(adjusted.activeRating, .below1100)
        XCTAssertEqual(adjusted.opponentRating, .atLeast2000)
        XCTAssertFalse(adjusted.useHistory)
        XCTAssertEqual(adjusted.clock, try OtterClock(baseSeconds: 60, incrementSeconds: 0, remainingFraction: 0.15))
        for value in [0.1, 0.8, 1.0, 1.2, 2] {
            settings.temperature = value
            let sampled = try settings.choose(from: prediction)
            XCTAssertTrue(prediction.moves.contains { $0.uci == sampled.uci })
        }
        await engine.unload()
    }

    func testOtterCanOpenAsWhiteAndRespondAsBlack() async throws {
        for color in [PieceColor.white, .black] {
            let model = GameViewModel(
                playerColor: color, pieceSet: .artDecoMonochrome, boardTheme: .classicGreen,
                startingEngine: .otter,
                minimumEngineThinkingSeconds: 0
            )
            model.setEvaluationBarVisible(false)
            model.startIfNeeded()
            XCTAssertEqual(model.selectedEngineKind, .otter)
            XCTAssertEqual(model.otterSettings, OtterSettings())
            if color == .white {
                model.handleUserMove(move: try Move(string: "e2e4"), isLegal: true)
            }
            let ply = color == .white ? 2 : 1
            for _ in 0..<500 {
                if model.liveMoveCount == ply { break }
                try await Task.sleep(for: .milliseconds(10))
            }
            XCTAssertEqual(model.liveMoveCount, ply)
            XCTAssertEqual(model.sideToMove, color)
            XCTAssertNil(model.evaluationEngineKind)
            model.setOtterSettings(OtterSettings(temperature: 0.8))
            XCTAssertEqual(model.otterSettings.temperature, 0.8)
            model.setSuggestionArrowCount(2)
            for _ in 0..<500 {
                if !model.moveLikelihoods.isEmpty { break }
                try await Task.sleep(for: .milliseconds(10))
            }
            XCTAssertEqual(model.boardModel.arrows.count, 2)
            XCTAssertTrue(model.moveLikelihoods.values.allSatisfy { $0 > 0 && $0 < 1 })
            model.setSuggestionArrowCount(0)
            XCTAssertTrue(model.moveLikelihoods.isEmpty)
            XCTAssertTrue(model.boardModel.arrows.isEmpty)
            model.cleanup()
            await EmbeddedEngineLifecycleCoordinator.shared.waitForPendingTeardown()
        }
    }

    func testBothComparisonsShowTheRecordedMoveWithoutChangingTheGame() async throws {
        var timeline = try GameTimeline()
        for move in ["e2e4", "e7e5", "g1f3"] {
            try timeline.append(Move(string: move))
        }
        let model = GameViewModel(playerColor: .white, pieceSet: .artDecoMonochrome, boardTheme: .classicGreen,
                                  initialTimeline: timeline)
        model.selectPosition(atPly: 1)
        let snapshot = try XCTUnwrap(model.ratingComparisonPosition)
        XCTAssertEqual(snapshot.moves, ["e2e4"])
        XCTAssertEqual(snapshot.playedMoveUCI, "e7e5")
        for engine in [DemoEngineKind.otter, .maia, .otter] {
            let table = try await model.compareRatings(
                at: snapshot, engine: engine, ratings: [1200, 1600, 2000], opponentRating: 1600
            )
            XCTAssertFalse(table.isTerminal)
            XCTAssertEqual(table.rows.first?.san, "e5")
            XCTAssertEqual(table.rows.first?.wasPlayed, true)
            XCTAssertEqual(table.rows.filter(\.wasPlayed).count, 1)
            for column in 0..<3 {
                let total = table.rows.reduce(0.0) { $0 + $1.probabilities[column] }
                XCTAssertEqual(total + (table.otherMoveProbabilities?[column] ?? 0), 1, accuracy: 0.0001)
            }
            XCTAssertEqual(model.positionFEN, snapshot.fen)
            XCTAssertEqual(model.liveMoveCount, 3)
            XCTAssertEqual(model.selectedEngineKind, .stockfish)
        }
        model.cleanup()
        await EmbeddedEngineLifecycleCoordinator.shared.waitForPendingTeardown()
    }

    func testReplacingAnAnalysisRetainsOnlyTheLatestRequestAndClosesTheSession() async throws {
        let engine = OtterEngine()
        var events: [EngineProviderEvent] = []
        let provider = OtterMoveProvider(engine: engine) { events.append($0) }
        func request() -> EngineSearchRequest {
            EngineSearchRequest(engineKind: .otter, purpose: .suggestions, fen: Position.standardStartingFEN,
                                sideToMove: .white, moveTimeMilliseconds: 250, multiPVCount: 3)
        }
        provider.startOrQueueSearch(request())
        let last = request()
        provider.cancelAnalysisSearch(queueReplacement: last)
        for _ in 0..<500 {
            if !provider.isBusy { break }
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTAssertEqual(events.count, 1)
        guard case .predictions(let moves, let actual) = events.first else {
            return XCTFail("Expected only the final ranked moves: \(events)")
        }
        XCTAssertEqual(actual, last)
        XCTAssertEqual(moves.count, 3)
        XCTAssertEqual(moves.map(\.probability), moves.map(\.probability).sorted(by: >))
        provider.suspend()
        let warm = await engine.isLoaded
        XCTAssertTrue(warm)
        provider.startOrQueueSearch(request())
        provider.closeGame()
        await EmbeddedEngineLifecycleCoordinator.shared.waitForPendingTeardown()
        let loaded = await engine.isLoaded
        XCTAssertFalse(loaded)
        XCTAssertFalse(provider.isBusy)
        XCTAssertEqual(events.count, 1)
    }
}
