//
// SwiftChessDemo provides an iOS SwiftUI chess demo built with SwiftChessTools and embedded engines.
//
// See THIRD_PARTY.md for dependency attribution and license details.
//
// Licensed under the MIT License.
// You may obtain a copy of the License in the LICENSE file
// See the LICENSE file for more information.
//

import Combine
import ChessCore
import ChessUI
import ChessUCI
import Foundation

/// Coordinate-label choices exposed by the demo's in-game preferences.
enum GameCoordinateLabelMode: String, CaseIterable, Identifiable, Sendable {
    case none
    case inside
    case outside

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .none:
            return "None"
        case .inside:
            return "Inside"
        case .outside:
            return "Outside"
        }
    }
}

/// Coordinates the chess game state, the UI, and the embedded engine.
///
/// Teaching focus:
/// - ChessCore handles rules, legal moves, and game state.
/// - ChessUI renders an independent copy of the selected position.
/// - The live Game is the sole authority for gameplay and engine work.
/// - DemoEngineProvider implementations isolate embedded engine UCI lifecycle.
final class GameViewModel: ObservableObject {
    typealias EngineProviderFactory = @MainActor (@escaping DemoEngineEventHandler) -> any DemoEngineProvider

    /// Lightweight model for the end-of-game alert content.
    struct GameResult: Identifiable {
        let id = UUID()
        let title: String
        let message: String
    }

    /// One external-move announcement, identified so repeated SAN can still be announced.
    struct MoveAnnouncement: Equatable {
        let id = UUID()
        let message: String
    }

    /// An engine score for one searched position, retained for this game only.
    struct RecordedEvaluation: Equatable {
        let fen: String
        let evaluation: ChessEvaluation
        let engineKind: DemoEngineKind
        let depth: Int?
    }

    /// Alert types shown by the GameView.
    enum GameAlert: Identifiable {
        case resignConfirmation
        case result(GameResult)

        /// Stable ID so SwiftUI can manage alert presentation.
        var id: String {
            switch self {
            case .resignConfirmation:
                return "resignConfirmation"
            case .result(let result):
                return result.id.uuidString
            }
        }
    }

    /// User-visible engine activity shown on the game screen.
    enum EngineActivityState: Equatable {
        case idle
        case thinking(engine: DemoEngineKind)
        case timeoutWaiting(engine: DemoEngineKind)
        case notice(String)

        var message: String? {
            switch self {
            case .idle:
                return nil
            case .thinking(let engine):
                return "\(engine.displayName) thinking..."
            case .timeoutWaiting(let engine):
                return "\(engine.displayName) timed out; waiting for best move..."
            case .notice(let message):
                return message
            }
        }

        var accessibilityValue: String {
            message ?? "Idle"
        }

        var showsProgress: Bool {
            switch self {
            case .thinking, .timeoutWaiting:
                return true
            case .idle, .notice:
                return false
            }
        }
    }

    /// Drives alert presentation in the view.
    @Published var activeAlert: GameAlert?
    /// Preserve the board, game history and engine session when changing appearance.
    @Published var pieceSet: DemoPieceSet {
        didSet {
            boardModel.pieceSet = pieceSet.preset
            pieceArtwork = pieceSet.artwork(renderingScale: pieceRenderingScale)
        }
    }
    // Resolve the twelve images only when the selection or size changes.
    private(set) var pieceArtwork: ChessPieceArtwork?
    @Published private var pieceRenderingScaleOverrides: [DemoPieceSet: CGFloat] = [:]

    var pieceRenderingScale: CGFloat {
        pieceRenderingScaleOverrides[pieceSet] ?? pieceSet.defaultScale
    }

    var hasPieceRenderingScaleOverride: Bool {
        pieceRenderingScaleOverrides[pieceSet] != nil
    }

    /// A custom size belongs only to the replacement images. In particular,
    /// resizing the knights leaves the user's Merida size unchanged.
    func setPieceRenderingScale(_ scale: CGFloat?) {
        let range = ChessBoardModel.pieceRenderingScaleRange
        let normalized = scale.flatMap { $0.isFinite ? min(max($0, range.lowerBound), range.upperBound) : nil }
        pieceRenderingScaleOverrides[pieceSet] = normalized
        switch pieceSet {
        case .builtIn(let preset):
            boardModel.pieceRenderingScaleOverrides[preset] = normalized
        case .prism, .customKnights:
            pieceArtwork = pieceSet.artwork(renderingScale: pieceRenderingScale)
        }
    }

    func resetPieceRenderingScale() {
        setPieceRenderingScale(nil)
    }

    /// Bundled theme or app-supplied palette selected in Preferences.
    @Published var boardTheme: DemoBoardTheme {
        didSet {
            boardTheme.apply(to: boardModel)
        }
    }
    /// Controls whether ChessUI hides coordinates or renders them inside or outside the board.
    @Published private(set) var coordinateLabelMode = GameCoordinateLabelMode.inside
    /// Controls whether the game screen shows ChessUI's status component.
    @Published var showsGameStatus = true
    /// Controls whether the game screen shows ChessUI's move-list component.
    @Published var showsMoveList = true
    /// Controls whether the game screen shows ChessUI's evaluation bar.
    @Published var showsEvaluationBar = true
    /// Material stays available even with engine evaluation disabled.
    @Published private(set) var showsMaterial = true
    /// Number of app-supplied engine suggestion arrows shown on the board.
    @Published private(set) var suggestionArrowCount: Int
    /// Move time used for future engine and suggestion searches.
    @Published private(set) var engineMoveTime: EngineMoveTime
    /// Embedded engine used for future live replies and suggestion analysis.
    @Published private(set) var selectedEngineKind: DemoEngineKind
    /// Human-game prediction settings; engine-demo settings live in each side's configuration.
    @Published private(set) var maiaSettings = MaiaSettings()
    @Published private(set) var otterSettings = OtterSettings()
    /// Original human-move probabilities, never searched evaluation scores.
    @Published private(set) var moveLikelihoods: [String: Double] = [:]
    /// Authoritative live status, never the historical board's status.
    @Published private(set) var gameStatus: GameStatus
    /// Authoritative live side to move.
    @Published private(set) var sideToMove: PieceColor
    /// Display-ready move records for ChessUI's move list.
    @Published private(set) var moveRecords: [ChessMoveRecord] = []
    /// Latest engine or automatic-scenario move to announce to assistive apps.
    @Published private(set) var moveAnnouncement: MoveAnnouncement?
    /// App-owned displayed ply. Zero represents the initial position.
    @Published private(set) var selectedMovePly: Int? = 0
    @Published private(set) var displayedGameStatus: GameStatus
    @Published private(set) var displayedSideToMove: PieceColor
    @Published private(set) var displayedMaterial: GameMaterial
    /// Display-ready evaluation derived from parsed engine output.
    @Published private(set) var evaluation: ChessEvaluation
    /// Engine that produced the displayed live evaluation, retained until replacement output arrives.
    @Published private(set) var evaluationEngineKind: DemoEngineKind?
    /// Scores are keyed by timeline ply, not move number or the browsing cursor.
    @Published private var recordedEvaluations: [Int: RecordedEvaluation] = [:]
    /// Current FEN exposed to UI tests for black-box board-change assertions.
    @Published private(set) var positionFEN: String
    /// Current engine activity or recoverable engine status notice.
    @Published private(set) var engineActivity: EngineActivityState = .idle
    /// Engine-vs-engine settings used only by demo mode.
    @Published private(set) var engineDemoConfiguration: EngineDemoConfiguration
    /// Playback state for engine-vs-engine demo mode.
    @Published private(set) var engineDemoRunState: EngineDemoRunState = .paused
    /// Engine and move time selected for the most recent engine-vs-engine move request.
    @Published private(set) var engineDemoLastMoveConfiguration: EngineDemoMoveConfiguration?

    /// The human player's color; used to gate whose turn it is.
    let playerColor: PieceColor
    /// Whether the game is user-driven or engine-vs-engine.
    let gameMode: DemoGameMode
    /// ChessUI model that binds to the board UI.
    let boardModel: ChessBoardModel

    /// FEN serializer from ChessCore.
    private let fenSerializer = FENSerializer()
    /// Mutable authoritative game, kept independent of the displayed board copy.
    private var liveGame: Game
    /// Validated live move history; selection and explicit outcomes remain app-owned.
    private var timeline: GameTimeline
    /// Optional deterministic move provider used for scenarios and scenario-backed UI tests.
    private let moveProvider: GameMoveProvider?
    /// Scenario being replayed, if this game was launched in scenario mode.
    private let scenario: GameScenario?
    /// Position used when replaying an engine-vs-engine demo from the beginning.
    private let initialPosition: Position
    /// Work item used to hold a fast engine reply until the minimum visible thinking time elapses.
    private var pendingEngineMoveWorkItem: DispatchWorkItem?
    /// Work item used to restore the normal game-status row after transient engine notices.
    private var engineActivityClearWorkItem: DispatchWorkItem?
    /// Work item used to advance automatic scenario replay.
    private var scenarioReplayWorkItem: DispatchWorkItem?
    /// Work item used to pace engine-vs-engine auto-play after a move has landed.
    private var engineDemoPacingWorkItem: DispatchWorkItem?
    /// Latest first move for each one-based MultiPV rank.
    private var suggestedMovesByRank: [Int: Move] = [:]
    /// FEN for the cached suggestion ranks.
    private var suggestedMovesPositionFEN: String?
    /// Ensures we only start the engine once when the view appears.
    private var didStart = false
    /// Minimum visible thinking time for an engine reply.
    private let minimumEngineThinkingSeconds: TimeInterval
    /// Delay between moves during automatic scenario replay.
    private let scenarioReplayDelaySeconds: TimeInterval
    /// Factory for the Stockfish-backed move and analysis provider.
    private let stockfishProviderFactory: EngineProviderFactory
    /// Human-move providers load their models on first use, not during setup.
    private let maiaProviderFactory: EngineProviderFactory
    private let otterProviderFactory: EngineProviderFactory
    private lazy var otterProvider: any DemoEngineProvider =
        otterProviderFactory { [weak self] event in
            self?.receiveEngineProviderEvent(event)
        }
    /// Human-model likelihoods are tied to the authoritative live position.
    private var moveLikelihoodsFEN: String?
    private lazy var maiaProvider: any DemoEngineProvider =
        maiaProviderFactory { [weak self] event in
            self?.receiveEngineProviderEvent(event)
        }
    /// Factory for the Arasan-backed move and analysis provider.
    private let arasanProviderFactory: EngineProviderFactory
    /// Stockfish-backed move and analysis provider for normal gameplay.
    private lazy var stockfishProvider: any DemoEngineProvider =
        stockfishProviderFactory { [weak self] event in
            self?.receiveEngineProviderEvent(event)
        }
    /// Arasan-backed move and analysis provider for normal gameplay.
    private lazy var arasanProvider: any DemoEngineProvider =
        arasanProviderFactory { [weak self] event in
            self?.receiveEngineProviderEvent(event)
        }
    /// When the current opponent search began, used to make the delay a minimum rather than additive.
    private var opponentSearchStartedAt: Date?
    /// Whether the current opponent search has crossed the provider timeout.
    private var opponentSearchTimedOut = false
    /// Latest legal first move from the current opponent search's principal variation.
    private var latestOpponentPrincipalVariationMove: Move?
    /// Exact active move-producing request, used to reject stale cross-engine events.
    private var activeOpponentSearchRequest: EngineSearchRequest?
    /// Identity of the live analysis request; retained while browsing history.
    private var activeAnalysisSearchRequest: EngineSearchRequest?
    /// Stockfish supplies display-only scores for human-model games. The
    /// completion action resumes analysis or playback, never applies its move.
    private enum IndependentEvaluationContinuation { case analysis, demoMove }
    private var independentEvaluationRequest: EngineSearchRequest?
    private var independentEvaluationContinuation: IndependentEvaluationContinuation?
    /// Seeded generator used by deterministic engine-vs-engine stress mode.
    private var engineDemoRandomGenerator: SeededRandomGenerator

    init(
        playerColor: PieceColor,
        pieceSet: ChessPieceSet,
        boardTheme: ChessBoardTheme,
        gameMode: DemoGameMode = .humanVsEngine,
        startingEngine: DemoEngineKind? = nil,
        engineDemoConfiguration: EngineDemoConfiguration = .defaultConfiguration(),
        scenario: GameScenario? = nil,
        minimumEngineThinkingSeconds: TimeInterval? = nil,
        scenarioReplayDelaySeconds: TimeInterval? = nil,
        stockfishProviderFactory: @escaping EngineProviderFactory = { StockfishMoveProvider(eventHandler: $0) },
        arasanProviderFactory: @escaping EngineProviderFactory = { ArasanMoveProvider(eventHandler: $0) },
        maiaProviderFactory: @escaping EngineProviderFactory = { MaiaMoveProvider(eventHandler: $0) },
        otterProviderFactory: @escaping EngineProviderFactory = { OtterMoveProvider(eventHandler: $0) },
        initialTimeline: GameTimeline? = nil
    ) {
        // Capture user configuration so the view model can enforce turn order.
        self.playerColor = playerColor
        self.scenario = scenario
        self.gameMode = scenario == nil ? gameMode : .humanVsEngine
        let normalizedEngineDemoConfiguration = engineDemoConfiguration.normalized()
        self.engineDemoConfiguration = normalizedEngineDemoConfiguration
        self.engineDemoRandomGenerator = SeededRandomGenerator(
            seed: normalizedEngineDemoConfiguration.stress.seed
        )
        if let scenario {
            self.moveProvider = ScenarioReplayMoveProvider(scenario: scenario)
        } else {
            self.moveProvider = nil
        }
        // Store the engine move time so future searches use the current setting.
        self.engineMoveTime = Self.initialEngineMoveTime
        // Default to Stockfish because it was the original demo engine.
        self.selectedEngineKind = startingEngine ?? Self.initialEngineKind
        // UI tests can lower the minimum visible thinking time while normal demo launches keep it.
        self.minimumEngineThinkingSeconds = Self.normalizedDelay(
            minimumEngineThinkingSeconds ?? Self.initialMinimumEngineThinkingSeconds
        )
        self.scenarioReplayDelaySeconds = Self.normalizedDelay(
            scenarioReplayDelaySeconds ?? Self.initialScenarioReplayDelaySeconds
        )
        self.stockfishProviderFactory = stockfishProviderFactory
        self.arasanProviderFactory = arasanProviderFactory
        self.maiaProviderFactory = maiaProviderFactory
        self.otterProviderFactory = otterProviderFactory
        // Keep the selected ChessUI artwork available for menus and board updates.
        self.pieceSet = .builtIn(pieceSet)
        // Keep the selected ChessUI board theme available for menus and board updates.
        self.boardTheme = .builtIn(boardTheme)
        // Use the scenario's starting position when replaying PGN fixtures.
        // Scenario roots are already validated by their loader. An injected
        // timeline supports deterministic model tests without mutating the UI.
        let startingTimeline = scenario.map { try! GameTimeline(initialPosition: $0.initialPosition) }
            ?? initialTimeline ?? (try! GameTimeline())
        let initialPosition = startingTimeline.initialPosition
        self.initialPosition = initialPosition
        self.timeline = startingTimeline
        let initialGame = try! startingTimeline.game(atPly: startingTimeline.moveCount)
        self.liveGame = initialGame
        self.moveRecords = startingTimeline.moveRecords
        self.selectedMovePly = startingTimeline.moveCount
        let initialFen = FENSerializer().fen(from: initialGame.position)
        self.positionFEN = initialFen
        self.gameStatus = initialGame.status
        self.sideToMove = initialGame.position.state.turn
        self.displayedGameStatus = initialGame.status
        self.displayedSideToMove = initialGame.position.state.turn
        self.displayedMaterial = GameMaterial(timeline: startingTimeline, displayedGame: initialGame)
        self.evaluation = Self.initialEvaluation
        self.evaluationEngineKind = nil
        self.suggestionArrowCount = Self.initialSuggestionArrowCount
        // ChessUI owns the board and perspective rendering.
        self.boardModel = ChessBoardModel(
            fen: initialFen,
            perspective: playerColor,
            boardTheme: boardTheme,
            pieceSet: pieceSet
        )
        if self.gameMode == .engineVsEngine {
            self.boardModel.moveAnimationDuration = Self.engineDemoMoveAnimationDuration
        }
        // Let ChessUI report only legal moves for the side to move; the view
        // model still gates those moves to the human player's turn.
        self.boardModel.interactionMode = self.moveProvider?.isAutomaticReplay == true
            || self.gameMode == .engineVsEngine || !Self.isOngoing(initialGame.status)
            ? .readOnly
            : .legalMovesOnly
        self.boardModel.setGame(initialGame)
    }

    /// Normal app runs use a visible thinking pause; UI tests can override it
    /// so move-flow coverage does not spend most of its time intentionally idle.
    private static var initialMinimumEngineThinkingSeconds: TimeInterval {
        let environment = ProcessInfo.processInfo.environment
        guard let delayValue = environment["SWIFT_CHESS_DEMO_UI_TEST_ENGINE_REPLY_DELAY"],
              let delay = TimeInterval(delayValue),
              delay.isFinite
        else {
            return 1.0
        }

        return normalizedDelay(delay)
    }

    /// Remaining delay required to make a search appear to take at least the minimum duration.
    static func remainingMinimumThinkingDelay(
        startedAt: Date?,
        now: Date = Date(),
        minimumDuration: TimeInterval
    ) -> TimeInterval {
        guard let startedAt, minimumDuration.isFinite else { return 0 }
        let elapsed = now.timeIntervalSince(startedAt)
        return max(0, minimumDuration - elapsed)
    }

    /// Scenario replay can run quickly in UI tests while staying visible in manual runs.
    private static var initialScenarioReplayDelaySeconds: TimeInterval {
        let environment = ProcessInfo.processInfo.environment
        guard let delayValue = environment["SWIFT_CHESS_DEMO_SCENARIO_REPLAY_DELAY"],
              let delay = TimeInterval(delayValue),
              delay.isFinite
        else {
            return 0.45
        }

        return normalizedDelay(delay)
    }

    /// Prevents malformed test-only environment values from creating invalid dispatch deadlines.
    private static func normalizedDelay(_ delay: TimeInterval) -> TimeInterval {
        guard delay.isFinite else { return 0 }
        return min(max(delay, 0), 60)
    }

    /// Engine-vs-engine mode can start a CPU-heavy search immediately after a
    /// move. Keeping board moves instantaneous avoids stale travel overlays.
    static let engineDemoMoveAnimationDuration: Double = 0

    /// UI tests can lower the engine move time to keep smoke flows fast without
    /// changing the normal demo default.
    private static var initialEngineMoveTime: EngineMoveTime {
        let environment = ProcessInfo.processInfo.environment
        guard let moveTimeValue = environment["SWIFT_CHESS_DEMO_UI_TEST_ENGINE_MOVE_TIME_MS"],
              let moveTimeMilliseconds = Int(moveTimeValue)
        else {
            return EngineMoveTime.defaultValue
        }

        return EngineMoveTime.closest(milliseconds: moveTimeMilliseconds)
    }

    /// UI tests and manual launches can select a non-default engine explicitly.
    static var initialEngineKind: DemoEngineKind {
        let environment = ProcessInfo.processInfo.environment
        guard let value = environment["SWIFT_CHESS_DEMO_ENGINE"]?.lowercased(),
              let engineKind = DemoEngineKind(rawValue: value)
        else {
            return .stockfish
        }

        return engineKind
    }

    /// UI tests can provide a deterministic starting evaluation without
    /// depending on live engine search output.
    private static var initialEvaluation: ChessEvaluation {
        let environment = ProcessInfo.processInfo.environment
        guard let value = environment["SWIFT_CHESS_DEMO_UI_TEST_EVALUATION"] else {
            return .unavailable
        }

        return evaluation(fromEnvironmentValue: value) ?? .unavailable
    }

    /// UI tests can start with suggestions visible without tapping the menu.
    private static var initialSuggestionArrowCount: Int {
        let environment = ProcessInfo.processInfo.environment
        guard let value = environment["SWIFT_CHESS_DEMO_UI_TEST_SUGGESTION_ARROW_COUNT"],
              let count = Int(value)
        else {
            return 0
        }

        return clampedSuggestionArrowCount(count)
    }

    /// Highest number of ranked engine suggestion lines the demo requests.
    private static let maximumSuggestionArrowCount = 3

    /// How long transient engine notices stay in the status row before normal status returns.
    private static let engineNoticeDisplaySeconds: TimeInterval = 3.5

    /// UI tests can simulate an engine `info score` update before a provider move is applied.
    private static var evaluationBeforeProviderReply: ChessEvaluation? {
        guard let value = ProcessInfo.processInfo.environment["SWIFT_CHESS_DEMO_UI_TEST_EVALUATION_BEFORE_REPLY"] else {
            return nil
        }

        return evaluation(fromEnvironmentValue: value)
    }

    private static func evaluation(fromEnvironmentValue value: String) -> ChessEvaluation? {
        let parts = value.split(separator: ":").map(String.init)
        if parts.count == 2, parts[0] == "cp", let centipawns = Int(parts[1]) {
            return .centipawns(centipawns)
        }

        if parts.count == 3, parts[0] == "mate", let moves = Int(parts[2]) {
            switch parts[1] {
            case "white":
                return .mate(moves: moves, side: .white)
            case "black":
                return .mate(moves: moves, side: .black)
            default:
                return nil
            }
        }

        return nil
    }

    private static func clampedSuggestionArrowCount(_ count: Int) -> Int {
        min(maximumSuggestionArrowCount, max(0, count))
    }

    /// Live provider for the currently selected embedded engine.
    private var selectedEngineProvider: any DemoEngineProvider {
        provider(for: selectedEngineKind)
    }

    /// Live provider for an explicit embedded engine.
    private func provider(for engineKind: DemoEngineKind) -> any DemoEngineProvider {
        switch engineKind {
        case .stockfish:
            return stockfishProvider
        case .arasan:
            return arasanProvider
        case .maia:
            return maiaProvider
        case .otter:
            return otterProvider
        }
    }

    /// Whether the current game is an engine-vs-engine demo run.
    var isEngineDemoMode: Bool {
        gameMode == .engineVsEngine && moveProvider == nil
    }

    /// Engine selection is only meaningful for live games, not deterministic scenarios.
    var showsEngineSelection: Bool {
        moveProvider == nil && !isEngineDemoMode
    }

    /// Engine switching is safe during display-only analysis, but not while an opponent move is pending.
    var canSwitchEngine: Bool {
        showsEngineSelection
            && selectedEngineProvider.activePurpose != .opponentMove
            && pendingEngineMoveWorkItem == nil
    }

    /// Engine-vs-engine controls are enabled when no search, delayed move, or pacing timer is active.
    var canStepEngineDemo: Bool {
        isEngineDemoMode
            && engineDemoRunState == .paused
            && !hasActiveEngineDemoWork
            && isGameOngoing
    }

    /// Whether a completed engine-vs-engine game can be restarted from the current screen.
    var canRestartEngineDemo: Bool {
        isEngineDemoMode
            && engineDemoRunState == .paused
            && !hasActiveEngineDemoWork
            && !isGameOngoing
    }

    /// Whether the current ChessCore status is still playable.
    var isGameOngoing: Bool {
        Self.isOngoing(gameStatus)
    }

    /// Selection is relative to this game's root, not FEN full-move numbers.
    var liveMoveCount: Int { timeline.moveCount }

    var isBrowsingHistory: Bool { selectedMovePly != liveMoveCount }

    var livePositionFEN: String { fenSerializer.fen(from: liveGame.position) }

    /// Captures the board under the replay cursor and the recorded prefix that
    /// produced it. The following move is available for comparing a past choice.
    var ratingComparisonPosition: RatingComparisonPosition? {
        guard let ply = selectedMovePly, (0...timeline.moveCount).contains(ply) else { return nil }
        let nextMove = ply < timeline.moveCount ? timeline.moveRecords[ply] : nil
        return RatingComparisonPosition(
            fen: positionFEN,
            initialFEN: fenSerializer.fen(from: timeline.initialPosition),
            moves: timeline.moves.prefix(ply).map(\.description),
            ply: ply,
            isBrowsingHistory: isBrowsingHistory,
            sideToMove: displayedSideToMove,
            lastMoveSAN: ply > 0 ? timeline.moveRecords[ply - 1].san : nil,
            playedMoveUCI: nextMove?.move.description
        )
    }

    func compareRatings(
        at position: RatingComparisonPosition, engine: DemoEngineKind, ratings: [Int], opponentRating: Int
    ) async throws -> RatingComparisonResult {
        if engine == .otter, let provider = otterProvider as? OtterMoveProvider {
            return try await position.compare(using: provider, ratings: ratings, opponentRating: opponentRating)
        }
        guard engine == .maia, let provider = maiaProvider as? MaiaMoveProvider else {
            throw RatingComparisonError.unavailable
        }
        return try await position.compare(using: provider, ratings: ratings, opponentRating: opponentRating)
    }

    /// Historical scores must match the selected position exactly.
    var displayedRecordedEvaluation: RecordedEvaluation? {
        guard isBrowsingHistory, let ply = selectedMovePly,
              let recorded = recordedEvaluations[ply], recorded.fen == positionFEN
        else { return nil }
        return recorded
    }

    var displayedEvaluation: ChessEvaluation {
        isBrowsingHistory ? displayedRecordedEvaluation?.evaluation ?? .unavailable : evaluation
    }

    var recordedEvaluationDescription: String {
        guard let recorded = displayedRecordedEvaluation else { return "Not evaluated" }
        var description = "Recorded evaluation · \(recorded.engineKind.displayName)"
        if let depth = recorded.depth { description += " · depth \(depth)" }
        return description
    }

    /// Human resign/confirmation UI is meaningful only for an active live game.
    var showsResignAction: Bool {
        isGameOngoing && moveProvider == nil && !isEngineDemoMode
    }

    /// Primary demo-control title derived from the playback state.
    var engineDemoPrimaryControlTitle: String {
        if canRestartEngineDemo {
            return "Play Again"
        }

        switch engineDemoRunState {
        case .playing:
            return "Pause"
        case .pausingAfterCurrentMove:
            return "Pausing"
        case .stepping:
            return "Stepping"
        case .paused:
            return "Play"
        }
    }

    /// Whether the demo has an in-flight move search, delayed move application, or pacing timer.
    private var hasActiveEngineDemoWork: Bool {
        activeOpponentSearchRequest != nil
            || pendingEngineMoveWorkItem != nil
            || engineDemoPacingWorkItem != nil
            || independentEvaluationRequest != nil
    }

    /// Test-only controls are opt-in through the UI test launch environment.
    var showsUITestMoveControls: Bool {
        moveProvider?.showsUITestMoveControls == true
    }

    /// Keeps the rich board-state diagnostic out of the production accessibility tree.
    var showsUITestDiagnostics: Bool {
        ProcessInfo.processInfo.environment["SWIFT_CHESS_DEMO_UI_TESTING"] == "1"
    }

    /// Scenario-derived coordinate moves exposed to UI tests.
    var uiTestMoveCoordinates: [String] {
        guard !isBrowsingHistory else { return [] }
        return moveProvider?.uiTestMoveCoordinates(for: liveGame) ?? []
    }

    /// Scenario state appended to the board accessibility marker for UI tests.
    var scenarioAccessibilityValue: String {
        guard let scenario else { return "" }

        return "Scenario: \(scenario.id), "
            + "Scenario ply: \(moveRecords.count)/\(scenario.targetPly), "
            + "Scenario status: \(statusAccessibilityDescription(for: gameStatus)), "
    }

    /// Updates whether ChessUI hides coordinates or renders them inside or outside the board.
    func setCoordinateLabelMode(_ mode: GameCoordinateLabelMode) {
        guard mode != coordinateLabelMode else { return }

        coordinateLabelMode = mode
        switch mode {
        case .none:
            boardModel.showsCoordinateLabels = false
        case .inside:
            boardModel.coordinateLabelPlacement = .inside
            boardModel.showsCoordinateLabels = true
        case .outside:
            boardModel.coordinateLabelPlacement = .outside
            boardModel.showsCoordinateLabels = true
        }
    }

    /// Updates whether the visible game status reference component is shown.
    func setGameStatusVisible(_ showsGameStatus: Bool) {
        self.showsGameStatus = showsGameStatus
    }

    /// Updates whether the visible move list reference component is shown.
    func setMoveListVisible(_ showsMoveList: Bool) {
        self.showsMoveList = showsMoveList
    }

    func setMaterialVisible(_ showsMaterial: Bool) {
        self.showsMaterial = showsMaterial
    }

    /// Updates whether the visible evaluation bar reference component is shown.
    func setEvaluationBarVisible(_ showsEvaluationBar: Bool) {
        guard showsEvaluationBar != self.showsEvaluationBar else { return }

        self.showsEvaluationBar = showsEvaluationBar
        if !showsEvaluationBar, independentEvaluationRequest != nil {
            finishIndependentEvaluation(resumeWork: true)
        }
        if showsEvaluationBar {
            refreshCurrentAnalysis(force: false)
        } else if selectedEngineProvider.activePurpose == .evaluation {
            cancelAnalysisSearch(clearSuggestions: false, queueReplacement: nil)
        }
    }

    /// Selects the embedded engine used for future live replies and suggestions.
    func setSelectedEngineKind(_ engineKind: DemoEngineKind) {
        guard engineKind != selectedEngineKind else { return }
        guard canSwitchEngine else { return }

        finishIndependentEvaluation(resumeWork: false)
        selectedEngineProvider.stop()
        activeAnalysisSearchRequest = nil
        selectedEngineKind = engineKind
        moveLikelihoods.removeAll()
        suggestedMovesByRank.removeAll()
        suggestedMovesPositionFEN = nil
        boardModel.clearArrows()
        finishOpponentSearch()
        setEngineActivity(.idle)
        if liveGame.position.state.turn == playerColor.opposite, moveProvider == nil {
            scheduleEngineMove()
        } else {
            refreshCurrentAnalysis(force: true)
        }
    }

    var canEditPredictionSettings: Bool {
        isEngineDemoMode ? (canStepEngineDemo || canRestartEngineDemo) : canSwitchEngine
    }

    func maiaSettings(for side: PieceColor?) -> MaiaSettings {
        if isEngineDemoMode, let side {
            return engineDemoConfiguration.sideConfiguration(for: side).maiaSettings
        }
        return maiaSettings
    }

    func canEditMaiaSettings(for side: PieceColor?) -> Bool {
        canEditSettings(for: .maia, side: side)
    }

    private func canEditSettings(for engine: DemoEngineKind, side: PieceColor?) -> Bool {
        guard canEditPredictionSettings else { return false }
        if isEngineDemoMode {
            guard let side else { return false }
            return engineDemoConfiguration.sideConfiguration(for: side).engineKind == engine
        }
        return side == nil && selectedEngineKind == engine
    }

    func setMaiaSettings(_ settings: MaiaSettings, for side: PieceColor? = nil) {
        guard canEditMaiaSettings(for: side), settings != maiaSettings(for: side),
              (600...2600).contains(settings.selfRating), (600...2600).contains(settings.opponentRating),
              settings.temperature.isFinite, (0...5).contains(settings.temperature),
              settings.topP.isFinite, settings.topP > 0, settings.topP <= 1 else { return }
        if isEngineDemoMode, let side {
            updateEngineDemoConfiguration { configuration in
                switch side {
                case .white: configuration.white.maiaSettings = settings
                case .black: configuration.black.maiaSettings = settings
                }
            }
            return
        }
        cancelAnalysisSearch(clearSuggestions: true, queueReplacement: nil)
        maiaSettings = settings
        refreshCurrentAnalysis(force: true)
    }

    func otterSettings(for side: PieceColor?) -> OtterSettings {
        if isEngineDemoMode, let side {
            return engineDemoConfiguration.sideConfiguration(for: side).otterSettings
        }
        return otterSettings
    }

    func canEditOtterSettings(for side: PieceColor?) -> Bool {
        canEditSettings(for: .otter, side: side)
    }

    func setOtterSettings(_ settings: OtterSettings, for side: PieceColor? = nil) {
        guard canEditOtterSettings(for: side), settings.isValid, settings != otterSettings(for: side) else { return }
        if isEngineDemoMode, let side {
            updateEngineDemoConfiguration { configuration in
                switch side {
                case .white: configuration.white.otterSettings = settings
                case .black: configuration.black.otterSettings = settings
                }
            }
            return
        }
        // Invalidate only prediction work. An independent score can still finish.
        cancelAnalysisSearch(clearSuggestions: true, queueReplacement: nil)
        otterSettings = settings
        refreshCurrentAnalysis(force: true)
    }

    /// Updates the engine move time used for future searches.
    func setEngineMoveTime(_ moveTime: EngineMoveTime) {
        guard moveTime != engineMoveTime else { return }

        engineMoveTime = moveTime

        if isEngineDemoMode {
            setEngineDemoMoveTime(moveTime, for: liveGame.position.state.turn)
            return
        }

        if liveGame.position.state.turn == playerColor.opposite {
            if moveProvider == nil,
               selectedEngineProvider.activePurpose == nil,
               pendingEngineMoveWorkItem == nil
            {
                scheduleEngineMove()
            }
            return
        }

        refreshCurrentAnalysis(force: true)
    }

    /// Updates how many engine-supplied move suggestion arrows the board shows.
    func setSuggestionArrowCount(_ count: Int) {
        let clampedCount = Self.clampedSuggestionArrowCount(count)
        guard clampedCount != suggestionArrowCount else { return }

        suggestionArrowCount = clampedCount
        if selectedEngineKind.predictsHumanMoves {
            cancelAnalysisSearch(clearSuggestions: true, queueReplacement: nil)
            refreshCurrentAnalysis(force: true)
            return
        }
        if clampedCount == 0 {
            if selectedEngineProvider.activePurpose?.isAnalysis == true {
                cancelAnalysisSearch(
                    clearSuggestions: true,
                    queueReplacement: showsEvaluationBar ? engineSearchRequest(purpose: .evaluation) : nil
                )
            } else {
                boardModel.clearArrows()
                refreshCurrentAnalysis(force: true)
            }
        } else {
            refreshSuggestionArrows()
            refreshCurrentAnalysis(force: true)
        }
    }

    /// Toggles continuous engine-vs-engine playback.
    func toggleEngineDemoPlayback() {
        switch engineDemoRunState {
        case .playing, .stepping, .pausingAfterCurrentMove:
            pauseEngineDemo()
        case .paused:
            if canRestartEngineDemo {
                restartEngineDemoAndPlay()
            } else {
                playEngineDemo()
            }
        }
    }

    /// Restarts a completed engine-vs-engine game using the current demo preferences.
    func restartEngineDemoAndPlay() {
        guard canRestartEngineDemo else { return }

        resetEngineDemoGame()
        engineDemoRunState = .playing
        syncSelectedEngineToCurrentEngineDemoSideIfIdle()
        scheduleEngineMove()
    }

    /// Starts continuous engine-vs-engine playback from the current position.
    func playEngineDemo() {
        guard isEngineDemoMode, isGameOngoing else { return }

        engineDemoRunState = .playing
        guard !hasActiveEngineDemoWork else { return }
        scheduleEngineMove()
    }

    /// Pauses engine-vs-engine playback after the current in-flight move, if any.
    func pauseEngineDemo() {
        guard isEngineDemoMode else { return }

        if let engineDemoPacingWorkItem {
            engineDemoPacingWorkItem.cancel()
            self.engineDemoPacingWorkItem = nil
            engineDemoRunState = .paused
            setEngineActivity(.idle)
            return
        }

        if activeOpponentSearchRequest != nil || pendingEngineMoveWorkItem != nil || independentEvaluationRequest != nil {
            engineDemoRunState = .pausingAfterCurrentMove
        } else {
            engineDemoRunState = .paused
            setEngineActivity(.idle)
        }
    }

    /// Applies exactly one engine-vs-engine move and then returns to paused state.
    func stepEngineDemo() {
        guard canStepEngineDemo else { return }

        engineDemoRunState = .stepping
        scheduleEngineMove()
    }

    /// Updates the engine-vs-engine pacing used after future moves are applied.
    func setEngineDemoPacing(_ pacing: EngineDemoPacing) {
        guard isEngineDemoMode, pacing != engineDemoConfiguration.pacing else { return }

        updateEngineDemoConfiguration { configuration in
            configuration.pacing = pacing
        }

        if engineDemoRunState == .playing, engineDemoPacingWorkItem != nil {
            engineDemoPacingWorkItem?.cancel()
            engineDemoPacingWorkItem = nil
            scheduleNextEngineDemoMoveAfterPacing()
        }
    }

    /// Updates the configured engine for one demo side.
    func setEngineDemoEngineKind(_ engineKind: DemoEngineKind, for side: PieceColor) {
        guard isEngineDemoMode else { return }

        updateEngineDemoConfiguration { configuration in
            switch side {
            case .white:
                configuration.white.engineKind = engineKind
            case .black:
                configuration.black.engineKind = engineKind
            }
        }
        syncSelectedEngineToCurrentEngineDemoSideIfIdle()
    }

    /// Updates the configured move time for one demo side.
    func setEngineDemoMoveTime(_ moveTime: EngineMoveTime, for side: PieceColor) {
        guard isEngineDemoMode else { return }

        updateEngineDemoConfiguration { configuration in
            switch side {
            case .white:
                configuration.white.moveTime = moveTime
            case .black:
                configuration.black.moveTime = moveTime
            }
        }
        syncSelectedEngineToCurrentEngineDemoSideIfIdle()
    }

    /// Enables or disables engine-vs-engine stress randomization.
    func setEngineDemoStressEnabled(_ isEnabled: Bool) {
        guard isEngineDemoMode else { return }

        updateEngineDemoConfiguration(resetRandomGenerator: true) { configuration in
            configuration.stress.isEnabled = isEnabled
        }
    }

    /// Enables or disables per-move engine randomization for stress mode.
    func setEngineDemoRandomizesEngineEachMove(_ randomizesEngineEachMove: Bool) {
        guard isEngineDemoMode else { return }

        updateEngineDemoConfiguration(resetRandomGenerator: true) { configuration in
            configuration.stress.randomizesEngineEachMove = randomizesEngineEachMove
        }
    }

    /// Enables or disables per-move move-time randomization for stress mode.
    func setEngineDemoRandomizesMoveTimeEachMove(_ randomizesMoveTimeEachMove: Bool) {
        guard isEngineDemoMode else { return }

        updateEngineDemoConfiguration(resetRandomGenerator: true) { configuration in
            configuration.stress.randomizesMoveTimeEachMove = randomizesMoveTimeEachMove
        }
    }

    /// Updates the minimum move time used by stress mode.
    func setEngineDemoStressMinimumMoveTime(_ moveTime: EngineMoveTime) {
        guard isEngineDemoMode else { return }

        updateEngineDemoConfiguration(resetRandomGenerator: true) { configuration in
            configuration.stress.minimumMoveTime = moveTime
        }
    }

    /// Updates the maximum move time used by stress mode.
    func setEngineDemoStressMaximumMoveTime(_ moveTime: EngineMoveTime) {
        guard isEngineDemoMode else { return }

        updateEngineDemoConfiguration(resetRandomGenerator: true) { configuration in
            configuration.stress.maximumMoveTime = moveTime
        }
    }

    /// Move-list taps and navigation buttons share the same display-only path.
    func selectMoveRecord(_ record: ChessMoveRecord) {
        selectPosition(atPly: record.ply)
    }

    /// Browses without altering the live game, timers, searches, or playback state.
    func selectPosition(atPly ply: Int) {
        guard (0...liveMoveCount).contains(ply), ply != selectedMovePly else { return }
        // Use the actual live Game at the end so an explicit draw claim is
        // retained; a replayed prefix intentionally has only rules-derived state.
        guard let displayedGame = ply == liveMoveCount
            ? liveGame.copy() : try? timeline.game(atPly: ply)
        else { return }
        selectedMovePly = ply
        installDisplayedGame(displayedGame)
    }

    func returnToLive() {
        selectPosition(atPly: liveMoveCount)
    }

    /// One synchronization path keeps the board, highlight, and display status
    /// aligned. Installing a copy also clears stale drags and promotion UI.
    private func installDisplayedGame(_ game: Game, animatedMove: Move? = nil) {
        boardModel.setGame(game)
        positionFEN = boardModel.fen
        displayedGameStatus = game.status
        displayedSideToMove = game.position.state.turn
        displayedMaterial = GameMaterial(timeline: timeline, displayedGame: game)
        boardModel.interactionMode = isBrowsingHistory || isEngineDemoMode
            || moveProvider?.isAutomaticReplay == true || !isGameOngoing
            ? .readOnly : .legalMovesOnly
        if let animatedMove {
            boardModel.setFEN(positionFEN, animatedMove: animatedMove)
        }
        refreshSuggestionArrows()
    }

    /// Starts the game loop on first appearance.
    func startIfNeeded() {
        // Guard so repeated `onAppear` calls do not restart the engine.
        guard !didStart else { return }
        didStart = true
        if isEngineDemoMode {
            boardModel.clearArrows()
            syncSelectedEngineToCurrentEngineDemoSideIfIdle()
            _ = checkForGameEnd()
            return
        }
        if moveProvider?.isAutomaticReplay == true {
            startAutomaticReplay()
            return
        }
        // If the provider supplies the side to move, let it make the first move.
        if checkForGameEnd() { return }
        if liveGame.position.state.turn != playerColor {
            scheduleEngineMove()
        } else {
            refreshCurrentAnalysis(force: false)
        }
    }

    /// Receives a move from ChessUI when the user interacts with the UI.
    func handleUserMove(move: Move, isLegal: Bool) {
        guard !isBrowsingHistory, isGameOngoing else { return }
        guard !isEngineDemoMode else { return }
        guard moveProvider?.isAutomaticReplay != true else { return }
        // Ignore illegal gestures, and ignore moves when it's not the user's turn.
        guard isLegal else { return }
        guard liveGame.position.state.turn == playerColor else { return }
        finishIndependentEvaluation(resumeWork: false)
        // A real user move invalidates analysis arrows for the previous position.
        cancelAnalysisSearch(clearSuggestions: true, queueReplacement: nil)
        // Apply the move in ChessCore and refresh the board UI.
        guard applyMove(move: move) else { return }
        // Stop here if the move ended the game.
        if checkForGameEnd() { return }
        // Otherwise, ask the selected engine for a reply and hold only fast results until
        // the minimum visible thinking time has elapsed.
        scheduleEngineMove()
    }

    /// Test-only move entry point used when simulator coordinate taps are too
    /// brittle for a UI smoke test.
    func performUITestMove(_ coordinateMove: String) {
        guard moveProvider?.showsUITestMoveControls == true,
              let move = try? Move(string: coordinateMove)
        else {
            return
        }

        handleUserMove(move: move, isLegal: liveGame.legalMoves.contains(move))
    }

    /// Ends the game immediately; used when the user resigns.
    func resign() {
        // We simply stop the engine; the UI dismisses in the view layer.
        stopEngineIfNeeded()
    }

    /// Requests a confirmation alert before resigning.
    func requestResignConfirmation() {
        guard showsResignAction else { return }
        activeAlert = .resignConfirmation
    }

    /// Claims a draw offered by ChessCore's current game status.
    func claimDraw(_ claim: GameDrawClaim) {
        guard !isBrowsingHistory, isGameOngoing else { return }
        do {
            try liveGame.claimDraw(claim)
        } catch {
            endGame(title: "Draw Claim Error", message: "That draw claim is not available.")
            return
        }

        refreshGameSnapshot()
        endGame(title: drawTitle(for: drawReason(for: claim)), message: "Draw")
    }

    /// Called when the view disappears; ensures background work stops.
    func cleanup() {
        stopEngineIfNeeded()
        (maiaProvider as? MaiaMoveProvider)?.closeGame()
        (otterProvider as? OtterMoveProvider)?.closeGame()
    }

    /// Starts automatic scenario playback from the current position.
    private func startAutomaticReplay() {
        boardModel.clearArrows()
        if checkForGameEnd() { return }
        scheduleAutomaticReplayMove()
    }

    /// Schedules the next automatic scenario move.
    private func scheduleAutomaticReplayMove() {
        guard moveProvider?.isAutomaticReplay == true else { return }
        scenarioReplayWorkItem?.cancel()

        let workItem = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.scenarioReplayWorkItem = nil
            self.applyNextAutomaticReplayMove()
        }

        scenarioReplayWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + scenarioReplayDelaySeconds, execute: workItem)
    }

    /// Applies one scenario move through the same path used by live gameplay.
    private func applyNextAutomaticReplayMove() {
        guard let moveProvider, moveProvider.isAutomaticReplay else { return }
        if checkForGameEnd() { return }

        guard scenario.map({ moveRecords.count < $0.targetPly }) ?? false else {
            return
        }

        guard let move = moveProvider.nextMove(for: liveGame, ply: moveRecords.count) else {
            endGame(title: "Scenario Error", message: "The scenario did not provide a legal move.")
            return
        }

        guard applyMove(
            move: move,
            failureTitle: "Scenario Error",
            failureMessage: "The scenario move is not legal in the current position.",
            announcesMove: true
        ) else {
            return
        }

        if checkForGameEnd() { return }

        if scenario.map({ moveRecords.count < $0.targetPly }) == true {
            scheduleAutomaticReplayMove()
        }
    }

    /// Applies a legal move to the ChessCore game and updates the board UI with FEN.
    @discardableResult
    private func applyMove(
        move: Move,
        failureTitle: String = "Move Error",
        failureMessage: String = "The move is not legal in the current position.",
        announcesMove: Bool = false
    ) -> Bool {
        guard isGameOngoing else { return false }
        let wasFollowingLive = !isBrowsingHistory
        let game = liveGame.copy()
        var updatedTimeline = timeline
        let record: ChessMoveRecord
        do {
            record = try updatedTimeline.append(move)
            // ChessCore updates internal rules state, move counters, and repetition history here.
            try game.applyLegal(move: move)
        } catch {
            endGame(title: failureTitle, message: failureMessage)
            return false
        }

        // Commit both authoritative representations only after both succeeded.
        liveGame = game
        timeline = updatedTimeline
        moveRecords = timeline.moveRecords
        if wasFollowingLive { selectedMovePly = liveMoveCount }
        refreshGameSnapshot(animatedMove: wasFollowingLive ? move : nil)

        if announcesMove {
            moveAnnouncement = MoveAnnouncement(
                message: (isBrowsingHistory ? "Live game: " : "")
                    + "\(record.side.displayName) moved \(record.san)."
            )
        }
        return true
    }

    /// Starts the opponent reply flow immediately.
    private func scheduleEngineMove() {
        pendingEngineMoveWorkItem?.cancel()
        pendingEngineMoveWorkItem = nil
        requestEngineMove()
    }

    /// Requests a selected-engine reply for the current position.
    private func requestEngineMove() {
        if isEngineDemoMode {
            requestEngineDemoMove()
            return
        }

        // Only search when it is the engine's turn.
        guard isGameOngoing, liveGame.position.state.turn == playerColor.opposite else { return }

        boardModel.clearArrows()

        if let moveProvider {
            beginOpponentSearch(engineKind: selectedEngineKind, request: nil)
            applyMoveProviderOpponentMove(moveProvider)
            return
        }

        let request = engineSearchRequest(purpose: .opponentMove)
        activeAnalysisSearchRequest = nil
        beginOpponentSearch(engineKind: request.engineKind, request: request)
        selectedEngineProvider.startOrQueueSearch(request)
    }

    /// Requests the next engine-vs-engine move for the side to move.
    private func requestEngineDemoMove() {
        guard isEngineDemoMode, isGameOngoing else { return }

        let moveConfiguration = nextEngineDemoMoveConfiguration()
        selectEngineDemoProvider(moveConfiguration.engineKind, moveTime: moveConfiguration.moveTime)
        engineDemoLastMoveConfiguration = moveConfiguration
        boardModel.clearArrows()

        let request = engineSearchRequest(
            purpose: .opponentMove,
            engineKind: moveConfiguration.engineKind,
            moveTime: moveConfiguration.moveTime
        )
        beginOpponentSearch(engineKind: request.engineKind, request: request)
        provider(for: moveConfiguration.engineKind).startOrQueueSearch(request)
    }

    /// Sets engine activity and clears transient notices after a short display interval.
    private func setEngineActivity(_ activity: EngineActivityState) {
        engineActivityClearWorkItem?.cancel()
        engineActivityClearWorkItem = nil
        engineActivity = activity

        guard case .notice = activity else { return }

        let workItem = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.engineActivityClearWorkItem = nil

            guard case .notice = self.engineActivity else { return }
            self.engineActivity = .idle
        }

        engineActivityClearWorkItem = workItem
        DispatchQueue.main.asyncAfter(
            deadline: .now() + Self.engineNoticeDisplaySeconds,
            execute: workItem
        )
    }

    /// Records user-visible state for a newly started opponent reply.
    private func beginOpponentSearch(
        engineKind: DemoEngineKind,
        request: EngineSearchRequest?
    ) {
        opponentSearchStartedAt = Date()
        opponentSearchTimedOut = false
        latestOpponentPrincipalVariationMove = nil
        activeOpponentSearchRequest = request
        setEngineActivity(.thinking(engine: engineKind))
    }

    /// Applies a deterministic provider move for scenario-backed UI tests.
    private func applyMoveProviderOpponentMove(_ moveProvider: GameMoveProvider) {
        guard let move = moveProvider.nextMove(for: liveGame, ply: moveRecords.count) else {
            endGame(title: "Scenario Error", message: "The scenario did not provide the expected reply.")
            return
        }

        if let providerEvaluation = Self.evaluationBeforeProviderReply {
            evaluation = providerEvaluation
            // The existing deterministic UI-test fixture describes this exact
            // pre-reply position, just as a real engine's score would.
            recordedEvaluations[liveMoveCount] = RecordedEvaluation(
                fen: livePositionFEN, evaluation: providerEvaluation,
                engineKind: selectedEngineKind, depth: nil
            )
        }

        scheduleOpponentMoveApplication(move: move)
    }

    /// Handles typed output from the selected engine provider.
    private func receiveEngineProviderEvent(_ event: EngineProviderEvent) {
        if receiveIndependentEvaluationEvent(event) { return }
        switch event {
        case .predictions(let predictions, let request):
            guard request.engineKind == .otter, request.purpose == .suggestions,
                  shouldAcceptEngineEvent(for: request) else { return }
            moveLikelihoodsFEN = request.fen
            moveLikelihoods.removeAll()
            suggestedMovesByRank.removeAll()
            for (index, candidate) in predictions.prefix(Self.maximumSuggestionArrowCount).enumerated() {
                suggestedMovesByRank[index + 1] = candidate.move
                moveLikelihoods[candidate.move.description] = candidate.probability
            }
            suggestedMovesPositionFEN = request.fen
            refreshSuggestionArrows()
        case .output(let output, let request):
            guard shouldAcceptEngineEvent(for: request) else { return }

            if case .info(let info) = output {
                if request.engineKind == .maia, request.purpose == .suggestions,
                   let text = info.string {
                    let fields = text.split(separator: " ")
                    if fields.count == 5, fields[0] == "Maia", fields[1] == "policy", fields[3] == "probability",
                       let probability = Double(fields[4]), probability.isFinite, (0...1).contains(probability) {
                        moveLikelihoodsFEN = request.fen
                        moveLikelihoods[String(fields[2])] = probability
                    }
                }
                recordEvaluation(info, request: request)
            }

            switch request.purpose {
            case .opponentMove:
                receiveOpponentEngineOutput(output, request: request)
            case .suggestions:
                receiveSuggestionEngineOutput(output, request: request)
            case .evaluation:
                receiveEvaluationEngineOutput(output, request: request)
            }

        case .timeout(let request):
            guard shouldAcceptEngineEvent(for: request) else { return }
            handleEngineTimeout(request)

        case .timeoutWithoutBestMove(let request):
            guard shouldAcceptEngineEvent(for: request) else { return }
            handleEngineTimeoutWithoutBestMove(request)

        case .failure(let message, let request):
            guard shouldAcceptEngineEvent(for: request) else { return }
            handleEngineFailure(message: message, request: request)
        }
    }

    /// Save the primary exact score at the searched ply. A score for an
    /// alternative MultiPV line or a search bound is not a position estimate.
    private func recordEvaluation(_ info: UCIInfoLine, request: EngineSearchRequest) {
        guard !request.engineKind.predictsHumanMoves,
              !usesIndependentEvaluation || request.engineKind == .stockfish,
              request.positionPly == liveMoveCount, request.fen == livePositionFEN,
              (info.multipv ?? 1) == 1, info.scoreBound == .exact,
              let score = info.whiteRelativeScore(sideToMove: request.sideToMove)
        else { return }

        recordedEvaluations[request.positionPly] = RecordedEvaluation(
            fen: request.fen, evaluation: chessEvaluation(from: score),
            engineKind: request.engineKind, depth: info.depth
        )
    }

    /// Ignores stale output from an engine, move time, or position that is no longer the active analysis target.
    private func shouldAcceptEngineEvent(for request: EngineSearchRequest) -> Bool {
        switch request.purpose {
        case .opponentMove:
            guard let activeOpponentSearchRequest else { return false }
            return request == activeOpponentSearchRequest
                && request.fen == livePositionFEN
                && request.sideToMove == liveGame.position.state.turn
                && isGameOngoing

        case .suggestions:
            guard request.engineKind == selectedEngineKind,
                  request == activeAnalysisSearchRequest, isGameOngoing
            else { return false }
            return suggestionArrowCount > 0
                && request.moveTimeMilliseconds == engineMoveTime.rawValue
                && request.fen == livePositionFEN

        case .evaluation:
            guard request.engineKind == selectedEngineKind,
                  request == activeAnalysisSearchRequest, isGameOngoing
            else { return false }
            return suggestionArrowCount == 0
                && showsEvaluationBar
                && request.moveTimeMilliseconds == engineMoveTime.rawValue
                && request.fen == livePositionFEN
        }
    }

    /// Handles parsed UCI output from an opponent-move search.
    private func receiveOpponentEngineOutput(
        _ output: UCIParsedLine,
        request: EngineSearchRequest
    ) {
        switch output {
        case .info(let info):
            if !request.engineKind.predictsHumanMoves,
               (!usesIndependentEvaluation || request.engineKind == .stockfish),
               let score = info.whiteRelativeScore(sideToMove: request.sideToMove) {
                evaluation = chessEvaluation(from: score)
                evaluationEngineKind = request.engineKind
            }
            updateOpponentFallbackMove(from: info)

        case .bestMove(let bestMove):
            let move = bestMove.move ?? latestOpponentPrincipalVariationMove
            let timeoutNotice = opponentSearchTimedOut
                ? "\(request.engineKind.displayName) timed out; played the best move found so far."
                : nil
            scheduleOpponentMoveApplication(
                move: move,
                engineKind: request.engineKind,
                statusNotice: timeoutNotice
            )

        case .id, .option, .uciOK, .readyOK, .copyProtection, .registration, .unknown:
            return
        }
    }

    /// Handles parsed UCI output from an evaluation-only search.
    private func receiveEvaluationEngineOutput(
        _ output: UCIParsedLine,
        request: EngineSearchRequest
    ) {
        switch output {
        case .info(let info):
            if !request.engineKind.predictsHumanMoves,
               (!usesIndependentEvaluation || request.engineKind == .stockfish),
               let score = info.whiteRelativeScore(sideToMove: request.sideToMove) {
                evaluation = chessEvaluation(from: score)
                evaluationEngineKind = request.engineKind
            }

        case .bestMove:
            return

        case .id, .option, .uciOK, .readyOK, .copyProtection, .registration, .unknown:
            return
        }
    }

    /// Handles parsed UCI output from a move-suggestion search.
    private func receiveSuggestionEngineOutput(
        _ output: UCIParsedLine,
        request: EngineSearchRequest
    ) {
        switch output {
        case .info(let info):
            if !request.engineKind.predictsHumanMoves,
               (!usesIndependentEvaluation || request.engineKind == .stockfish),
               let score = info.whiteRelativeScore(sideToMove: request.sideToMove) {
                evaluation = chessEvaluation(from: score)
                evaluationEngineKind = request.engineKind
            }

            if suggestionArrowCount > 0 {
                updateSuggestionArrow(from: info, positionFEN: request.fen)
            }

        case .bestMove(let bestMove):
            if suggestionArrowCount > 0,
               suggestedMovesByRank.isEmpty,
               let move = bestMove.move
            {
                suggestedMovesByRank[1] = move
                suggestedMovesPositionFEN = request.fen
                refreshSuggestionArrows()
            }

        case .id, .option, .uciOK, .readyOK, .copyProtection, .registration, .unknown:
            return
        }
    }

    /// Handles the engine move after receiving a parsed `bestmove` line.
    private func receiveEngineMove(move: Move?, engineKind: DemoEngineKind, statusNotice: String? = nil) {
        // A nil move means the engine has no legal move.
        guard let move else {
            let message = statusNotice ?? (opponentSearchTimedOut
                ? "\(engineKind.displayName) timed out before returning a move."
                : "\(engineKind.displayName) did not return a move.")
            finishOpponentSearchWithoutMove(message: message)
            return
        }

        guard applyMove(
            move: move,
            failureTitle: "Engine Error",
            failureMessage: "\(engineKind.displayName) returned an illegal move.",
            announcesMove: true
        ) else {
            return
        }

        // Check if the engine's move ended the game.
        if checkForGameEnd() {
            return
        }

        if isEngineDemoMode {
            setEngineActivity(statusNotice.map(EngineActivityState.notice) ?? .idle)
            if usesIndependentEvaluation, showsEvaluationBar {
                startIndependentEvaluation(then: .demoMove)
            } else {
                handleEngineDemoMoveApplied()
            }
            return
        }

        setEngineActivity(statusNotice.map(EngineActivityState.notice) ?? .idle)
        refreshCurrentAnalysis(force: false)
    }

    /// Handles provider-reported engine search timeouts.
    private func handleEngineTimeout(_ request: EngineSearchRequest) {
        if request.purpose == .suggestions {
            setEngineActivity(.notice("Suggestion analysis timed out."))
            return
        }

        if request.purpose == .evaluation {
            setEngineActivity(.notice("Evaluation analysis timed out."))
            return
        }

        opponentSearchTimedOut = true
        setEngineActivity(.timeoutWaiting(engine: request.engineKind))
    }

    /// Handles a timeout where `stop` did not produce a `bestmove` quickly.
    private func handleEngineTimeoutWithoutBestMove(_ request: EngineSearchRequest) {
        if request.purpose == .suggestions {
            setEngineActivity(.notice("Suggestion analysis timed out before returning a move."))
            return
        }

        if request.purpose == .evaluation {
            setEngineActivity(.notice("Evaluation analysis timed out before returning a score."))
            return
        }

        if let move = latestOpponentPrincipalVariationMove {
            scheduleOpponentMoveApplication(
                move: move,
                engineKind: request.engineKind,
                statusNotice: "\(request.engineKind.displayName) timed out; played the best move found so far."
            )
        } else {
            finishOpponentSearchWithoutMove(
                message: "\(request.engineKind.displayName) timed out before returning a move."
            )
        }
    }

    /// Handles provider setup failures without mutating the board.
    private func handleEngineFailure(message: String, request: EngineSearchRequest) {
        if request.purpose == .suggestions {
            setEngineActivity(.notice("\(request.engineKind.displayName) analysis failed: \(message)"))
            return
        }

        if request.purpose == .evaluation {
            setEngineActivity(.notice("\(request.engineKind.displayName) evaluation failed: \(message)"))
            return
        }

        finishOpponentSearchWithoutMove(message: "\(request.engineKind.displayName) failed: \(message)")
    }

    /// Caches the latest legal first principal-variation move for timeout fallback.
    private func updateOpponentFallbackMove(from info: UCIInfoLine) {
        guard info.multipv == nil || info.multipv == 1,
              let move = info.principalVariation.first,
              liveGame.legalMoves.contains(move)
        else {
            return
        }

        latestOpponentPrincipalVariationMove = move
    }

    /// Applies the opponent move after any remaining minimum thinking time.
    private func scheduleOpponentMoveApplication(
        move: Move?,
        engineKind: DemoEngineKind? = nil,
        statusNotice: String? = nil
    ) {
        pendingEngineMoveWorkItem?.cancel()
        let engineKind = engineKind ?? selectedEngineKind
        // A fast reply may wait for the visible thinking interval. Recheck the
        // exact live request and position when that timer eventually fires.
        let expectedRequest = activeOpponentSearchRequest
        let expectedFEN = livePositionFEN
        let expectedMoveCount = liveMoveCount

        let remainingDelay = isEngineDemoMode
            ? 0
            : Self.remainingMinimumThinkingDelay(
                startedAt: opponentSearchStartedAt,
                minimumDuration: minimumEngineThinkingSeconds
            )

        guard remainingDelay > 0 else {
            finishOpponentSearch()
            receiveEngineMove(move: move, engineKind: engineKind, statusNotice: statusNotice)
            return
        }

        let workItem = DispatchWorkItem { [weak self] in
            guard let self,
                  self.activeOpponentSearchRequest == expectedRequest,
                  self.livePositionFEN == expectedFEN,
                  self.liveMoveCount == expectedMoveCount,
                  self.isGameOngoing
            else { return }
            self.pendingEngineMoveWorkItem = nil
            self.finishOpponentSearch()
            self.receiveEngineMove(move: move, engineKind: engineKind, statusNotice: statusNotice)
        }

        pendingEngineMoveWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + remainingDelay, execute: workItem)
    }

    /// Clears transient search metadata after an opponent search produces a move.
    private func finishOpponentSearch() {
        opponentSearchStartedAt = nil
        opponentSearchTimedOut = false
        latestOpponentPrincipalVariationMove = nil
        activeOpponentSearchRequest = nil
    }

    /// Leaves the game alive when the engine failed to provide a recoverable move.
    private func finishOpponentSearchWithoutMove(message: String) {
        pendingEngineMoveWorkItem?.cancel()
        pendingEngineMoveWorkItem = nil
        finishOpponentSearch()
        if isEngineDemoMode {
            engineDemoRunState = .paused
        }
        setEngineActivity(.notice(message))
    }

    /// Advances or pauses the engine-vs-engine loop after one move has been applied.
    private func handleEngineDemoMoveApplied() {
        switch engineDemoRunState {
        case .playing:
            scheduleNextEngineDemoMoveAfterPacing()

        case .stepping, .pausingAfterCurrentMove:
            engineDemoRunState = .paused

        case .paused:
            return
        }
    }

    /// Schedules the next automatic engine-vs-engine search after the configured post-move delay.
    private func scheduleNextEngineDemoMoveAfterPacing() {
        guard isEngineDemoMode, engineDemoRunState == .playing, isGameOngoing else { return }

        engineDemoPacingWorkItem?.cancel()
        let delay = engineDemoConfiguration.pacing.delay
        guard delay > 0 else {
            scheduleEngineMove()
            return
        }

        let workItem = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.engineDemoPacingWorkItem = nil
            guard self.engineDemoRunState == .playing else { return }
            self.scheduleEngineMove()
        }

        engineDemoPacingWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: workItem)
    }

    /// Cancels any running engine search without assuming it was active.
    private func stopEngineIfNeeded() {
        finishIndependentEvaluation(resumeWork: false)
        activeAnalysisSearchRequest = nil
        suggestedMovesByRank.removeAll()
        suggestedMovesPositionFEN = nil
        boardModel.clearArrows()
        // Cancel any delayed application of a fast engine reply.
        pendingEngineMoveWorkItem?.cancel()
        pendingEngineMoveWorkItem = nil
        finishOpponentSearch()
        engineDemoPacingWorkItem?.cancel()
        engineDemoPacingWorkItem = nil
        engineDemoRunState = .paused
        setEngineActivity(.idle)
        // Cancel automatic scenario replay, if active.
        scenarioReplayWorkItem?.cancel()
        scenarioReplayWorkItem = nil
        moveProvider?.cancel()
        stockfishProvider.stop()
        arasanProvider.stop()
        maiaProvider.stop()
        otterProvider.stop()
        moveLikelihoods.removeAll()
    }

    /// Restores the board and derived game state while preserving user-selected demo preferences.
    private func resetEngineDemoGame() {
        stopEngineIfNeeded()
        activeAlert = nil

        let game = Game(position: initialPosition)
        liveGame = game
        timeline = try! GameTimeline(initialPosition: initialPosition)

        moveRecords.removeAll()
        moveAnnouncement = nil
        selectedMovePly = 0
        evaluation = Self.initialEvaluation
        evaluationEngineKind = nil
        recordedEvaluations.removeAll()
        suggestedMovesByRank.removeAll()
        suggestedMovesPositionFEN = nil
        latestOpponentPrincipalVariationMove = nil
        opponentSearchTimedOut = false
        opponentSearchStartedAt = nil
        activeOpponentSearchRequest = nil
        engineDemoLastMoveConfiguration = nil
        engineDemoRandomGenerator = SeededRandomGenerator(seed: engineDemoConfiguration.stress.seed)
        boardModel.clearArrows()
        refreshGameSnapshot()
        setEngineActivity(.idle)
    }

    /// Evaluates draw and win conditions using ChessCore state.
    private func checkForGameEnd() -> Bool {
        switch liveGame.status {
        case .checkmate(let winner):
            let message = checkmateMessage(winner: winner)
            endGame(title: "Checkmate", message: message)
            return true

        case .draw(let reason):
            endGame(title: drawTitle(for: reason), message: "Draw")
            return true

        case .ongoing(let drawClaims):
            guard isEngineDemoMode,
                  let drawClaim = automaticEngineDemoDrawClaim(from: drawClaims)
            else {
                return false
            }

            do {
                try liveGame.claimDraw(drawClaim)
            } catch {
                return false
            }

            refreshGameSnapshot()
            endGame(title: drawTitle(for: drawReason(for: drawClaim)), message: "Draw")
            return true
        }
    }

    /// Chooses a claimable draw to auto-claim in engine-vs-engine mode.
    private func automaticEngineDemoDrawClaim(from drawClaims: Set<GameDrawClaim>) -> GameDrawClaim? {
        if drawClaims.contains(.threefoldRepetition) {
            return .threefoldRepetition
        }

        if drawClaims.contains(.fiftyMoveRule) {
            return .fiftyMoveRule
        }

        return nil
    }

    /// Presents the game result and stops the engine.
    private func endGame(title: String, message: String) {
        // Always stop the engine before presenting an end-state.
        stopEngineIfNeeded()
        boardModel.clearArrows()
        activeAlert = .result(GameResult(title: title, message: message))
    }

    /// Visibility depends on the user's preference, not the current move engine.
    /// Keeping the bar's geometry stable prevents the board shifting each ply.
    var displaysEvaluationBar: Bool { showsEvaluationBar }

    var evaluationAccessibilityDescription: String {
        if isBrowsingHistory { return recordedEvaluationDescription }
        if independentEvaluationRequest != nil { return "Updating Stockfish evaluation" }
        return evaluationEngineKind.map { "\($0.displayName) evaluation" } ?? "Not evaluated"
    }

    private var usesIndependentEvaluation: Bool {
        guard moveProvider == nil else { return false }
        if !isEngineDemoMode { return selectedEngineKind.predictsHumanMoves }
        return engineDemoConfiguration.white.engineKind.predictsHumanMoves
            || engineDemoConfiguration.black.engineKind.predictsHumanMoves
            || engineDemoLastMoveConfiguration?.engineKind.predictsHumanMoves == true
            || (engineDemoConfiguration.stress.isEnabled && engineDemoConfiguration.stress.randomizesEngineEachMove)
    }

    private var hasCurrentStockfishEvaluation: Bool {
        guard let score = recordedEvaluations[liveMoveCount] else { return false }
        return score.engineKind == .stockfish && score.fen == livePositionFEN
    }

    /// Evaluate the resulting position after a move, or before human-model
    /// suggestions. Suspend other engines first so native stream ownership and
    /// large model lifetimes stay serialized through the shared coordinator.
    private func startIndependentEvaluation(then continuation: IndependentEvaluationContinuation) {
        if let active = independentEvaluationRequest, active.fen == livePositionFEN {
            independentEvaluationContinuation = continuation
            return
        }
        finishIndependentEvaluation(resumeWork: false)
        activeAnalysisSearchRequest = nil
        if selectedEngineKind != .stockfish { selectedEngineProvider.suspend() }
        let request = engineSearchRequest(purpose: .evaluation, engineKind: .stockfish, moveTime: .quarterSecond)
        independentEvaluationContinuation = continuation
        independentEvaluationRequest = request
        stockfishProvider.startOrQueueSearch(request)
    }

    /// A bestmove here is only an end-of-evaluation marker. It never chooses or
    /// applies a game move. Exact request/FEN/ply guards reject old-position data.
    private func receiveIndependentEvaluationEvent(_ event: EngineProviderEvent) -> Bool {
        let request: EngineSearchRequest
        switch event {
        case .predictions:
            return false
        case .output(_, let value), .timeout(let value), .timeoutWithoutBestMove(let value), .failure(_, let value):
            request = value
        }
        guard request == independentEvaluationRequest else { return false }
        guard request.fen == livePositionFEN, request.positionPly == liveMoveCount, isGameOngoing else {
            finishIndependentEvaluation(resumeWork: false)
            return true
        }
        switch event {
        case .output(.info(let info), _):
            recordEvaluation(info, request: request)
            if (info.multipv ?? 1) == 1, info.scoreBound == .exact,
               let score = info.whiteRelativeScore(sideToMove: request.sideToMove) {
                evaluation = chessEvaluation(from: score)
                evaluationEngineKind = .stockfish
            }
        case .output(.bestMove, _):
            finishIndependentEvaluation(resumeWork: true)
        case .failure, .timeoutWithoutBestMove:
            setEngineActivity(.notice("Evaluation unavailable."))
            finishIndependentEvaluation(resumeWork: true)
        case .timeout:
            // The provider sends stop and owns its bounded bestmove grace period.
            break
        case .output, .predictions:
            break
        }
        return true
    }

    private func finishIndependentEvaluation(resumeWork: Bool) {
        guard independentEvaluationRequest != nil else { return }
        let continuation = independentEvaluationContinuation
        independentEvaluationRequest = nil
        independentEvaluationContinuation = nil
        stockfishProvider.suspend()
        guard resumeWork, isGameOngoing else { return }
        switch continuation {
        case .demoMove:
            handleEngineDemoMoveApplied()
        case .analysis:
            if selectedEngineKind.predictsHumanMoves, !isEngineDemoMode,
               liveGame.position.state.turn == playerColor, suggestionArrowCount > 0 {
                refreshSuggestionAnalysis(force: true)
            }
        case nil:
            break
        }
    }

    /// Starts or refreshes selected-engine analysis for the current player-turn position.
    private func refreshCurrentAnalysis(force: Bool) {
        guard isGameOngoing else {
            boardModel.clearArrows()
            return
        }
        guard !isEngineDemoMode else {
            boardModel.clearArrows()
            if usesIndependentEvaluation, showsEvaluationBar, !hasActiveEngineDemoWork {
                startIndependentEvaluation(then: .demoMove)
            }
            return
        }

        guard liveGame.position.state.turn == playerColor else {
            boardModel.clearArrows()
            return
        }

        guard selectedEngineProvider.activePurpose != .opponentMove else { return }

        if selectedEngineKind.predictsHumanMoves {
            if showsEvaluationBar, !hasCurrentStockfishEvaluation {
                startIndependentEvaluation(then: .analysis)
            } else if suggestionArrowCount > 0 {
                refreshSuggestionAnalysis(force: force)
            } else {
                boardModel.clearArrows()
            }
            return
        }

        if suggestionArrowCount > 0 {
            refreshSuggestionAnalysis(force: force)
            return
        }

        boardModel.clearArrows()

        guard showsEvaluationBar, moveProvider == nil, !selectedEngineKind.predictsHumanMoves else {
            if selectedEngineProvider.activePurpose == .evaluation {
                cancelAnalysisSearch(clearSuggestions: false, queueReplacement: nil)
            }
            return
        }

        let request = engineSearchRequest(purpose: .evaluation)
        if force || selectedEngineProvider.activePurpose == .evaluation {
            startOrReplaceAnalysisSearch(request, clearSuggestions: false)
        } else if selectedEngineProvider.activePurpose == nil {
            startEngineSearch(request)
        }
    }

    /// Starts or refreshes a move-suggestion search when the player is on move.
    private func refreshSuggestionAnalysis(force: Bool) {
        guard suggestionArrowCount > 0 else { return }

        let fen = livePositionFEN
        if !force, suggestedMovesPositionFEN == fen {
            refreshSuggestionArrows()
            return
        }

        if !force,
           selectedEngineProvider.activePurpose == .suggestions,
           selectedEngineProvider.activeFEN == fen
        {
            refreshSuggestionArrows()
            return
        }

        if let moveProvider {
            applyMoveProviderSuggestionArrows(moveProvider)
        } else {
            startOrReplaceAnalysisSearch(
                engineSearchRequest(purpose: .suggestions),
                clearSuggestions: true
            )
        }
    }

    /// Cancels or replaces a display-only analysis search, preserving opponent searches.
    private func cancelAnalysisSearch(clearSuggestions: Bool, queueReplacement: EngineSearchRequest?) {
        activeAnalysisSearchRequest = queueReplacement
        selectedEngineProvider.cancelAnalysisSearch(queueReplacement: queueReplacement)
        suggestedMovesByRank.removeAll()
        suggestedMovesPositionFEN = nil

        if clearSuggestions {
            moveLikelihoods.removeAll()
            moveLikelihoodsFEN = nil
            boardModel.clearArrows()
        }
    }

    /// Replaces any running analysis search with a new request.
    private func startOrReplaceAnalysisSearch(_ request: EngineSearchRequest, clearSuggestions: Bool) {
        guard selectedEngineProvider.activePurpose != .opponentMove else { return }

        if selectedEngineProvider.activePurpose?.isAnalysis == true {
            cancelAnalysisSearch(clearSuggestions: clearSuggestions, queueReplacement: request)
        } else {
            startEngineSearch(request)
        }
    }

    /// Starts one engine search after clearing stale suggestion state.
    private func startEngineSearch(_ request: EngineSearchRequest) {
        activeAnalysisSearchRequest = request
        if request.engineKind.predictsHumanMoves { moveLikelihoods.removeAll() }
        if request.purpose == .suggestions {
            suggestedMovesByRank.removeAll()
            suggestedMovesPositionFEN = nil
            boardModel.clearArrows()
        }

        selectedEngineProvider.startOrQueueSearch(request)
    }

    /// Captures the authoritative live position, never the browsed board FEN.
    private func engineSearchRequest(
        purpose: EngineSearchPurpose,
        engineKind: DemoEngineKind? = nil,
        moveTime: EngineMoveTime? = nil
    ) -> EngineSearchRequest {
        let resolvedMoveTime = moveTime ?? engineMoveTime
        let resolvedEngineKind = engineKind ?? selectedEngineKind
        return EngineSearchRequest(
            engineKind: resolvedEngineKind,
            purpose: purpose,
            fen: livePositionFEN,
            sideToMove: liveGame.position.state.turn,
            moveTimeMilliseconds: resolvedMoveTime.rawValue,
            multiPVCount: purpose == .suggestions ? Self.maximumSuggestionArrowCount : 1,
            safetyTimeoutSeconds: nil,
            positionPly: liveMoveCount,
            maiaSettings: isEngineDemoMode
                ? engineDemoConfiguration.sideConfiguration(for: liveGame.position.state.turn).maiaSettings
                : maiaSettings,
            otterSettings: otterSettings(for: liveGame.position.state.turn),
            initialFEN: resolvedEngineKind.predictsHumanMoves ? fenSerializer.fen(from: initialPosition) : nil,
            moves: resolvedEngineKind.predictsHumanMoves ? timeline.moves.map { $0.description } : []
        )
    }

    /// Chooses the concrete engine and move time for the current engine-vs-engine move.
    private func nextEngineDemoMoveConfiguration() -> EngineDemoMoveConfiguration {
        let side = liveGame.position.state.turn
        var sideConfiguration = engineDemoConfiguration.sideConfiguration(for: side)
        let stress = engineDemoConfiguration.stress.normalized()

        if stress.isEnabled {
            if stress.randomizesEngineEachMove,
               let randomizedEngine = DemoEngineKind.allCases.randomElement(using: &engineDemoRandomGenerator)
            {
                sideConfiguration.engineKind = randomizedEngine
            }

            if stress.randomizesMoveTimeEachMove {
                let allowedMoveTimes = EngineMoveTime.allCases.filter {
                    $0.rawValue >= stress.minimumMoveTime.rawValue
                        && $0.rawValue <= stress.maximumMoveTime.rawValue
                }
                sideConfiguration.moveTime = allowedMoveTimes.randomElement(using: &engineDemoRandomGenerator)
                    ?? sideConfiguration.moveTime
            }
        }

        return EngineDemoMoveConfiguration(
            side: side,
            engineKind: sideConfiguration.engineKind,
            moveTime: sideConfiguration.moveTime
        )
    }

    /// Applies a normalized engine-vs-engine configuration mutation.
    private func updateEngineDemoConfiguration(
        resetRandomGenerator: Bool = false,
        _ update: (inout EngineDemoConfiguration) -> Void
    ) {
        var updatedConfiguration = engineDemoConfiguration
        update(&updatedConfiguration)
        updatedConfiguration = updatedConfiguration.normalized()

        let shouldResetRandomGenerator = resetRandomGenerator
            || updatedConfiguration.stress.seed != engineDemoConfiguration.stress.seed
        engineDemoConfiguration = updatedConfiguration

        if shouldResetRandomGenerator {
            engineDemoRandomGenerator = SeededRandomGenerator(seed: updatedConfiguration.stress.seed)
        }
    }

    /// A picker change while paused can switch providers before the next move.
    /// Release native stream ownership in that path as well as during playback.
    private func selectEngineDemoProvider(_ kind: DemoEngineKind, moveTime: EngineMoveTime) {
        if selectedEngineKind != kind, engineDemoLastMoveConfiguration?.engineKind == selectedEngineKind {
            selectedEngineProvider.suspend()
        }
        selectedEngineKind = kind
        engineMoveTime = moveTime
    }

    /// Keeps board accessibility and status metadata aligned with the next demo side while idle.
    private func syncSelectedEngineToCurrentEngineDemoSideIfIdle() {
        guard isEngineDemoMode, !hasActiveEngineDemoWork else { return }

        let configuration = engineDemoConfiguration.sideConfiguration(for: liveGame.position.state.turn)
        selectEngineDemoProvider(configuration.engineKind, moveTime: configuration.moveTime)
    }

    /// Creates deterministic suggestion arrows from a non-live-engine provider.
    private func applyMoveProviderSuggestionArrows(_ moveProvider: GameMoveProvider) {
        guard suggestionArrowCount > 0,
              liveGame.position.state.turn == playerColor
        else {
            boardModel.clearArrows()
            return
        }

        let rankedMoves = moveProvider.suggestionMoves(
            for: liveGame,
            maxCount: Self.maximumSuggestionArrowCount
        )

        suggestedMovesByRank = Dictionary(
            uniqueKeysWithValues: rankedMoves
                .prefix(Self.maximumSuggestionArrowCount)
                .enumerated()
                .map { index, move in (index + 1, move) }
        )
        suggestedMovesPositionFEN = livePositionFEN
        refreshSuggestionArrows()
    }

    /// Updates one suggested move from a parsed `info multipv` line.
    private func updateSuggestionArrow(from info: UCIInfoLine, positionFEN: String) {
        guard let move = info.principalVariation.first else { return }

        let rank = info.multipv ?? 1
        guard (1...Self.maximumSuggestionArrowCount).contains(rank) else { return }

        suggestedMovesByRank[rank] = move
        suggestedMovesPositionFEN = positionFEN
        refreshSuggestionArrows()
    }

    /// Maps ranked suggested moves into ChessUI board arrows.
    private func refreshSuggestionArrows() {
        guard suggestionArrowCount > 0, !isBrowsingHistory,
              suggestedMovesPositionFEN == livePositionFEN, isGameOngoing
        else {
            boardModel.clearArrows()
            return
        }

        boardModel.arrows = (1...suggestionArrowCount).compactMap { rank in
            guard let move = suggestedMovesByRank[rank] else { return nil }
            return suggestionArrow(for: move, rank: rank)
        }
    }

    /// Creates the ChessUI arrow for one suggested move.
    private func suggestionArrow(for move: Move, rank: Int) -> ChessBoardArrow? {
        ChessBoardArrow(
            from: move.from.coordinate,
            to: move.to.coordinate,
            style: suggestionArrowStyle(for: rank),
            label: suggestionArrowLabel(for: move, rank: rank)
        )
    }

    /// Built-in ranked arrow styles stop at three suggestions.
    private func suggestionArrowStyle(for rank: Int) -> ChessBoardArrowStyle {
        switch rank {
        case 1:
            return .primarySuggestion
        case 2:
            return .secondarySuggestion
        default:
            return .tertiarySuggestion
        }
    }

    /// Accessibility text that identifies each suggestion rank.
    private func suggestionArrowLabel(for move: Move, rank: Int) -> String {
        let rankText: String
        switch rank {
        case 1:
            rankText = selectedEngineKind.predictsHumanMoves ? "Most likely move" : "Best suggestion"
        case 2:
            rankText = "Second suggestion"
        default:
            rankText = "Third suggestion"
        }

        return "\(rankText) \(move.from.coordinate) to \(move.to.coordinate)"
    }

    /// Converts a claimable rule into the terminal draw reason shown by the UI.
    private func drawReason(for drawClaim: GameDrawClaim) -> GameDrawReason {
        switch drawClaim {
        case .fiftyMoveRule:
            return .fiftyMoveRule
        case .threefoldRepetition:
            return .threefoldRepetition
        }
    }

    /// Refreshes published state derived from the backing ChessCore game.
    private func refreshGameSnapshot(animatedMove: Move? = nil) {
        if moveLikelihoodsFEN != livePositionFEN { moveLikelihoods.removeAll(); moveLikelihoodsFEN = nil }
        gameStatus = liveGame.status
        sideToMove = liveGame.position.state.turn
        if !isBrowsingHistory {
            installDisplayedGame(liveGame, animatedMove: animatedMove)
        }
    }

    /// Maps reusable ChessUCI score data into ChessUI's display model.
    private func chessEvaluation(from score: UCIWhiteScore) -> ChessEvaluation {
        switch score {
        case .centipawns(let centipawns):
            return .centipawns(centipawns)
        case .mate(let moves, let side):
            return .mate(moves: moves, side: side)
        }
    }

    /// User-facing alert title for a terminal draw.
    private func drawTitle(for reason: GameDrawReason) -> String {
        switch reason {
        case .stalemate:
            return "Stalemate"
        case .insufficientMaterial:
            return "Draw by insufficient material"
        case .deadPosition:
            return "Draw by dead position"
        case .seventyFiveMoveRule:
            return "Draw by 75-move rule"
        case .fivefoldRepetition:
            return "Draw by repetition"
        case .fiftyMoveRule:
            return "Draw by 50-move rule"
        case .threefoldRepetition:
            return "Draw by repetition"
        }
    }

    /// User-facing checkmate message for live games and deterministic scenarios.
    private func checkmateMessage(winner: PieceColor) -> String {
        if moveProvider?.isAutomaticReplay == true || isEngineDemoMode {
            return "\(winner.displayName) wins"
        }

        return winner == playerColor ? "You win" : "\(selectedEngineKind.displayName) wins"
    }

    /// Accessibility-friendly status text used by scenario UI tests.
    private func statusAccessibilityDescription(for status: GameStatus) -> String {
        switch status {
        case .ongoing:
            return "Ongoing"
        case .checkmate(let winner):
            return "Checkmate, \(winner.displayName) wins"
        case .draw(let reason):
            return "Draw, \(drawTitle(for: reason))"
        }
    }

    /// Pattern-matches ChessCore's ongoing status without caring about available draw claims.
    private static func isOngoing(_ status: GameStatus) -> Bool {
        switch status {
        case .ongoing:
            return true
        case .checkmate, .draw:
            return false
        }
    }
}

extension PieceColor {
    var displayName: String {
        switch self {
        case .white:
            return "White"
        case .black:
            return "Black"
        }
    }
}
