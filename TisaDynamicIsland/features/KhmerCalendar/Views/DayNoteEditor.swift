//
//  DayNoteEditor.swift
//  TisaDynamicIsland
//
//  Write or change one note: a title, an optional time, and an optional alert at that time.
//  Dressed in the theme's color: the field lights up in it while you type, Time and Alert are
//  chips that fill with it when on, and Save is a glowing pill of it. Over a picture theme the
//  field, chips and buttons sit on dark glass so they stay readable.
//  It takes the keyboard for the notch while it is open (see NotchTyping).
//

import KhmerCalendarKit
import SwiftUI

struct DayNoteEditor: View {
    let day: DayKey
    let editing: DayNote?
    let onClose: () -> Void

    @State private var title: String
    @State private var hasTime: Bool
    @State private var time: Date
    @State private var alert: Bool
    @State private var alertsDenied = false
    @FocusState private var titleFocused: Bool

    init(day: DayKey, editing: DayNote?, onClose: @escaping () -> Void) {
        self.day = day
        self.editing = editing
        self.onClose = onClose
        _title = State(initialValue: editing?.title ?? "")
        _hasTime = State(initialValue: editing?.time != nil)
        _alert = State(initialValue: editing?.alert ?? false)

        let calendar = Calendar.current
        var start = calendar.date(byAdding: .hour, value: 1, to: Date()) ?? Date()
        start = calendar.date(bySetting: .minute, value: 0, of: start) ?? start
        if let set = editing?.time {
            start = calendar.date(from: DateComponents(hour: set.hour, minute: set.minute)) ?? start
        }
        _time = State(initialValue: start)
    }

    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Shown once the title nears its limit.
    private var charactersLeft: Int? {
        let left = DayNote.maxTitleLength - title.count
        return left <= 30 ? left : nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            header
            titleField
            options
            if alertsDenied {
                deniedNotice
            }
            Spacer(minLength: 0)
            footer
        }
        .onExitCommand(perform: onClose)
        .onChange(of: hasTime) { _, on in
            if !on { alert = false }
        }
        .onChange(of: alert) { _, on in
            guard on else { return }
            Task {
                if await DayNoteAlerts.requestPermission() {
                    alertsDenied = false
                    // A note saved while macOS was still asking got no alert; schedule it now.
                    DayNoteStore.shared.syncAlerts()
                } else {
                    alert = false
                    alertsDenied = await DayNoteAlerts.isDenied()
                }
            }
        }
        .onAppear {
            NotchTyping.begin()
            // Focus after the window has become key, or the field stays without a cursor.
            DispatchQueue.main.async { titleFocused = true }
        }
        .onDisappear { NotchTyping.end() }
    }

    private var header: some View {
        HStack(spacing: 6) {
            Image(systemName: editing == nil ? "square.and.pencil" : "pencil")
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(HomeStyle.onAccent)
                .frame(width: 18, height: 18)
                .background(RoundedRectangle(cornerRadius: 5.5, style: .continuous).fill(NoteStyle.accentFill))
                .overlay(RoundedRectangle(cornerRadius: 5.5, style: .continuous).strokeBorder(NoteStyle.sheen, lineWidth: 0.75))
                .shadow(color: Color.effectiveAccent.opacity(0.5), radius: 4, y: 1)
            Text(editing == nil ? "New note" : "Edit note")
                .font(.notch(.label))
                .lineLimit(1)
                .ink(Ink.detail, Ink.detail)
            Spacer(minLength: 4)
            HStack(spacing: 3) {
                Image(systemName: "calendar")
                    .font(.system(size: 8.5, weight: .semibold))
                    .foregroundStyle(Ink.detail)
                Text("\(KhmerFormat.numerals(day.day, script: .current)) \(KhmerFormat.solarMonthName(day.month, script: .current)) \(KhmerFormat.numerals(day.year, script: .current))")
                    .font(.notch(.caption).monospacedDigit())
                    .lineLimit(1)
                    .inkColor(NotchInk.secondary, Ink.reset)
            }
            .padding(.horizontal, 7)
            .frame(height: 18)
            .background(Capsule().fill(Ink.rowFill))
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.12), lineWidth: 0.5))
        }
    }

    private var titleField: some View {
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        return HStack(spacing: 6) {
            Image(systemName: "text.alignleft")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(titleFocused ? Ink.detail : HomeStyle.tertiary)
            TextField("Note", text: $title, prompt: Text("What's on this day?"))
                .textFieldStyle(.plain)
                .font(.notch(.body))
                .foregroundStyle(.white)
                .focused($titleFocused)
                .onSubmit(save)
                .onChange(of: title) { _, new in
                    if new.count > DayNote.maxTitleLength { title = String(new.prefix(DayNote.maxTitleLength)) }
                }
            if let charactersLeft {
                Text("\(charactersLeft)")
                    .font(.notchNumber(11, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(charactersLeft <= 10 ? HomeStyle.warning : HomeStyle.tertiary)
            }
        }
        .padding(.horizontal, 8)
        .frame(height: 26)
        .background {
            // A soft halo in the theme's color while typing.
            shape.stroke(Color.effectiveAccent, lineWidth: 2)
                .blur(radius: 4)
                .opacity(titleFocused ? 0.55 : 0)
            shape.fill(Ink.rowFill)
            shape.fill(Color.effectiveAccent.opacity(titleFocused ? 0.07 : 0))
        }
        .overlay(
            shape.strokeBorder(titleFocused ? AnyShapeStyle(NoteStyle.ring) : AnyShapeStyle(Color.white.opacity(0.12)),
                               lineWidth: titleFocused ? 1.2 : 1)
        )
        .animation(.easeOut(duration: 0.18), value: titleFocused)
    }

    private var options: some View {
        HStack(spacing: 6) {
            NoteChip(title: "Time", symbol: "clock", isOn: $hasTime.animation(.snappy(duration: 0.22)))
            if hasTime {
                DatePicker("Time", selection: $time, displayedComponents: .hourAndMinute)
                    .labelsHidden()
                    .datePickerStyle(.stepperField)
                    .controlSize(.small)
                    .fixedSize()
                    .transition(.opacity.combined(with: .scale(scale: 0.9, anchor: .leading)))
            }
            NoteChip(title: "Alert", symbol: alert ? "bell.fill" : "bell", isOn: $alert)
                .disabled(!hasTime)
                .help(hasTime ? "Show a notification at this time" : "Set a time first")
            Spacer(minLength: 0)
        }
    }

    private var deniedNotice: some View {
        HStack(spacing: 5) {
            Image(systemName: "bell.slash.fill")
                .font(.system(size: 8.5))
            Text("Alerts are off in System Settings")
                .font(.notch(.caption))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            Button("Open") { DayNoteAlerts.openSystemSettings() }
                .buttonStyle(.plain)
                .font(.notch(.caption).weight(.semibold))
                .foregroundStyle(Ink.detail)
        }
        .foregroundStyle(HomeStyle.warning)
    }

    private var footer: some View {
        HStack(spacing: 6) {
            Button(action: save) {
                Label("Save", systemImage: "checkmark")
            }
            .buttonStyle(NoteButtonStyle(kind: .primary))
            .disabled(!canSave)
            Button("Cancel", action: onClose)
                .buttonStyle(NoteButtonStyle(kind: .secondary))
            Spacer(minLength: 0)
            if let editing {
                Button {
                    DayNoteStore.shared.delete(id: editing.id)
                    onClose()
                } label: {
                    Label("Delete", systemImage: "trash")
                }
                .buttonStyle(NoteButtonStyle(kind: .destructive))
            }
        }
    }

    private func save() {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: time)
        let chosen = hasTime ? (hour: parts.hour ?? 0, minute: parts.minute ?? 0) : nil
        guard let note = DayNote.make(
            id: editing?.id ?? UUID(), day: day, title: title, time: chosen, alert: alert,
            createdAt: editing?.createdAt ?? Date()
        ) else { return }
        DayNoteStore.shared.save(note)
        onClose()
    }
}

/// The theme's color as the note editor wears it.
private enum NoteStyle {
    /// A solid fill, lighter at the top like lit glass.
    static var accentFill: LinearGradient {
        LinearGradient(colors: [Color.effectiveAccent.mix(with: .white, by: 0.18), Color.effectiveAccent.mix(with: .black, by: 0.12)],
                       startPoint: .top, endPoint: .bottom)
    }

    /// A see-through wash, for chips that are on.
    static var wash: LinearGradient {
        LinearGradient(colors: [Color.effectiveAccent.opacity(0.42), Color.effectiveAccent.opacity(0.2)],
                       startPoint: .top, endPoint: .bottom)
    }

    /// The field's edge while typing: bright at the top left, fading round to the bottom right.
    static var ring: LinearGradient {
        LinearGradient(colors: [Ink.detail, Color.effectiveAccent.opacity(0.55), Color.effectiveAccent.opacity(0.85)],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    /// A thin highlight along the top edge of a solid pill.
    static let sheen = LinearGradient(colors: [Color.white.opacity(0.45), Color.white.opacity(0.05)],
                                      startPoint: .top, endPoint: .bottom)
}

/// A switch drawn as a pill: faint when off, filled with the theme's color when on.
private struct NoteChip: View {
    let title: String
    let symbol: String
    @Binding var isOn: Bool

    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button {
            isOn.toggle()
        } label: {
            HStack(spacing: 4) {
                Image(systemName: symbol)
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(isOn ? Ink.detail : HomeStyle.secondary)
                Text(title)
                    .font(.notch(.caption).weight(.semibold))
                    .foregroundStyle(isOn ? Color.white : NotchInk.secondary)
            }
            .padding(.horizontal, 9)
            .frame(height: 22)
            .background {
                Capsule().fill(Ink.rowFill)
                Capsule().fill(NoteStyle.wash).opacity(isOn ? 1 : 0)
            }
            .overlay(Capsule().strokeBorder(isOn ? Color.effectiveAccent.opacity(0.8) : Color.white.opacity(0.12), lineWidth: 1))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .opacity(isEnabled ? 1 : 0.4)
        .animation(.easeOut(duration: 0.15), value: isOn)
        .accessibilityLabel(title)
        .accessibilityValue(isOn ? "On" : "Off")
        .accessibilityAddTraits(.isToggle)
    }
}

private struct NoteButtonStyle: ButtonStyle {
    enum Kind { case primary, secondary, destructive }
    let kind: Kind

    func makeBody(configuration: Configuration) -> some View {
        NoteButton(kind: kind, configuration: configuration)
    }
}

private struct NoteButton: View {
    let kind: NoteButtonStyle.Kind
    let configuration: ButtonStyleConfiguration

    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        configuration.label
            .labelStyle(NoteButtonLabelStyle())
            .font(.notch(kind == .primary ? .label : .headline, size: 11.5))
            .foregroundStyle(foreground)
            .padding(.horizontal, 11)
            .frame(height: 24)
            .background { background }
            .overlay(Capsule().strokeBorder(edge, lineWidth: kind == .primary ? 0.75 : 1))
            .shadow(color: kind == .primary && isEnabled ? Color.effectiveAccent.opacity(0.45) : .clear, radius: 6, y: 2)
            .opacity(isEnabled ? 1 : 0.45)
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
            .contentShape(Capsule())
    }

    private var foreground: Color {
        switch kind {
        case .primary: return HomeStyle.onAccent
        case .secondary: return NotchInk.primary
        case .destructive: return HomeStyle.alert
        }
    }

    @ViewBuilder
    private var background: some View {
        switch kind {
        case .primary:
            Capsule().fill(NoteStyle.accentFill)
        case .secondary:
            Capsule().fill(Ink.active ? Ink.rowFill : Color.white.opacity(0.09))
        case .destructive:
            Capsule().fill(Ink.rowFill)
            Capsule().fill(HomeStyle.destructive.opacity(0.18))
        }
    }

    private var edge: AnyShapeStyle {
        switch kind {
        case .primary: return AnyShapeStyle(NoteStyle.sheen)
        case .secondary: return AnyShapeStyle(Color.white.opacity(0.12))
        case .destructive: return AnyShapeStyle(HomeStyle.destructive.opacity(0.5))
        }
    }
}

/// Icon and title close together, the icon a touch smaller.
private struct NoteButtonLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) {
            configuration.icon
                .font(.system(size: 9.5, weight: .bold))
            configuration.title
        }
    }
}
