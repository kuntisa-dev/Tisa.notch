//
//  ClipboardHistoryView.swift
//  TisaDynamicIsland
//
//  The Clipboard tab of the open notch: recent copies as cards.
//  Click a card to copy it again, then paste with ⌘V.
//

import AppKit
import Defaults
import SwiftUI

struct ClipboardHistoryView: View {
    @EnvironmentObject var vm: TisaViewModel
    @ObservedObject private var manager = ClipboardHistoryManager.shared
    @Default(.enableClipboardHistory) private var enabled

    var body: some View {
        Group {
            if !enabled {
                placeholder(icon: "clipboard", title: "Clipboard history is off", subtitle: "Turn it on in Settings › Clipboard")
            } else if manager.entries.isEmpty {
                placeholder(icon: "doc.on.clipboard", title: "Nothing copied yet", subtitle: "Text and images you copy will show up here")
            } else {
                HStack(alignment: .top, spacing: 10) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        LazyHStack(spacing: 8) {
                            ForEach(manager.entries) { entry in
                                ClipboardCard(
                                    entry: entry,
                                    justCopied: manager.lastCopiedID == entry.id,
                                    onCopy: { copyAndClose(entry) },
                                    onRemove: { withAnimation(.smooth) { manager.remove(entry) } }
                                )
                            }
                        }
                        .padding(.vertical, 2)
                    }
                    Button {
                        withAnimation(.smooth) { manager.clear() }
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(NotchInk.secondary)
                            .frame(width: 28, height: 28)
                            .background(Circle().fill(Ink.rowFill))
                            .overlay(Circle().strokeBorder(Color.white.opacity(0.14), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .help("Clear clipboard history")
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func copyAndClose(_ entry: ClipboardEntry) {
        manager.copy(entry)
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(450))
            vm.close()
        }
    }

    private func placeholder(icon: String, title: String, subtitle: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 22))
                .inkColor(HomeStyle.secondary, Ink.detail)
            Text(title)
                .font(.notch(.headline, size: 13))
                .foregroundStyle(.white)
            Text(subtitle)
                .font(.notch(.caption))
                .inkColor(HomeStyle.secondary, Ink.detail)
        }
        .inkPlate()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct ClipboardCard: View {
    let entry: ClipboardEntry
    let justCopied: Bool
    let onCopy: () -> Void
    let onRemove: () -> Void

    @State private var isHovering = false
    @State private var thumbnail: CGImage?

    var body: some View {
        Button(action: onCopy) {
            VStack(alignment: .leading, spacing: 6) {
                content
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                HStack(spacing: 4) {
                    if let icon = entry.sourceIcon {
                        Image(nsImage: icon)
                            .resizable()
                            .frame(width: 12, height: 12)
                    }
                    Text(justCopied ? "Copied" : entry.date.formatted(.relative(presentation: .numeric)))
                        .font(.notch(.caption).monospacedDigit())
                        .foregroundStyle(justCopied ? Color.green : HomeStyle.secondary)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                }
            }
            .padding(8)
            .frame(width: 128, height: 104)
            // The shared dark glass, so the card stays readable on picture themes.
            .homeCard(highlight: isHovering ? Color.effectiveAccent : nil)
            .contentShape(RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
        .help("Click to copy, then paste with ⌘V")
        // Kept outside the copy button so clicking it only removes the item.
        .overlay(alignment: .topTrailing) {
            if isHovering {
                Button(action: onRemove) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(NotchInk.secondary)
                }
                .buttonStyle(.plain)
                .padding(4)
                .help("Remove")
            }
        }
        .onHover { isHovering = $0 }
    }

    @ViewBuilder
    private var content: some View {
        switch entry.content {
        case .text:
            Text(verbatim: entry.previewText)
                .font(.notch(.body, size: 12))
                .foregroundStyle(.white)
                .lineLimit(5)
                .multilineTextAlignment(.leading)
        case .image:
            if let thumbnail {
                Image(decorative: thumbnail, scale: 1)
                    .resizable()
                    .scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            } else {
                Image(systemName: "photo")
                    .foregroundStyle(HomeStyle.secondary)
                    .task(id: entry.id) {
                        let image = await entry.imagePreview?.image()
                        if !Task.isCancelled { thumbnail = image }
                    }
            }
        }
    }
}
