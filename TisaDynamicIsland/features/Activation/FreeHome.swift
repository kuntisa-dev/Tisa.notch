import Defaults
import KhmerCalendarKit
import SwiftUI

/// A fixed layout keeps music and today's calendar available without instantiating Pro widgets.
struct FreeHome: View {
    @ObservedObject private var coordinator = TisaViewCoordinator.shared
    @Default(.khmerCalendarLatin) private var latin

    var body: some View {
        HStack(spacing: 8) {
            NowPlayingBox(size: .large)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            VStack(spacing: 8) {
                Button { coordinator.currentView = .calendar } label: {
                    TimelineView(.everyMinute) { context in
                        today(context.date)
                    }
                    .padding(.horizontal, 12)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                    .homeCard()
                }
                .buttonStyle(.plain)
                .help("Preview the full calendar, notes and routines")
                HStack(spacing: 8) {
                    shortcut(.healthMonitor, "waveform.path.ecg", "Health")
                    shortcut(.photoBooth, "camera.fill", "Booth")
                    shortcut(.fans, "fan.fill", "Fans")
                }
                .frame(height: 49)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(.top, 2)
    }

    private func today(_ date: Date) -> some View {
        let day = DayKey(date, calendar: .current)
        let script: CalendarScript = latin ? .latin : .khmer
        let holidays = KhmerCalendar.holidays(day)
        return VStack(alignment: .leading, spacing: 3) {
            Label(KhmerFormat.dateLine(day, script: script), systemImage: "calendar")
                .font(.notch(.headline, size: 14)).foregroundStyle(.white)
            Text(KhmerFormat.lunarLine(KhmerCalendar.date(day), script: script))
                .font(.notch(.caption)).foregroundStyle(.secondary)
            if !holidays.isEmpty {
                Text(holidays.map { latin ? $0.englishName : $0.khmerName }.joined(separator: " · "))
                    .font(.notch(.caption)).foregroundStyle(TisaPalette.gold)
            }
        }
        .lineLimit(1).minimumScaleFactor(0.72)
    }

    private func shortcut(_ tab: NotchViews, _ icon: String, _ title: String) -> some View {
        Button { coordinator.currentView = tab } label: {
            VStack(spacing: 3) {
                Image(systemName: icon).font(.system(size: 14, weight: .semibold))
                Text(title).font(.system(size: 10, weight: .medium))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay(alignment: .topTrailing) {
                Image(systemName: "lock.fill").font(.system(size: 8)).foregroundStyle(TisaPalette.gold).padding(6)
            }
            .homeCard()
        }
        .buttonStyle(.plain)
        .help("Preview \(tab.title) in Pro")
    }
}
