import SwiftUI

/// iPhone layout: start page with bottom navigation, or a page with address bar + toolbar.
struct PhoneRootView: View {
    @EnvironmentObject private var tabs: TabManager
    @EnvironmentObject private var router: Router

    var body: some View {
        PhoneBrowserView(tab: tabs.selectedTab)
            .fullScreenCover(isPresented: $router.showTabSwitcher) {
                TabSwitcherView(embedded: false)
                    .preferredColorScheme(.dark)
                    .tint(Theme.accent)
            }
    }
}

private struct PhoneBrowserView: View {
    @ObservedObject var tab: BrowserTab

    private var showsPage: Bool { !tab.showingHome }

    var body: some View {
        VStack(spacing: 0) {
            if showsPage {
                PhoneTopBar(tab: tab)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
            ZStack {
                WebViewContainer(webView: tab.webView)
                    .opacity(showsPage ? 1 : 0)
                if !showsPage {
                    HomeView(tab: tab, wide: false)
                        .transition(.opacity)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            if showsPage {
                PhoneBrowsingBar(tab: tab)
            } else {
                PhoneHomeBar(tab: tab)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: showsPage)
        .background(Theme.background.ignoresSafeArea())
        .ignoresSafeArea(.keyboard, edges: .bottom)
    }
}

private struct PhoneTopBar: View {
    @ObservedObject var tab: BrowserTab

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                AddressField(tab: tab, height: 42, showsReload: true)
                MediaFoundButton(tab: tab)
            }
            .padding(.horizontal, 12)
            .padding(.top, 4)
            .padding(.bottom, 8)
            .animation(.spring(response: 0.3, dampingFraction: 0.8), value: tab.detectedMedia.isEmpty)
            LoadingBar(progress: tab.progress, isLoading: tab.isLoading)
        }
        .background(Theme.background)
    }
}

/// Toolbar shown while a page is open.
private struct PhoneBrowsingBar: View {
    @ObservedObject var tab: BrowserTab
    @EnvironmentObject private var tabs: TabManager
    @EnvironmentObject private var router: Router

    var body: some View {
        HStack(spacing: 0) {
            ToolbarIconButton(systemName: "chevron.backward", enabled: tab.canGoBack, iconSize: 19) { tab.goBack() }
                .frame(maxWidth: .infinity)
            ToolbarIconButton(systemName: "chevron.forward", enabled: tab.canGoForward, iconSize: 19) { tab.goForward() }
                .frame(maxWidth: .infinity)
            ToolbarIconButton(systemName: "house", iconSize: 19) {
                withAnimation(.easeInOut(duration: 0.25)) { tab.goHome() }
            }
            .frame(maxWidth: .infinity)
            Button { router.showTabs() } label: {
                TabCountIcon(count: tabs.tabList(isPrivate: tab.isPrivate).count,
                             color: tab.isPrivate ? Theme.privateTint : Theme.textPrimary)
            }
            .buttonStyle(ToolbarIconStyle())
            .frame(maxWidth: .infinity)
            ToolbarIconButton(systemName: "ellipsis", iconSize: 19) { router.present(.menu) }
                .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 6)
        .frame(height: 50)
        .background(Theme.background.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) { Rectangle().fill(Theme.stroke).frame(height: 1) }
    }
}

/// Bottom navigation on the start page (matches the reference design).
private struct PhoneHomeBar: View {
    @ObservedObject var tab: BrowserTab
    @EnvironmentObject private var tabs: TabManager
    @EnvironmentObject private var router: Router
    @EnvironmentObject private var downloads: DownloadManager

    var body: some View {
        HStack(spacing: 0) {
            HomeBarItem(icon: "house.fill", title: "Home", selected: true) {}
            HomeBarItem(icon: "square.on.square", title: "Tabs",
                        badge: tabs.tabList(isPrivate: tab.isPrivate).count) { router.showTabs() }
            HomeBarItem(icon: "bookmark", title: "Bookmarks") { router.present(.bookmarks) }
            HomeBarItem(icon: "arrow.down.to.line", title: "Downloads",
                        progress: downloads.overallProgress) { router.present(.downloads) }
            HomeBarItem(icon: "ellipsis", title: "Menu") { router.present(.menu) }
        }
        .padding(.top, 8)
        .padding(.bottom, 2)
        .background(Theme.background.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) { Rectangle().fill(Theme.stroke).frame(height: 1) }
    }
}

private struct HomeBarItem: View {
    let icon: String
    let title: String
    var selected = false
    var badge: Int? = nil
    var progress: Double? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                ZStack(alignment: .topTrailing) {
                    ZStack {
                        if let progress {
                            ProgressRing(progress: progress, lineWidth: 2)
                                .frame(width: 30, height: 30)
                        }
                        Image(systemName: icon)
                            .font(.system(size: 20, weight: .regular))
                            .foregroundStyle(selected ? Theme.accent : Theme.textPrimary)
                    }
                    .frame(width: 34, height: 28)
                    if let badge, badge > 0 {
                        CountBadge(count: badge)
                            .scaleEffect(0.78)
                            .offset(x: 9, y: -8)
                    }
                }
                Text(title)
                    .font(.starz(11, .medium))
                    .foregroundStyle(selected ? Theme.accent : Theme.textSecondary)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
    }
}
