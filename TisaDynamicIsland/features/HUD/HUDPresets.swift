import Defaults
import SwiftUI

extension HUDPreset: Defaults.Serializable {}

struct HUDPresetSettings: View {
    @Default(.hudPresets) private var presets

    var body: some View {
        Section {
            ForEach($presets) { $preset in
                VStack(spacing: 8) {
                    HStack {
                        TextField("Preset name", text: $preset.name)
                            .textFieldStyle(.roundedBorder)
                            .accessibilityLabel("Preset name")
                            .help("Name this volume and brightness preset")
                        Button {
                            let id = preset.id
                            presets.removeAll { $0.id == id }
                        } label: { Image(systemName: "minus.circle") }
                        .accessibilityLabel("Remove \(preset.title)").help("Remove this preset")
                    }
                    slider("Volume", "speaker.wave.2.fill", $preset.volume)
                    slider("Brightness", "sun.max.fill", $preset.brightness)
                }
            }
            Button { presets = HUDPreset.add(to: presets) } label: {
                Label("Add preset", systemImage: "plus.circle")
            }
            .disabled(presets.count >= HUDPreset.maximum)
            .accessibilityLabel("Add preset").help("Save up to three pairs of levels")
        } header: { SettingsHeading("Quick presets", "slider.horizontal.3") }
        footer: { Text("Double-click the open notch HUD to choose a preset. Volume limits still apply.") }
    }

    private func slider(_ name: String, _ symbol: String, _ value: Binding<Double>) -> some View {
        HStack {
            Label(name, systemImage: symbol).frame(width: 110, alignment: .leading)
            Slider(value: value, in: 0...1, step: 0.01)
                .accessibilityLabel("Preset \(name)").help("Set the preset’s \(name.lowercased())")
            Text("\(HUDLevel.percent(value.wrappedValue))%").font(.notchNumber(12)).frame(width: 44)
        }
    }
}

struct HUDPresetChips: View {
    let presets: [HUDPreset]
    let apply: (HUDPreset) -> Void
    let cancel: () -> Void
    var body: some View {
        HStack(spacing: 4) {
            ForEach(presets.prefix(HUDPreset.maximum)) { item in
                Button { apply(item) } label: {
                    Text(item.title).font(.notch(.caption).weight(.semibold))
                        .lineLimit(1).truncationMode(.tail)
                        .frame(minWidth: 20, maxWidth: 60)
                        .padding(.horizontal, 5).padding(.vertical, 4)
                        .background(Color.effectiveAccent.opacity(0.35), in: Capsule())
                }
                .accessibilityLabel("Apply \(item.title)")
                .help("\(item.title) · Volume \(HUDLevel.percent(item.volume))% · Brightness \(HUDLevel.percent(item.brightness))%")
            }
            Button(action: cancel) { Image(systemName: "xmark").frame(width: 16, height: 18) }
                .accessibilityLabel("Close presets").help("Back to the level control")
        }
        .buttonStyle(.plain)
        .foregroundStyle(NotchInk.primary)
        .padding(3)
        .modifier(HUDSurface(capsule: true))
    }
}
