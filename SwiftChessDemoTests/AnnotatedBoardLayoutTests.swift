// SPDX-License-Identifier: MIT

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
            let view = UIHostingConfiguration {
                ChessAnnotatedGameView(game: study)
                    .environment(\.dynamicTypeSize, .large)
                    .frame(width: size.width, height: size.height)
                    .ignoresSafeArea()
            }
            .margins(.all, 0)
            .makeContentView()
            view.frame = CGRect(origin: .zero, size: size)
            // Mount beside the app's hosting view in its existing window. This
            // exercises SwiftUI appearance without changing the focused scene.
            window.insertSubview(view, at: 0)
            defer { view.removeFromSuperview() }

            // Wait for the browser to appear and the board to lay out, rather
            // than measuring the outer frame of a potentially empty ScrollView.
            let deadline = ContinuousClock.now + .seconds(5)
            var painted: CGRect?
            repeat {
                view.layoutIfNeeded()
                painted = try greenSquareBounds(in: view)
                if painted == nil { try await Task.sleep(for: .milliseconds(50)) }
            } while painted == nil && ContinuousClock.now < deadline

            let board = try XCTUnwrap(painted, "No checkerboard rendered at width \(width)")
            XCTAssertGreaterThan(board.width, width == 390 ? 300 : 400)
            XCTAssertEqual(board.width, board.height, accuracy: 12)
            if width == 900 {
                XCTAssertLessThan(board.maxX, 600, "The wide layout should leave room beside the board")
            }
        }
    }

    /// Measure the extent of the Classic Green squares in a small RGBA copy of
    /// the rendered hierarchy. Sampling every four points tolerates fractional
    /// layout and avoids tying the test to piece artwork or exact color bytes.
    private func greenSquareBounds(in view: UIView) throws -> CGRect? {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(bounds: view.bounds, format: format).image { _ in
            view.drawHierarchy(in: view.bounds, afterScreenUpdates: true)
        }
        let width = Int(view.bounds.width) / 4
        let height = Int(view.bounds.height) / 4
        let bitmap = try XCTUnwrap(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
        ))
        bitmap.draw(try XCTUnwrap(image.cgImage), in: CGRect(x: 0, y: 0, width: width, height: height))
        let pixels = try XCTUnwrap(bitmap.data).assumingMemoryBound(to: UInt8.self)
        var extent = CGRect.null
        for y in 0..<height {
            for x in 0..<width {
                let index = (y * width + x) * 4
                let green = Int(pixels[index + 1])
                if green > Int(pixels[index]) + 25 && green > Int(pixels[index + 2]) + 25 {
                    extent = extent.union(CGRect(x: x * 4, y: y * 4, width: 4, height: 4))
                }
            }
        }
        return extent.isNull ? nil : extent
    }
}
