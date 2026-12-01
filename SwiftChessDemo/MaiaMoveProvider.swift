//
// SwiftChessDemo provides an iOS SwiftUI chess demo built with SwiftChessTools and embedded engines.
//
// See THIRD_PARTY.md for dependency attribution and license details.
//
// Licensed under the MIT License.
// You may obtain a copy of the License in the LICENSE file
// See the LICENSE file for more information.
//

import Foundation
import MaiaUCI
import MaiaEmbedded

/// Maia owns its state and never redirects the process's C++ streams.
private final class MaiaEngineTransport: EmbeddedEngineTransport, @unchecked Sendable {
    private let engine: MaiaEngine
    init(model: MaiaSession, lineHandler: @escaping @Sendable (String) -> Void) throws {
        engine = MaiaEngine(session: model, lineHandler: lineHandler)
        try engine.start()
    }
    nonisolated func sendCommand(_ command: String) { engine.sendCommand(command) }
    nonisolated func stop() { engine.stop() }
    nonisolated func shutdown() async { await engine.shutdown() }
}

/// Uses the same request, timeout and stale-event policy as the other engines.
@MainActor
final class MaiaMoveProvider: DemoEngineProvider {
    private let session: EmbeddedEngineProviderSession
    private let model: MaiaSession?
    private var isClosed = false

    init(eventHandler: @escaping DemoEngineEventHandler) {
        let model = Bundle.main.url(forResource: "maia3-79m", withExtension: "onnx").map {
            MaiaSession(configuration: .init(modelURL: $0))
        }
        self.model = model
        session = EmbeddedEngineProviderSession(
            engineKind: .maia, startupSequence: .providerSendsUCI,
            lifecycleCoordinator: .shared,
            transportFactory: { lineHandler in
                guard let model else { throw MaiaError.modelNotFound }
                return try MaiaEngineTransport(model: model, lineHandler: lineHandler)
            },
            eventHandler: eventHandler)
    }
    let engineKind: DemoEngineKind = .maia
    var activePurpose: EngineSearchPurpose? { session.activePurpose }
    var activeFEN: String? { session.activeFEN }
    var isBusy: Bool { session.isBusy }
    func startOrQueueSearch(_ request: EngineSearchRequest) { session.startOrQueueSearch(request) }
    func cancelAnalysisSearch(queueReplacement: EngineSearchRequest?) {
        session.cancelAnalysisSearch(queueReplacement: queueReplacement)
    }
    func stop() { session.stop() }

    /// The comparison and UCI adapter use one native model for this game.
    func compare(_ request: MaiaRequest, ratings: [MaiaRatingPair]) async throws -> [MaiaPrediction] {
        guard let model else { throw MaiaError.modelNotFound }
        await EmbeddedEngineLifecycleCoordinator.shared.waitForPendingTeardown()
        try checkComparisonIsActive()
        try await model.prepare()
        try checkComparisonIsActive()
        return try await model.compare(request, ratings: ratings)
    }

    /// Drain the UCI adapter first. The actor drains any in-flight comparison
    /// before unloading, and the coordinator gates the next game's model load.
    func closeGame() {
        guard !isClosed else { return }
        isClosed = true
        stop()
        if let model {
            EmbeddedEngineLifecycleCoordinator.shared.enqueueLifecycleOperation {
                await model.unload()
            }
        }
    }

    private func checkComparisonIsActive() throws {
        try Task.checkCancellation()
        if isClosed { throw CancellationError() }
    }
}
