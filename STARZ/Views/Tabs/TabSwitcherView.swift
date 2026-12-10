import SwiftUI

/// Grid of open tabs, with separate normal and private groups.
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
                LazyVGrid(columns: [GridItem(.adaptive(minimum: embedded ? 210 : 150), spacing: 14)],
                          spacing: 14) {
                    ForEach(visibleTabs) { tab in
                        TabCard(tab: tab,
                                isSelected: tab.id == tabs.selectedTabID,
                                onSelect: { select(tab) },
                                onClose: {
                                    withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) { tabs.close(tab) }
                                })
                        .transition(.scale(scale: 0.85).combined(with: .opacity))
                    }
                }
                .padding(16)
                .animation(.spring(response: 0.35, dampingFraction: 0.85), value: visibleTabs.map(\.id))
            }
            .overlay {
                if visibleTabs.isEmpty {
                    EmptyStateView(icon: showPrivate ? "eye.slash" : "square.on.square",
                                   title: showPrivate ? "No Private Tabs" : "No Tabs",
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
                withAnimation { tabs.closeAll(isPrivate: showPrivate) }
            }
        }
    }

    private var header: some View {
        HStack {
            Text(embedded ? "Tabs" : "")
                .font(.starz(22, .bold))
                .foregroundStyle(Theme.textPrimary)
                .frame(minWidth: embedded ? 80 : 0, alignment: .leading)
            Spacer()
            ModeToggle(showPrivate: $showPrivate,
                       normalCount: tabs.tabList(isPrivate: false).count,
                       privateCount: tabs.tabList(isPrivate: true).count)
            Spacer()
            Color.clear.frame(width: embedded ? 80 : 0, height: 1)
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 4)
    }

    private var footer: some View {
        HStack {
            Button("Close All") { confirmCloseAll = true }
                .font(.starz(16, .medium))
                .foregroundStyle(visibleTabs.isEmpty ? Theme.textTertiary : Theme.danger)
                .disabled(visibleTabs.isEmpty)
                .frame(minWidth: 90, alignment: .leading)
            Spacer()
            Button {
                let tab = tabs.newTab(isPrivate: showPrivate)
                tabs.select(tab)
                finish()
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(Theme.onAccent)
                    .frame(width: 56, height: 56)
                    .background(Circle().fill(Theme.accentGradient))
                    .shadow(color: Theme.accent.opacity(0.3), radius: 12, y: 4)
            }
            .buttonStyle(PressableButtonStyle())
            .accessibilityLabel(showPrivate ? "New Private Tab" : "New Tab")
            Spacer()
            Button("Done") { finish() }
                .font(.starz(16, .semibold))
                .foregroundStyle(Theme.accent)
                .frame(minWidth: 90, alignment: .trailing)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 10)
        .background(Theme.background)
        .overlay(alignment: .top) { Rectangle().fill(Theme.stroke).frame(height: 1) }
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
    @Namespace private var namespace

    var body: some View {
        HStack(spacing: 4) {
            segment(title: "Tabs", count: normalCount, isPrivate: false)
            segment(title: "Private", count: privateCount, isPrivate: true)
        }
        .padding(4)
        .background(Capsule().fill(Theme.surface))
        .overlay(Capsule().strokeBorder(Theme.stroke))
    }

    private func segment(title: String, count: Int, isPrivate: Bool) -> some View {
        let selected = showPrivate == isPrivate
        return Button {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) { showPrivate = isPrivate }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: isPrivate ? "eye.slash" : "square.on.square")
                    .font(.system(size: 13, weight: .semibold))
                Text("\(title) \(count)")
                    .font(.starz(14, .semibold))
                    .monospacedDigit()
            }
            .foregroundStyle(selected ? Theme.onAccent : Theme.textSecondary)
            .padding(.horizontal, 14)
            .frame(height: 34)
            .background {
                if selected {
                    Capsule()
                        .fill(isPrivate ? AnyShapeStyle(Theme.privateTint) : AnyShapeStyle(Theme.accentGradient))
                        .matchedGeometryEffect(id: "mode", in: namespace)
                }
            }
        }
        .buttonStyle(.plain)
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
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(Theme.textSecondary)
                        .frame(width: 24, height: 24)
                        .background(Circle().fill(Theme.surfaceHighlight))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close tab")
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)

            preview
                .frame(maxWidth: .infinity)
                .frame(height: 200)
                .clipped()
        }
        .background(Theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(isSelected ? Theme.accent : Theme.stroke, lineWidth: isSelected ? 2 : 1)
        )
        .shadow(color: .black.opacity(0.3), radius: 10, y: 4)
        .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .onTapGesture(perform: onSelect)
    }

    @ViewBuilder
    private var preview: some View {
        if tab.url == nil && tab.pendingURL == nil || (tab.showingHome && tab.snapshot == nil) {
            ZStack {
                Theme.background
                VStack(spacing: 8) {
                    StarLogo(size: 30, animated: false)
                    Text("STARZ").font(.system(size: 14, weight: .semibold)).tracking(1.5)
                        .foregroundStyle(Theme.textSecondary)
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
