import SwiftUI
import QuickLook
import UIKit

struct DownloadsView: View {
    var showsDone: Bool

    @EnvironmentObject private var downloads: DownloadManager
    @EnvironmentObject private var router: Router
    @State private var previewURL: URL? = nil
    @State private var confirmDeleteAll = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                StorageCard()

                if downloads.items.isEmpty {
                    EmptyStateView(icon: "arrow.down.circle",
                                   title: "No downloads",
                                   message: "Files and media you download are saved on this device and appear in the Files app under STARZ › Downloads.")
                        .padding(.top, 20)
                }

                if !downloads.activeItems.isEmpty {
                    sectionHeader("In progress", downloads.activeItems.count)
                    VStack(spacing: 8) {
                        ForEach(downloads.activeItems) { item in
                            DownloadRow(item: item, onOpen: { previewURL = item.fileURL })
                                .transition(.opacity)
                        }
                    }
                }

                if !downloads.finishedItems.isEmpty {
                    HStack {
                        sectionHeader("Recent", downloads.finishedItems.count)
                        Spacer()
                        Button {
                            withAnimation(.easeOut(duration: 0.2)) { downloads.clearFinished() }
                        } label: { ConsoleLabel(text: "Clear list", color: Theme.accent) }
                        .buttonStyle(.plain)
                    }
                    VStack(spacing: 8) {
                        ForEach(downloads.finishedItems) { item in
                            DownloadRow(item: item, onOpen: { previewURL = item.fileURL })
                                .transition(.opacity)
                        }
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: 760)
            .frame(maxWidth: .infinity)
            .animation(.easeOut(duration: 0.2), value: downloads.items.map(\.id))
            .animation(.easeOut(duration: 0.2), value: downloads.items.map(\.state))
        }
        .background(Theme.background.ignoresSafeArea())
        .quickLookPreview($previewURL)
        .navigationTitle("Downloads")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Menu {
                    Button { Presenter.openDownloadsInFiles() } label: {
                        Label("Show in Files", systemImage: "folder")
                    }
                    Button(role: .destructive) { confirmDeleteAll = true } label: {
                        Label("Delete All Files", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
            if showsDone {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { router.sheet = nil }
                }
            }
        }
        .confirmationDialog("Delete all downloaded files?", isPresented: $confirmDeleteAll, titleVisibility: .visible) {
            Button("Delete All Files", role: .destructive) { downloads.deleteAllFiles() }
        } message: {
            Text("Files in STARZ › Downloads will be removed from this device.")
        }
    }

    private func sectionHeader(_ title: String, _ count: Int) -> some View {
        HStack(spacing: 8) {
            ConsoleLabel(text: title)
            BracketCount(count: count, color: Theme.textTertiary, size: 11)
        }
    }
}

private struct StorageCard: View {
    @EnvironmentObject private var downloads: DownloadManager

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "internaldrive")
                .font(.system(size: 16, weight: .light))
                .foregroundStyle(Theme.textSecondary)
                .frame(width: 20)
            VStack(alignment: .leading, spacing: 2) {
                Text("Saved on this device")
                    .font(.starz(14, .semibold))
                    .foregroundStyle(Theme.textPrimary)
                Text("\(ByteFormat.string(downloads.storageUsed)) in Files › On My \(UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "iPhone") › STARZ")
                    .font(.starz(12, .regular))
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(2)
            }
            Spacer()
            Button { Presenter.openDownloadsInFiles() } label: {
                ConsoleLabel(text: "Files", color: Theme.accent)
                    .padding(.horizontal, 12)
                    .frame(height: 30 * Theme.density)
                    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Theme.strokeStrong))
            }
            .buttonStyle(PressableButtonStyle())
        }
        .padding(12)
        .starzCard(radius: 12)
    }
}

struct DownloadRow: View {
    let item: DownloadItem
    let onOpen: () -> Void
    @EnvironmentObject private var downloads: DownloadManager

    var body: some View {
        HStack(spacing: 12) {
            FileBadge(item: item)
            VStack(alignment: .leading, spacing: 6) {
                Text(item.filename)
                    .font(.starz(14, .semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                if item.state == .downloading || item.state == .paused {
                    DownloadProgressBar(progress: item.fraction,
                                        indeterminate: item.totalBytes <= 0,
                                        paused: item.state == .paused)
                }
                Text(statusText)
                    .font(.starzMono(11))
                    .foregroundStyle(statusColor)
                    .monospacedDigit()
                    .lineLimit(1)
                    .contentTransition(.numericText())
            }
            Spacer(minLength: 4)
            controls
        }
        .padding(12)
        .starzCard(radius: 12)
        .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .onTapGesture {
            if item.state == .completed { onOpen() }
        }
        .contextMenu {
            if item.state == .completed {
                Button(action: onOpen) { Label("Open", systemImage: "eye") }
                Button { Presenter.share([item.fileURL]) } label: { Label("Share", systemImage: "square.and.arrow.up") }
                Button { Presenter.exportToFiles([item.fileURL]) } label: {
                    Label("Save to Files…", systemImage: "folder.badge.plus")
                }
            }
            Button { UIPasteboard.general.url = item.sourceURL } label: {
                Label("Copy Source Link", systemImage: "link")
            }
            Divider()
            Button(role: .destructive) {
                withAnimation { downloads.remove(item.id, deleteFile: true) }
            } label: {
                Label(item.state == .completed ? "Delete File" : "Remove", systemImage: "trash")
            }
        }
    }

    @ViewBuilder
    private var controls: some View {
        switch item.state {
        case .downloading:
            HStack(spacing: 6) {
                if !item.isWebKitDownload {
                    RoundControl(icon: "pause.fill") { downloads.pause(item.id) }
                }
                RoundControl(icon: "xmark") { withAnimation { downloads.cancel(item.id) } }
            }
        case .paused:
            HStack(spacing: 6) {
                RoundControl(icon: "play.fill", prominent: true) { downloads.resume(item.id) }
                RoundControl(icon: "xmark") { withAnimation { downloads.cancel(item.id) } }
            }
        case .failed, .cancelled:
            HStack(spacing: 6) {
                if item.canRetry {
                    RoundControl(icon: "arrow.clockwise", prominent: true) { downloads.resume(item.id) }
                }
                RoundControl(icon: "trash") { withAnimation { downloads.remove(item.id, deleteFile: true) } }
            }
        case .completed:
            Menu {
                Button(action: onOpen) { Label("Open", systemImage: "eye") }
                Button { Presenter.share([item.fileURL]) } label: { Label("Share", systemImage: "square.and.arrow.up") }
                Button { Presenter.exportToFiles([item.fileURL]) } label: {
                    Label("Save to Files…", systemImage: "folder.badge.plus")
                }
                Button(role: .destructive) {
                    withAnimation { downloads.remove(item.id, deleteFile: true) }
                } label: { Label("Delete File", systemImage: "trash") }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 14, weight: .regular))
                    .foregroundStyle(Theme.textSecondary)
                    .frame(width: 32 * Theme.density, height: 32 * Theme.density)
                    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Theme.stroke))
            }
        }
    }

    private var statusText: String {
        switch item.state {
        case .downloading:
            var parts: [String] = []
            if item.totalBytes > 0 {
                parts.append("\(ByteFormat.string(item.receivedBytes)) of \(ByteFormat.string(item.totalBytes))")
            } else {
                parts.append(ByteFormat.string(item.receivedBytes))
            }
            if item.bytesPerSecond > 0 {
                parts.append("\(ByteFormat.string(Int64(item.bytesPerSecond)))/s")
                if item.totalBytes > 0 {
                    let remaining = Double(item.totalBytes - item.receivedBytes) / item.bytesPerSecond
                    let eta = ByteFormat.duration(remaining)
                    if !eta.isEmpty { parts.append(eta) }
                }
            }
            return parts.joined(separator: " · ")
        case .paused:
            let size = item.totalBytes > 0
                ? "\(ByteFormat.string(item.receivedBytes)) of \(ByteFormat.string(item.totalBytes))"
                : ByteFormat.string(item.receivedBytes)
            return "Paused · \(size)"
        case .completed:
            let when = item.completedAt.map { RelativeTime.string(from: $0) } ?? ""
            return "\(ByteFormat.string(item.totalBytes)) · \(item.kind.label) · \(when)"
        case .failed:
            return "Failed · \(item.errorMessage ?? "Unknown error")"
        case .cancelled:
            return "Cancelled"
        }
    }

    private var statusColor: Color {
        switch item.state {
        case .failed: return Theme.danger
        case .completed: return Theme.textSecondary
        case .cancelled: return Theme.textTertiary
        default: return Theme.textSecondary
        }
    }
}

/// File-type tile with a progress ring while downloading.
private struct FileBadge: View {
    let item: DownloadItem

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(Theme.stroke)
                .frame(width: 40, height: 40)
            if item.state == .downloading || item.state == .paused {
                ProgressRing(progress: item.totalBytes > 0 ? item.fraction : 0.15, lineWidth: 1.5)
                    .frame(width: 32, height: 32)
            }
            Image(systemName: item.kind.icon)
                .font(.system(size: 14, weight: .light))
                .foregroundStyle(item.state == .failed ? Theme.danger
                                 : item.state == .completed ? Theme.success : Theme.accent)
        }
    }
}

private struct RoundControl: View {
    let icon: String
    var prominent = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .regular))
                .foregroundStyle(prominent ? Theme.onAccent : Theme.textSecondary)
                .frame(width: 32 * Theme.density, height: 32 * Theme.density)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(prominent ? Theme.accent : Color.clear))
                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(prominent ? Color.clear : Theme.stroke))
        }
        .buttonStyle(PressableButtonStyle())
    }
}
