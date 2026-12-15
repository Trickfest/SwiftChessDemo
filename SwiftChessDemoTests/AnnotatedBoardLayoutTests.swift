// SPDX-License-Identifier: MIT

import ChessCore
import ChessUI
import SwiftUI
@testable import SwiftChessDemo
import XCTest

@MainActor
final class AnnotatedBoardLayoutTests: XCTestCase {
    func testStudyRendersASquareBoardInBothLayouts() async throws {
        let study = try AnnotatedGameSampleView.sample.get()
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let window = try XCTUnwrap(scenes.compactMap(\.keyWindow).first)

        for width in [390, 900] {
            let size = CGSize(width: width, height: 720)
            let configuration = { (choice: DemoPieceSet) in
                UIHostingConfiguration {
                    AnnotatedGameSampleView.study(study, pieces: choice)
                        // Scroll-edge blur otherwise reflects the upper pieces into the margin.
                        .scrollEdgeEffectHidden()
                        .environment(\.dynamicTypeSize, .large)
                        .frame(width: size.width, height: size.height)
                        .ignoresSafeArea()
                }
                .margins(.all, 0)
            }
            let view = configuration(.builtIn(.sashiteMerida)).makeContentView()
            view.frame = CGRect(origin: .zero, size: size)
            // Mount beside the app's hosting view in its existing window. This
            // exercises SwiftUI appearance without changing the focused scene.
            window.insertSubview(view, at: 0)
            defer { view.removeFromSuperview() }

            let original = try await renderedBoard(in: view)
            let board = original.bounds
            XCTAssertGreaterThan(board.width, width == 390 ? 300 : 400)
            XCTAssertEqual(board.width, board.height, accuracy: 12)
            if width == 900 {
                XCTAssertLessThan(board.maxX, 600, "The wide layout should leave room beside the board")
            }

            // Exercise the actual study selections. Updating the menu label alone
            // must not pass when the study still displays the previous preset.
            let occupied = Array(0..<16) + Array(48..<64)
            view.configuration = configuration(.builtIn(.classicStaunton))
            let classic = try await renderedBoard(in: view, from: original, changed: occupied)
            view.configuration = configuration(.prism)
            let prism = try await renderedBoard(in: view, from: classic, changed: occupied)
            XCTAssertEqual(prism.changedSquares(from: original), occupied)
            view.configuration = configuration(.customKnights)
            _ = try await renderedBoard(in: view, from: original, changed: [1, 6, 57, 62])
            view.configuration = configuration(.builtIn(.sashiteMerida))
            _ = try await renderedBoard(in: view, from: original, changed: [])
        }
    }

    private struct BoardSample {
        let bounds: CGRect
        let tiles: [[UInt8]]

        func changedSquares(from other: Self) -> [Int] {
            tiles.indices.filter { tile in
                zip(tiles[tile], other.tiles[tile]).contains { abs(Int($0) - Int($1)) > 16 }
            }
        }
    }

    private func renderedBoard(in view: UIView, from original: BoardSample? = nil,
                               changed: [Int] = []) async throws -> BoardSample {
        let deadline = ContinuousClock.now + .seconds(5)
        var actual: [Int] = []
        repeat {
            view.layoutIfNeeded()
            if let sample = try sampleBoard(in: view) {
                guard let original else { return sample }
                actual = sample.changedSquares(from: original)
                if sample.bounds == original.bounds && actual == changed { return sample }
            }
            try await Task.sleep(for: .milliseconds(50))
        } while ContinuousClock.now < deadline
        throw BoardRenderError.unexpectedSquares(width: view.bounds.width, expected: changed, actual: actual)
    }

    private enum BoardRenderError: Error {
        case unexpectedSquares(width: CGFloat, expected: [Int], actual: [Int])
    }

    /// Sample every four points at native image resolution. Downsampling the
    /// whole image first blends the piece edges into nearby square colors.
    private func sampleBoard(in view: UIView) throws -> BoardSample? {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(bounds: view.bounds, format: format).image { _ in
            view.drawHierarchy(in: view.bounds, afterScreenUpdates: true)
        }
        let width = Int(view.bounds.width)
        let height = Int(view.bounds.height)
        let bitmap = try XCTUnwrap(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
        ))
        bitmap.draw(try XCTUnwrap(image.cgImage), in: CGRect(x: 0, y: 0, width: width, height: height))
        let pixels = Data(bytes: try XCTUnwrap(bitmap.data), count: bitmap.bytesPerRow * height)
        var extent = CGRect.null
        for y in stride(from: 0, to: height, by: 4) {
            for x in stride(from: 0, to: width, by: 4) {
                let index = (y * width + x) * 4
                let red = Int(pixels[index])
                let green = Int(pixels[index + 1])
                let blue = Int(pixels[index + 2])
                if green > red + 25 && green > blue + 25 {
                    extent = extent.union(CGRect(x: x, y: y, width: 4, height: 4))
                }
            }
        }
        extent = extent.intersection(view.bounds)
        guard !extent.isEmpty else { return nil }
        // Sample a 7 x 7 grid in the central 60% of each tile, clear of the labels.
        let tileWidth = extent.width / 8
        let tileHeight = extent.height / 8
        let tiles = (0..<64).map { tile in
            let left = extent.minX + CGFloat(tile % 8) * tileWidth
            let top = extent.minY + CGFloat(tile / 8) * tileHeight
            var channels = [UInt8]()
            for row in 2...8 {
                for column in 2...8 {
                    let x = Int(left + tileWidth * CGFloat(column) / 10)
                    let y = Int(top + tileHeight * CGFloat(row) / 10)
                    let index = (y * width + x) * 4
                    channels.append(contentsOf: pixels[index..<(index + 3)])
                }
            }
            return channels
        }
        return BoardSample(bounds: extent, tiles: tiles)
    }
}
