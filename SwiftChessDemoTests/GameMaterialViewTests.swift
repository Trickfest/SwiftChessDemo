// SPDX-License-Identifier: MIT

import ChessCore
import ChessUI
import SwiftUI
@testable import SwiftChessDemo
import XCTest

@MainActor
final class GameMaterialViewTests: XCTestCase {
    func testCapturedIconsFollowTheSelectedSetAndKeepTheirSize() throws {
        // 4.Bxc6 dxc6 5.Nxe5 leaves a knight and pawn on one row and a bishop on the other.
        let moves = ["e2e4", "e7e5", "g1f3", "b8c6", "f1b5", "a7a6", "b5c6", "d7c6", "f3e5"]
        let line = try GameTimeline(moves: moves.map(Move.init(string:)))
        let material = GameMaterial(timeline: line, displayedGame: try line.game(atPly: line.moveCount))
        XCTAssertEqual(material.captures(by: .white).map(\.piece.kind), [.pawn, .knight])
        XCTAssertEqual(material.captures(by: .black).map(\.piece.kind), [.bishop])
        let merida = try render(material, set: .builtIn(.sashiteMerida))
        let classic = try render(material, set: .builtIn(.classicStaunton))
        let knights = try render(material, set: .customKnights)
        let prism = try render(material, set: .prism)
        let resized = try render(material, set: .prism, scale: 0.50)
        XCTAssertNotEqual(merida.pngData(), classic.pngData())
        XCTAssertNotEqual(merida.pngData(), knights.pngData())
        XCTAssertNotEqual(knights.pngData(), prism.pngData())
        XCTAssertEqual(prism.pngData(), resized.pngData())
        XCTAssertLessThanOrEqual(prism.size.height, 60)
        let black = try render(material, set: .builtIn(.sashiteMerida), bottom: .black, colorScheme: .dark)
        XCTAssertEqual(black.size, merida.size)
        _ = try render(material, set: .builtIn(.classicStaunton), width: 288,
                       opponent: nil, colorScheme: .dark, typeSize: .accessibility5)
    }

    func testFullCaptureRowsFitPhoneTabletAndAccessibilityWidths() throws {
        // Exercise the maximum fifteen captures on both sides without a long replay.
        let kings = try FENSerializer().position(from: "4k3/8/8/8/8/8/8/4K3 w - - 0 1")
        let full = GameMaterial(timeline: try GameTimeline(), displayedGame: Game(position: kings))
        XCTAssertEqual(full.captures(by: .white).map(\.count), [8, 2, 2, 2, 1])
        let phone = try render(full, set: .prism, width: 288, colorScheme: .dark)
        let tablet = try render(full, set: .builtIn(.classicStaunton), width: 640, opponent: nil)
        let large = try render(full, set: .customKnights, width: 340, typeSize: .accessibility3)
        XCTAssertLessThanOrEqual(tablet.size.height, phone.size.height)
        XCTAssertGreaterThan(large.size.height, tablet.size.height)
    }

    private func render(
        _ material: GameMaterial, set: DemoPieceSet, scale: CGFloat? = nil,
        width: CGFloat = 340, bottom: PieceColor = .white, opponent: DemoEngineKind? = .stockfish,
        colorScheme: ColorScheme = .light, typeSize: DynamicTypeSize = .large
    ) throws -> UIImage {
        let view = GameMaterialView(material: material, bottomColor: bottom, opponent: opponent, pieceSet: set.preset)
            .chessPieceArtwork(set.artwork(renderingScale: scale))
            .background(colorScheme == .dark ? Color.black : Color.white)
            .environment(\.colorScheme, colorScheme)
            .environment(\.dynamicTypeSize, typeSize)
        let renderer = ImageRenderer(content: view)
        renderer.proposedSize = ProposedViewSize(width: width, height: nil)
        renderer.scale = 2
        let image = try XCTUnwrap(renderer.uiImage)
        XCTAssertEqual(image.size.width, width, accuracy: 1)
        if scale == nil {
            let attachment = XCTAttachment(image: image)
            attachment.name = "Material \(set.displayName) \(Int(width)) \(typeSize) \(colorScheme)"
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        return image
    }
}
