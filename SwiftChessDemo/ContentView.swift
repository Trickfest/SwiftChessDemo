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
import Foundation

/// UI-facing representation of which side the human will play.
///
/// This is intentionally a local enum so the view can expose friendly
/// strings while still mapping cleanly to ChessCore's `PieceColor`.
private enum PlayerSide: String, CaseIterable, Identifiable {
    case white = "Play as White"
    case black = "Play as Black"

    /// Stable identifier for SwiftUI list/picker diffing.
    var id: String { rawValue }

    /// The ChessCore color that corresponds to the UI choice.
    var pieceColor: PieceColor {
        switch self {
        case .white:
            return .white
        case .black:
            return .black
        }
    }

    /// Creates a UI choice from a ChessCore color.
    init(pieceColor: PieceColor) {
        switch pieceColor {
        case .white:
            self = .white
        case .black:
            self = .black
        }
    }
}

/// Launch screen where the user configures the demo before starting a game.
struct ContentView: View {
    /// Scenario requested by launch environment, if any.
    private let requestedScenarioResult: Result<GameScenario?, GameScenarioLoadingError>
    /// Scenario-index validation requested by launch environment, if any.
    private let scenarioIndexValidationResult: Result<GameScenarioIndexValidationSummary, GameScenarioIndexValidationError>?
    /// Which side the user has selected in the segmented control.
    @State private var playerSide: PlayerSide
    /// Top-level mode for manually started games.
    @State private var gameMode: DemoGameMode
    @State private var engine = GameViewModel.initialEngineKind
    @State private var otterSettings = OtterSettings()

    /// Creates the setup view and applies scenario defaults when requested.
    init(
        requestedScenarioResult: Result<GameScenario?, GameScenarioLoadingError> = GameScenarioLoader.requestedScenario(),
        scenarioIndexValidationResult: Result<GameScenarioIndexValidationSummary, GameScenarioIndexValidationError>? = GameScenarioIndexLoader.requestedValidation()
    ) {
        self.requestedScenarioResult = requestedScenarioResult
        self.scenarioIndexValidationResult = scenarioIndexValidationResult
        let requestedScenario = (try? requestedScenarioResult.get()) ?? nil
        _playerSide = State(initialValue: PlayerSide(pieceColor: requestedScenario?.initialPerspective ?? .white))
        _gameMode = State(initialValue: .humanVsEngine)
    }

    var body: some View {
        // NavigationStack enables the push to the game screen.
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    modePicker

                    if requestedScenario != nil || gameMode == .humanVsEngine {
                        sidePicker
                    }

                    if requestedScenario == nil, gameMode == .humanVsEngine {
                        HStack {
                            Text("Opponent").accessibilityHidden(true)
                            Picker("Opponent", selection: $engine) {
                                ForEach(DemoEngineKind.allCases) { kind in
                                    Text(kind.displayName).tag(kind)
                                }
                            }
                            .pickerStyle(.menu)
                            .labelsHidden()
                            .accessibilityIdentifier("Setup.opponent")
                        }
                        if engine == .otter {
                            OtterSettingsView(settings: $otterSettings)
                                .frame(maxWidth: 420)
                                .accessibilityIdentifier("Setup.otterSettings")
                        }
                    }

                    if let requestedScenario {
                        Text(requestedScenario.title)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .accessibilityIdentifier("Setup.scenarioTitle")
                    }

                    if let scenarioLoadingError {
                        Text("Scenario load error")
                            .font(.caption)
                            .foregroundStyle(.red)
                            .accessibilityIdentifier("Setup.scenarioError")

                        Text(scenarioLoadingError.localizedDescription)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .accessibilityIdentifier("Setup.scenarioErrorDetail")
                    }

                    if let scenarioIndexValidationResult {
                        switch scenarioIndexValidationResult {
                        case .success(let summary):
                            Text("Scenario index valid")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .accessibilityIdentifier("Setup.scenarioIndexStatus")

                            Text(summary.displayText)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                                .accessibilityIdentifier("Setup.scenarioIndexDetail")

                        case .failure(let error):
                            Text("Scenario index error")
                                .font(.caption)
                                .foregroundStyle(.red)
                                .accessibilityIdentifier("Setup.scenarioIndexStatus")

                            Text(error.localizedDescription)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                                .accessibilityIdentifier("Setup.scenarioIndexDetail")
                        }
                    }

                    // The main transition into gameplay; passes config into GameView.
                    NavigationLink("Start Game") {
                        GameView(
                            playerColor: requestedScenario?.initialPerspective ?? playerSide.pieceColor,
                            pieceSet: .sashiteMerida,
                            boardTheme: .classicGreen,
                            gameMode: requestedScenario == nil ? gameMode : .humanVsEngine,
                            startingEngine: requestedScenario == nil && gameMode == .humanVsEngine ? engine : nil,
                            startingOtterSettings: otterSettings,
                            engineDemoConfiguration: engineDemoConfiguration,
                            scenario: requestedScenario
                        )
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(scenarioLoadingError != nil || scenarioIndexValidationError != nil)

                    NavigationLink("Explore an Annotated Game") {
                        AnnotatedGameSampleView()
                    }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("Setup.exploreAnnotatedGame")
                }
                .frame(maxWidth: .infinity)
                .padding()
            }
            .navigationTitle("Swift Chess Demo")
        }
    }

    private var requestedScenario: GameScenario? {
        try? requestedScenarioResult.get()
    }

    private var scenarioLoadingError: GameScenarioLoadingError? {
        guard case .failure(let error) = requestedScenarioResult else { return nil }
        return error
    }

    private var scenarioIndexValidationError: GameScenarioIndexValidationError? {
        guard case .failure(let error)? = scenarioIndexValidationResult else { return nil }
        return error
    }

    private var modePicker: some View {
        Picker("Mode", selection: $gameMode) {
            ForEach(DemoGameMode.allCases) { mode in
                Text(mode.displayName).tag(mode)
            }
        }
        .pickerStyle(.segmented)
        .accessibilityIdentifier("Setup.gameModePicker")
        .disabled(requestedScenario != nil)
    }

    private var sidePicker: some View {
        Picker("Side", selection: $playerSide) {
            ForEach(PlayerSide.allCases) { side in
                Text(side.rawValue).tag(side)
            }
        }
        .pickerStyle(.segmented)
        .accessibilityIdentifier("Setup.sidePicker")
        .disabled(requestedScenario != nil)
    }

    /// Initial Engine vs Engine settings. Further changes live on the game screen.
    private var engineDemoConfiguration: EngineDemoConfiguration {
        EngineDemoConfiguration.defaultConfiguration(defaultMoveTime: Self.initialEngineMoveTime).normalized()
    }

    /// UI-test launches can lower the setup default so live engine smoke tests stay fast.
    private static var initialEngineMoveTime: EngineMoveTime {
        let environment = ProcessInfo.processInfo.environment
        guard let moveTimeValue = environment["SWIFT_CHESS_DEMO_UI_TEST_ENGINE_MOVE_TIME_MS"],
              let moveTimeMilliseconds = Int(moveTimeValue)
        else {
            return EngineDemoConfiguration.defaultMoveTime
        }

        return EngineMoveTime.closest(milliseconds: moveTimeMilliseconds)
    }
}

// SwiftUI preview for quick UI iteration in Xcode.
#Preview {
    ContentView()
}
