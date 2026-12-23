//
//  TisaHeader.swift
//  TisaDynamicIsland
//
//

import Defaults
import SwiftUI

struct TisaHeader: View {
    @EnvironmentObject var vm: TisaViewModel
    @ObservedObject var batteryModel = BatteryStatusViewModel.shared
    @ObservedObject var coordinator = TisaViewCoordinator.shared
    @StateObject var tvm = ShelfStateViewModel.shared
    @ObservedObject var homeEditor = HomeEditor.shared
    @DecorationModes private var seasonModes
    @Default(.avengersHeroes) private var heroes

    var body: some View {
        let season = seasonModes.current()
        let hasPortraits = season == .avengers && !heroes.isEmpty
        // In the starter layout the decorations occupy the area beside the camera.
        let showTitle = !hasPortraits && (ProAccess.shared.isPro || season == nil)
        HStack(spacing: 0) {
            GeometryReader { geo in
                HStack {
                    if ((!tvm.isEmpty || coordinator.alwaysShowTabs) && Defaults[.tisaShelf]) || tabs.count > 1 {
                        TabSelectionView(availableWidth: geo.size.width)
                    } else if vm.notchState == .open {
                        EmptyView()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            }
            .frame(maxWidth: .infinity)
            .opacity(vm.notchState == .closed ? 0 : 1)
            .blur(radius: vm.notchState == .closed ? 20 : 0)
            .zIndex(2)

            if vm.notchState == .open {
                Rectangle()
                    .fill(NSScreen.screen(withUUID: coordinator.selectedScreenUUID)?.safeAreaInsets.top ?? 0 > 0 ? .black : .clear)
                    .frame(width: vm.closedNotchSize.width)
                    .mask {
                        NotchShape()
                    }
            }

            HStack(spacing: 8) {
                // The open feature's name, right of the camera; it steps aside for the volume HUD
                // and hides when the space is too narrow for it.
                if vm.notchState == .open && !showsOpenHUD && showTitle {
                    ViewThatFits(in: .horizontal) {
                        FeatureName(view: coordinator.currentView)
                        Color.clear.frame(width: 0, height: 0)
                    }
                    .padding(.leading, 10)
                }
                Spacer(minLength: 0)
                HStack(spacing: 4) {
                    if vm.notchState == .open {
                        if showsOpenHUD && coordinator.sneakPeek.type == .notice {
                            HUDEventRow()
                        } else if showsOpenHUD {
                            OpenNotchHUD(type: $coordinator.sneakPeek.type, value: $coordinator.sneakPeek.value, icon: $coordinator.sneakPeek.icon)
                                .transition(.scale(scale: 0.8).combined(with: .opacity))
                        } else {
                            if hasPortraits && !homeEditor.isEditing {
                                AvengersHeaderIcons(heroes: heroes)
                                    .layoutPriority(-1)
                                    .accessibilityElement(children: .combine)
                                    .accessibilityLabel(coordinator.currentView.title)
                            }
                            if !ProAccess.shared.isPro {
                                GlassCircleButton(icon: "crown.fill", help: "Super Notch Pro · Redeem code") {
                                    SettingsWindowController.shared.showPro()
                                }
                            } else if coordinator.currentView == .home && Defaults[.tisaHome] {
                                GlassCircleButton(icon: homeEditor.isEditing ? "checkmark" : "pencil", help: homeEditor.isEditing ? "Done editing Home" : "Edit Home") {
                                    withAnimation(.smooth) { homeEditor.setEditing(!homeEditor.isEditing) }
                                }
                            }
                            if ProAccess.shared.isPro && Defaults[.showMirror] {
                                GlassCircleButton(icon: vm.isCameraExpanded ? "web.camera.fill" : "web.camera", help: "Mirror") {
                                    vm.toggleCameraPreview()
                                }
                            }
                            if !ProAccess.shared.isPro || Defaults[.settingsIconInNotch] {
                                GlassCircleButton(icon: "gearshape.fill", help: "Settings") {
                                    DispatchQueue.main.async {
                                        SettingsWindowController.shared.showWindow()
                                    }
                                }
                            }
                            if Defaults[.showBatteryIndicator] {
                                TisaBatteryView(
                                    batteryWidth: 30,
                                    isCharging: batteryModel.isCharging,
                                    isInLowPowerMode: batteryModel.isInLowPowerMode,
                                    isPluggedIn: batteryModel.isPluggedIn,
                                    levelBattery: batteryModel.levelBattery,
                                    maxCapacity: batteryModel.maxCapacity,
                                    timeToFullCharge: batteryModel.timeToFullCharge,
                                    isForNotification: false
                                )
                                .fixedSize(horizontal: true, vertical: false)
                                .layoutPriority(1)
                            }
                        }
                    }
                }
                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minX } action: { minX in
                    if vm.notchState == .open && vm.headerControlsMinX != minX { vm.headerControlsMinX = minX }
                }
                .font(.system(.headline, design: .rounded))
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
            .opacity(vm.notchState == .closed ? 0 : 1)
            .blur(radius: vm.notchState == .closed ? 20 : 0)
            .zIndex(2)
        }
        .foregroundColor(.gray)
        .environmentObject(vm)
    }

    private var showsOpenHUD: Bool {
        isHUDType(coordinator.sneakPeek.type) && coordinator.sneakPeek.show && Defaults[.showOpenNotchHUD]
    }

    func isHUDType(_ type: SneakContentType) -> Bool {
        switch type {
        case .volume, .brightness, .backlight, .mic, .notice:
            return true
        default:
            return false
        }
    }
}

/// The open feature's name beside the camera, on the same glass as the round buttons when the
/// cards are see-through.
private struct FeatureName: View {
    let view: NotchViews

    var body: some View {
        let onGlass = Ink.glassMode != nil
        Text(view.title)
            .font(.notch(.title, size: 14))
            .foregroundStyle(NotchInk.primary)
            .lineLimit(1)
            .fixedSize()
            .glassTextShadow()
            .padding(.horizontal, onGlass ? 10 : 0)
            .frame(height: 26)
            .background {
                if onGlass {
                    Color.clear.headerGlass(in: Capsule())
                }
            }
            .accessibilityAddTraits(.isHeader)
    }
}

extension NotchViews {
    /// What the feature is called in the tab bar's tooltips and beside the camera.
    var title: String {
        if self == .home { return "Home" }
        return NotchTab.allCases.first { $0.view == self }?.title ?? ""
    }
}

#Preview {
    TisaHeader().environmentObject(TisaViewModel())
}
