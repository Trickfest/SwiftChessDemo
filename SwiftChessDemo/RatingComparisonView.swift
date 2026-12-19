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
import SwiftUI
import OtterEmbedded

/// Compares raw move probabilities for the board shown when this sheet opened.
struct RatingComparisonView: View {
    private struct Selection: Equatable {
        var engine: DemoEngineKind
        var ratings = [1200, 1600, 2000]
        var opponentRating = 1600
        var retryCount = 0
    }

    private enum Outcome {
        case result(RatingComparisonResult)
        case failed
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var selection: Selection
    @State private var response: (selection: Selection, outcome: Outcome)?
    @State private var board: ChessBoardModel

    private let position: RatingComparisonPosition
    private let compare: @MainActor (RatingComparisonPosition, DemoEngineKind, [Int], Int) async throws -> RatingComparisonResult
    private var availableRatings: [Int] {
        let range = selection.engine == .otter ? 1000...2000 : 600...2600
        return Array(stride(from: range.lowerBound, through: range.upperBound, by: 100))
    }

    private func ratingLabel(_ rating: Int, full: Bool = false) -> String {
        guard selection.engine == .otter else { return String(rating) }
        let band = OtterRating(elo: rating)
        return full || band == .below1100 || band == .atLeast2000 ? band.label : String(rating)
    }

    // Preserve comparable inputs on a switch, but never show duplicate or
    // unavailable bands when a Maia rating lies outside Otter's range.
    private var engineSelection: Binding<DemoEngineKind> {
        Binding(get: { selection.engine }, set: { engine in
            if engine == .otter {
                let bands = selection.ratings.map { min(2000, max(1000, $0)) }
                selection.ratings = Set(bands).count == bands.count ? bands : [1200, 1600, 2000]
                selection.opponentRating = min(2000, max(1000, selection.opponentRating))
            }
            selection.engine = engine
        })
    }
    private static let moveColumnWidth: CGFloat = 72

    init(
        position: RatingComparisonPosition,
        initialEngine: DemoEngineKind,
        perspective: PieceColor,
        boardTheme: DemoBoardTheme,
        pieceSet: ChessPieceSet,
        pieceRenderingScaleOverrides: [ChessPieceSet: CGFloat],
        compare: @escaping @MainActor (RatingComparisonPosition, DemoEngineKind, [Int], Int) async throws -> RatingComparisonResult
    ) {
        _selection = State(initialValue: Selection(engine: initialEngine == .otter ? .otter : .maia))
        self.position = position
        self.compare = compare
        let preview = ChessBoardModel(
            fen: position.fen,
            perspective: perspective,
            pieceSet: pieceSet,
            pieceRenderingScaleOverrides: pieceRenderingScaleOverrides,
            showsCoordinateLabels: false,
            interactionMode: .readOnly
        )
        boardTheme.apply(to: preview)
        _board = State(initialValue: preview)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    positionSummary
                    ratingControls
                    comparisonContent
                }
                .frame(maxWidth: 520)
                .frame(maxWidth: .infinity)
                .padding(16)
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("Compare Ratings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .accessibilityIdentifier("RatingComparison.done")
                }
            }
        }
        .task(id: selection) { [selection] in
            await loadComparison(for: selection)
        }
    }

    private var positionSummary: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 14) {
                boardPreview
                positionDetails
            }
            VStack(alignment: .leading, spacing: 12) {
                positionDetails
                boardPreview
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color.accentColor.opacity(0.10), in: RoundedRectangle(cornerRadius: 16))
    }

    private var boardPreview: some View {
        ChessBoardView(model: board)
            .frame(width: 88, height: 88)
            .clipShape(.rect(cornerRadius: 6))
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private var positionDetails: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(positionDescription)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
            Text(position.sideToMove == .white ? "White to move" : "Black to move")
                .font(.headline)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("RatingComparison.position")
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var positionDescription: String {
        let context = position.isBrowsingHistory ? "History" : "Live snapshot"
        if let lastMove = position.lastMoveSAN {
            return "\(context) · after \(lastMove)"
        }
        return position.ply == 0 ? "\(context) · starting position" : context
    }

    private var ratingControls: some View {
        card {
            Picker("Prediction model", selection: engineSelection) {
                Text("Maia").tag(DemoEngineKind.maia)
                Text("Otter").tag(DemoEngineKind.otter)
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("RatingComparison.engine")

            Text(position.sideToMove == .white ? "White ratings" : "Black ratings")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)

            if selection.engine == .otter {
                Text("Each rating represents a 100-point band. Otter uses a simulated 10-minute game with half the time left.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: 8) { moverRatings }
            } else {
                HStack(spacing: 8) { moverRatings }
            }

            Divider()

            ViewThatFits(in: .horizontal) {
                HStack {
                    opponentLabel
                    Spacer(minLength: 8)
                    opponentMenu
                }
                VStack(alignment: .leading, spacing: 8) {
                    opponentLabel
                    opponentMenu
                }
            }
        }
    }

    private var moverRatings: some View {
        ForEach(selection.ratings.indices, id: \.self) { index in
            ratingMenu(
                value: selection.ratings[index],
                label: "Comparison rating \(index + 1)",
                identifier: "RatingComparison.rating.\(index)",
                unavailableRatings: selection.ratings.filter { $0 != selection.ratings[index] }
            ) { rating in
                selection.ratings[index] = rating
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var opponentLabel: some View {
        Text("Opponent rating")
            .font(.subheadline)
            .fixedSize(horizontal: true, vertical: false)
            .accessibilityHidden(true)
    }

    private var opponentMenu: some View {
        ratingMenu(
            value: selection.opponentRating,
            label: "Opponent rating",
            identifier: "RatingComparison.opponentRating"
        ) { rating in
            selection.opponentRating = rating
        }
    }

    private func ratingMenu(
        value: Int,
        label: String,
        identifier: String,
        unavailableRatings: [Int] = [],
        select: @escaping (Int) -> Void
    ) -> some View {
        Menu {
            ForEach(availableRatings, id: \.self) { rating in
                Button {
                    select(rating)
                } label: {
                    if rating == value {
                        Label(ratingLabel(rating, full: true), systemImage: "checkmark")
                    } else {
                        Text(ratingLabel(rating, full: true))
                    }
                }
                .disabled(unavailableRatings.contains(rating))
            }
        } label: {
            HStack(spacing: 6) {
                Text(ratingLabel(value))
                    .fontWeight(.semibold)
                    .monospacedDigit()
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption2.weight(.semibold))
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .padding(.horizontal, 8)
            .background(Color.accentColor.opacity(0.10), in: RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(label)
        .accessibilityValue(ratingLabel(value, full: true))
        .accessibilityIdentifier(identifier)
    }

    private var comparisonContent: some View {
        card {
            Text("Move likelihood")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("RatingComparison.results")
            Text("How often \(selection.engine.displayName) expects players at each rating to choose these moves.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if let response, response.selection == selection {
                switch response.outcome {
                case .result(let result):
                    if result.isTerminal {
                        Label("This position is game over.", systemImage: "flag.checkered")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    } else {
                        resultTable(result)
                    }
                case .failed:
                    Text("\(selection.engine.displayName) couldn’t compare this position.")
                        .font(.subheadline)
                    Button("Try Again") { selection.retryCount += 1 }
                        .buttonStyle(.bordered)
                }
            } else {
                ProgressView("Comparing ratings…")
                    .padding(.vertical, 10)
            }
        }
    }

    private func resultTable(_ result: RatingComparisonResult) -> some View {
        VStack(spacing: 8) {
            if !dynamicTypeSize.isAccessibilitySize {
                HStack(spacing: 8) {
                    Text("Move")
                        .frame(width: Self.moveColumnWidth, alignment: .leading)
                    ForEach(selection.ratings, id: \.self) { rating in
                        Text(ratingLabel(rating))
                            .monospacedDigit()
                            .frame(maxWidth: .infinity)
                    }
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            }

            ForEach(result.rows) { row in
                Divider()
                moveRow(title: row.san, wasPlayed: row.wasPlayed, probabilities: row.probabilities)
                    .accessibilityIdentifier("RatingComparison.move.\(row.san)")
            }

            if let other = result.otherMoveProbabilities {
                Divider()
                moveRow(title: "Other moves", wasPlayed: false, probabilities: other)
            }
        }
        .padding(.top, 4)
    }

    private func moveRow(title: String, wasPlayed: Bool, probabilities: [Double]) -> some View {
        let ratingsAndProbabilities = Array(zip(selection.ratings, probabilities))
        return Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 6) {
                    moveTitle(title, wasPlayed: wasPlayed)
                    ForEach(ratingsAndProbabilities, id: \.0) { rating, probability in
                        LabeledContent(ratingLabel(rating, full: true), value: formattedProbability(probability))
                            .font(.subheadline)
                    }
                }
            } else {
                HStack(alignment: .center, spacing: 8) {
                    moveTitle(title, wasPlayed: wasPlayed)
                        .frame(width: Self.moveColumnWidth, alignment: .leading)
                    ForEach(ratingsAndProbabilities, id: \.0) { _, probability in
                        probabilityCell(probability)
                    }
                }
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(wasPlayed ? "\(title), played" : title)
        .accessibilityValue(ratingsAndProbabilities.map { rating, probability in
            "\(ratingLabel(rating, full: true)), \(formattedProbability(probability))"
        }.joined(separator: "; "))
    }

    private func moveTitle(_ title: String, wasPlayed: Bool) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.subheadline.weight(.semibold))
            if wasPlayed {
                Text("Played")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Color.accentColor)
            }
        }
    }

    private func probabilityCell(_ probability: Double) -> some View {
        VStack(spacing: 4) {
            Text(formattedProbability(probability))
                .font(.subheadline.monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            GeometryReader { geometry in
                Capsule()
                    .fill(Color.accentColor.opacity(0.14))
                    .overlay(alignment: .leading) {
                        Capsule()
                            .fill(Color.accentColor)
                            .frame(width: geometry.size.width * min(max(probability, 0), 1))
                    }
            }
            .frame(height: 4)
        }
        .frame(maxWidth: .infinity)
    }

    private func formattedProbability(_ probability: Double) -> String {
        let percentStyle = FloatingPointFormatStyle<Double>.Percent.percent.precision(.fractionLength(1))
        if probability > 0, probability < 0.001 {
            return "<\(0.001.formatted(percentStyle))"
        }
        return probability.formatted(percentStyle)
    }

    private func card<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10, content: content)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }

    private func loadComparison(for request: Selection) async {
        do {
            let result = try await compare(position, request.engine, request.ratings, request.opponentRating)
            try Task.checkCancellation()
            response = (request, .result(result))
        } catch is CancellationError {
            // Leaving the sheet or choosing another rating invalidates this request.
        } catch {
            guard !Task.isCancelled else { return }
            response = (request, .failed)
        }
    }
}
