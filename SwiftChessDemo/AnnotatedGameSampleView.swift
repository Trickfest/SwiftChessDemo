// SPDX-License-Identifier: MIT

import ChessCore
import ChessUI
import SwiftUI

/// A PGN bundled with this app supplies the entire study, including its scores.
struct AnnotatedGameSampleView: View {
    @State private var pieceSet = DemoPieceSet.builtIn(.sashiteMerida)

    static let sample = Result {
        guard let url = Bundle.main.url(forResource: "FirstReplies", withExtension: "pgn") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try PGNSerializer().annotatedGame(from: String(contentsOf: url, encoding: .utf8))
    }

    static func study(_ game: AnnotatedPGNGame, pieces: DemoPieceSet) -> some View {
        ChessAnnotatedGameView(game: game, pieceSet: pieces.preset, keyboardShortcutsEnabled: true)
            .chessPieceArtwork(pieces.artwork())
    }

    var body: some View {
        Group {
            switch Self.sample {
            case .success(let game):
                Self.study(game, pieces: pieceSet)
            case .failure(let error):
                ContentUnavailableView("Couldn’t open the study", systemImage: "doc.text",
                                       description: Text(error.localizedDescription))
            }
        }
        .navigationTitle("First replies to 1.e4")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu("Pieces", systemImage: "square.grid.3x3") {
                    Picker("Pieces", selection: $pieceSet) {
                        ForEach(DemoPieceSet.studyChoices, id: \.self) { choice in
                            Text(choice.displayName).tag(choice)
                        }
                    }
                }
                .accessibilityIdentifier("Study.pieceSetPicker")
                .accessibilityValue(pieceSet.displayName)
            }
        }
    }
}
