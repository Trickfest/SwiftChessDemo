// SPDX-License-Identifier: MIT

import ChessUI
import SwiftUI
@testable import SwiftChessDemo
import XCTest

@MainActor
final class DemoPieceArtworkTests: XCTestCase {
    func testPresetAndCustomChoicesAreDistinct() {
        XCTAssertEqual(DemoPieceSet.gameChoices,
                       ChessPieceSet.availableSets.map(DemoPieceSet.builtIn) + [.prism, .customKnights])
        XCTAssertEqual(DemoPieceSet.studyChoices, [
            .builtIn(.sashiteMerida), .builtIn(.classicStaunton), .prism, .customKnights
        ])
        XCTAssertEqual(DemoPieceSet.gameChoices.filter { $0.displayName == "Classic Staunton" },
                       [.builtIn(.classicStaunton)])
        for preset in ChessPieceSet.availableSets {
            let choice = DemoPieceSet.builtIn(preset)
            XCTAssertEqual(choice.preset, preset)
            XCTAssertEqual(choice.defaultScale, preset.renderingScale)
            XCTAssertNil(choice.artwork())
        }
    }

    func testPrismAssetsAreBundledAndDistinct() throws {
        var assets = Set<Data>()
        for side in ["White", "Black"] {
            for kind in ["King", "Queen", "Rook", "Bishop", "Knight", "Pawn"] {
                let name = "prism\(side)\(kind)"
                let image = try XCTUnwrap(UIImage(named: name), name)
                XCTAssertEqual(image.size.width, image.size.height)
                XCTAssertGreaterThan(image.size.width, 0)
                assets.insert(try XCTUnwrap(image.pngData()))
            }
        }
        XCTAssertEqual(assets.count, 12)
    }

    func testCustomSetReplacesAllPiecesAndPartialSetChangesOnlyKnights() throws {
        let preset = try tiles(for: .builtIn(.sashiteMerida))
        let staunton = try tiles(for: .builtIn(.classicStaunton))
        let all = try tiles(for: .prism)
        let knights = try tiles(for: .customKnights)
        let sameSize = try tiles(for: .prism, scale: DemoPieceSet.customKnights.defaultScale)
        let occupied = Array(0..<16) + Array(48..<64)
        let knightSquares = [1, 6, 57, 62]
        XCTAssertEqual(preset.indices.filter { preset[$0] != staunton[$0] }, occupied)
        XCTAssertEqual(staunton.indices.filter { staunton[$0] != all[$0] }, occupied)
        XCTAssertEqual(preset.indices.filter { preset[$0] != all[$0] }, occupied)
        XCTAssertEqual(preset.indices.filter { preset[$0] != knights[$0] }, knightSquares)
        for index in knightSquares {
            XCTAssertEqual(knights[index], sameSize[index])
        }
    }

    /// Render through the public modifier, including the compiled app catalog.
    /// Comparing cells avoids fixed reference images tied to a simulator OS.
    private func tiles(for choice: DemoPieceSet, scale: CGFloat? = nil) throws -> [Data] {
        let side = 320
        let model = ChessBoardModel(fen: initialFEN, boardTheme: .classicGreen, pieceSet: choice.preset)
        model.size = CGFloat(side)
        let view = ChessBoardView(model: model)
            .chessPieceArtwork(choice.artwork(renderingScale: scale))
            .frame(width: model.size, height: model.size)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        let image = try XCTUnwrap(renderer.cgImage)
        if scale == nil {
            let attachment = XCTAttachment(image: UIImage(cgImage: image))
            attachment.name = choice.displayName
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        let tile = image.width / 8
        return try (0..<64).map { index in
            let rect = CGRect(x: (index % 8) * tile, y: (index / 8) * tile, width: tile, height: tile)
            let cell = try XCTUnwrap(image.cropping(to: rect))
            // A CGImage crop may still share its parent's entire backing store.
            let context = try XCTUnwrap(CGContext(data: nil, width: tile, height: tile,
                bitsPerComponent: 8, bytesPerRow: tile * 4, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(cell, in: CGRect(origin: .zero, size: rect.size))
            return Data(bytes: try XCTUnwrap(context.data), count: tile * tile * 4)
        }
    }
}
