//
//  ContentView.swift
//  TisaDynamicIslandApp
//
//  Modified by Richard Kunkli on 24/08/2024.
//

import AVFoundation
import Combine
import Defaults
import KeyboardShortcuts
import SwiftUI
import SwiftUIIntrospect

@MainActor
struct ContentView: View {
    @EnvironmentObject var vm: TisaViewModel
    @ObservedObject var webcamManager = WebcamManager.shared

    @ObservedObject var coordinator = TisaViewCoordinator.shared
    @ObservedObject var musicManager = MusicManager.shared
    @ObservedObject var batteryModel = BatteryStatusViewModel.shared
    @ObservedObject var brightnessManager = BrightnessManager.shared
    @ObservedObject var volumeManager = VolumeManager.shared
    @ObservedObject var downloadMonitor = DownloadMonitor.shared
    @ObservedObject var tabEditor = TabBarEditor.shared
    @ObservedObject var routineReminders = RoutineReminders.shared
    /// When Santa's wave, the Halloween spider, the Khmer New Year goodbye or a hero's exit starts on this notch (each display has its own).
    @State private var farewellStart: Date?
    /// The hero who leaves with its power next time; it changes on every close.
    @State private var farewellHero: AvengersHero = .thor
    @State private var hoverTask: Task<Void, Never>?
    @State private var isHovering: Bool = false
    @State private var anyDropDebounceTask: Task<Void, Never>?

    @State private var gestureProgress: CGFloat = .zero

    @State private var haptics: Bool = false

    @Namespace var albumArtNamespace

    @Default(.hudStyle) private var hudStyle
    @Default(.inlineHUD) private var inlineHUD
    @Default(.hudScroll) private var hudScroll
    @Default(.useMusicVisualizer) var useMusicVisualizer

    @Default(.showNotHumanFace) var showNotHumanFace

    @Default(.tisaGlassStyle) var tisaGlassStyle
    @ActiveNotchTheme private var notchTheme
    @Default(.starterAccent) private var starterAccent
    @Default(.themeSetsAccent) var themeSetsAccent
    @Default(.cardGlassChoice) var cardGlassChoice
    @Default(.themeColorIcons) var themeColorIcons
    @Default(.textOnGlass) var textOnGlass
    @DecorationModes private var seasonModes
    @Default(.christmasLevel) var christmasLevel
    @Default(.khmerNewYearLevel) var khmerNewYearLevel
    @Default(.halloweenLevel) var halloweenLevel
    @Default(.avengersLevel) var avengersLevel
    @Default(.avengersHeroes) var avengersHeroes

    // Shared interactive spring for movement/resizing to avoid conflicting animations
    private let animationSpring = Animation.interactiveSpring(response: 0.38, dampingFraction: 0.8, blendDuration: 0)

    @Default(.extendHoverArea) private var extendHoverArea
    @Default(.tisaShelf) private var shelfEnabled
    private var extendedHoverPadding: CGFloat {
        extendHoverArea && vm.notchState == .closed ? 30 : 0
    }

    private var topCornerRadius: CGFloat {
       ((vm.notchState == .open) && Defaults[.cornerRadiusScaling])
                ? cornerRadiusInsets.opened.top
                : cornerRadiusInsets.closed.top
    }

    private var bottomCornerRadius: CGFloat {
        ((vm.notchState == .open) && Defaults[.cornerRadiusScaling])
            ? cornerRadiusInsets.opened.bottom
            : cornerRadiusInsets.closed.bottom
    }

    private var currentNotchShape: NotchShape {
        NotchShape(topCornerRadius: topCornerRadius, bottomCornerRadius: bottomCornerRadius)
    }

    private var season: Season? {
        seasonModes.current()
    }

    /// The season's lights on the open notch, and on the closed one when it shows.
    private var showsSeasonLights: Bool {
        guard christmasLevel.shows(.lights, in: season) || halloweenLevel.shows(.lights, in: season)
            || khmerNewYearLevel.shows(.lights, in: season) || season == .avengers else { return false }
        if vm.notchState == .open { return true }
        guard vm.effectiveClosedNotchHeight > 0 else { return false }
        // In front of a full-screen app the lights stay, unless the notch is meant to hide there:
        // always, or (Now Playing only) while something plays, so they keep out of a full-screen video.
        if vm.hideOnClosed && (Defaults[.hideNotchOption] == .always || musicManager.isPlaying) { return false }
        return true
    }

    /// A hero leaves with its power as the notch closes: Avengers at Full.
    private var showsHeroExit: Bool {
        season == .avengers && avengersLevel == .full
    }

    /// The hero after `farewellHero` among the portraits shown in the header, or among all three when none are.
    private var nextFarewellHero: AvengersHero {
        let pool = avengersHeroes.isEmpty ? AvengersHero.allCases : avengersHeroes
        var hero = farewellHero.next
        while !pool.contains(hero) { hero = hero.next }
        return hero
    }

    /// An in-progress (or just-finished) browser download takes the closed notch over the music activity.
    private var showDownloadActivity: Bool {
        ProAccess.shared.isPro && Defaults[.enableDownloadListener]
            && vm.notchState == .closed
            && !vm.hideOnClosed
            && !coordinator.expandingView.show
            && (downloadMonitor.isActive || downloadMonitor.recentlyCompleted != nil)
    }

    private var computedChinWidth: CGFloat {
        var chinWidth: CGFloat = vm.closedNotchSize.width

        if coordinator.expandingView.type == .battery && coordinator.expandingView.show
            && vm.notchState == .closed && Defaults[.showPowerStatusNotifications]
        {
            chinWidth = 640
        } else if showDownloadActivity {
            chinWidth += (2 * max(0, vm.effectiveClosedNotchHeight - 12) + 20)
        } else if (!coordinator.expandingView.show || coordinator.expandingView.type == .music)
            && vm.notchState == .closed && (musicManager.isPlaying || !musicManager.isPlayerIdle)
            && coordinator.musicLiveActivityEnabled && !vm.hideOnClosed
        {
            chinWidth += (2 * max(0, vm.effectiveClosedNotchHeight - 12) + 20)
        } else if !coordinator.expandingView.show && vm.notchState == .closed
            && (!musicManager.isPlaying && musicManager.isPlayerIdle) && Defaults[.showNotHumanFace]
            && !vm.hideOnClosed
        {
            chinWidth += (2 * max(0, vm.effectiveClosedNotchHeight - 12) + 20)
        }

        return chinWidth
    }

    var body: some View {
        // Calculate scale based on gesture progress only
        let gestureScale: CGFloat = {
            guard gestureProgress != 0 else { return 1.0 }
            let scaleFactor = 1.0 + gestureProgress * 0.01
            return max(0.6, scaleFactor)
        }()
        
        ZStack(alignment: .top) {
            VStack(spacing: 0) {
                let mainLayout = NotchLayout()
                    // A new theme redraws everything, so the accent color changes everywhere at once.
                    .id("\(ProAccess.shared.isPro)-\(starterAccent)-\(notchTheme.rawValue)-\(themeSetsAccent)-\(cardGlassChoice.rawValue)-\(themeColorIcons)-\(textOnGlass.rawValue)")
                    // The notch's letters are SF Pro Rounded on every theme, open and closed (NotchType).
                    .fontDesign(.rounded)
                    .frame(alignment: .top)
                    .padding(
                        .horizontal,
                        vm.notchState == .open
                        ? Defaults[.cornerRadiusScaling]
                        ? (cornerRadiusInsets.opened.top) : (cornerRadiusInsets.opened.bottom)
                        : cornerRadiusInsets.closed.bottom
                    )
                    .padding([.horizontal, .bottom], vm.notchState == .open ? 12 : 0)
                    .background {
                        NotchBackdrop(isOpen: vm.notchState == .open)
                    }
                    .clipShape(currentNotchShape)
                    .background(alignment: .bottomTrailing) {
                        // Santa waving goodbye from behind the closed notch.
                        if vm.notchState == .closed, let start = farewellStart, showsSeasonLights,
                           christmasLevel.shows(.goodbyeWave, in: season) {
                            ChristmasGoodbye(start: start, topCornerRadius: topCornerRadius)
                        }
                    }
                    .background(alignment: .bottomTrailing) {
                        // The girl waving goodbye from behind the closed notch.
                        if vm.notchState == .closed, let start = farewellStart, showsSeasonLights,
                           khmerNewYearLevel.shows(.goodbye, in: season) {
                            KhmerNewYearGoodbye(start: start, topCornerRadius: topCornerRadius)
                        }
                    }
                    .background(alignment: .bottomTrailing) {
                        // A hero leaving with its power beside the closed notch.
                        if vm.notchState == .closed, let start = farewellStart, showsSeasonLights, showsHeroExit {
                            AvengersExit(hero: farewellHero, start: start, topCornerRadius: topCornerRadius)
                        }
                    }
                    .background(alignment: .topLeading) {
                        // The spider dropping from the closed notch to say Boo.
                        if vm.notchState == .closed, let start = farewellStart, showsSeasonLights,
                           halloweenLevel.shows(.spiderDrop, in: season) {
                            HalloweenSpider(start: start)
                        }
                    }
                    .overlay {
                        if vm.notchState == .open && tisaGlassStyle {
                            NotchRimLight(shape: currentNotchShape)
                                .transition(.opacity)
                        }
                    }
                    .overlay {
                        ZStack {
                            if vm.notchState == .open && christmasLevel.shows(.drift, in: season) {
                                ChristmasDrift(topCornerRadius: topCornerRadius)
                                    .clipShape(currentNotchShape)
                                    .transition(.opacity)
                            }
                            if vm.notchState == .open && halloweenLevel.shows(.fog, in: season) {
                                HalloweenFog()
                                    .clipShape(currentNotchShape)
                                    .transition(.opacity)
                            }
                            if vm.notchState == .open && khmerNewYearLevel.shows(.village, in: season) {
                                KhmerVillage(topCornerRadius: topCornerRadius)
                                    .clipShape(currentNotchShape)
                                    .transition(.opacity)
                            }
                            if showsSeasonLights && season == .avengers {
                                AvengersRim(isOpen: vm.notchState == .open, top: topCornerRadius, bottom: bottomCornerRadius)
                                    .transition(.opacity)
                            } else if showsSeasonLights && season == .khmerNewYear {
                                KhmerNewYearLights(isOpen: vm.notchState == .open, topCornerRadius: topCornerRadius,
                                                   bottomCornerRadius: bottomCornerRadius,
                                                   hangingFlags: khmerNewYearLevel.shows(.hangingFlags, in: season))
                                    .transition(.opacity)
                            } else if showsSeasonLights && season == .halloween {
                                HalloweenLights(isOpen: vm.notchState == .open, topCornerRadius: topCornerRadius,
                                                bottomCornerRadius: bottomCornerRadius,
                                                drape: halloweenLevel.shows(.drape, in: season))
                                    .transition(.opacity)
                            } else if showsSeasonLights {
                                ChristmasLights(isOpen: vm.notchState == .open, topCornerRadius: topCornerRadius,
                                                bottomCornerRadius: bottomCornerRadius,
                                                icicles: christmasLevel.shows(.icicles, in: season))
                                    .transition(.opacity)
                            }
                        }
                    }
                    .overlay(alignment: .top) {
                        Rectangle()
                            .fill(.black)
                            .frame(height: 1)
                            .padding(.horizontal, topCornerRadius)
                    }
                    .shadow(
                        color: ((vm.notchState == .open || isHovering) && Defaults[.enableShadow])
                            ? .black.opacity(0.7) : .clear, radius: Defaults[.cornerRadiusScaling] ? 6 : 4
                    )
                    .padding(
                        .bottom,
                        vm.effectiveClosedNotchHeight == 0 ? 10 : 0
                    )
                
                mainLayout
                    .frame(height: vm.notchState == .open ? vm.notchSize.height : nil)
                    .conditionalModifier(true) { view in
                        let openAnimation = Animation.spring(response: 0.42, dampingFraction: 0.8, blendDuration: 0)
                        let closeAnimation = Animation.spring(response: 0.45, dampingFraction: 1.0, blendDuration: 0)
                        
                        return view
                            .animation(vm.notchState == .open ? openAnimation : closeAnimation, value: vm.notchState)
                            .animation(.smooth, value: gestureProgress)
                    }
                    .contentShape(Rectangle())
                    .background(HUDScroll(closed: vm.notchState == .closed && !coordinator.firstLaunch) {
                        hoverTask?.cancel()
                    })
                    .onTapGesture {
                        doOpen()
                    }
                    .conditionalModifier(Defaults[.enableGestures]) { view in
                        view
                            .panGesture(direction: .down, scroll: !hudScroll || vm.notchState != .closed) { translation, phase in
                                handleDownGesture(translation: translation, phase: phase)
                            }
                    }
                    .conditionalModifier(Defaults[.closeGestureEnabled] && Defaults[.enableGestures]) { view in
                        view
                            .panGesture(direction: .up) { translation, phase in
                                handleUpGesture(translation: translation, phase: phase)
                            }
                    }
                    // Expand pointer tracking only. Keep the notch, scroll surface and chin in place.
                    .padding([.horizontal, .bottom], extendedHoverPadding)
                    .onHover(perform: handleHover)
                    .padding([.horizontal, .bottom], -extendedHoverPadding)
                    .onReceive(NotificationCenter.default.publisher(for: .sharingDidFinish)) { _ in
                        if vm.notchState == .open && !isHovering && !vm.isBatteryPopoverActive {
                            hoverTask?.cancel()
                            hoverTask = Task {
                                try? await Task.sleep(for: .milliseconds(100))
                                guard !Task.isCancelled else { return }
                                await MainActor.run {
                                    if self.vm.notchState == .open && !self.isHovering && !self.vm.isBatteryPopoverActive && !SharingStateManager.shared.preventNotchClose {
                                        self.vm.close()
                                    }
                                }
                            }
                        }
                    }
                    .onChange(of: vm.notchState) { _, newState in
                        if newState == .closed && isHovering {
                            withAnimation {
                                isHovering = false
                            }
                        }
                        // Santa waves goodbye, the spider drops, the girl waves, or a hero uses its power,
                        // as the notch closes, where the closed-notch lights show.
                        if newState == .closed && showsSeasonLights
                            && (christmasLevel.shows(.goodbyeWave, in: season) || halloweenLevel.shows(.spiderDrop, in: season)
                                || khmerNewYearLevel.shows(.goodbye, in: season) || showsHeroExit)
                            && DecorationScene.shared.motionAllowed {
                            if showsHeroExit { farewellHero = nextFarewellHero }
                            farewellStart = Date().addingTimeInterval(0.35)
                        } else if newState == .open {
                            farewellStart = nil
                        }
                    }
                    .task(id: farewellStart) {
                        guard let start = farewellStart else { return }
                        try? await Task.sleep(for: .seconds(start.timeIntervalSinceNow + max(GoodbyeWave.duration, SpiderDrop.duration, HeroExit.duration)))
                        if farewellStart == start { farewellStart = nil }
                    }
                    .onChange(of: vm.isBatteryPopoverActive) {
                        if !vm.isBatteryPopoverActive && !isHovering && vm.notchState == .open && !SharingStateManager.shared.preventNotchClose {
                            hoverTask?.cancel()
                            hoverTask = Task {
                                try? await Task.sleep(for: .milliseconds(100))
                                guard !Task.isCancelled else { return }
                                await MainActor.run {
                                    if !self.vm.isBatteryPopoverActive && !self.isHovering && self.vm.notchState == .open && !SharingStateManager.shared.preventNotchClose {
                                        self.vm.close()
                                    }
                                }
                            }
                        }
                    }
                    .sensoryFeedback(.alignment, trigger: haptics)
                    .contextMenu {
                        Button("Settings") {
                            DispatchQueue.main.async {
                                SettingsWindowController.shared.showWindow()
                            }
                        }
                        .keyboardShortcut(KeyEquivalent(","), modifiers: .command)
                        //                    Button("Edit") { // Doesnt work....
                        //                        let dn = DynamicNotch(content: EditPanelView())
                        //                        dn.toggle()
                        //                    }
                        //                    .keyboardShortcut("E", modifiers: .command)
                    }
                if vm.chinHeight > 0 {
                    Rectangle()
                        .fill(Color.black.opacity(0.01))
                        .frame(width: computedChinWidth, height: vm.chinHeight)
                }
            }
        }
        .padding(.bottom, 8)
        .frame(maxWidth: windowSize.width, maxHeight: windowSize.height, alignment: .top)
        .compositingGroup()
        .scaleEffect(
            x: gestureScale,
            y: gestureScale,
            anchor: .top
        )
        .animation(.smooth, value: gestureProgress)
        .background(dragDetector)
        .preferredColorScheme(.dark)
        .environmentObject(vm)
        .onChange(of: vm.anyDropZoneTargeting) { _, isTargeted in
            anyDropDebounceTask?.cancel()

            if isTargeted {
                guard shelfEnabled else { return }
                if vm.notchState == .closed {
                    coordinator.currentView = .shelf
                    doOpen()
                }
                return
            }

            anyDropDebounceTask = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(500))
                guard !Task.isCancelled else { return }

                if vm.dropEvent {
                    vm.dropEvent = false
                    return
                }

                vm.dropEvent = false
                if !SharingStateManager.shared.preventNotchClose {
                    vm.close()
                }
            }
        }
    }

    @ViewBuilder
    func NotchLayout() -> some View {
        VStack(alignment: .leading) {
            VStack(alignment: .leading) {
                if coordinator.helloAnimationRunning {
                    Spacer()
                    HelloAnimation(onFinish: {
                        vm.closeHello()
                    }).frame(
                        width: getClosedNotchSize().width,
                        height: 80
                    )
                    .padding(.top, 40)
                    Spacer()
                } else {
                    if coordinator.expandingView.type == .battery && coordinator.expandingView.show
                        && vm.notchState == .closed && Defaults[.showPowerStatusNotifications]
                    {
                        HStack(spacing: 0) {
                            HStack {
                                Text(batteryModel.statusText)
                                    .font(.notch(.caption).weight(.semibold))
                                    .foregroundStyle(.white)
                            }

                            Rectangle()
                                .fill(.black)
                                .frame(width: vm.closedNotchSize.width + 10)

                            HStack {
                                TisaBatteryView(
                                    batteryWidth: 30,
                                    isCharging: batteryModel.isCharging,
                                    isInLowPowerMode: batteryModel.isInLowPowerMode,
                                    isPluggedIn: batteryModel.isPluggedIn,
                                    levelBattery: batteryModel.levelBattery,
                                    isForNotification: true
                                )
                            }
                            .frame(width: 76, alignment: .trailing)
                        }
                        .frame(height: vm.effectiveClosedNotchHeight, alignment: .center)
                      } else if coordinator.sneakPeek.show && coordinator.sneakPeek.type != .notice && hudStyle.usesInline(inlineHUD) && (coordinator.sneakPeek.type != .music) && (coordinator.sneakPeek.type != .battery) && vm.notchState == .closed {
                          InlineHUD(type: $coordinator.sneakPeek.type, value: $coordinator.sneakPeek.value, icon: $coordinator.sneakPeek.icon, hoverAnimation: $isHovering, gestureProgress: $gestureProgress)
                              .transition(.opacity)
                      } else if showDownloadActivity {
                          DownloadLiveActivity()
                              .transition(.opacity)
                      } else if (!coordinator.expandingView.show || coordinator.expandingView.type == .music) && vm.notchState == .closed && (musicManager.isPlaying || !musicManager.isPlayerIdle) && coordinator.musicLiveActivityEnabled && !vm.hideOnClosed {
                          MusicLiveActivity()
                              .frame(alignment: .center)
                      } else if !coordinator.expandingView.show && vm.notchState == .closed && (!musicManager.isPlaying && musicManager.isPlayerIdle) && Defaults[.showNotHumanFace] && !vm.hideOnClosed  {
                          TisaFaceAnimation()
                       } else if vm.notchState == .open {
                           TisaHeader()
                               .frame(height: max(24, vm.effectiveClosedNotchHeight))
                               .opacity(gestureProgress != 0 ? 1.0 - min(abs(gestureProgress) * 0.1, 0.3) : 1.0)
                       } else {
                           Rectangle().fill(.clear).frame(width: vm.closedNotchSize.width - 20, height: vm.effectiveClosedNotchHeight)
                       }

                      if coordinator.sneakPeek.show {
                          if coordinator.sneakPeek.type == .notice && vm.notchState == .closed {
                              HUDEventRow().frame(maxWidth: 270).padding(.bottom, 8)
                          } else if (coordinator.sneakPeek.type != .music) && (coordinator.sneakPeek.type != .battery) && !hudStyle.usesInline(inlineHUD) && vm.notchState == .closed {
                              SystemEventIndicatorModifier(
                                  eventType: $coordinator.sneakPeek.type,
                                  value: $coordinator.sneakPeek.value,
                                  icon: $coordinator.sneakPeek.icon,
                                  sendEventBack: { newVal in
                                      switch coordinator.sneakPeek.type {
                                      case .volume:
                                          coordinator.sneakPeek.value = CGFloat(VolumeManager.shared.setAbsolute(Float32(newVal)))
                                      case .backlight:
                                          KeyboardBacklightManager.shared.setAbsolute(value: Float(newVal))
                                      case .brightness:
                                          BrightnessManager.shared.setAbsolute(value: Float32(newVal))
                                      default:
                                          break
                                      }
                                  }
                              )
                              .padding(.bottom, 10)
                              .padding(.leading, 4)
                              .padding(.trailing, 8)
                          }
                          // Old sneak peek music
                          else if coordinator.sneakPeek.type == .music {
                              if vm.notchState == .closed && !vm.hideOnClosed && Defaults[.sneakPeekStyles] == .standard {
                                  HStack(alignment: .center) {
                                      Image(systemName: "music.note")
                                      GeometryReader { geo in
                                          MarqueeText(.constant(musicManager.songTitle + " - " + musicManager.artistName),  textColor: Defaults[.playerColorTinting] ? Color(nsColor: musicManager.avgColor).ensureMinimumBrightness(factor: 0.6) : .gray, minDuration: 1, frameWidth: geo.size.width)
                                      }
                                  }
                                  .foregroundStyle(.gray)
                                  .padding(.bottom, 10)
                              }
                          }
                      }
                  }
              }
              .conditionalModifier((coordinator.sneakPeek.show && (coordinator.sneakPeek.type == .music) && vm.notchState == .closed && !vm.hideOnClosed && Defaults[.sneakPeekStyles] == .standard) || (coordinator.sneakPeek.show && (coordinator.sneakPeek.type != .music) && (vm.notchState == .closed))) { view in
                  view
                      .fixedSize()
              }
              .zIndex(2)
            if vm.notchState == .open {
                VStack {
                    if !ProAccess.shared.isPro && coordinator.currentView.needsPro {
                        ProPreview(page: coordinator.currentView.previewPage, title: coordinator.currentView.title)
                    } else if ProAccess.shared.isPro && tabEditor.isEditing {
                        TabEditView()
                    } else {
                    switch coordinator.currentView {
                    case .home:
                        if !ProAccess.shared.isPro {
                            FreeHome()
                        } else if Defaults[.tisaHome] {
                            TisaHomeView()
                        } else {
                            NotchHomeView(albumArtNamespace: albumArtNamespace)
                        }
                    case .apps:
                        AppsTabView()
                    case .calendar:
                        CalendarTabView()
                    case .downloads:
                        DownloadsTabView()
                    case .fans:
                        FansTabView()
                    case .healthMonitor:
                        HealthMonitorView()
                    case .aiUsage:
                        AIUsageTabView()
                    case .shelf:
                        ShelfView()
                    case .clipboard:
                        ClipboardHistoryView()
                    case .photoBooth:
                        PhotoBoothView()
                    }
                    }
                }
                .overlayPreferenceValue(DecorationCardsKey.self, alignment: .topLeading) { cards in
                    // The season's decorations on every tab's cards (Home draws its own from its grid).
                    if !(ProAccess.shared.isPro && coordinator.currentView == .home && Defaults[.tisaHome]) && !tabEditor.isEditing {
                        SeasonalPageOverlay(anchors: cards)
                    }
                }
                .overlay {
                    // A due routine covers the tab until it is answered.
                    if ProAccess.shared.isPro && routineReminders.current != nil {
                        RoutinePopout()
                    }
                }
                .transition(
                    .scale(scale: 0.8, anchor: .top)
                    .combined(with: .opacity)
                    .animation(.smooth(duration: 0.35))
                )
                .zIndex(1)
                .allowsHitTesting(vm.notchState == .open)
                .opacity(gestureProgress != 0 ? 1.0 - min(abs(gestureProgress) * 0.1, 0.3) : 1.0)
            }
        }
        .onDrop(of: [.fileURL, .url, .utf8PlainText, .plainText, .data], delegate: GeneralDropTargetDelegate(isTargeted: $vm.generalDropTargeting))
    }

    @ViewBuilder
    func TisaFaceAnimation() -> some View {
        HStack {
            HStack {
                Rectangle()
                    .fill(.clear)
                    .frame(
                        width: max(0, vm.effectiveClosedNotchHeight - 12),
                        height: max(0, vm.effectiveClosedNotchHeight - 12)
                    )
                Rectangle()
                    .fill(.black)
                    .frame(width: vm.closedNotchSize.width - 20)
                MinimalFaceFeatures()
            }
        }.frame(
            height: vm.effectiveClosedNotchHeight,
            alignment: .center
        )
    }

    @ViewBuilder
    func MusicLiveActivity() -> some View {
        HStack {
            Image(nsImage: musicManager.albumArt)
                .resizable()
                .clipped()
                .clipShape(
                    RoundedRectangle(
                        cornerRadius: MusicPlayerImageSizes.cornerRadiusInset.closed)
                )
                .matchedGeometryEffect(id: "albumArt", in: albumArtNamespace)
                .frame(
                    width: max(0, vm.effectiveClosedNotchHeight - 12),
                    height: max(0, vm.effectiveClosedNotchHeight - 12)
                )

            Rectangle()
                .fill(.black)
                .overlay(
                    HStack(alignment: .top) {
                        if coordinator.expandingView.show
                            && coordinator.expandingView.type == .music
                        {
                            MarqueeText(
                                .constant(musicManager.songTitle),
                                textColor: Defaults[.coloredSpectrogram]
                                    ? Color(nsColor: musicManager.avgColor) : NotchInk.secondary,
                                minDuration: 0.4,
                                frameWidth: 100
                            )
                            .opacity(
                                (coordinator.expandingView.show
                                    && Defaults[.sneakPeekStyles] == .inline)
                                    ? 1 : 0
                            )
                            Spacer(minLength: vm.closedNotchSize.width)
                            // Song Artist
                            Text(musicManager.artistName)
                                .lineLimit(1)
                                .truncationMode(.tail)
                                .foregroundStyle(
                                    Defaults[.coloredSpectrogram]
                                        ? Color(nsColor: musicManager.avgColor)
                                        : Color.gray
                                )
                                .opacity(
                                    (coordinator.expandingView.show
                                        && coordinator.expandingView.type == .music
                                        && Defaults[.sneakPeekStyles] == .inline)
                                        ? 1 : 0
                                )
                        }
                    }
                )
                .frame(
                    width: (coordinator.expandingView.show
                        && coordinator.expandingView.type == .music
                        && Defaults[.sneakPeekStyles] == .inline)
                        ? 380
                        : vm.closedNotchSize.width
                            + -cornerRadiusInsets.closed.top
                )

            HStack {
                if ProAccess.shared.isPro && useMusicVisualizer {
                    Rectangle()
                        .fill(
                            Defaults[.coloredSpectrogram]
                                ? Color(nsColor: musicManager.avgColor).gradient
                                : Color.gray.gradient
                        )
                        .frame(width: 50, alignment: .center)
                        .matchedGeometryEffect(id: "spectrum", in: albumArtNamespace)
                        .mask {
                            AudioSpectrumView(isPlaying: $musicManager.isPlaying)
                                .frame(width: 16, height: 12)
                        }
                } else {
                    LottieAnimationContainer()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(
                width: max(
                    0,
                    vm.effectiveClosedNotchHeight - 12
                        + gestureProgress / 2
                ),
                height: max(
                    0,
                    vm.effectiveClosedNotchHeight - 12
                ),
                alignment: .center
            )
        }
        .frame(
            height: vm.effectiveClosedNotchHeight,
            alignment: .center
        )
    }

    @ViewBuilder
    var dragDetector: some View {
        if shelfEnabled && vm.notchState == .closed {
            Color.clear
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
        .onDrop(of: [.fileURL, .url, .utf8PlainText, .plainText, .data], isTargeted: $vm.dragDetectorTargeting) { providers in
            guard Defaults[.tisaShelf] else { return false }
            vm.dropEvent = true
            ShelfStateViewModel.shared.load(providers)
            return true
        }
        } else {
            EmptyView()
        }
    }

    private func doOpen() {
        withAnimation(animationSpring) {
            vm.open()
        }
    }

    // MARK: - Hover Management

    private func handleHover(_ hovering: Bool) {
        if coordinator.firstLaunch { return }
        hoverTask?.cancel()
        
        if hovering {
            withAnimation(animationSpring) {
                isHovering = true
            }
            
            if vm.notchState == .closed && Defaults[.enableHaptics] {
                haptics.toggle()
            }
            
            guard vm.notchState == .closed,
                  !coordinator.sneakPeek.show,
                  Defaults[.openNotchOnHover] else { return }
            
            hoverTask = Task {
                try? await Task.sleep(for: .seconds(Defaults[.minimumHoverDuration]))
                guard !Task.isCancelled else { return }
                
                await MainActor.run {
                    guard self.vm.notchState == .closed,
                          self.isHovering,
                          !self.coordinator.sneakPeek.show else { return }
                    
                    self.doOpen()
                }
            }
        } else {
            hoverTask = Task {
                try? await Task.sleep(for: .milliseconds(100))
                guard !Task.isCancelled else { return }
                
                await MainActor.run {
                    withAnimation(animationSpring) {
                        self.isHovering = false
                    }
                    
                    if self.vm.notchState == .open && !self.vm.isBatteryPopoverActive && !SharingStateManager.shared.preventNotchClose {
                        self.vm.close()
                    }
                }
            }
        }
    }

    // MARK: - Gesture Handling

    private func handleDownGesture(translation: CGFloat, phase: NSEvent.Phase) {
        guard vm.notchState == .closed else { return }

        if phase == .ended {
            withAnimation(animationSpring) { gestureProgress = .zero }
            return
        }

        withAnimation(animationSpring) {
            gestureProgress = (translation / Defaults[.gestureSensitivity]) * 20
        }

        if translation > Defaults[.gestureSensitivity] {
            if Defaults[.enableHaptics] {
                haptics.toggle()
            }
            withAnimation(animationSpring) {
                gestureProgress = .zero
            }
            doOpen()
        }
    }

    private func handleUpGesture(translation: CGFloat, phase: NSEvent.Phase) {
        guard vm.notchState == .open, !vm.isHoveringCalendar, !vm.isHoveringLyrics else { return }

        withAnimation(animationSpring) {
            gestureProgress = (translation / Defaults[.gestureSensitivity]) * -20
        }

        if phase == .ended {
            withAnimation(animationSpring) {
                gestureProgress = .zero
            }
        }

        if translation > Defaults[.gestureSensitivity] {
            withAnimation(animationSpring) {
                isHovering = false
            }
            if !SharingStateManager.shared.preventNotchClose { 
                gestureProgress = .zero
                vm.close()
            }

            if Defaults[.enableHaptics] {
                haptics.toggle()
            }
        }
    }
}

struct FullScreenDropDelegate: DropDelegate {
    @Binding var isTargeted: Bool
    let onDrop: () -> Void

    func dropEntered(info _: DropInfo) {
        isTargeted = true
    }

    func dropExited(info _: DropInfo) {
        isTargeted = false
    }

    func performDrop(info _: DropInfo) -> Bool {
        isTargeted = false
        onDrop()
        return true
    }

}

struct GeneralDropTargetDelegate: DropDelegate {
    @Binding var isTargeted: Bool

    func dropEntered(info: DropInfo) {
        isTargeted = Defaults[.tisaShelf]
    }

    func dropExited(info: DropInfo) {
        isTargeted = false
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        return DropProposal(operation: .cancel)
    }

    func performDrop(info: DropInfo) -> Bool {
        return false
    }
}

#Preview {
    let vm = TisaViewModel()
    vm.open()
    return ContentView()
        .environmentObject(vm)
        .frame(width: vm.notchSize.width, height: vm.notchSize.height)
}
