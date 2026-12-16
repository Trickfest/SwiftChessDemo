// SPDX-License-Identifier: MIT

import ChessCore
@testable import SwiftChessDemo
import XCTest

@MainActor
final class GameMaterialTests: XCTestCase {
    func testRecaptureRestoresBalanceButKeepsBothPawns() throws {
        let line = try timeline(["e2e4", "d7d5", "e4d5", "d8d5"])
        let start = try material(line, at: 0)
        XCTAssertEqual(start.score(for: .white), "Even")
        XCTAssertEqual(start.captures(by: .white), [])
        XCTAssertEqual(start.captures(by: .black), [])

        let ahead = try material(line, at: 3)
        XCTAssertEqual(ahead.score(for: .white), "+1")
        XCTAssertEqual(ahead.score(for: .black), "−1")
        XCTAssertEqual(ahead.score(for: nil), "White +1")
        XCTAssertEqual(ahead.spokenScore(for: .black), "You are behind by 1 point")
        XCTAssertEqual(ahead.captures(by: .white), [.init(piece: Piece(kind: .pawn, color: .black), count: 1)])
        XCTAssertEqual(ahead.captures(by: .black), [])

        let even = try material(line, at: 4)
        XCTAssertEqual(even.score(for: nil), "Even")
        XCTAssertEqual(even.captures(by: .white), ahead.captures(by: .white))
        XCTAssertEqual(even.captures(by: .black), [.init(piece: Piece(kind: .pawn, color: .white), count: 1)])
    }

    func testCustomRootScoresWhatIsOnTheBoardWithoutInventingCaptures() throws {
        let line = try timeline([], fen: "4k3/8/8/8/8/8/QRBN1P2/4K3 b - - 0 37")
        let root = try material(line, at: 0)
        XCTAssertEqual(root.whiteAdvantage, 9 + 5 + 3 + 3 + 1)
        XCTAssertEqual(root.captures(by: .white), [])
        XCTAssertEqual(root.captures(by: .black), [])
    }

    func testEnPassantAndRepeatedCapturesOfTheSameKind() throws {
        let line = try timeline(["e2e4", "a7a6", "e4e5", "d7d5", "e5d6", "a6a5", "d6c7"])
        let enPassant = try material(line, at: 5)
        XCTAssertEqual(enPassant.whiteAdvantage, 1)
        XCTAssertEqual(enPassant.captures(by: .white), [.init(piece: Piece(kind: .pawn, color: .black), count: 1)])
        let second = try material(line, at: 7)
        XCTAssertEqual(second.whiteAdvantage, 2)
        XCTAssertEqual(second.captures(by: .white), [.init(piece: Piece(kind: .pawn, color: .black), count: 2)])
    }

    func testBlackPromotionAddsEightPointsWithoutAPawnCapture() throws {
        let line = try timeline(["a2a1q"], fen: "7k/8/8/8/8/8/p7/7K b - - 0 38")
        let root = try material(line, at: 0)
        XCTAssertEqual(root.score(for: .black), "+1")
        XCTAssertEqual(root.captures(by: .white), [])
        let promoted = try material(line, at: 1)
        XCTAssertEqual(promoted.score(for: nil), "Black +9")
        XCTAssertEqual(promoted.spokenScore(for: nil), "Black leads by 9 points")
        XCTAssertEqual(promoted.whiteAdvantage - root.whiteAdvantage, -8)
        XCTAssertEqual(promoted.captures(by: .white), [])
        XCTAssertEqual(promoted.captures(by: .black), [])
    }

    func testCaptureUnderpromotionAndCaptureOfPromotedPiece() throws {
        let line = try timeline(["a7b8n", "c8b8"], fen: "1rk5/P7/8/8/8/8/8/4K3 w - - 0 1")
        let promoted = try material(line, at: 1)
        XCTAssertEqual(promoted.score(for: .white), "+3")
        XCTAssertEqual(promoted.captures(by: .white), [.init(piece: Piece(kind: .rook, color: .black), count: 1)])
        XCTAssertEqual(promoted.captures(by: .black), [])
        let taken = try material(line, at: 2)
        XCTAssertEqual(taken.score(for: .white), "Even")
        XCTAssertEqual(taken.captures(by: .black), [.init(piece: Piece(kind: .knight, color: .white), count: 1)])
        XCTAssertEqual(taken.captures(by: .white), promoted.captures(by: .white))
        let before = try material(line, at: 0)
        XCTAssertEqual(before.whiteAdvantage, -4)
        XCTAssertEqual(before.captures(by: .black), [])
    }

    private func timeline(_ moves: [String], fen: String? = nil) throws -> GameTimeline {
        let root = try fen.map { try FENSerializer().position(from: $0) } ?? .standard
        return try GameTimeline(initialPosition: root, moves: moves.map(Move.init(string:)))
    }

    private func material(_ line: GameTimeline, at ply: Int) throws -> GameMaterial {
        GameMaterial(timeline: line, displayedGame: try line.game(atPly: ply))
    }
}
