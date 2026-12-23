import SwiftUI

struct ProBadge: View {
    var body: some View {
        Label("PRO", systemImage: "lock.fill")
            .font(.system(size: 9, weight: .bold, design: .rounded))
            .foregroundStyle(TisaPalette.gold)
            .padding(.horizontal, 7).frame(height: 18)
            .background(TisaPalette.gold.opacity(0.14), in: Capsule())
            .fixedSize()
            .accessibilityLabel("Requires Pro")
    }
}

struct ProRow: View {
    let title: String

    var body: some View {
        Button { SettingsWindowController.shared.showPro() } label: {
            HStack {
                Text(title).multilineTextAlignment(.leading)
                Spacer()
                ProBadge()
                Image(systemName: "chevron.right").font(.caption2)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

extension NotchViews {
    var needsPro: Bool {
        switch self {
        case .home, .shelf: return false
        case .calendar, .apps, .downloads, .fans, .healthMonitor, .aiUsage, .clipboard, .photoBooth: return true
        }
    }

    var previewPage: SettingsPage {
        switch self {
        case .calendar: return .khmerCalendar
        case .downloads: return .downloads
        case .fans: return .fans
        case .healthMonitor: return .healthMonitor
        case .aiUsage: return .aiUsage
        case .clipboard: return .clipboard
        case .photoBooth: return .photoBooth
        case .shelf: return .shelf
        case .apps, .home: return .home
        }
    }
}

extension SettingsPage {
    var previewItems: [String] {
        switch self {
        case .clipboard: return ["Copied text", "Saved links", "Images"]
        case .downloads: return ["Safari", "Chrome", "Firefox"]
        case .photoBooth: return ["Mirror", "Photo strips", "Khmer stamps"]
        case .aiUsage: return ["Claude", "Codex", "Cursor"]
        case .healthMonitor: return ["CPU", "Memory", "GPU"]
        case .fans: return ["Temperature", "Fan speed", "Profiles"]
        case .calendar, .khmerCalendar: return ["Month", "Notes", "Routines"]
        case .home: return ["Widgets", "Tab order", "Recent apps"]
        case .shortcuts: return ["Clipboard", "Photo Booth", "Notch"]
        default: return ["Display", "Controls", "Preferences"]
        }
    }
}

/// Decorative samples only. No real locked view, sensors, account or user data is loaded.
struct ProPreview: View {
    let page: SettingsPage
    let title: String

    var body: some View {
        ZStack {
            HStack(spacing: 10) {
                ForEach(Array(page.previewItems.enumerated()), id: \.offset) { index, item in
                    VStack(alignment: .leading, spacing: 10) {
                        Label(item, systemImage: ["square.stack.fill", "chart.bar.fill", "sparkles"][index])
                            .font(.headline)
                        sample(index)
                            .frame(height: 52)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(page.colors[0].opacity(0.2), in: RoundedRectangle(cornerRadius: 16))
                }
            }
            .blur(radius: 4).opacity(0.68).accessibilityHidden(true).allowsHitTesting(false)
            VStack(spacing: 8) {
                Label(title, systemImage: "lock.fill")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                Text(page.previewItems.joined(separator: "  ·  "))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                Button { SettingsWindowController.shared.showPro() } label: {
                    Text("Unlock Pro")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Color.black)
                        .padding(.horizontal, 18).frame(height: 27)
                        .background(TisaPalette.gold.gradient, in: Capsule())
                }.buttonStyle(.plain)
            }
            .padding(.horizontal, 24).padding(.vertical, 12)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(.white.opacity(0.14)))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .decorationCard()
    }

    @ViewBuilder
    private func sample(_ index: Int) -> some View {
        let tint = page.colors[index % 2]
        switch page {
        case .calendar, .khmerCalendar:
            Grid(horizontalSpacing: 9, verticalSpacing: 4) {
                ForEach(0..<4) { week in
                    GridRow {
                        ForEach(0..<7) { day in
                            Circle().fill(day == 6 ? tint : .white.opacity(0.6)).frame(width: 9, height: 9)
                        }
                    }
                }
            }
        case .photoBooth:
            HStack(spacing: 8) {
                ForEach(0..<3) { _ in
                    Image(systemName: "person.crop.square.fill")
                        .resizable().scaledToFit().foregroundStyle(tint.gradient)
                }
            }
        case .healthMonitor, .fans:
            HStack(alignment: .bottom, spacing: 4) {
                ForEach(0..<16) { column in
                    RoundedRectangle(cornerRadius: 2)
                        .fill(tint.gradient)
                        .frame(height: CGFloat(10 + ((column * 13 + index * 7) % 41)))
                }
            }
        default:
            VStack(spacing: 10) {
                ForEach(0..<3) { row in
                    GeometryReader { g in
                        Capsule().fill(tint)
                            .frame(width: g.size.width * [0.78, 0.46, 0.63][(row + index) % 3])
                    }
                    .frame(height: 7)
                    .background(.white.opacity(0.1), in: Capsule())
                }
            }
        }
    }
}

struct LockedSettings: View {
    let page: SettingsPage

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ProPreview(page: page, title: page.title).frame(height: 155)
                ForEach(page.previewItems, id: \.self) { option in
                    HStack {
                        Text(option)
                        Spacer()
                        ProBadge()
                        Toggle(option, isOn: .constant(false)).labelsHidden().toggleStyle(.switch).disabled(true)
                    }
                    .padding(14)
                    .background(TisaPalette.card, in: RoundedRectangle(cornerRadius: 12))
                }
                Button("Already have a code? Redeem it here") { SettingsWindowController.shared.showPro() }
                    .buttonStyle(.link)
            }
            .padding(.horizontal, 28).padding(.vertical, 18)
        }
    }
}
