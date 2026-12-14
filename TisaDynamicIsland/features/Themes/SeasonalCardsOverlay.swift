//
//  SeasonalCardsOverlay.swift
//  TisaDynamicIsland
//
//  Lays the season's decorations over a tab's cards: Christmas snow, tree and Santa, Halloween
//  cobwebs, pumpkin and ghost, or Khmer New Year flags, pagoda and children. Home passes its grid's tiles; every other tab reports
//  its cards through `DecorationCardsKey`.
//

import Defaults
import SwiftUI

/// The cards a tab shows (anything styled with `.homeCard()`), gathered so seasonal
/// decorations can rest on them.
struct DecorationCardsKey: PreferenceKey {
    static let defaultValue: [Anchor<CGRect>] = []

    static func reduce(value: inout [Anchor<CGRect>], nextValue: () -> [Anchor<CGRect>]) {
        value.append(contentsOf: nextValue())
    }
}

extension View {
    /// Marks a card-like panel that isn't styled with `.homeCard()` (the Shelf, Photo Booth's
    /// preview), so seasonal decorations rest on it too.
    func decorationCard() -> some View {
        anchorPreference(key: DecorationCardsKey.self, value: .bounds) { [$0] }
    }
}

/// The season's decorations over a tab's cards when its level calls for them, sized from the
/// real cards, the camera and the header's buttons. Kept apart from the tabs so only this
/// redraws when the notch's size or the header changes.
struct SeasonalCardsOverlay: View {
    /// Cards with the top row at y = 0.
    let tiles: [CGRect]
    let gridSize: CGSize
    /// The area's right edge in window coordinates, to line up with the header's buttons.
    let gridMaxX: CGFloat

    @EnvironmentObject private var vm: TisaViewModel
    @DecorationModes private var seasonModes
    @Default(.christmasLevel) private var christmasLevel
    @Default(.khmerNewYearLevel) private var khmerNewYearLevel
    @Default(.halloweenLevel) private var halloweenLevel

    var body: some View {
        let season = seasonModes.current()
        let reserve = vm.headerControlsMinX.map { max(0, gridMaxX - $0) } ?? 0
        if season == .avengers {
            AvengersCards(tiles: tiles, gridSize: gridSize, cameraWidth: vm.closedNotchSize.width, trailingReserve: reserve)
        } else if christmasLevel.shows(.tileSnow, in: season) {
            ChristmasHomeLayer(tiles: tiles, gridSize: gridSize, cameraWidth: vm.closedNotchSize.width, trailingReserve: reserve)
        } else if halloweenLevel.shows(.cobwebs, in: season) {
            HalloweenHomeLayer(tiles: tiles, gridSize: gridSize, cameraWidth: vm.closedNotchSize.width, trailingReserve: reserve)
        } else if khmerNewYearLevel.shows(.flags, in: season) {
            KhmerNewYearHomeLayer(tiles: tiles, gridSize: gridSize, cameraWidth: vm.closedNotchSize.width, trailingReserve: reserve)
        }
    }
}

/// The season's decorations on a tab other than Home: its outer cards, measured from the top
/// row's edge.
struct SeasonalPageOverlay: View {
    let anchors: [Anchor<CGRect>]

    var body: some View {
        GeometryReader { proxy in
            let cards = DecorationPlacement.alignedToTop(DecorationPlacement.outerCards(anchors.map { proxy[$0] }))
            if !cards.cards.isEmpty {
                SeasonalCardsOverlay(tiles: cards.cards,
                                     gridSize: CGSize(width: proxy.size.width, height: max(0, proxy.size.height - cards.top)),
                                     gridMaxX: proxy.frame(in: .global).maxX)
                    .offset(y: cards.top)
            }
        }
    }
}
