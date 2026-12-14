//
// SwiftChessDemo provides an iOS SwiftUI chess demo built with SwiftChessTools and embedded engines.
//
// See THIRD_PARTY.md for dependency attribution and license details.
//
// Licensed under the MIT License.
// You may obtain a copy of the License in the LICENSE file
// See the LICENSE file for more information.
//

import SwiftUI
import XCTest
@testable import SwiftChessDemo

/// Exercise the expanded controls without launching or driving an XCUI session.
@MainActor
final class OtterLayoutTests: XCTestCase {
    func testSettingsFitCompactAndRegularColumns() async throws {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let window = try XCTUnwrap(scenes.compactMap(\.keyWindow).first)
        for (width, size) in [(320, DynamicTypeSize.large), (360, .large), (320, .accessibility2)] {
            let view = UIHostingConfiguration {
                OtterSettingsView(settings: .constant(.init()), isExpanded: true)
                    .environment(\.dynamicTypeSize, size)
                    .padding(12)
                    .fixedSize(horizontal: false, vertical: true)
                    .background(Color(uiColor: .systemBackground))
                    .ignoresSafeArea()
            }.margins(.all, 0).makeContentView()
            window.insertSubview(view, at: 0)
            defer { view.removeFromSuperview() }
            let bounds = CGSize(width: width, height: 0)
            let fitted = view.systemLayoutSizeFitting(
                bounds, withHorizontalFittingPriority: .required, verticalFittingPriority: .fittingSizeLevel
            )
            XCTAssertLessThanOrEqual(fitted.width, CGFloat(width) + 1)
            XCTAssertGreaterThan(fitted.height, 300)
            view.frame = CGRect(origin: .zero, size: fitted)
            view.layoutIfNeeded()
            try await Task.sleep(for: .milliseconds(100))
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            let image = UIGraphicsImageRenderer(bounds: view.bounds, format: format).image { _ in
                view.drawHierarchy(in: view.bounds, afterScreenUpdates: true)
            }
            let attachment = XCTAttachment(image: image)
            attachment.name = "Otter \(width) \(size)"
            attachment.lifetime = .keepAlways
            add(attachment)
        }
    }
}
