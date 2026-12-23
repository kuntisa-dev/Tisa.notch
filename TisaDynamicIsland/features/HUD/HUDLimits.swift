import Defaults
import SwiftUI

struct HUDLimitSettings: View {
    @Default(.hudPersonalLimit) private var personal
    @Default(.hudSpeakerLimit) private var speakers

    var body: some View {
        Section {
            row("Headphones & AirPods", "headphones", $personal)
            row("Speakers & other outputs", "hifispeaker.fill", $speakers)
        } header: { SettingsHeading("Maximum volume", "speaker.wave.2.fill") }
        footer: { Text("Applies while Super Notch is running to outputs with adjustable system volume. 100% removes the limit.") }
    }

    private func row(_ label: String, _ icon: String, _ value: Binding<Double>) -> some View {
        HStack {
            SettingsLabel(label, icon, SettingsTint.sky)
            Spacer()
            Slider(value: value, in: 0...1, step: 0.01)
                .frame(maxWidth: 180)
                .accessibilityLabel("Maximum volume for \(label)")
                .help("Set the maximum system volume for \(label)")
            Text("\(HUDLevel.percent(value.wrappedValue))%").font(.notchNumber(12)).frame(width: 42)
        }
    }
}

struct HUDLimitNote: View {
    @ObservedObject private var volume = VolumeManager.shared
    var body: some View {
        Text("Limited to \(HUDLevel.percent(Double(volume.limit)))%")
            .font(.notch(.caption).weight(.semibold))
            .foregroundStyle(NotchInk.primary).lineLimit(1).minimumScaleFactor(0.7)
    }
}
