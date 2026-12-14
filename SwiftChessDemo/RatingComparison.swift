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
import Foundation
import MaiaEmbedded
import OtterEmbedded

/// The selected timeline position, captured when the comparison opens.
struct RatingComparisonPosition {
    let fen: String
    let initialFEN: String
    let moves: [String]
    let ply: Int
    let isBrowsingHistory: Bool
    let sideToMove: PieceColor
    let lastMoveSAN: String?
    let playedMoveUCI: String?

    func compare(
        using provider: MaiaMoveProvider, ratings: [Int], opponentRating: Int
    ) async throws -> RatingComparisonResult {
        let request = MaiaRequest(initialFEN: initialFEN, moves: moves, useHistory: true)
        let pairs = ratings.map { MaiaRatingPair(selfRating: $0, opponentRating: opponentRating) }
        let predictions = try await provider.compare(request, ratings: pairs)
        try Task.checkCancellation()

        guard let first = predictions.first else { throw RatingComparisonError.unavailable }
        if first.terminal { return .terminal }
        return try makeTable(predictions.map {
            Column(rankedMoves: $0.rankedMoves, probabilities: $0.probabilities)
        })
    }

    func compare(
        using provider: OtterMoveProvider, ratings: [Int], opponentRating: Int
    ) async throws -> RatingComparisonResult {
        var columns: [Column] = []
        for rating in ratings {
            try Task.checkCancellation()
            let request = OtterRequest(
                initialFEN: initialFEN, moves: moves,
                activeRating: OtterRating(elo: rating), opponentRating: OtterRating(elo: opponentRating)
            )
            do {
                let prediction = try await provider.compare(request)
                columns.append(Column(
                    rankedMoves: prediction.moves.map(\.uci),
                    probabilities: Dictionary(uniqueKeysWithValues: prediction.moves.map { ($0.uci, $0.probability) })
                ))
            } catch OtterError.gameOver {
                return .terminal
            }
        }
        try Task.checkCancellation()
        return try makeTable(columns)
    }

    private struct Column {
        let rankedMoves: [String]
        let probabilities: [String: Double]
    }

    private func makeTable(_ predictions: [Column]) throws -> RatingComparisonResult {
        guard let first = predictions.first else { throw RatingComparisonError.unavailable }

        // Take the leading candidates from every rating so a move that is common
        // at only one level still earns a row. Keep the recorded move visible.
        var featured = Set(predictions.flatMap { $0.rankedMoves.prefix(3) })
        if let playedMoveUCI, first.probabilities[playedMoveUCI] != nil {
            featured.insert(playedMoveUCI)
        }
        let game = Game(position: try FENSerializer().validatedPosition(from: fen))
        let serializer = SANSerializer()
        let rows = try featured.map { coordinate in
            let move = try Move(string: coordinate)
            return RatingComparisonResult.Row(
                id: coordinate,
                san: serializer.san(for: move, in: game),
                probabilities: predictions.map { $0.probabilities[coordinate, default: 0] },
                wasPlayed: coordinate == playedMoveUCI
            )
        }.sorted { lhs, rhs in
            if lhs.wasPlayed != rhs.wasPlayed { return lhs.wasPlayed }
            let lhsPeak = lhs.probabilities.max() ?? 0
            let rhsPeak = rhs.probabilities.max() ?? 0
            return lhsPeak == rhsPeak ? lhs.id < rhs.id : lhsPeak > rhsPeak
        }
        let otherMoves = first.rankedMoves.filter { !featured.contains($0) }
        let otherProbabilities = otherMoves.isEmpty ? nil : predictions.map { prediction in
            otherMoves.reduce(0) { $0 + prediction.probabilities[$1, default: 0] }
        }
        return RatingComparisonResult(rows: rows, isTerminal: false, otherMoveProbabilities: otherProbabilities)
    }
}

struct RatingComparisonResult {
    static let terminal = Self(rows: [], isTerminal: true, otherMoveProbabilities: nil)

    struct Row: Identifiable {
        let id: String
        let san: String
        let probabilities: [Double]
        let wasPlayed: Bool
    }

    let rows: [Row]
    let isTerminal: Bool
    let otherMoveProbabilities: [Double]?
}

enum RatingComparisonError: LocalizedError {
    case unavailable

    var errorDescription: String? { "Rating comparison is unavailable for this game." }
}
