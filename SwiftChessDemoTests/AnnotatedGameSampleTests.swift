// SPDX-License-Identifier: MIT

import ChessCore
@testable import SwiftChessDemo
import XCTest

@MainActor
final class AnnotatedGameSampleTests: XCTestCase {
    func testBundledStudyContainsThreeRepliesAndANestedKnightVariation() throws {
        let study = try AnnotatedGameSampleView.sample.get()
        XCTAssertEqual(study.mainline.moveRecords.map(\.san), ["e4", "e5", "Nf3", "Nc6", "Bc4", "Bc5"])

        let opening = try XCTUnwrap(study.root.childIDs.first.flatMap(study.node(at:)))
        let replies = opening.childIDs.compactMap(study.node(at:))
        XCTAssertEqual(replies.compactMap { $0.moveRecord?.san }, ["e5", "c5", "e6"])

        let sicilian = try XCTUnwrap(replies.first { $0.moveRecord?.san == "c5" })
        let knightMoves = sicilian.childIDs.compactMap(study.node(at:))
        XCTAssertEqual(knightMoves.compactMap { $0.moveRecord?.san }, ["Nf3", "Nc3"])
        let nested = try XCTUnwrap(knightMoves.first { $0.moveRecord?.san == "Nc3" })
        XCTAssertEqual(study.path(to: nested.id), [study.rootID, opening.id, sicilian.id, nested.id])
        XCTAssertEqual(try study.game(at: nested.id).moveHistory.map(\.description), ["e2e4", "c7c5", "b1c3"])
        XCTAssertEqual(nested.nags.map(\.rawValue), [5])
        XCTAssertEqual(nested.moveRecord?.annotations.elapsedMoveTime?.milliseconds, 3_000)
    }

    func testBundledAnnotationsBelongToTheirOwnPositions() throws {
        let study = try AnnotatedGameSampleView.sample.get()
        let records = study.mainline.moveRecords
        let e5 = try XCTUnwrap(records.first { $0.san == "e5" }).annotations
        XCTAssertEqual(e5.evaluation?.score, .centipawns(20))
        XCTAssertEqual(e5.evaluation?.depth, 12)
        XCTAssertEqual(e5.clock?.milliseconds, 298_000)
        XCTAssertEqual(e5.arrows, [.init(from: Square(coordinate: "e5"), to: Square(coordinate: "d4"), color: .green)])

        let c5 = try XCTUnwrap(study.nodes.compactMap(\.moveRecord).first { $0.san == "c5" }).annotations
        XCTAssertEqual(c5.evaluation?.score, .centipawns(35))
        XCTAssertEqual(c5.evaluation?.depth, 14)
        XCTAssertEqual(c5.squares, [.init(square: Square(coordinate: "d4"), color: .yellow)])

        let nf3 = try XCTUnwrap(records.first { $0.san == "Nf3" }).annotations
        XCTAssertEqual(nf3.prose, "White develops with an attack on e5.")
        XCTAssertNil(nf3.evaluation)
        XCTAssertNil(nf3.clock)
        XCTAssertTrue(nf3.arrows.isEmpty)
        XCTAssertTrue(nf3.squares.isEmpty)
    }
}
