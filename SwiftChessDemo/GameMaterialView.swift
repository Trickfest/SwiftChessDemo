// SPDX-License-Identifier: MIT

import ChessCore
import ChessUI
import SwiftUI

/// Rows follow the board orientation. Each row shows the pieces taken by
/// that player, so the artwork is always the other side's color.
struct GameMaterialView: View {
    @Environment(\.colorScheme) private var colorScheme
    let material: GameMaterial
    let bottomColor: PieceColor
    let opponent: DemoEngineKind?
    let pieceSet: ChessPieceSet

    private var human: PieceColor? { opponent == nil ? nil : bottomColor }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                captures()
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 1) {
                    scoreLabel
                    score
                }
            }
            VStack(alignment: .leading, spacing: 6) {
                ViewThatFits(in: .horizontal) {
                    HStack {
                        scoreLabel
                        Spacer(minLength: 0)
                        score
                    }
                    VStack(alignment: .leading) {
                        scoreLabel
                        score
                    }
                }
                ViewThatFits(in: .horizontal) {
                    captures()
                    captures(stacked: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("Game.material")
    }

    private var scoreLabel: some View {
        Text(human == nil ? "Material" : "Your material")
            .font(.caption)
            .foregroundStyle(.primary.opacity(0.7))
            .accessibilityHidden(true)
    }

    private var score: some View {
        Text(material.score(for: human))
            .font(.headline.monospacedDigit())
            .accessibilityLabel("Material")
            .accessibilityValue(material.spokenScore(for: human))
            .accessibilityIdentifier("Game.materialScore")
            .accessibilitySortPriority(1)
    }

    private func captures(stacked: Bool = false) -> some View {
        Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 2) {
            row(for: bottomColor.opposite, name: opponent?.displayName ?? bottomColor.opposite.displayName, stacked: stacked)
            row(for: bottomColor, name: human == nil ? bottomColor.displayName : "You", stacked: stacked)
        }
    }

    @ViewBuilder
    private func row(for side: PieceColor, name: String, stacked: Bool) -> some View {
        let groups = material.captures(by: side)
        let label = Text(name)
            .font(.caption.weight(.medium))
            .foregroundStyle(.primary.opacity(0.7))
            .fixedSize()
            .accessibilityHidden(true)
        let icons = HStack(spacing: 1) {
            if groups.isEmpty {
                Text("—").font(.caption).foregroundStyle(.secondary)
            }
            ForEach(groups) { group in
                // Overlap identical pieces only, keeping different kinds distinct.
                HStack(spacing: -11) {
                    ForEach(0..<group.count, id: \.self) { _ in
                        ChessPieceIcon(group.piece, pieceSet: pieceSet)
                            .frame(width: 20, height: 20)
                    }
                }
            }
        }
        .frame(minHeight: 20)
        .padding(.horizontal, 3)
        .background {
            if colorScheme == .dark && !groups.isEmpty {
                Color.white.opacity(0.5).clipShape(RoundedRectangle(cornerRadius: 5))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name) captured")
        .accessibilityValue(groups.isEmpty ? "No pieces" : groups.map(\.description).joined(separator: ", "))
        .accessibilityIdentifier("Game.material.\(side.displayName)")

        if stacked {
            VStack(alignment: .leading, spacing: 2) {
                label
                icons
            }
        } else {
            GridRow {
                label
                icons
            }
        }
    }
}

private extension GameMaterial.Capture {
    var description: String {
        let kind = switch piece.kind {
        case .pawn: "pawn"
        case .knight: "knight"
        case .bishop: "bishop"
        case .rook: "rook"
        case .queen: "queen"
        case .king: "king"
        }
        return "\(count) \(piece.color.displayName.lowercased()) \(kind)\(count == 1 ? "" : "s")"
    }
}
