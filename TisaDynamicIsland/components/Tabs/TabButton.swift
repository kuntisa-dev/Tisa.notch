//
//  TabButton.swift
//  TisaDynamicIsland
//
//

import Defaults
import SwiftUI

struct TabButton: View {
    let label: String
    let icon: String
    let selected: Bool
    /// Narrower when many tabs share the bar.
    var horizontalPadding: CGFloat = 12
    let onClick: () -> Void

    /// Every icon gets the same width so the tab bar can work out what fits beside the camera.
    static let iconWidth: CGFloat = 18

    @State private var hovering = false
    @DecorationModes private var seasonModes
    @Default(.christmasLevel) private var christmasLevel
    @Default(.khmerNewYearLevel) private var khmerNewYearLevel
    @Default(.halloweenLevel) private var halloweenLevel

    private var season: Season? {
        seasonModes.current()
    }

    var body: some View {
        Button(action: onClick) {
            Image(systemName: icon)
                .font(.system(size: NotchIcon.tab, weight: selected ? .bold : .semibold))
                .symbolEffect(.bounce, value: selected)
                .frame(width: Self.iconWidth)
                .overlay(alignment: .topTrailing) {
                    // The brim sits on the icon's top edge, the pompom hanging off to the right; low
                    // and narrow enough to stay inside the classic bar's capsule clip.
                    if selected && season == .avengers {
                        AvengersTabBadge()
                            .offset(x: 3, y: -6)
                    } else if selected && christmasLevel.shows(.tabHat, in: season) {
                        ChristmasTabHat()
                            .offset(x: 3, y: -6)
                    } else if selected && halloweenLevel.shows(.tabHat, in: season) {
                        HalloweenTabHat()
                            .offset(x: 3, y: -6)
                    } else if selected && khmerNewYearLevel.shows(.tabBow, in: season) {
                        KhmerTabBow()
                            .offset(x: 3, y: -6)
                    }
                }
                .padding(.horizontal, horizontalPadding)
                .frame(maxHeight: .infinity)
                .contentShape(Capsule())
                .scaleEffect(hovering && !selected ? 1.08 : 1)
        }
        .buttonStyle(GlassPressStyle())
        .help(label)
        .onHover { isHovering in
            withAnimation(.smooth(duration: 0.2)) { hovering = isHovering }
        }
    }
}

#Preview {
    TabButton(label: "Home", icon: "tray.fill", selected: true) {
        print("Tapped")
    }
}
