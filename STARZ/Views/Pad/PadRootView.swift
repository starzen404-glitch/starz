import SwiftUI

/// iPad layout: sidebar, tab strip, toolbar and content area.
struct PadRootView: View {
    @EnvironmentObject private var tabs: TabManager
    @EnvironmentObject private var router: Router
    @State private var sidebarVisible = true

    var body: some View {
        HStack(spacing: 0) {
            if sidebarVisible {
                PadSidebar()
                    .frame(width: 256)
                    .transition(.move(edge: .leading))
                Rectangle().fill(Theme.stroke).frame(width: 1).ignoresSafeArea()
            }
            VStack(spacing: 0) {
                PadTabStrip()
                PadToolbar(tab: tabs.selectedTab, sidebarVisible: $sidebarVisible)
                ZStack {
                    PadBrowserContent(tab: tabs.selectedTab)
                    if router.padSection != .browser {
                        sectionView
                            .background(Theme.background)
                            .transition(.opacity)
                    }
                }
                .animation(.easeInOut(duration: 0.2), value: router.padSection)
            }
            .background(Theme.background)
        }
        .background(Theme.sidebar.ignoresSafeArea())
        .ignoresSafeArea(.keyboard, edges: .bottom)
    }

    @ViewBuilder
    private var sectionView: some View {
        switch router.padSection {
        case .browser: EmptyView()
        case .tabs: TabSwitcherView(embedded: true)
        case .bookmarks: NavigationStack { BookmarksView(showsDone: false) }
        case .history: NavigationStack { HistoryView(showsDone: false) }
        case .downloads: NavigationStack { DownloadsView(showsDone: false) }
        }
    }
}

private struct PadBrowserContent: View {
    @ObservedObject var tab: BrowserTab

    var body: some View {
        ZStack {
            WebViewContainer(webView: tab.webView)
                .opacity(tab.showingHome ? 0 : 1)
            if tab.showingHome {
                HomeView(tab: tab, wide: true)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: tab.showingHome)
    }
}

// MARK: - Sidebar

private struct PadSidebar: View {
    @EnvironmentObject private var tabs: TabManager
    @EnvironmentObject private var router: Router
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var downloads: DownloadManager
    @State private var workspacesExpanded = true
    @State private var showNewWorkspace = false
    @State private var newWorkspaceName = ""
    @State private var workspaceToDelete: Workspace? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                StarLogo(size: 16)
                Text("STARZ")
                    .font(.starz(15, .semibold))
                    .tracking(3)
                    .foregroundStyle(Theme.textPrimary)
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 16)

            ScrollView {
                VStack(alignment: .leading, spacing: 2) {
                    SidebarItem(icon: "house", title: "Home", selected: router.padSection == .browser) {
                        if router.padSection == .browser {
                            withAnimation(.easeInOut(duration: 0.25)) { tabs.selectedTab.goHome() }
                        } else {
                            router.padSection = .browser
                        }
                    }
                    SidebarItem(icon: "square.on.square", title: "Tabs",
                                selected: router.padSection == .tabs, badge: tabs.tabs.count) {
                        router.padSection = .tabs
                    }
                    SidebarItem(icon: "bookmark", title: "Bookmarks", selected: router.padSection == .bookmarks) {
                        router.padSection = .bookmarks
                    }
                    SidebarItem(icon: "clock", title: "History", selected: router.padSection == .history) {
                        router.padSection = .history
                    }
                    SidebarItem(icon: "arrow.down.circle", title: "Downloads",
                                selected: router.padSection == .downloads,
                                progress: downloads.overallProgress) {
                        router.padSection = .downloads
                    }

                    Rectangle().fill(Theme.stroke).frame(height: 1)
                        .padding(.vertical, 12)
                        .padding(.horizontal, 8)

                    workspacesHeader
                    if workspacesExpanded {
                        ForEach(store.workspaces) { ws in
                            WorkspaceSidebarRow(workspace: ws,
                                                active: ws.id == store.activeWorkspace.id) {
                                withAnimation(.easeInOut(duration: 0.2)) { store.setActiveWorkspace(ws.id) }
                                Haptics.light()
                            }
                            .contextMenu {
                                Button { router.showBrowser(); tabs.requestOpenAll(ws) } label: {
                                    Label("Open All Websites", systemImage: "square.stack.3d.up")
                                }
                                Button { router.present(.workspaceDetail(ws.id)) } label: {
                                    Label("Edit Collection", systemImage: "pencil")
                                }
                                if store.workspaces.count > 1 {
                                    Button(role: .destructive) { workspaceToDelete = ws } label: {
                                        Label("Delete", systemImage: "trash")
                                    }
                                }
                            }
                            .transition(.opacity)
                        }
                        Button {
                            newWorkspaceName = ""
                            showNewWorkspace = true
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "plus").font(.system(size: 12, weight: .regular))
                                ConsoleLabel(text: "New collection", color: Theme.textSecondary)
                            }
                            .foregroundStyle(Theme.textSecondary)
                            .frame(maxWidth: .infinity, minHeight: 36 * Theme.density)
                            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(Theme.strokeStrong, style: StrokeStyle(lineWidth: 1, dash: [3, 3])))
                        }
                        .buttonStyle(PressableButtonStyle())
                        .padding(.top, 8)
                        .padding(.horizontal, 8)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 16)
            }

            Rectangle().fill(Theme.stroke).frame(height: 1).padding(.horizontal, 18)
            SidebarItem(icon: "gearshape", title: "Settings", selected: false) {
                router.present(.settings)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
        }
        .background(Theme.sidebar.ignoresSafeArea())
        .alert("New Collection", isPresented: $showNewWorkspace) {
            TextField("Name", text: $newWorkspaceName)
            Button("Create") {
                let id = store.addWorkspace(name: newWorkspaceName)
                store.setActiveWorkspace(id)
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Group websites you open together, like Study or Work.")
        }
        .confirmationDialog("Delete “\(workspaceToDelete?.name ?? "")”?",
                            isPresented: Binding(get: { workspaceToDelete != nil },
                                                 set: { if !$0 { workspaceToDelete = nil } }),
                            titleVisibility: .visible) {
            Button("Delete Collection", role: .destructive) {
                if let ws = workspaceToDelete { store.deleteWorkspace(ws.id) }
                workspaceToDelete = nil
            }
        } message: {
            Text("Its websites will be removed. Your tabs stay open.")
        }
    }

    private var workspacesHeader: some View {
        Button {
            withAnimation(.easeOut(duration: 0.2)) { workspacesExpanded.toggle() }
        } label: {
            HStack(spacing: 8) {
                ConsoleLabel(text: "Collections")
                BracketCount(count: store.workspaces.count, color: Theme.textTertiary, size: 11)
                Spacer()
                Image(systemName: "chevron.down")
                    .font(.system(size: 11, weight: .regular))
                    .foregroundStyle(Theme.textTertiary)
                    .rotationEffect(.degrees(workspacesExpanded ? 0 : -90))
            }
            .padding(.horizontal, 12)
            .frame(height: 32)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct SidebarItem: View {
    let icon: String
    let title: String
    var selected: Bool
    var badge: Int? = nil
    var progress: Double? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                ZStack {
                    if let progress {
                        ProgressRing(progress: progress, lineWidth: 1.5).frame(width: 22, height: 22)
                    }
                    Image(systemName: icon)
                        .font(.system(size: 14, weight: .regular))
                }
                .frame(width: 20)
                .foregroundStyle(selected ? Theme.accent : Theme.textSecondary)
                Text(title)
                    .font(.starz(14, selected ? .semibold : .medium))
                    .foregroundStyle(selected ? Theme.textPrimary : Theme.textSecondary)
                Spacer()
                if let badge, badge > 0 {
                    BracketCount(count: badge, color: Theme.textTertiary, size: 11)
                }
            }
            .padding(.horizontal, 12)
            .frame(height: 36 * Theme.density)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(selected ? Theme.surfaceHighlight : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
    }
}

private struct WorkspaceSidebarRow: View {
    let workspace: Workspace
    let active: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: workspace.icon)
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(active ? Theme.accent : Theme.textTertiary)
                    .frame(width: 20)
                Text(workspace.name.uppercased())
                    .font(.starz(12, active ? .semibold : .medium))
                    .tracking(0.8)
                    .foregroundStyle(active ? Theme.textPrimary : Theme.textSecondary)
                    .lineLimit(1)
                Spacer()
                BracketCount(count: workspace.shortcuts.count,
                             color: active ? Theme.accent : Theme.textTertiary, size: 11)
            }
            .padding(.horizontal, 12)
            .frame(height: 36 * Theme.density)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(active ? Theme.surfaceHighlight : Color.clear)
            )
            .overlay(alignment: .leading) {
                if active { Rectangle().fill(Theme.accent).frame(width: 2, height: 16) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
    }
}

// MARK: - Tab strip

private struct PadTabStrip: View {
    @EnvironmentObject private var tabs: TabManager
    @EnvironmentObject private var router: Router

    var body: some View {
        HStack(spacing: 6) {
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(tabs.tabs) { tab in
                            PadTabChip(tab: tab,
                                       selected: tab.id == tabs.selectedTabID && router.padSection == .browser,
                                       onSelect: {
                                           tabs.select(tab)
                                           router.padSection = .browser
                                       },
                                       onClose: {
                                           withAnimation(.easeOut(duration: 0.2)) { tabs.close(tab) }
                                       })
                            .id(tab.id)
                            .contextMenu {
                                Button { tabs.close(tab) } label: { Label("Close Tab", systemImage: "xmark") }
                                Button { tabs.closeOthers(than: tab) } label: {
                                    Label("Close Other Tabs", systemImage: "xmark.square")
                                }
                            }
                            .transition(.opacity)
                        }
                    }
                    .padding(.leading, 12)
                    .animation(.easeOut(duration: 0.2), value: tabs.tabs.map(\.id))
                }
                .onChange(of: tabs.selectedTabID) { _, id in
                    withAnimation { proxy.scrollTo(id, anchor: .center) }
                }
            }

            Button {
                tabs.newTab()
                router.padSection = .browser
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 16, weight: .regular))
                    .foregroundStyle(Theme.textSecondary)
                    .frame(width: 36 * Theme.density, height: 36 * Theme.density)
            }
            .buttonStyle(ToolbarIconStyle())
            .keyboardShortcut("t", modifiers: .command)
            .contextMenu {
                Button { tabs.newTab(isPrivate: true); router.padSection = .browser } label: {
                    Label("New Private Tab", systemImage: "eye.slash")
                }
            }
            .padding(.trailing, 10)

            // Hidden keyboard shortcuts.
            Button("") { tabs.close(tabs.selectedTab) }
                .keyboardShortcut("w", modifiers: .command)
                .frame(width: 0, height: 0)
                .opacity(0)
            Button("") { tabs.newTab(isPrivate: true); router.padSection = .browser }
                .keyboardShortcut("n", modifiers: [.command, .shift])
                .frame(width: 0, height: 0)
                .opacity(0)
        }
        .padding(.top, 8)
        .padding(.bottom, 4)
        .background(Theme.sidebar)
    }
}

private struct PadTabChip: View {
    @ObservedObject var tab: BrowserTab
    let selected: Bool
    let onSelect: () -> Void
    let onClose: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Group {
                if tab.isPrivate {
                    Image(systemName: "eye.slash").foregroundStyle(Theme.privateTint)
                } else if tab.url == nil && tab.pendingURL == nil {
                    StarShape().fill(Theme.accent).frame(width: 12, height: 12)
                } else {
                    Image(systemName: IconGuess.symbol(for: tab.currentOrPendingURL))
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            .font(.system(size: 12, weight: .regular))
            .frame(width: 16)

            Text(tab.displayTitle)
                .font(.starz(13, selected ? .semibold : .medium))
                .foregroundStyle(selected ? Theme.textPrimary : Theme.textSecondary)
                .lineLimit(1)

            Spacer(minLength: 4)

            if tab.isLoading {
                ProgressView().controlSize(.mini).tint(Theme.accent)
            }
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .regular))
                    .foregroundStyle(Theme.textSecondary)
                    .frame(width: 22, height: 22)
            }
            .buttonStyle(.plain)
        }
        .padding(.leading, 12)
        .padding(.trailing, 6)
        .frame(width: 188, height: 34 * Theme.density)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(selected ? Theme.surfaceRaised : Color.clear)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(selected ? Theme.strokeStrong : Theme.stroke)
        )
        .overlay(alignment: .top) {
            if selected { Rectangle().fill(Theme.accent).frame(height: 1).padding(.horizontal, 8) }
        }
        .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .onTapGesture(perform: onSelect)
    }
}

// MARK: - Toolbar

private struct PadToolbar: View {
    @ObservedObject var tab: BrowserTab
    @Binding var sidebarVisible: Bool
    @EnvironmentObject private var router: Router
    @EnvironmentObject private var tabs: TabManager

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                ToolbarIconButton(systemName: "sidebar.left", iconSize: 18) {
                    withAnimation(.easeOut(duration: 0.2)) { sidebarVisible.toggle() }
                }
                ToolbarIconButton(systemName: "arrow.left", enabled: tab.canGoBack || (tab.showingHome && tab.url != nil)) {
                    tab.goBack()
                }
                .keyboardShortcut("[", modifiers: .command)
                ToolbarIconButton(systemName: "arrow.right", enabled: tab.canGoForward) { tab.goForward() }
                    .keyboardShortcut("]", modifiers: .command)
                ToolbarIconButton(systemName: tab.isLoading ? "xmark" : "arrow.clockwise",
                                  enabled: !tab.showingHome) {
                    tab.isLoading ? tab.stop() : tab.reload()
                }
                .keyboardShortcut("r", modifiers: .command)

                AddressField(tab: tab, height: 42, showsBookmark: true)
                    .padding(.horizontal, 8)
                    .frame(maxWidth: 820)

                MediaFoundButton(tab: tab)
                ToolbarIconButton(systemName: "ellipsis", iconSize: 18) { router.showPadMenu = true }
                    .rotationEffect(.degrees(90))
                    .popover(isPresented: $router.showPadMenu, arrowEdge: .top) {
                        MenuSheet()
                            .frame(width: 380, height: 580)
                            .presentationBackground(Theme.surface)
                            .preferredColorScheme(.dark)
                            .tint(Theme.accent)
                    }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .animation(.easeOut(duration: 0.2), value: tab.detectedMedia.isEmpty)
            LoadingBar(progress: tab.progress, isLoading: tab.isLoading)
        }
        .background(Theme.background)
    }
}
