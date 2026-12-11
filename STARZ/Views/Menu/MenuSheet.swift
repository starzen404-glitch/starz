import SwiftUI
import UIKit

/// The browser menu (⋯): quick actions plus actions for the current page.
struct MenuSheet: View {
    @EnvironmentObject private var tabs: TabManager

    var body: some View {
        MenuContent(tab: tabs.selectedTab)
    }
}

private struct MenuContent: View {
    @ObservedObject var tab: BrowserTab
    @EnvironmentObject private var tabs: TabManager
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var router: Router
    @EnvironmentObject private var downloads: DownloadManager
    @Environment(\.dismiss) private var dismiss

    private var hasPage: Bool { !tab.showingHome && tab.url != nil }
    private var host: String { tab.url?.host ?? "" }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                    MenuTile(icon: "plus.square.on.square", title: "New Tab") {
                        close { _ = tabs.newTab() }
                    }
                    MenuTile(icon: "eye.slash", title: "Private Tab", iconColor: Theme.privateTint) {
                        close { _ = tabs.newTab(isPrivate: true) }
                    }
                    MenuTile(icon: "bookmark", title: "Bookmarks") { route(.bookmarks) }
                    MenuTile(icon: "clock", title: "History") { route(.history) }
                    MenuTile(icon: "arrow.down.circle", title: "Downloads",
                             badge: downloads.activeCount) { route(.downloads) }
                    MenuTile(icon: "square.stack.3d.up", title: "Collections") { route(.workspaces) }
                    MenuTile(icon: "square.and.arrow.up", title: "Share", enabled: hasPage) {
                        guard let url = tab.url else { return }
                        close { Presenter.share([url]) }
                    }
                    MenuTile(icon: "gearshape", title: "Settings") { route(.settings) }
                }

                if hasPage {
                    VStack(spacing: 0) {
                        MenuRow(icon: store.isBookmarked(tab.url) ? "star.fill" : "star",
                                title: store.isBookmarked(tab.url) ? "Remove Bookmark" : "Add Bookmark") {
                            if let url = tab.url {
                                let added = store.toggleBookmark(url: url, title: tab.title)
                                tabs.showToast(added ? "Added to Bookmarks" : "Removed from Bookmarks",
                                               icon: added ? "star.fill" : "star.slash")
                            }
                        }
                        divider
                        MenuRow(icon: tab.isDesktopMode ? "iphone" : "desktopcomputer",
                                title: tab.isDesktopMode ? "Request Mobile Website" : "Request Desktop Website") {
                            close { tab.toggleDesktopMode() }
                        }
                        divider
                        MenuRow(icon: "text.magnifyingglass", title: "Find on Page") {
                            close(delay: 0.5) { tab.findOnPage() }
                        }
                        divider
                        MenuRow(icon: "film.stack", title: "Media on This Page",
                                value: tab.detectedMedia.isEmpty ? "None found" : "\(tab.detectedMedia.count)") {
                            route(.media)
                        }
                        divider
                        MenuToggleRow(icon: "shield.lefthalf.filled",
                                      title: tab.blockedCount > 0 ? "Block Ads on This Site · \(tab.blockedCount) blocked"
                                                                  : "Block Ads on This Site",
                                      isOn: Binding(
                                        get: { !store.isAdBlockExempt(host) },
                                        set: { block in
                                            store.setAdBlockExempt(!block, host: host)
                                            tab.reload()
                                        }))
                        .disabled(store.settings.blockingLevel == .off)
                        divider
                        MenuToggleRow(icon: "curlybraces",
                                      title: "JavaScript on This Site",
                                      isOn: Binding(
                                        get: { tabs.isJavaScriptEnabled(host: host) },
                                        set: { enabled in
                                            store.setJavaScript(enabled, host: host)
                                            tab.reload()
                                        }))
                        divider
                        MenuRow(icon: "link", title: "Copy Link") {
                            if let url = tab.url {
                                UIPasteboard.general.url = url
                                tabs.showToast("Link copied", icon: "doc.on.doc")
                            }
                            dismiss()
                        }
                    }
                    .starzCard(radius: 12, fill: Theme.surfaceRaised)
                }

                HStack(spacing: 8) {
                    Image(systemName: "lock.shield")
                        .font(.system(size: 12, weight: .regular))
                        .foregroundStyle(Theme.textTertiary)
                    Text("No tracking or telemetry. Your data stays on this device")
                        .font(.starz(11, .regular))
                        .foregroundStyle(Theme.textTertiary)
                }
                .padding(.top, 2)
            }
            .padding(.horizontal, 16)
            .padding(.top, 20)
            .padding(.bottom, 20)
        }
        .background(Theme.surface.ignoresSafeArea())
    }

    private var divider: some View {
        Rectangle().fill(Theme.stroke).frame(height: 1).padding(.leading, 44)
    }

    private func route(_ destination: SheetRoute) {
        dismiss()
        router.present(destination)
    }

    private func close(delay: Double = 0, _ action: @escaping () -> Void) {
        dismiss()
        router.showPadMenu = false
        if router.sheet == .menu { router.sheet = nil }
        if delay > 0 {
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                action()
            }
        } else {
            action()
        }
    }
}

private struct MenuTile: View {
    let icon: String
    let title: String
    var iconColor: Color = Theme.textPrimary
    var badge: Int = 0
    var enabled: Bool = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: icon)
                        .font(.system(size: 17, weight: .light))
                        .foregroundStyle(enabled ? iconColor : Theme.textTertiary)
                        .frame(width: 32, height: 24)
                    if badge > 0 {
                        CountBadge(count: badge).offset(x: 8, y: -6)
                    }
                }
                Text(title.uppercased())
                    .font(.starz(9, .semibold))
                    .tracking(0.8)
                    .foregroundStyle(enabled ? Theme.textSecondary : Theme.textTertiary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 60 * Theme.density)
            .starzCard(radius: 10, fill: Theme.surfaceRaised)
        }
        .buttonStyle(PressableButtonStyle())
        .disabled(!enabled)
    }
}

private struct MenuRow: View {
    let icon: String
    let title: String
    var value: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .regular))
                    .foregroundStyle(Theme.textSecondary)
                    .frame(width: 20)
                Text(title)
                    .font(.starz(14, .medium))
                    .foregroundStyle(Theme.textPrimary)
                Spacer()
                if let value {
                    Text(value)
                        .font(.starz(14, .regular))
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            .padding(.horizontal, 12)
            .frame(height: 44 * Theme.density)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct MenuToggleRow: View {
    let icon: String
    let title: String
    @Binding var isOn: Bool

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(Theme.textSecondary)
                .frame(width: 20)
            Toggle(title, isOn: $isOn)
                .font(.starz(14, .medium))
                .foregroundStyle(Theme.textPrimary)
                .tint(Theme.accent)
        }
        .padding(.horizontal, 12)
        .frame(height: 44 * Theme.density)
    }
}

/// Lists downloadable media and files found on the current page.
struct MediaSheet: View {
    @EnvironmentObject private var tabs: TabManager

    var body: some View {
        MediaList(tab: tabs.selectedTab)
    }
}

private struct MediaList: View {
    @ObservedObject var tab: BrowserTab
    @EnvironmentObject private var tabs: TabManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if tab.detectedMedia.isEmpty {
                    EmptyStateView(icon: "film.stack",
                                   title: "No media found",
                                   message: "STARZ lists videos, audio and files on this page that can be saved. Protected streams can't be downloaded.")
                        .frame(maxHeight: .infinity)
                } else {
                    List {
                        Section {
                            ForEach(tab.detectedMedia) { media in
                                HStack(spacing: 12) {
                                    Image(systemName: media.fileKind.icon)
                                        .font(.system(size: 14, weight: .light))
                                        .foregroundStyle(Theme.textSecondary)
                                        .frame(width: 20)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(media.displayName)
                                            .font(.starz(15, .semibold))
                                            .foregroundStyle(Theme.textPrimary)
                                            .lineLimit(1)
                                            .truncationMode(.middle)
                                        Text("\(media.fileKind.label) · \(media.url.host ?? "")")
                                            .font(.starz(12, .regular))
                                            .foregroundStyle(Theme.textSecondary)
                                            .lineLimit(1)
                                    }
                                    Spacer()
                                    Button {
                                        // The confirmation panel shows over the browser, so close this sheet first.
                                        dismiss()
                                        tabs.startDownload(url: media.url, suggestedFilename: nil, from: tab, title: media.title)
                                    } label: {
                                        Image(systemName: "arrow.down")
                                            .font(.system(size: 12, weight: .regular))
                                            .foregroundStyle(Theme.onAccent)
                                            .frame(width: 32 * Theme.density, height: 32 * Theme.density)
                                            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.accent))
                                    }
                                    .buttonStyle(PressableButtonStyle())
                                }
                                .padding(.vertical, 4)
                                .contextMenu {
                                    Button { UIPasteboard.general.url = media.url } label: {
                                        Label("Copy Link", systemImage: "doc.on.doc")
                                    }
                                    Button { tabs.newTab(url: media.url, isPrivate: tab.isPrivate) ; dismiss() } label: {
                                        Label("Open in New Tab", systemImage: "plus.square.on.square")
                                    }
                                }
                            }
                        } footer: {
                            Text("Only download content you have the right to save.")
                        }
                        .listRowBackground(Theme.surface)
                    }
                    .starzList()
                }
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("Media on This Page")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
