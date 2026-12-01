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

/// Compares raw move probabilities for the board shown when this sheet opened.
struct MaiaComparisonView: View {
    private struct Selection: Equatable {
        var ratings = [1200, 1600, 2000]
        var opponentRating = 1600
        var retryCount = 0
    }

    private enum Outcome {
        case result(MaiaComparisonResult)
        case failed
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var selection = Selection()
    @State private var response: (selection: Selection, outcome: Outcome)?
    @State private var board: ChessBoardModel

    private let position: MaiaComparisonPosition
    private let compare: @MainActor (MaiaComparisonPosition, [Int], Int) async throws -> MaiaComparisonResult
    private static let availableRatings = Array(stride(from: 600, through: 2600, by: 100))
    private static let moveColumnWidth: CGFloat = 72

    init(
        position: MaiaComparisonPosition,
        perspective: PieceColor,
        boardTheme: ChessBoardTheme,
        pieceSet: ChessPieceSet,
        compare: @escaping @MainActor (MaiaComparisonPosition, [Int], Int) async throws -> MaiaComparisonResult
    ) {
        self.position = position
        self.compare = compare
        _board = State(initialValue: ChessBoardModel(
            fen: position.fen,
            perspective: perspective,
            boardTheme: boardTheme,
            pieceSet: pieceSet,
            showsCoordinateLabels: false,
            interactionMode: .readOnly
        ))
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
            .navigationTitle("Compare Maia Ratings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .accessibilityIdentifier("MaiaComparison.done")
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
        .accessibilityIdentifier("MaiaComparison.position")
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
            Text(position.sideToMove == .white ? "White ratings" : "Black ratings")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)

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
                identifier: "MaiaComparison.rating.\(index)",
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
            identifier: "MaiaComparison.opponentRating"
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
            ForEach(Self.availableRatings, id: \.self) { rating in
                Button {
                    select(rating)
                } label: {
                    if rating == value {
                        Label(String(rating), systemImage: "checkmark")
                    } else {
                        Text(String(rating))
                    }
                }
                .disabled(unavailableRatings.contains(rating))
            }
        } label: {
            HStack(spacing: 6) {
                Text(String(value))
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
        .accessibilityValue(String(value))
        .accessibilityIdentifier(identifier)
    }

    private var comparisonContent: some View {
        card {
            Text("Move likelihood")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("MaiaComparison.results")
            Text("How often Maia expects players at each rating to choose these moves.")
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
                    Text("Maia couldn’t compare this position.")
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

    private func resultTable(_ result: MaiaComparisonResult) -> some View {
        VStack(spacing: 8) {
            if !dynamicTypeSize.isAccessibilitySize {
                HStack(spacing: 8) {
                    Text("Move")
                        .frame(width: Self.moveColumnWidth, alignment: .leading)
                    ForEach(selection.ratings, id: \.self) { rating in
                        Text(String(rating))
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
                    .accessibilityIdentifier("MaiaComparison.move.\(row.san)")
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
                        LabeledContent(String(rating), value: formattedProbability(probability))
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
            "\(rating), \(formattedProbability(probability))"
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
            let result = try await compare(position, request.ratings, request.opponentRating)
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
