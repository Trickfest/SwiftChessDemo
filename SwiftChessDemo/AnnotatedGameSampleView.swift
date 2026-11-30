// SPDX-License-Identifier: MIT

import ChessCore
import ChessUI
import SwiftUI

/// A PGN bundled with this app supplies the entire study, including its scores.
struct AnnotatedGameSampleView: View {
    static let sample = Result {
        guard let url = Bundle.main.url(forResource: "FirstReplies", withExtension: "pgn") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try PGNSerializer().annotatedGame(from: String(contentsOf: url, encoding: .utf8))
    }

    var body: some View {
        Group {
            switch Self.sample {
            case .success(let game):
                ChessAnnotatedGameView(game: game, keyboardShortcutsEnabled: true)
            case .failure(let error):
                ContentUnavailableView("Couldn’t open the study", systemImage: "doc.text",
                                       description: Text(error.localizedDescription))
            }
        }
        .navigationTitle("First replies to 1.e4")
        .navigationBarTitleDisplayMode(.inline)
    }
}
