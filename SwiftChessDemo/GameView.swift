//
// SwiftChessDemo provides an iOS SwiftUI chess demo built with SwiftChessTools and embedded engines.
//
// See THIRD_PARTY.md for dependency attribution and license details.
//
// Licensed under the MIT License.
// You may obtain a copy of the License in the LICENSE file
// See the LICENSE file for more information.
//

import SwiftUI
import ChessCore
import ChessUI

/// Gameplay screen that hosts the ChessUI board and controls.
struct GameView: View {
    /// Used to dismiss back to the configuration screen.
    @Environment(\.dismiss) private var dismiss
    /// Chooses a compact or regular display-controls layout without duplicating controls.
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    /// Switches dense control rows to vertical layouts at accessibility text sizes.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// Owns the game logic and engine integration for this screen.
    @StateObject private var viewModel: GameViewModel
    /// Last measured board area width, used to keep the board and evaluation bar in sync.
    @State private var boardContainerWidth: CGFloat = 320
    @State private var ratingComparison: RatingComparisonPresentation?

    private struct RatingComparisonPresentation: Identifiable {
        let id = UUID()
        let position: RatingComparisonPosition
        let engine: DemoEngineKind
    }

    private static let regularMaxBoardAreaWidth: CGFloat = 720
    private static let compactMaxBoardAreaWidth: CGFloat = 620
    // Leave enough room for signed scores such as "+0.7" after the reusable
    // bar applies its capsule padding. A narrower bar truncates the label on
    // regular-width devices even though the board has ample horizontal room.
    private static let verticalEvaluationBarWidth: CGFloat = 44
    private static let horizontalEvaluationBarHeight: CGFloat = 26
    private static let regularEvaluationSpacing: CGFloat = 10
    private static let compactEvaluationSpacing: CGFloat = 8

    /// Creates the view model with the chosen side, board styling, and optional scenario.
    init(
        playerColor: PieceColor,
        pieceSet: ChessPieceSet,
        boardTheme: ChessBoardTheme,
        gameMode: DemoGameMode = .humanVsEngine,
        startingEngine: DemoEngineKind? = nil,
        engineDemoConfiguration: EngineDemoConfiguration = .defaultConfiguration(),
        scenario: GameScenario? = nil
    ) {
        _viewModel = StateObject(
            wrappedValue: GameViewModel(
                playerColor: playerColor,
                pieceSet: pieceSet,
                boardTheme: boardTheme,
                gameMode: gameMode,
                startingEngine: startingEngine,
                engineDemoConfiguration: engineDemoConfiguration,
                scenario: scenario
            )
        )
    }

    var body: some View {
        ScrollView {
            gameLayout
                .padding()
                .padding(.bottom, 32)
        }
        .accessibilityIdentifier("Game.scrollView")
        .navigationTitle("Game")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button {
                    if viewModel.showsResignAction {
                        viewModel.requestResignConfirmation()
                    } else {
                        dismiss()
                    }
                } label: {
                    Label("Back", systemImage: "chevron.backward")
                }
            }
        }
        .onAppear {
            // Start the engine if the user is playing black.
            viewModel.startIfNeeded()
        }
        .onDisappear {
            // Always shut down the engine when leaving the screen.
            viewModel.cleanup()
        }
        .onChange(of: viewModel.moveAnnouncement) { _, announcement in
            guard let announcement else { return }
            AccessibilityNotification.Announcement(announcement.message).post()
        }
        .sheet(item: $ratingComparison) { comparison in
            RatingComparisonView(
                position: comparison.position,
                initialEngine: comparison.engine,
                perspective: viewModel.playerColor,
                boardTheme: viewModel.boardTheme,
                pieceSet: viewModel.pieceSet.preset,
                pieceRenderingScaleOverrides: viewModel.boardModel.pieceRenderingScaleOverrides,
                compare: viewModel.compareRatings
            )
            .chessPieceArtwork(viewModel.pieceArtwork)
        }
        .alert(item: $viewModel.activeAlert) { alert in
            switch alert {
            case .resignConfirmation:
                return Alert(
                    title: Text("Are you sure you want to resign?"),
                    primaryButton: .destructive(Text("Resign")) {
                        viewModel.resign()
                        dismiss()
                    },
                    secondaryButton: .cancel()
                )
            case .result(let result):
                return Alert(
                    title: Text(result.title),
                    message: Text(result.message),
                    dismissButton: .default(Text("OK"))
                )
            }
        }
    }

    @ViewBuilder
    private var gameLayout: some View {
        if horizontalSizeClass == .regular {
            regularGameLayout
        } else {
            compactGameLayout
        }
    }

    private var regularGameLayout: some View {
        HStack(alignment: .top, spacing: 24) {
            boardArea
                .frame(maxWidth: Self.regularMaxBoardAreaWidth)

            referencePanel
                .frame(width: 360)
        }
        .frame(maxWidth: 1120, alignment: .center)
        .frame(maxWidth: .infinity)
    }

    private var compactGameLayout: some View {
        VStack(spacing: 16) {
            boardArea
            referencePanel
        }
        .frame(maxWidth: Self.compactMaxBoardAreaWidth)
        .frame(maxWidth: .infinity)
    }

    private var boardArea: some View {
        VStack(spacing: 12) {
            if viewModel.showsGameStatus {
                statusDisplay
            }

            if horizontalSizeClass != .regular, viewModel.showsMoveList {
                compactMoveListStrip
            }

            boardWithEvaluation

            if viewModel.showsMaterial {
                GameMaterialView(
                    material: viewModel.displayedMaterial,
                    bottomColor: viewModel.playerColor,
                    opponent: viewModel.isEngineDemoMode ? nil : viewModel.selectedEngineKind,
                    pieceSet: viewModel.pieceSet.preset
                )
                .chessPieceArtwork(viewModel.pieceArtwork)
            }

            moveNavigation

            compareRatingsButton

            if viewModel.showsUITestMoveControls {
                uiTestMoveControls
            }
        }
    }

    private var compareRatingsButton: some View {
        Button {
            if let position = viewModel.ratingComparisonPosition {
                let engine = viewModel.isEngineDemoMode
                    ? engineDemoSideConfiguration(for: position.sideToMove).engineKind
                    : viewModel.selectedEngineKind
                ratingComparison = RatingComparisonPresentation(position: position, engine: engine)
            }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "chart.bar.xaxis")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Color.accentColor)
                    .frame(width: 34)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 3) {
                    Text("Compare Ratings")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text("Explore likely moves with Maia or Otter")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Image(systemName: "chevron.forward")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.accentColor)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(minHeight: 44)
            .background(Color.accentColor.opacity(0.10), in: RoundedRectangle(cornerRadius: 12))
            .contentShape(.rect(cornerRadius: 12))
        }
        .buttonStyle(.borderless)
        .accessibilityLabel("Compare Ratings")
        .accessibilityHint("Opens a comparison of likely moves from the displayed board")
        .accessibilityIdentifier("Game.compareRatings")
    }

    /// Browsing displays the selected position's recorded score, if available.
    private var displaysEvaluationBar: Bool {
        viewModel.displaysEvaluationBar
    }

    private var moveNavigation: some View {
        VStack(spacing: 8) {
            ChessMoveNavigationView(
                selectedPly: viewModel.selectedMovePly ?? 0,
                moveCount: viewModel.liveMoveCount,
                // Window-wide arrows would conflict with the piece-size slider.
                // Native controls remain keyboard/VoiceOver accessible.
                keyboardShortcutsEnabled: false,
                onSelectPly: viewModel.selectPosition(atPly:)
            )
            .buttonStyle(.bordered)

            if viewModel.isBrowsingHistory {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 12) {
                        historyDescription
                        Spacer(minLength: 0)
                        returnToLiveButton
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        historyDescription
                        returnToLiveButton
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(12)
                .background(Color.accentColor.opacity(0.10), in: RoundedRectangle(cornerRadius: 8))
                // Give the banner its own container. Without one, ViewThatFits
                // can apply this identifier to the Return to Live button.
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("Game.historyBanner")
            } else {
                Text("Live · \(viewModel.liveMoveCount) recorded moves")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("Game.historyPosition")
            }
        }
    }

    private var historyDescription: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("Position \(viewModel.selectedMovePly ?? 0) of \(viewModel.liveMoveCount)")
                .font(.subheadline.weight(.semibold))
                .accessibilityIdentifier("Game.historyPosition")
            Text("History is read-only. Live play is unchanged.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if viewModel.showsEvaluationBar {
                Text(viewModel.recordedEvaluationDescription)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("Game.recordedEvaluation")
            }
        }
    }

    private var returnToLiveButton: some View {
        Button("Return to Live", action: viewModel.returnToLive)
            .buttonStyle(.borderedProminent)
            .frame(minHeight: 44)
            .accessibilityHint("Show the latest position and resume following live moves")
            .accessibilityIdentifier("Game.returnToLive")
    }

    @ViewBuilder
    private var boardWithEvaluation: some View {
        GeometryReader { geometry in
            let sideLength = resolvedBoardSideLength(for: geometry.size.width)

            boardWithEvaluationContent(sideLength: sideLength)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                .onAppear {
                    updateBoardContainerWidth(geometry.size.width)
                }
                .onChange(of: geometry.size.width) { _, newWidth in
                    updateBoardContainerWidth(newWidth)
                }
            }
        .frame(height: boardWithEvaluationHeight)
    }

    @ViewBuilder
    private func boardWithEvaluationContent(sideLength: CGFloat) -> some View {
        if horizontalSizeClass == .regular {
            HStack(alignment: .top, spacing: displaysEvaluationBar ? Self.regularEvaluationSpacing : 0) {
                if displaysEvaluationBar {
                    verticalEvaluationBar
                        .frame(width: Self.verticalEvaluationBarWidth, height: sideLength)
                }

                boardView
                    .frame(width: sideLength, height: sideLength)
            }
            .frame(height: sideLength)
        } else {
            VStack(spacing: displaysEvaluationBar ? Self.compactEvaluationSpacing : 0) {
                if displaysEvaluationBar {
                    horizontalEvaluationBar
                        .frame(width: sideLength, height: Self.horizontalEvaluationBarHeight)
                }

                boardView
                    .frame(width: sideLength, height: sideLength)
            }
        }
    }

    private var resolvedBoardSideLength: CGFloat {
        resolvedBoardSideLength(for: boardContainerWidth)
    }

    private var boardWithEvaluationHeight: CGFloat {
        let sideLength = resolvedBoardSideLength

        if horizontalSizeClass == .regular {
            return sideLength
        }

        let evaluationHeight = displaysEvaluationBar
            ? Self.horizontalEvaluationBarHeight + Self.compactEvaluationSpacing
            : 0
        return sideLength + evaluationHeight
    }

    private func resolvedBoardSideLength(for width: CGFloat) -> CGFloat {
        let availableWidth = max(width, 1)

        if horizontalSizeClass == .regular {
            let reservedWidth = displaysEvaluationBar
                ? Self.verticalEvaluationBarWidth + Self.regularEvaluationSpacing
                : 0
            return max(1, min(Self.regularMaxBoardAreaWidth - reservedWidth, availableWidth - reservedWidth))
        }

        return max(1, min(Self.compactMaxBoardAreaWidth, availableWidth))
    }

    private func updateBoardContainerWidth(_ width: CGFloat) {
        guard width > 0, abs(width - boardContainerWidth) > 0.5 else { return }
        boardContainerWidth = width
    }

    private var boardView: some View {
        // ChessUI view; delivers user moves via the onMove callback.
        ChessBoardView(model: viewModel.boardModel)
            .onMove { attempt in
                viewModel.handleUserMove(move: attempt.move, isLegal: attempt.isLegal)
            }
            .chessPieceArtwork(viewModel.pieceArtwork)
            .aspectRatio(1, contentMode: .fit)
            .overlay(alignment: .topLeading) {
                if viewModel.showsUITestDiagnostics {
                    // Separate state marker keeps UI-test assertions independent
                    // from visual board rendering without adding a production
                    // VoiceOver navigation stop.
                    Color.clear
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Game board diagnostics")
                        .accessibilityIdentifier("Game.boardState")
                        .accessibilityValue(boardAccessibilityValue)
                        .allowsHitTesting(false)
                }
            }
    }

    private var verticalEvaluationBar: some View {
        ChessEvaluationBar(
            evaluation: viewModel.displayedEvaluation,
            orientation: .vertical,
            whiteSide: viewModel.playerColor == .white ? .bottom : .top
        )
        .accessibilityLabel(viewModel.isBrowsingHistory ? "Recorded evaluation" : "Evaluation")
        .accessibilityHint(viewModel.evaluationAccessibilityDescription)
    }

    private var horizontalEvaluationBar: some View {
        ChessEvaluationBar(
            evaluation: viewModel.displayedEvaluation,
            orientation: .horizontal,
            whiteSide: .leading
        )
        .accessibilityLabel(viewModel.isBrowsingHistory ? "Recorded evaluation" : "Evaluation")
        .accessibilityHint(viewModel.evaluationAccessibilityDescription)
    }

    private var boardAccessibilityValue: String {
        return "Pieces: \(viewModel.pieceSet.displayName), "
            + "Board: \(viewModel.boardTheme.displayName), "
            + "Piece size: \(Int((viewModel.pieceRenderingScale * 100).rounded()))%, "
            + "Coordinates: \(viewModel.coordinateLabelMode.displayName), "
            + "Mode: \(viewModel.gameMode.displayName), "
            + "Suggestions: \(viewModel.suggestionArrowCount), "
            + "Suggestion arrows: \(suggestionArrowAccessibilityValue), "
            + "Move time: \(viewModel.engineMoveTime.displayName), "
            + "Engine: \(viewModel.selectedEngineKind.displayName), "
            + "Evaluation engine: \(viewModel.evaluationEngineKind?.displayName ?? "None"), "
            + "History: \(viewModel.isBrowsingHistory ? "Browsing" : "Live"), "
            + "Selected ply: \(viewModel.selectedMovePly ?? 0), Live ply: \(viewModel.liveMoveCount), "
            + "Engine status: \(viewModel.engineActivity.accessibilityValue), "
            + engineDemoAccessibilityValue
            + viewModel.scenarioAccessibilityValue
            + "FEN: \(viewModel.positionFEN)"
    }

    private var suggestionArrowAccessibilityValue: String {
        let labels = viewModel.boardModel.arrows.compactMap(\.label)
        return labels.isEmpty ? "None" : labels.joined(separator: " | ")
    }

    private var engineDemoAccessibilityValue: String {
        guard viewModel.isEngineDemoMode else { return "" }

        return "Demo state: \(viewModel.engineDemoPrimaryControlTitle), "
            + "White engine: \(viewModel.engineDemoConfiguration.white.engineKind.displayName), "
            + "White move time: \(viewModel.engineDemoConfiguration.white.moveTime.displayName), "
            + "Black engine: \(viewModel.engineDemoConfiguration.black.engineKind.displayName), "
            + "Black move time: \(viewModel.engineDemoConfiguration.black.moveTime.displayName), "
            + "Pacing: \(viewModel.engineDemoConfiguration.pacing.displayName)"
    }

    private func engineDemoSideConfiguration(for color: PieceColor) -> EngineDemoSideConfiguration {
        viewModel.engineDemoConfiguration.sideConfiguration(for: color)
    }

    private var referencePanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            if viewModel.isEngineDemoMode {
                engineDemoControlsSection
            }

            displayOptionsSection

            if horizontalSizeClass == .regular, viewModel.showsMoveList {
                moveListSection
            }

            if viewModel.showsResignAction {
                Button {
                    viewModel.requestResignConfirmation()
                } label: {
                    Label("Resign", systemImage: "flag")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("Game.resignButton")
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    private var displayOptionsSection: some View {
        panelSection("Preferences") {
            if horizontalSizeClass == .regular {
                VStack(spacing: 10) {
                    pieceSetControl
                    pieceSizeControl
                    boardThemeControl
                    if !viewModel.isEngineDemoMode {
                        suggestionArrowsControl
                        engineSelectionControl
                    }
                    coordinateLabelsControl
                    gameStatusToggle
                    moveListToggle
                    evaluationBarToggle
                    materialToggle
                    if !viewModel.isEngineDemoMode {
                        engineMoveTimeControl
                    }
                }
            } else {
                compactDisplayOptions
            }
        }
    }

    private var compactDisplayOptions: some View {
        VStack(spacing: 10) {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: 10) {
                    pieceSetControl
                    boardThemeControl
                }
            } else {
                HStack(spacing: 10) {
                    pieceSetControl
                    boardThemeControl
                }
            }

            pieceSizeControl

            if !viewModel.isEngineDemoMode {
                suggestionArrowsControl

                engineSelectionControl
            }

            if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: 8) {
                    coordinateLabelsControl
                    gameStatusToggle
                    moveListToggle
                    evaluationBarToggle
                    materialToggle
                }
            } else {
                VStack(spacing: 8) {
                    HStack(spacing: 10) {
                        coordinateLabelsControl
                        gameStatusToggle
                    }

                    HStack(spacing: 10) {
                        moveListToggle
                        evaluationBarToggle
                    }
                    materialToggle
                }
            }

            if !viewModel.isEngineDemoMode {
                engineMoveTimeControl
            }
        }
    }

    private var engineDemoControlsSection: some View {
        panelSection("Engine Demo") {
            VStack(spacing: 10) {
                Group {
                    if dynamicTypeSize.isAccessibilitySize {
                        VStack(spacing: 10) {
                            engineDemoPrimaryButton
                            engineDemoStepButton
                        }
                    } else {
                        HStack(spacing: 10) {
                            engineDemoPrimaryButton
                            engineDemoStepButton
                        }
                    }
                }

                engineDemoPacingControl
                engineDemoSideControl(title: "White", color: .white)
                engineDemoSideControl(title: "Black", color: .black)
                engineDemoStressControls
            }
        }
    }

    /// Primary demo action, split out so accessibility sizes can stack the button row.
    private var engineDemoPrimaryButton: some View {
        Button {
            viewModel.toggleEngineDemoPlayback()
        } label: {
            Label(
                viewModel.engineDemoPrimaryControlTitle,
                systemImage: engineDemoPrimaryControlSystemImage
            )
            .frame(maxWidth: .infinity, minHeight: 34)
        }
        .buttonStyle(.borderedProminent)
        .disabled(engineDemoPrimaryControlIsDisabled)
        .accessibilityIdentifier("Game.engineDemoPlayPauseButton")
    }

    /// One-move demo action paired with the primary playback control.
    private var engineDemoStepButton: some View {
        Button {
            viewModel.stepEngineDemo()
        } label: {
            Label("Step", systemImage: "forward.end")
                .frame(maxWidth: .infinity, minHeight: 34)
        }
        .buttonStyle(.bordered)
        .disabled(!viewModel.canStepEngineDemo)
        .accessibilityIdentifier("Game.engineDemoStepButton")
    }

    private var engineDemoPacingControl: some View {
        Menu {
            ForEach(EngineDemoPacing.allCases) { pacing in
                Button(pacing.displayName) {
                    viewModel.setEngineDemoPacing(pacing)
                }
                .disabled(pacing == viewModel.engineDemoConfiguration.pacing)
            }
        } label: {
            displayControlLabel(
                title: "Pacing",
                value: viewModel.engineDemoConfiguration.pacing.displayName,
                systemImage: "timer"
            )
        }
        .frame(maxWidth: .infinity)
        .buttonStyle(.bordered)
        .accessibilityIdentifier("Game.engineDemoPacingPicker")
        .accessibilityValue(viewModel.engineDemoConfiguration.pacing.displayName)
    }

    private func engineDemoSideControl(title: String, color: PieceColor) -> some View {
        VStack(spacing: 8) {
            Menu {
                ForEach(DemoEngineKind.allCases) { engineKind in
                    Button(engineKind.displayName) {
                        viewModel.setEngineDemoEngineKind(engineKind, for: color)
                    }
                    .disabled(engineKind == engineDemoSideConfiguration(for: color).engineKind)
                }
            } label: {
                displayControlLabel(
                    title: "\(title) Engine",
                    value: engineDemoSideConfiguration(for: color).engineKind.displayName,
                    systemImage: "cpu"
                )
            }
            .frame(maxWidth: .infinity)
            .buttonStyle(.bordered)
            .accessibilityIdentifier("Game.engineDemo\(title)EnginePicker")
            .accessibilityValue(engineDemoSideConfiguration(for: color).engineKind.displayName)

            predictionSettings(for: engineDemoSideConfiguration(for: color).engineKind, side: color)

            Menu {
                ForEach(EngineMoveTime.allCases) { moveTime in
                    Button(moveTime.displayName) {
                        viewModel.setEngineDemoMoveTime(moveTime, for: color)
                    }
                    .disabled(moveTime == engineDemoSideConfiguration(for: color).moveTime)
                }
            } label: {
                displayControlLabel(
                    title: "\(title) Move Time",
                    value: engineDemoSideConfiguration(for: color).moveTime.displayName,
                    systemImage: "timer"
                )
            }
            .frame(maxWidth: .infinity)
            .buttonStyle(.bordered)
            .accessibilityIdentifier("Game.engineDemo\(title)MoveTimePicker")
            .accessibilityValue(engineDemoSideConfiguration(for: color).moveTime.displayName)
            .disabled(engineDemoSideConfiguration(for: color).engineKind.predictsHumanMoves)
        }
    }

    private var engineDemoStressControls: some View {
        VStack(spacing: 8) {
            displayToggleRow(
                title: "Stress mode",
                systemImage: "shuffle",
                isOn: viewModel.engineDemoConfiguration.stress.isEnabled,
                accessibilityIdentifier: "Game.engineDemoStressToggle"
            ) {
                viewModel.setEngineDemoStressEnabled(!viewModel.engineDemoConfiguration.stress.isEnabled)
            }

            if viewModel.engineDemoConfiguration.stress.isEnabled {
                displayToggleRow(
                    title: "Random engines",
                    systemImage: "cpu",
                    isOn: viewModel.engineDemoConfiguration.stress.randomizesEngineEachMove,
                    accessibilityIdentifier: "Game.engineDemoRandomEnginesToggle"
                ) {
                    viewModel.setEngineDemoRandomizesEngineEachMove(
                        !viewModel.engineDemoConfiguration.stress.randomizesEngineEachMove
                    )
                }

                displayToggleRow(
                    title: "Random move times",
                    systemImage: "timer",
                    isOn: viewModel.engineDemoConfiguration.stress.randomizesMoveTimeEachMove,
                    accessibilityIdentifier: "Game.engineDemoRandomMoveTimesToggle"
                ) {
                    viewModel.setEngineDemoRandomizesMoveTimeEachMove(
                        !viewModel.engineDemoConfiguration.stress.randomizesMoveTimeEachMove
                    )
                }

                if viewModel.engineDemoConfiguration.stress.randomizesMoveTimeEachMove {
                    engineDemoStressMoveTimeControl(title: "Minimum", isMinimum: true)
                    engineDemoStressMoveTimeControl(title: "Maximum", isMinimum: false)
                }
            }
        }
    }

    private func engineDemoStressMoveTimeControl(title: String, isMinimum: Bool) -> some View {
        let selectedMoveTime = isMinimum
            ? viewModel.engineDemoConfiguration.stress.minimumMoveTime
            : viewModel.engineDemoConfiguration.stress.maximumMoveTime

        return Menu {
            ForEach(EngineMoveTime.allCases) { moveTime in
                Button(moveTime.displayName) {
                    if isMinimum {
                        viewModel.setEngineDemoStressMinimumMoveTime(moveTime)
                    } else {
                        viewModel.setEngineDemoStressMaximumMoveTime(moveTime)
                    }
                }
                .disabled(moveTime == selectedMoveTime)
            }
        } label: {
            displayControlLabel(
                title: "\(title) Move Time",
                value: selectedMoveTime.displayName,
                systemImage: "slider.horizontal.3"
            )
        }
        .buttonStyle(.bordered)
        .frame(maxWidth: .infinity)
        .accessibilityIdentifier("Game.engineDemoStress\(title)MoveTimePicker")
    }

    private var engineDemoPrimaryControlSystemImage: String {
        if viewModel.canRestartEngineDemo {
            return "arrow.counterclockwise"
        }

        switch viewModel.engineDemoRunState {
        case .playing, .stepping, .pausingAfterCurrentMove:
            return "pause.fill"
        case .paused:
            return "play.fill"
        }
    }

    private var engineDemoPrimaryControlIsDisabled: Bool {
        switch viewModel.engineDemoRunState {
        case .stepping, .pausingAfterCurrentMove:
            return true
        case .playing:
            return false
        case .paused:
            return !viewModel.isGameOngoing && !viewModel.canRestartEngineDemo
        }
    }

    private var statusDisplay: some View {
        VStack(alignment: .leading, spacing: 8) {
            if viewModel.isBrowsingHistory {
                Text("Displayed position")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                ChessGameStatusView(
                    status: viewModel.displayedGameStatus,
                    turn: viewModel.displayedSideToMove
                )
                .accessibilityIdentifier("Game.historicalStatus")
                Divider()
                Text("Live game")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }

            if viewModel.engineActivity.message != nil {
                engineStatusContent
            } else if viewModel.isBrowsingHistory {
                // Draw claims belong to live play; return there before acting.
                ChessGameStatusView(status: viewModel.gameStatus, turn: viewModel.sideToMove)
                    .accessibilityIdentifier("Game.liveStatus")
            } else {
                ChessGameStatusView(
                    status: viewModel.gameStatus,
                    turn: viewModel.sideToMove
                ) { claim in
                    viewModel.claimDraw(claim)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background {
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.secondary.opacity(0.08))
        }
    }

    private var engineStatusContent: some View {
        HStack(spacing: 8) {
            Text(viewModel.engineActivity.message ?? "")
                .font(.callout.weight(.semibold))
                .foregroundStyle(Color.primary)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                .minimumScaleFactor(dynamicTypeSize.isAccessibilitySize ? 1 : 0.72)

            if viewModel.engineActivity.showsProgress {
                ProgressView()
                    .controlSize(.small)
                    .tint(Color.primary)
            }

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(viewModel.isBrowsingHistory ? "Live engine status" : "Engine status")
        .accessibilityValue(viewModel.engineActivity.accessibilityValue)
        .accessibilityIdentifier("Game.engineStatus")
    }

    private var compactMoveListStrip: some View {
        ChessMoveListView(
            records: viewModel.moveRecords,
            selectedPly: viewModel.selectedMovePly,
            title: nil,
            layout: .horizontal,
            scrollBehavior: .selectedMove,
            scrollIndicatorVisibility: .hidden
        ) { record in
            viewModel.selectMoveRecord(record)
        }
        .frame(maxWidth: .infinity, minHeight: 42, maxHeight: 42)
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background {
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.secondary.opacity(0.08))
        }
    }

    private var moveListSection: some View {
        panelSection("Moves") {
            ChessMoveListView(
                records: viewModel.moveRecords,
                selectedPly: viewModel.selectedMovePly,
                title: nil,
                layout: .vertical,
                scrollBehavior: .selectedMove
            ) { record in
                viewModel.selectMoveRecord(record)
            }
            .frame(height: horizontalSizeClass == .regular ? 260 : 150)
        }
    }

    private var pieceSetControl: some View {
        Menu {
            Picker("Pieces", selection: $viewModel.pieceSet) {
                ForEach(DemoPieceSet.gameChoices, id: \.self) { pieceSet in
                    Text(pieceSet.displayName).tag(pieceSet)
                }
            }
        } label: {
            displayControlLabel(
                title: "Pieces",
                value: viewModel.pieceSet.displayName,
                systemImage: "square.grid.3x3"
            )
        }
        .frame(maxWidth: .infinity)
        .buttonStyle(.bordered)
        .accessibilityIdentifier("Game.pieceSetPicker")
        .accessibilityValue(viewModel.pieceSet.displayName)
    }

    private var pieceSizeControl: some View {
        let sizeLabel = viewModel.pieceSet == .customKnights ? "Knight size" : "Piece size"
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(sizeLabel)
                Spacer()
                Text("\(Int((viewModel.pieceRenderingScale * 100).rounded()))%")
                    .monospacedDigit()
                    .accessibilityIdentifier("Game.pieceSizeValue")
                Button("Default") {
                    viewModel.resetPieceRenderingScale()
                }
                .buttonStyle(.bordered)
                .disabled(!viewModel.hasPieceRenderingScaleOverride)
                .accessibilityLabel("Reset \(sizeLabel.lowercased()) to default")
                .accessibilityIdentifier("Game.resetPieceSize")
            }
            Slider(
                value: Binding(
                    get: { viewModel.pieceRenderingScale },
                    set: { viewModel.setPieceRenderingScale($0) }
                ),
                in: ChessBoardModel.pieceRenderingScaleRange,
                step: 0.01
            )
            .accessibilityLabel("\(sizeLabel) for \(viewModel.pieceSet.displayName)")
            .accessibilityValue("\(Int((viewModel.pieceRenderingScale * 100).rounded())) percent")
            .accessibilityIdentifier("Game.pieceSizeSlider")
        }
        .font(.subheadline)
    }

    private var boardThemeControl: some View {
        Menu {
            Picker("Board", selection: $viewModel.boardTheme) {
                ForEach(DemoBoardTheme.gameChoices, id: \.self) { boardTheme in
                    Text(boardTheme.displayName).tag(boardTheme)
                }
            }
        } label: {
            displayControlLabel(
                title: "Board",
                value: viewModel.boardTheme.displayName,
                systemImage: "square.grid.2x2"
            )
        }
        .frame(maxWidth: .infinity)
        .buttonStyle(.bordered)
        .accessibilityIdentifier("Game.boardThemePicker")
        .accessibilityValue(viewModel.boardTheme.displayName)
    }

    private var suggestionArrowsControl: some View {
        Menu {
            ForEach(0...3, id: \.self) { count in
                Button(suggestionArrowOptionTitle(for: count)) {
                    viewModel.setSuggestionArrowCount(count)
                }
            }
        } label: {
            displayControlLabel(
                title: "Suggestions",
                value: suggestionArrowOptionTitle(for: viewModel.suggestionArrowCount),
                systemImage: "arrow.up.right"
            )
        }
        .frame(maxWidth: .infinity)
        .buttonStyle(.bordered)
        .accessibilityIdentifier("Game.suggestionCountPicker")
        .accessibilityValue(suggestionArrowOptionTitle(for: viewModel.suggestionArrowCount))
    }

    @ViewBuilder
    private var engineSelectionControl: some View {
        if viewModel.showsEngineSelection {
            Menu {
                ForEach(DemoEngineKind.allCases) { engineKind in
                    Button(engineKind.displayName) {
                        viewModel.setSelectedEngineKind(engineKind)
                    }
                    .disabled(engineKind == viewModel.selectedEngineKind)
                }
            } label: {
                displayControlLabel(
                    title: "Engine",
                    value: viewModel.selectedEngineKind.displayName,
                    systemImage: "cpu"
                )
            }
            .frame(maxWidth: .infinity)
            .buttonStyle(.bordered)
            .disabled(!viewModel.canSwitchEngine)
            .accessibilityIdentifier("Game.enginePicker")
            .accessibilityValue(viewModel.selectedEngineKind.displayName)

            predictionSettings(for: viewModel.selectedEngineKind)
            if viewModel.selectedEngineKind.predictsHumanMoves, !viewModel.isBrowsingHistory,
               !viewModel.moveLikelihoods.isEmpty {
                Text(viewModel.moveLikelihoods.sorted { $0.value > $1.value }.map {
                    "\($0.key): \(Int(($0.value * 100).rounded()))%"
                }.joined(separator: " · "))
                .font(.caption)
                .accessibilityIdentifier("Game.\(viewModel.selectedEngineKind.rawValue)Likelihoods")
            }
        }
    }

    @ViewBuilder
    private func predictionSettings(for engine: DemoEngineKind, side: PieceColor? = nil) -> some View {
        if engine == .otter {
            OtterSettingsView(settings: Binding(
                get: { viewModel.otterSettings(for: side) },
                set: { viewModel.setOtterSettings($0, for: side) }
            ), side: side)
            .disabled(!viewModel.canEditOtterSettings(for: side))
            .accessibilityIdentifier("Game.\(side == nil ? "otter" : side == .white ? "whiteOtter" : "blackOtter")Settings")
        } else {
            MaiaSettingsView(viewModel: viewModel, side: side)
        }
    }

    private var engineMoveTimeControl: some View {
        Menu {
            ForEach(EngineMoveTime.allCases) { moveTime in
                Button(moveTime.displayName) {
                    viewModel.setEngineMoveTime(moveTime)
                }
                .disabled(moveTime == viewModel.engineMoveTime)
            }
        } label: {
            displayControlLabel(
                title: "Move Time",
                value: viewModel.engineMoveTime.displayName,
                systemImage: "timer"
            )
        }
        .frame(maxWidth: .infinity)
        .buttonStyle(.bordered)
        .accessibilityIdentifier("Game.engineMoveTimePicker")
        .accessibilityValue(viewModel.engineMoveTime.displayName)
        .disabled(viewModel.selectedEngineKind.predictsHumanMoves)
    }

    private var coordinateLabelsControl: some View {
        Menu {
            ForEach(GameCoordinateLabelMode.allCases) { mode in
                Button(mode.displayName) {
                    viewModel.setCoordinateLabelMode(mode)
                }
                .disabled(mode == viewModel.coordinateLabelMode)
            }
        } label: {
            displayControlLabel(
                title: "Coordinates",
                value: viewModel.coordinateLabelMode.displayName,
                systemImage: "number.square"
            )
        }
        .frame(maxWidth: .infinity)
        .buttonStyle(.bordered)
        .accessibilityIdentifier("Game.coordinateLabelModePicker")
        .accessibilityValue(viewModel.coordinateLabelMode.displayName)
    }

    private var gameStatusToggle: some View {
        displayToggleRow(
            title: "Status",
            systemImage: "list.bullet.rectangle",
            isOn: viewModel.showsGameStatus,
            accessibilityIdentifier: "Game.statusToggle"
        ) {
            viewModel.setGameStatusVisible(!viewModel.showsGameStatus)
        }
    }

    private var moveListToggle: some View {
        displayToggleRow(
            title: "Move list",
            systemImage: "list.number",
            isOn: viewModel.showsMoveList,
            accessibilityIdentifier: "Game.moveListToggle"
        ) {
            viewModel.setMoveListVisible(!viewModel.showsMoveList)
        }
    }

    private var evaluationBarToggle: some View {
        displayToggleRow(
            title: "Evaluation",
            systemImage: "chart.bar.fill",
            isOn: viewModel.showsEvaluationBar,
            accessibilityIdentifier: "Game.evaluationToggle"
        ) {
            viewModel.setEvaluationBarVisible(!viewModel.showsEvaluationBar)
        }
    }

    private var materialToggle: some View {
        displayToggleRow(
            title: "Material",
            systemImage: "scalemass",
            isOn: viewModel.showsMaterial,
            accessibilityIdentifier: "Game.materialToggle"
        ) {
            viewModel.setMaterialVisible(!viewModel.showsMaterial)
        }
    }

    private var uiTestMoveControls: some View {
        VStack(spacing: 6) {
            Text(viewModel.positionFEN)
                .font(.caption2.monospaced())
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("UITest.positionFEN")

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(viewModel.uiTestMoveCoordinates, id: \.self) { move in
                        Button(move) {
                            viewModel.performUITestMove(move)
                        }
                        .accessibilityIdentifier("UITest.move.\(move)")
                    }
                }
                .padding(.horizontal)
            }
        }
        .frame(height: 64)
    }

    private func displayControlLabel(title: String, value: String, systemImage: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: systemImage)
                .frame(width: 18)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.caption2)
                    .foregroundStyle(.secondary)

                Text(value)
                    .font(.caption)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
                    .minimumScaleFactor(dynamicTypeSize.isAccessibilitySize ? 1 : 0.72)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, minHeight: 44)
    }

    private func displayToggleRow(
        title: String,
        systemImage: String,
        isOn: Bool,
        accessibilityIdentifier: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Label(title, systemImage: systemImage)
                    .font(.caption)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
                    .minimumScaleFactor(dynamicTypeSize.isAccessibilitySize ? 1 : 0.78)

                Spacer(minLength: 6)

                toggleIndicator(isOn: isOn)
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier(accessibilityIdentifier)
        .accessibilityLabel(title)
        .accessibilityValue(isOn ? "Shown" : "Hidden")
        .frame(maxWidth: .infinity)
    }

    private func toggleIndicator(isOn: Bool) -> some View {
        RoundedRectangle(cornerRadius: 11)
            .fill(isOn ? Color.accentColor.opacity(0.28) : Color.secondary.opacity(0.18))
            .frame(width: 38, height: 22)
            .overlay(alignment: isOn ? .trailing : .leading) {
                Circle()
                    .fill(isOn ? Color.accentColor : Color.secondary)
                    .frame(width: 18, height: 18)
                    .padding(2)
            }
            .accessibilityHidden(true)
    }

    private func panelSection<Content: View>(
        _ title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.headline)
                .frame(maxWidth: .infinity, alignment: .leading)

            content()
        }
        .padding(14)
        .background {
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.secondary.opacity(0.08))
        }
    }

    private func suggestionArrowOptionTitle(for count: Int) -> String {
        switch count {
        case 0:
            return "Off"
        case 1:
            return "1 arrow"
        default:
            return "\(count) arrows"
        }
    }
}
