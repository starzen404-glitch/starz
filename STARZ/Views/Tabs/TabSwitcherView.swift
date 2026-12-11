import SwiftUI

/// Open tabs: a list on iPhone, a grid of previews on iPad; normal and private tabs separately.
struct TabSwitcherView: View {
    var embedded: Bool

    @EnvironmentObject private var tabs: TabManager
    @EnvironmentObject private var router: Router
    @Environment(\.dismiss) private var dismiss
    @State private var showPrivate = false
    @State private var confirmCloseAll = false

    private var visibleTabs: [BrowserTab] { tabs.tabList(isPrivate: showPrivate) }

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                if embedded {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 200), spacing: 12)], spacing: 12) {
                        ForEach(visibleTabs) { tab in
                            TabCard(tab: tab,
                                    isSelected: tab.id == tabs.selectedTabID,
                                    onSelect: { select(tab) },
                                    onClose: { close(tab) })
                            .transition(.opacity)
                        }
                    }
                    .padding(16)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(visibleTabs.enumerated()), id: \.element.id) { index, tab in
                            TabRow(tab: tab, index: index + 1,
                                   isSelected: tab.id == tabs.selectedTabID,
                                   onSelect: { select(tab) },
                                   onClose: { close(tab) })
                            .transition(.opacity)
                            if index < visibleTabs.count - 1 {
                                Rectangle().fill(Theme.stroke).frame(height: 1).padding(.leading, 44)
                            }
                        }
                    }
                    .starzCard(radius: 12)
                    .padding(16)
                }
            }
            .animation(.easeOut(duration: 0.2), value: visibleTabs.map(\.id))
            .overlay {
                if visibleTabs.isEmpty {
                    EmptyStateView(icon: showPrivate ? "eye.slash" : "square.on.square",
                                   title: showPrivate ? "No private tabs" : "No tabs",
                                   message: showPrivate
                                   ? "Private tabs don't save history, and their cookies and site data are erased when you close them."
                                   : "Open a new tab to start browsing.")
                }
            }
            footer
        }
        .background(Theme.background.ignoresSafeArea())
        .onAppear {
            showPrivate = tabs.selectedTab.isPrivate
            tabs.selectedTab.captureSnapshot()
        }
        .confirmationDialog("Close all \(showPrivate ? "private " : "")tabs?",
                            isPresented: $confirmCloseAll, titleVisibility: .visible) {
            Button("Close \(visibleTabs.count) Tabs", role: .destructive) {
                withAnimation(.easeOut(duration: 0.2)) { tabs.closeAll(isPrivate: showPrivate) }
            }
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            HStack(spacing: 8) {
                ConsoleLabel(text: showPrivate ? "Private" : "Tabs", color: Theme.textPrimary, size: 13)
                BracketCount(count: visibleTabs.count, color: Theme.accent, size: 13)
            }
            Spacer()
            ModeToggle(showPrivate: $showPrivate,
                       normalCount: tabs.tabList(isPrivate: false).count,
                       privateCount: tabs.tabList(isPrivate: true).count)
            if !embedded {
                Button { finish() } label: { ConsoleLabel(text: "Done", color: Theme.accent) }
                    .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 4)
    }

    private var footer: some View {
        HStack(spacing: 8) {
            Button("Close All") { confirmCloseAll = true }
                .buttonStyle(SecondaryPillButtonStyle(height: 40))
                .disabled(visibleTabs.isEmpty)
                .opacity(visibleTabs.isEmpty ? 0.5 : 1)
            Button {
                let tab = tabs.newTab(isPrivate: showPrivate)
                tabs.select(tab)
                finish()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus").font(.system(size: 12, weight: .regular))
                    Text(showPrivate ? "New Private Tab" : "New Tab")
                }
            }
            .buttonStyle(PrimaryPillButtonStyle(height: 40))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Theme.background)
        .overlay(alignment: .top) { Rectangle().fill(Theme.stroke).frame(height: 1) }
    }

    private func close(_ tab: BrowserTab) {
        withAnimation(.easeOut(duration: 0.2)) { tabs.close(tab) }
    }

    private func select(_ tab: BrowserTab) {
        tabs.select(tab)
        finish()
    }

    private func finish() {
        if embedded {
            router.padSection = .browser
        } else {
            dismiss()
        }
    }
}

private struct ModeToggle: View {
    @Binding var showPrivate: Bool
    let normalCount: Int
    let privateCount: Int

    var body: some View {
        HStack(spacing: 0) {
            segment(icon: "square.on.square", count: normalCount, isPrivate: false)
            segment(icon: "eye.slash", count: privateCount, isPrivate: true)
        }
        .padding(2)
        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Theme.stroke))
    }

    private func segment(icon: String, count: Int, isPrivate: Bool) -> some View {
        let selected = showPrivate == isPrivate
        return Button {
            withAnimation(.easeOut(duration: 0.15)) { showPrivate = isPrivate }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: icon).font(.system(size: 11, weight: .regular))
                Text("\(count)").font(.starzMono(12)).monospacedDigit()
            }
            .foregroundStyle(selected ? (isPrivate ? Theme.privateTint : Theme.accent) : Theme.textTertiary)
            .padding(.horizontal, 10)
            .frame(height: 28 * Theme.density)
            .background(RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(selected ? Theme.surfaceHighlight : Color.clear))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isPrivate ? "Private tabs, \(count)" : "Tabs, \(count)")
    }
}

/// One tab as a list row (iPhone): number, site icon, title and address, close.
private struct TabRow: View {
    @ObservedObject var tab: BrowserTab
    let index: Int
    let isSelected: Bool
    let onSelect: () -> Void
    let onClose: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Text(String(format: "%02d", index))
                .font(.starzMono(11))
                .foregroundStyle(isSelected ? Theme.accent : Theme.textTertiary)
                .frame(width: 22, alignment: .leading)
            Image(systemName: tab.isPrivate ? "eye.slash" : IconGuess.symbol(for: tab.currentOrPendingURL))
                .font(.system(size: 13, weight: .regular))
                .foregroundStyle(tab.isPrivate ? Theme.privateTint : Theme.textSecondary)
                .frame(width: 16)
            VStack(alignment: .leading, spacing: 2) {
                Text(tab.displayTitle)
                    .font(.starz(14, isSelected ? .semibold : .medium))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                if let url = tab.currentOrPendingURL {
                    Text(URLHelpers.displayHost(url))
                        .font(.starzMono(11))
                        .foregroundStyle(Theme.textTertiary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .regular))
                    .foregroundStyle(Theme.textSecondary)
                    .frame(width: 32, height: 32)
                    .contentShape(Rectangle())
            }
            .buttonStyle(ToolbarIconStyle())
            .accessibilityLabel("Close tab")
        }
        .padding(.leading, 12)
        .padding(.trailing, 4)
        .frame(minHeight: 48 * Theme.density)
        .background(isSelected ? Theme.surfaceHighlight : Color.clear)
        .overlay(alignment: .leading) {
            if isSelected { Rectangle().fill(Theme.accent).frame(width: 2) }
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: onSelect)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}

private struct TabCard: View {
    @ObservedObject var tab: BrowserTab
    let isSelected: Bool
    let onSelect: () -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: tab.isPrivate ? "eye.slash" : IconGuess.symbol(for: tab.currentOrPendingURL))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(tab.isPrivate ? Theme.privateTint : Theme.textSecondary)
                Text(tab.displayTitle)
                    .font(.starz(13, .semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                Spacer(minLength: 4)
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .regular))
                        .foregroundStyle(Theme.textSecondary)
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close tab")
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)

            preview
                .frame(maxWidth: .infinity)
                .frame(height: 180)
                .clipped()
        }
        .background(Theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(isSelected ? Theme.accent : Theme.stroke, lineWidth: 1)
        )
        .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .onTapGesture(perform: onSelect)
    }

    @ViewBuilder
    private var preview: some View {
        if tab.url == nil && tab.pendingURL == nil || (tab.showingHome && tab.snapshot == nil) {
            ZStack {
                Theme.background
                VStack(spacing: 8) {
                    StarLogo(size: 18)
                    ConsoleLabel(text: "STARZ", color: Theme.textTertiary)
                }
            }
        } else if let snapshot = tab.snapshot {
            Image(uiImage: snapshot)
                .resizable()
                .scaledToFill()
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        } else {
            ZStack {
                Theme.surfaceRaised
                VStack(spacing: 10) {
                    Image(systemName: IconGuess.symbol(for: tab.currentOrPendingURL))
                        .font(.system(size: 28, weight: .light))
                        .foregroundStyle(Theme.textSecondary)
                    Text(URLHelpers.displayHost(tab.currentOrPendingURL))
                        .font(.starz(13, .medium))
                        .foregroundStyle(Theme.textTertiary)
                        .lineLimit(1)
                        .padding(.horizontal, 10)
                }
            }
        }
    }
}
