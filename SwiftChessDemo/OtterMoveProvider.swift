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
import ChessUCI
import Foundation
import OtterEmbedded

/// Otter is a direct, cancellable Swift predictor, not a UCI search engine.
/// A single game-scoped actor serves both colors, suggestions and comparisons.
@MainActor
final class OtterMoveProvider: DemoEngineProvider {
    let engineKind: DemoEngineKind = .otter
    private let engine: OtterEngine
    private let eventHandler: DemoEngineEventHandler
    private var active: EngineSearchRequest?
    private var predictionTask: Task<Void, Never>?
    private var deadline: Task<Void, Never>?
    private var closed = false

    init(engine: OtterEngine = OtterEngine(), eventHandler: @escaping DemoEngineEventHandler) {
        self.engine = engine
        self.eventHandler = eventHandler
    }

    var activePurpose: EngineSearchPurpose? { active?.purpose }
    var activeFEN: String? { active?.fen }
    var isBusy: Bool { active != nil }

    func startOrQueueSearch(_ request: EngineSearchRequest) {
        guard !closed, request.engineKind == .otter, active?.purpose != .opponentMove else { return }
        stop()
        guard request.purpose != .evaluation else {
            eventHandler(.failure(message: "Otter does not evaluate positions.", request: request))
            return
        }

        active = request
        predictionTask = Task { [weak self, engine] in
            do {
                await EmbeddedEngineLifecycleCoordinator.shared.waitForPendingTeardown()
                try Task.checkCancellation()
                let input = try request.otterSettings.request(
                    initialFEN: request.initialFEN ?? request.fen,
                    moves: request.initialFEN == nil ? [] : request.moves
                )
                let prediction = try await engine.predict(input)
                try Task.checkCancellation()
                try self?.complete(request, prediction: prediction)
            } catch OtterError.gameOver {
                self?.finish(request, with: .output(.bestMove(.init(rawLine: "bestmove (none)", move: nil)), request: request))
            } catch {
                guard !Task.isCancelled else { return }
                self?.finish(request, with: .failure(message: error.localizedDescription, request: request))
            }
        }
        deadline = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(request.safetyTimeoutSeconds)) }
            catch { return }
            self?.finish(request, with: .timeoutWithoutBestMove(request))
        }
    }

    private func complete(_ request: EngineSearchRequest, prediction: OtterPrediction) throws {
        guard active == request else { return }
        if request.purpose == .suggestions {
            let ranked = try prediction.moves.prefix(request.multiPVCount).map {
                PredictedMove(move: try Move(string: $0.uci), probability: $0.probability)
            }
            finish(request, with: .predictions(ranked, request: request))
        } else {
            let choice = try request.otterSettings.choose(from: prediction)
            let best = UCIBestMove(rawLine: "bestmove \(choice.uci)", move: try Move(string: choice.uci))
            finish(request, with: .output(.bestMove(best), request: request))
        }
    }

    private func finish(_ request: EngineSearchRequest, with event: EngineProviderEvent) {
        guard active == request else { return }
        stop()
        eventHandler(event)
    }

    func cancelAnalysisSearch(queueReplacement: EngineSearchRequest?) {
        guard active?.purpose != .opponentMove else { return }
        stop()
        if let queueReplacement { startOrQueueSearch(queueReplacement) }
    }

    /// Keep inference warm between turns, including while Stockfish evaluates.
    func stop() {
        active = nil
        predictionTask?.cancel()
        predictionTask = nil
        deadline?.cancel()
        deadline = nil
    }

    func closeGame() {
        guard !closed else { return }
        closed = true
        stop()
        EmbeddedEngineLifecycleCoordinator.shared.enqueueLifecycleOperation { [engine] in
            await engine.unload()
        }
    }

    func compare(_ request: OtterRequest) async throws -> OtterPrediction {
        await EmbeddedEngineLifecycleCoordinator.shared.waitForPendingTeardown()
        guard !closed else { throw CancellationError() }
        let prediction = try await engine.predict(request)
        guard !closed else { throw CancellationError() }
        return prediction
    }
}
