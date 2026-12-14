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

/// Shared event callback signature used by embedded engine providers.
typealias DemoEngineEventHandler = @MainActor (EngineProviderEvent) -> Void

/// Embedded engines exposed by the demo game screen.
enum DemoEngineKind: String, CaseIterable, Hashable, Identifiable, Sendable {
    case stockfish
    case arasan
    case maia
    case otter

    /// Human models predict moves; only the search engines supply scores.
    var predictsHumanMoves: Bool { self == .maia || self == .otter }

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .stockfish:
            return "Stockfish"
        case .arasan:
            return "Arasan"
        case .maia:
            return "Maia"
        case .otter:
            return "Otter"
        }
    }
}

/// Move-time values exposed by the demo for live engine searches.
enum EngineMoveTime: Int, CaseIterable, Identifiable, Sendable {
    case quarterSecond = 250
    case halfSecond = 500
    case oneSecond = 1_000
    case twoSeconds = 2_000
    case fiveSeconds = 5_000
    case tenSeconds = 10_000

    var id: Int { rawValue }

    var displayName: String {
        switch self {
        case .quarterSecond:
            return "250ms"
        case .halfSecond:
            return "500ms"
        case .oneSecond:
            return "1s"
        case .twoSeconds:
            return "2s"
        case .fiveSeconds:
            return "5s"
        case .tenSeconds:
            return "10s"
        }
    }

    static let defaultValue: EngineMoveTime = .oneSecond

    static func closest(milliseconds: Int) -> EngineMoveTime {
        guard let minimum = allCases.first, let maximum = allCases.last else {
            return defaultValue
        }
        if milliseconds <= minimum.rawValue { return minimum }
        if milliseconds >= maximum.rawValue { return maximum }

        return allCases.min { lhs, rhs in
            abs(lhs.rawValue - milliseconds) < abs(rhs.rawValue - milliseconds)
        } ?? defaultValue
    }
}

/// Distinguishes searches that apply a move from analysis searches that update
/// display-only UI such as evaluation and suggestion arrows.
enum EngineSearchPurpose: Equatable, Sendable {
    case opponentMove
    case suggestions
    case evaluation

    var isAnalysis: Bool {
        switch self {
        case .suggestions, .evaluation:
            return true
        case .opponentMove:
            return false
        }
    }
}

/// One engine request against one board position.
struct EngineSearchRequest: Equatable, Sendable {
    static let safetyTimeoutGraceSeconds = 3

    /// Distinguishes repeated searches of the same FEN, including after reset.
    let id: UUID
    /// Timeline position being searched, captured before a move is applied.
    let positionPly: Int
    let engineKind: DemoEngineKind
    let purpose: EngineSearchPurpose
    let fen: String
    let sideToMove: PieceColor
    let moveTimeMilliseconds: Int
    let multiPVCount: Int
    let safetyTimeoutSeconds: Int
    let maiaSettings: MaiaSettings
    let otterSettings: OtterSettings
    let initialFEN: String?
    let moves: [String]

    init(
        engineKind: DemoEngineKind,
        purpose: EngineSearchPurpose,
        fen: String,
        sideToMove: PieceColor,
        moveTimeMilliseconds: Int,
        multiPVCount: Int,
        safetyTimeoutSeconds: Int? = nil,
        id: UUID = UUID(),
        positionPly: Int = 0,
        maiaSettings: MaiaSettings = .init(),
        otterSettings: OtterSettings = .init(),
        initialFEN: String? = nil,
        moves: [String] = []
    ) {
        self.id = id
        self.maiaSettings = maiaSettings
        self.otterSettings = otterSettings
        self.initialFEN = initialFEN
        self.moves = moves
        self.positionPly = positionPly
        self.engineKind = engineKind
        self.purpose = purpose
        self.fen = fen
        self.sideToMove = sideToMove
        self.moveTimeMilliseconds = max(1, moveTimeMilliseconds)
        self.multiPVCount = min(256, max(1, multiPVCount))
        self.safetyTimeoutSeconds = max(
            1,
            safetyTimeoutSeconds ?? Self.defaultSafetyTimeoutSeconds(for: self.moveTimeMilliseconds)
        )
    }

    static func defaultSafetyTimeoutSeconds(for moveTimeMilliseconds: Int) -> Int {
        let positiveMilliseconds = max(1, moveTimeMilliseconds)
        let wholeSeconds = positiveMilliseconds / 1_000
        let roundedSeconds = wholeSeconds + (positiveMilliseconds.isMultiple(of: 1_000) ? 0 : 1)
        let (timeout, overflowed) = roundedSeconds.addingReportingOverflow(safetyTimeoutGraceSeconds)
        return overflowed ? Int.max : timeout
    }
}

/// Typed output from a live engine provider.
enum EngineProviderEvent: Equatable, Sendable {
    case predictions([PredictedMove], request: EngineSearchRequest)
    case output(UCIParsedLine, request: EngineSearchRequest)
    case timeout(EngineSearchRequest)
    case timeoutWithoutBestMove(EngineSearchRequest)
    case failure(message: String, request: EngineSearchRequest)
}

/// A human model's original probability, before any sampling adjustments.
struct PredictedMove: Equatable, Sendable {
    let move: Move
    let probability: Double
}

/// App-local abstraction shared by UCI engines and direct prediction providers.
@MainActor
protocol DemoEngineProvider: AnyObject {
    var engineKind: DemoEngineKind { get }
    var activePurpose: EngineSearchPurpose? { get }
    var activeFEN: String? { get }
    var isBusy: Bool { get }

    func startOrQueueSearch(_ request: EngineSearchRequest)
    func cancelAnalysisSearch(queueReplacement: EngineSearchRequest?)
    func suspend()
    func stop()
}

extension DemoEngineProvider {
    /// Providers without a reusable inactive state fall back to terminal teardown.
    func suspend() {
        stop()
    }
}
