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
import OtterEmbedded
import SwiftUI

/// Time control is a model input, not a search budget or a running game clock.
enum OtterTimeControl: Int, CaseIterable, Sendable {
    case halfMinute = 30, bullet = 60, blitz = 180, rapid = 600, classical = 1800

    var label: String {
        switch self {
        case .halfMinute: "30 seconds"
        case .bullet: "1 minute"
        case .blitz: "3 minutes"
        case .rapid: "10 minutes"
        case .classical: "30 minutes"
        }
    }
}

struct OtterSettings: Equatable, Sendable {
    var activeRating = OtterRating.r1600
    var opponentRating = OtterRating.r1600
    var temperature = 1.0
    var useHistory = true
    var timeControl = OtterTimeControl.rapid
    var remainingPercent = 50

    var isValid: Bool {
        (0...2).contains(temperature) && (0...100).contains(remainingPercent)
    }

    func request(initialFEN: String, moves: [String]) throws -> OtterRequest {
        try OtterRequest(
            initialFEN: initialFEN, moves: moves,
            activeRating: activeRating, opponentRating: opponentRating,
            useHistory: useHistory,
            clock: OtterClock(
                baseSeconds: timeControl.rawValue, incrementSeconds: 0,
                remainingFraction: Double(remainingPercent) / 100
            )
        )
    }

    /// Zero is a Demo shortcut for always choosing the most likely legal move.
    func choose(from prediction: OtterPrediction) throws -> OtterMove {
        if temperature == 0, let first = prediction.moves.first { return first }
        return try prediction.sample(temperature: temperature)
    }
}

struct OtterSettingsView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Binding var settings: OtterSettings
    var side: PieceColor? = nil
    @State var isExpanded = false
    @State private var temperature = OtterSettings().temperature
    @State private var remainingPercent = Double(OtterSettings().remainingPercent)

    private var mover: String {
        switch side {
        case .white: "White"
        case .black: "Black"
        case nil: "Side to move"
        }
    }

    private func ratingPicker(_ label: String, selection: Binding<OtterRating>) -> some View {
        optionRow(label) {
            Picker(label, selection: selection) {
                ForEach(OtterRating.allCases, id: \.self) { rating in
                    Text(rating.label).tag(rating)
                }
            }
        }
    }

    private func optionRow(_ title: String, @ViewBuilder picker: () -> some View) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(spacing: 4))
        return layout {
            Text(title).accessibilityHidden(true)
            if !dynamicTypeSize.isAccessibilitySize { Spacer(minLength: 0) }
            picker().pickerStyle(.menu).labelsHidden().fixedSize(horizontal: true, vertical: false)
        }
    }

    var body: some View {
        DisclosureGroup("Otter settings", isExpanded: $isExpanded) {
            VStack(alignment: .leading, spacing: 12) {
                ratingPicker(mover, selection: $settings.activeRating)
                ratingPicker("Opponent", selection: $settings.opponentRating)
                Text("Temperature: \(temperature, specifier: "%.1f")")
                Slider(value: $temperature, in: 0...2, step: 0.1) { editing in
                    if !editing { settings.temperature = temperature }
                }
                .accessibilityLabel("Temperature")
                .accessibilityValue(Text("\(temperature, specifier: "%.1f")"))
                Toggle("Use recorded game history", isOn: $settings.useHistory)
                Text("Otter predicts human moves. Zero temperature always plays the most likely move. History uses up to 20 half-moves.")
                    .font(.caption).foregroundStyle(.secondary)
                Divider()
                optionRow("Simulated clock") {
                    Picker("Simulated clock", selection: $settings.timeControl) {
                        ForEach(OtterTimeControl.allCases, id: \.self) { control in
                            Text(control.label).tag(control)
                        }
                    }
                }
                Text("Time remaining: \(Int(remainingPercent))%")
                Slider(value: $remainingPercent, in: 0...100, step: 5) { editing in
                    if !editing { settings.remainingPercent = Int(remainingPercent) }
                }
                .accessibilityLabel("Time remaining")
                Text("This tells Otter how much time pressure to simulate. No clock runs during the game.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            .padding(.top, 8)
        }
        .onChange(of: settings, initial: true) { _, settings in
            temperature = settings.temperature
            remainingPercent = Double(settings.remainingPercent)
        }
    }
}
