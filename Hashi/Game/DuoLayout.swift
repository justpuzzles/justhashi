import SwiftUI

// The play screen's arrangement, chosen by the window's shape and never by
// device or orientation (iPhone Duo, iPad windows, Split View).
//
// One custom `Layout` instead of an HStack/VStack switch: the board, the
// panel and the tools keep their identity when the window turns, opens,
// closes or folds, so a stroke in progress, the hint card and every bit of
// view state survive the resize (`docs/ENGINEERING.md`, "iPhone Duo").

/// What a child of `DuoGameLayout` is.
nonisolated enum DuoRole: Sendable {
    case header, board, panel, session, controls
}

private nonisolated struct DuoRoleKey: LayoutValueKey {
    static let defaultValue: DuoRole = .panel
}

extension View {
    /// Tags a child of `DuoGameLayout` with its place on the play screen.
    func duoRole(_ role: DuoRole) -> some View {
        layoutValue(key: DuoRoleKey.self, value: role)
    }
}

/// Stacked: header, board, then the panel and the tools at the bottom edge.
/// Side by side: the board leading, a column (header, panel, session card,
/// tools at the bottom) trailing. An active fold puts the board on one side
/// of it and everything else on the other; the board never crosses it.
nonisolated struct DuoGameLayout: SwiftUI.Layout {
    /// The board leading and a column beside it (wide, regular windows).
    var sideBySide: Bool
    /// The active fold (an iPhone Duo partly folded), in this layout's
    /// coordinates. Nil while the device is flat or closed.
    var fold: CGRect?
    /// The largest board side.
    var boardCap: CGFloat
    /// The largest share of a wide window the board may take.
    var boardShare: CGFloat = 0.66
    /// The column's widest; it starts no narrower than `columnMin`.
    var columnMax: CGFloat = 420
    var columnMin: CGFloat = 240
    var spacing: CGFloat = 14
    /// Space around the board in a stack (sides) and beside it (ends).
    var margin: CGFloat = 16
    /// The widest a stacked screen's content runs (an iPad in portrait).
    var stackMax: CGFloat = .infinity

    func sizeThatFits(proposal: ProposedViewSize, subviews: LayoutSubviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: LayoutSubviews, cache: inout ()) {
        let fold = self.fold.map { $0.offsetBy(dx: bounds.minX, dy: bounds.minY) }.flatMap { f -> CGRect? in
            // A fold that misses the window (a stale value mid-resize) is no fold.
            let clipped = f.intersection(bounds)
            return clipped.isNull || clipped.isEmpty ? nil : clipped
        }
        if let fold, fold.width > fold.height {
            placeAcrossFold(in: bounds, above: fold.minY, below: fold.maxY, subviews: subviews)
        } else if let fold {
            placeBesideFold(in: bounds, leading: fold.minX, trailing: fold.maxX, subviews: subviews)
        } else if sideBySide {
            placeSideBySide(in: bounds, subviews: subviews)
        } else {
            placeStacked(in: bounds, subviews: subviews)
        }
    }

    // MARK: Arrangements

    /// One column: header on top, the panel and the tools docked to the
    /// bottom edge, the board centred in what is left. A hint that grows
    /// pushes the board up before it shrinks it, so it rarely moves.
    private func placeStacked(in whole: CGRect, subviews: LayoutSubviews) {
        let b = whole.insetBy(dx: max(0, (whole.width - stackMax) / 2), dy: 0)
        let width = b.width
        let header = height(of: .header, width: width, subviews)
        let controls = height(of: .controls, width: width, subviews)
        let session = height(of: .session, width: width, subviews)
        let panel = height(of: .panel, width: width, subviews)

        var y = b.minY
        place(.header, at: CGPoint(x: b.minX, y: y), width: width, height: header, subviews)
        if header > 0 { y += header + spacing }
        var bottom = b.maxY
        place(.controls, at: CGPoint(x: b.minX, y: bottom - controls), width: width, height: controls, subviews)
        if controls > 0 { bottom -= controls + spacing }
        place(.session, at: CGPoint(x: b.minX, y: bottom - session), width: width, height: session, subviews)
        if session > 0 { bottom -= session + spacing }
        let panelTop = bottom - panel
        place(.panel, at: CGPoint(x: b.minX, y: panelTop), width: width, height: panel, subviews)

        // The board: as wide as the window allows, centred between the
        // header and the tools, then nudged up clear of the panel.
        let band = max(0, bottom - y)
        let clearOfPanel = panel > 0 ? panelTop - spacing : bottom
        let side = max(0, min(width - 2 * margin, boardCap, max(0, clearOfPanel - y)))
        var top = y + (band - side) / 2
        if top + side > clearOfPanel { top = max(y, clearOfPanel - side) }
        place(.board, at: CGPoint(x: b.midX - side / 2, y: top), width: side, height: side, subviews)
    }

    /// Board leading, sized by the height; the column beside it carries the
    /// header, the panel and the session card from the top and the tools at
    /// the bottom, aligned with the board's edges.
    private func placeSideBySide(in b: CGRect, subviews: LayoutSubviews) {
        let vertical = max(margin, min(40, b.height * 0.06))
        var side = min(b.height - 2 * vertical, b.width * boardShare, boardCap,
                       b.width - 3 * margin - columnMin)
        side = max(0, side)
        let columnWidth = min(columnMax, b.width - side - 3 * margin)
        // The pair is centred as a group when the window is wider than both.
        let used = side + margin + columnWidth
        let x0 = b.minX + max(margin, (b.width - used) / 2)
        let boardRect = CGRect(x: x0, y: b.midY - side / 2, width: side, height: side)
        place(.board, at: boardRect.origin, width: side, height: side, subviews)
        placeColumn(in: CGRect(x: boardRect.maxX + margin, y: boardRect.minY,
                               width: columnWidth, height: side), subviews: subviews)
    }

    /// Book pose: the board fills the leading region, the column the
    /// trailing one.
    private func placeBesideFold(in b: CGRect, leading: CGFloat, trailing: CGFloat, subviews: LayoutSubviews) {
        let region = CGRect(x: b.minX, y: b.minY, width: leading - b.minX, height: b.height)
        let side = max(0, min(region.width - 2 * margin, b.height - 2 * margin, boardCap))
        place(.board, at: CGPoint(x: region.midX - side / 2, y: region.midY - side / 2),
              width: side, height: side, subviews)
        let columnRect = CGRect(x: trailing + margin, y: b.minY + margin,
                                width: max(0, b.maxX - trailing - 2 * margin),
                                height: max(0, b.height - 2 * margin))
        placeColumn(in: columnRect, subviews: subviews)
    }

    /// Tabletop: the board fills the upper region; the header, the panel,
    /// the session card and the tools stay together below the fold, the
    /// tools on the bottom edge.
    private func placeAcrossFold(in b: CGRect, above: CGFloat, below: CGFloat, subviews: LayoutSubviews) {
        let upper = CGRect(x: b.minX, y: b.minY, width: b.width, height: max(0, above - b.minY))
        let side = max(0, min(b.width - 2 * margin, upper.height - spacing, boardCap))
        place(.board, at: CGPoint(x: upper.midX - side / 2, y: upper.midY - side / 2),
              width: side, height: side, subviews)
        let lower = CGRect(x: b.minX, y: below + spacing / 2, width: b.width,
                           height: max(0, b.maxY - below - spacing / 2))
            .insetBy(dx: max(0, (b.width - stackMax) / 2), dy: 0)
        placeColumn(in: lower, subviews: subviews)
    }

    /// Header, panel and session card from the top of `r`, the tools on its
    /// bottom edge.
    private func placeColumn(in r: CGRect, subviews: LayoutSubviews) {
        var y = r.minY
        for role in [DuoRole.header, .panel, .session] {
            let h = height(of: role, width: r.width, subviews)
            place(role, at: CGPoint(x: r.minX, y: y), width: r.width, height: h, subviews)
            if h > 0 { y += h + spacing }
        }
        // The tools hold the bottom edge even when the column overflows
        // (huge text): they are what the hands need.
        let controls = height(of: .controls, width: r.width, subviews)
        place(.controls, at: CGPoint(x: r.minX, y: r.maxY - controls),
              width: r.width, height: controls, subviews)
    }

    // MARK: Helpers

    private func height(of role: DuoRole, width: CGFloat, _ subviews: LayoutSubviews) -> CGFloat {
        subviews.filter { $0[DuoRoleKey.self] == role }
            .map { $0.sizeThatFits(ProposedViewSize(width: width, height: nil)).height }
            .max() ?? 0
    }

    private func place(_ role: DuoRole, at point: CGPoint, width: CGFloat, height: CGFloat,
                       _ subviews: LayoutSubviews) {
        for view in subviews where view[DuoRoleKey.self] == role {
            view.place(at: point, anchor: .topLeading,
                       proposal: ProposedViewSize(width: width, height: height))
        }
    }
}

/// Where an iPhone Duo's fold is.
enum DuoFold {
    /// The active fold region in `geo`'s coordinates: iOS 27.1's `.division`
    /// reserved region, which is zero-width and inactive while the device is
    /// flat. Nil on anything older and on every other device.
    static func active(in geo: GeometryProxy) -> CGRect? {
        #if DEBUG
        if let simulated = simulated(in: geo) { return simulated }
        #endif
        #if os(iOS)
        if #available(iOS 27.1, *) {
            return geo.reservedRegions(kind: .division).first(where: \.isActive)?.frame
        }
        #endif
        return nil
    }

    #if DEBUG
    /// `-DuoFold tabletop|book` (DEBUG): a 34pt fold through the middle of
    /// the inner display's long side, at the place Apple's guides show it,
    /// for checking the folded arrangements where no simulator folds.
    private static func simulated(in geo: GeometryProxy) -> CGRect? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let i = arguments.firstIndex(of: "-DuoFold"), i + 1 < arguments.count else { return nil }
        let global = geo.frame(in: .global)
        let screen = global.union(CGRect(origin: .zero, size: CGSize(width: 1, height: 1)))
        switch arguments[i + 1] {
        case "tabletop" where screen.height > screen.width:
            return CGRect(x: -global.minX, y: 475 - 17 - global.minY, width: screen.width + global.minX, height: 34)
        case "book" where screen.width > screen.height:
            return CGRect(x: 475 - 17 - global.minX, y: -global.minY, width: 34, height: screen.height + global.minY)
        default:
            return nil
        }
    }
    #endif
}
