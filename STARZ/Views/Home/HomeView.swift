import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// The STARZ start page shown in every new tab.
struct HomeView: View {
    @ObservedObject var tab: BrowserTab
    var wide: Bool

    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var router: Router

    var body: some View {
        ScrollView {
            VStack(spacing: wide ? 30 : 22) {
                HomeHeader(tab: tab, wide: wide)
                HomeSearchField(tab: tab, wide: wide)
                QuickAccessSection(tab: tab, wide: wide)
                OpenAllRow(wide: wide)
                if store.settings.showRecentlyVisited && !tab.isPrivate {
                    RecentlyVisitedSection(tab: tab, wide: wide)
                }
                if tab.isPrivate {
                    PrivateNotice()
                }
            }
            .frame(maxWidth: wide ? 780 : .infinity)
            .padding(.horizontal, wide ? 40 : 18)
            .padding(.top, wide ? 28 : 8)
            .padding(.bottom, 36)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .background {
            ZStack(alignment: .top) {
                Theme.background
                if wide {
                    WaveLines()
                        .frame(height: 300)
                        .padding(.top, 20)
                } else {
                    RadialGradient(colors: [Theme.accent.opacity(0.10), .clear],
                                   center: .top, startRadius: 10, endRadius: 320)
                        .frame(height: 360)
                }
            }
            .ignoresSafeArea()
        }
    }
}

// MARK: - Header

private struct HomeHeader: View {
    @ObservedObject var tab: BrowserTab
    var wide: Bool
    @EnvironmentObject private var router: Router

    var body: some View {
        ZStack(alignment: .top) {
            BrandMark(style: .stacked,
                      subtitle: tab.isPrivate ? "Private Tab" : "Private Browser",
                      scale: wide ? 1.15 : 1)
                .padding(.top, wide ? 22 : 18)

            HStack(alignment: .top) {
                if tab.url != nil || tab.pendingURL != nil {
                    Button {
                        withAnimation(.easeInOut(duration: 0.25)) { tab.returnToPage() }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "chevron.backward")
                                .font(.system(size: 12, weight: .bold))
                            Text(URLHelpers.displayHost(tab.currentOrPendingURL))
                                .font(.starz(13, .semibold))
                                .lineLimit(1)
                        }
                        .foregroundStyle(Theme.textPrimary)
                        .padding(.horizontal, 12)
                        .frame(height: 34)
                        .frame(maxWidth: 150)
                        .background(Capsule().fill(Theme.surface))
                        .overlay(Capsule().strokeBorder(Theme.stroke))
                    }
                    .buttonStyle(PressableButtonStyle())
                }
                Spacer()
                if !wide {
                    Button { router.present(.settings) } label: {
                        Image(systemName: "gearshape")
                            .font(.system(size: 18, weight: .regular))
                            .foregroundStyle(Theme.textPrimary)
                            .frame(width: 42, height: 42)
                            .background(Circle().fill(Theme.surface))
                            .overlay(Circle().strokeBorder(Theme.stroke))
                    }
                    .buttonStyle(PressableButtonStyle())
                    .accessibilityLabel("Settings")
                }
            }
        }
    }
}

// MARK: - Search

private struct HomeSearchField: View {
    @ObservedObject var tab: BrowserTab
    var wide: Bool
    @State private var query = ""
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: wide ? 19 : 17, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
            TextField("", text: $query,
                      prompt: Text(wide ? "Search the web or enter a URL" : "Search or enter a URL")
                        .foregroundColor(Theme.textTertiary))
                .font(.starz(wide ? 17 : 16, .medium))
                .foregroundStyle(Theme.textPrimary)
                .focused($focused)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.webSearch)
                .submitLabel(.go)
                .onSubmit(go)
            if !query.isEmpty {
                Button { query = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.textTertiary)
                }
                .buttonStyle(.plain)
            } else {
                Button(action: pasteAndGo) {
                    Image(systemName: "doc.on.clipboard")
                        .font(.system(size: 17, weight: .regular))
                        .foregroundStyle(Theme.textSecondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Paste and Go")
            }
        }
        .padding(.horizontal, 18)
        .frame(height: wide ? 56 : 52)
        .background(Capsule().fill(Theme.surface))
        .overlay(Capsule().strokeBorder(focused ? Theme.accent.opacity(0.65) : Theme.strokeStrong, lineWidth: 1))
        .shadow(color: .black.opacity(0.25), radius: 12, y: 4)
        .padding(.horizontal, wide ? 30 : 0)
        .animation(.easeOut(duration: 0.2), value: focused)
    }

    private func go() {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        focused = false
        query = ""
        withAnimation(.easeInOut(duration: 0.25)) { tab.loadInput(text) }
    }

    private func pasteAndGo() {
        guard let text = UIPasteboard.general.string, !text.isEmpty else { return }
        query = text
        go()
    }
}

// MARK: - Quick access grid

private struct QuickAccessSection: View {
    @ObservedObject var tab: BrowserTab
    var wide: Bool
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var router: Router
    @EnvironmentObject private var tabs: TabManager
    @State private var editing = false
    @State private var dragging: Shortcut? = nil

    private var workspace: Workspace { store.activeWorkspace }
    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 12), count: wide ? 6 : 4)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle(title: "Quick Access",
                         actionTitle: editing ? "Done" : "Edit") {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { editing.toggle() }
            }
            if editing {
                Text("Tap a website to edit it. Drag to reorder. The pink check marks the websites Open All will open.")
                    .font(.starz(13, .regular))
                    .foregroundStyle(Theme.textSecondary)
                    .transition(.opacity)
            }

            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(workspace.shortcuts) { shortcut in
                    ShortcutTile(shortcut: shortcut, editing: editing, compact: !wide)
                        .onTapGesture { tap(shortcut) }
                        .contextMenu { contextMenu(for: shortcut) }
                        .onDrag {
                            dragging = shortcut
                            return NSItemProvider(object: shortcut.id.uuidString as NSString)
                        }
                        .onDrop(of: [UTType.text],
                                delegate: ShortcutDropDelegate(target: shortcut,
                                                               workspaceID: workspace.id,
                                                               dragging: $dragging,
                                                               store: store))
                        .overlay(alignment: .topLeading) {
                            if editing {
                                Button {
                                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                        store.deleteShortcut(shortcut.id, in: workspace.id)
                                    }
                                } label: {
                                    Image(systemName: "minus.circle.fill")
                                        .font(.system(size: 20))
                                        .symbolRenderingMode(.palette)
                                        .foregroundStyle(Theme.textPrimary, Theme.surfaceHighlight)
                                }
                                .buttonStyle(.plain)
                                .offset(x: -7, y: -7)
                                .transition(.scale.combined(with: .opacity))
                            }
                        }
                        .overlay(alignment: .topTrailing) {
                            if editing {
                                Button {
                                    store.setIncludeInOpenAll(!shortcut.includeInOpenAll,
                                                              shortcut: shortcut.id, in: workspace.id)
                                    Haptics.light()
                                } label: {
                                    Image(systemName: shortcut.includeInOpenAll ? "checkmark.circle.fill" : "circle")
                                        .font(.system(size: 19))
                                        .foregroundStyle(shortcut.includeInOpenAll ? Theme.accent : Theme.textTertiary)
                                        .background(Circle().fill(Theme.background).padding(2))
                                }
                                .buttonStyle(.plain)
                                .offset(x: 7, y: -7)
                                .transition(.scale.combined(with: .opacity))
                            }
                        }
                }
                AddShortcutTile(compact: !wide) {
                    router.present(.shortcutEditor(workspaceID: workspace.id, shortcutID: nil))
                }
            }
            .animation(.spring(response: 0.35, dampingFraction: 0.8), value: workspace.shortcuts)
        }
        .onChange(of: store.settings.activeWorkspaceID) { _, _ in editing = false }
    }

    private func tap(_ shortcut: Shortcut) {
        if editing {
            router.present(.shortcutEditor(workspaceID: workspace.id, shortcutID: shortcut.id))
        } else if let url = URLHelpers.webURL(from: shortcut.url) {
            withAnimation(.easeInOut(duration: 0.25)) { tab.load(url) }
        }
    }

    @ViewBuilder
    private func contextMenu(for shortcut: Shortcut) -> some View {
        if let url = URLHelpers.webURL(from: shortcut.url) {
            Button { tab.load(url) } label: { Label("Open", systemImage: "arrow.up.right.square") }
            Button { tabs.newTab(url: url, isPrivate: tab.isPrivate, select: false); tabs.showToast("Opened in a background tab", icon: "plus.square.on.square") } label: {
                Label("Open in New Tab", systemImage: "plus.square.on.square")
            }
            Button { tabs.newTab(url: url, isPrivate: true) } label: {
                Label("Open in Private Tab", systemImage: "eye.slash")
            }
        }
        Divider()
        Button {
            store.setIncludeInOpenAll(!shortcut.includeInOpenAll, shortcut: shortcut.id, in: workspace.id)
        } label: {
            Label(shortcut.includeInOpenAll ? "Remove from Open All" : "Include in Open All",
                  systemImage: shortcut.includeInOpenAll ? "minus.circle" : "checkmark.circle")
        }
        Button {
            router.present(.shortcutEditor(workspaceID: workspace.id, shortcutID: shortcut.id))
        } label: { Label("Edit", systemImage: "pencil") }
        Button(role: .destructive) {
            store.deleteShortcut(shortcut.id, in: workspace.id)
        } label: { Label("Delete", systemImage: "trash") }
    }
}

struct ShortcutTile: View {
    let shortcut: Shortcut
    var editing: Bool = false
    var compact: Bool = true

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: shortcut.icon)
                .font(.system(size: compact ? 22 : 24, weight: .regular))
                .foregroundStyle(Theme.textPrimary)
                .frame(height: 28)
            Text(shortcut.title)
                .font(.starz(12, .medium))
                .foregroundStyle(Theme.textPrimary.opacity(0.9))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity)
        .frame(height: compact ? 80 : 86)
        .starzCard(radius: 16, fill: Theme.surface)
        .opacity(editing && !shortcut.includeInOpenAll ? 0.55 : 1)
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

private struct AddShortcutTile: View {
    var compact: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: "plus")
                    .font(.system(size: 22, weight: .light))
                    .foregroundStyle(Theme.textPrimary)
                    .frame(height: 28)
                Text("Add")
                    .font(.starz(12, .medium))
                    .foregroundStyle(Theme.textPrimary.opacity(0.9))
            }
            .frame(maxWidth: .infinity)
            .frame(height: compact ? 80 : 86)
            .starzCard(radius: 16, fill: Theme.surface.opacity(0.6))
        }
        .buttonStyle(PressableButtonStyle())
    }
}

@MainActor
private struct ShortcutDropDelegate: DropDelegate {
    let target: Shortcut
    let workspaceID: UUID
    @Binding var dragging: Shortcut?
    let store: AppStore

    func dropEntered(info: DropInfo) {
        guard let dragging, dragging.id != target.id else { return }
        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
            store.moveShortcut(dragging.id, onto: target.id, in: workspaceID)
        }
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: .move)
    }

    func performDrop(info: DropInfo) -> Bool {
        dragging = nil
        return true
    }
}

// MARK: - Open All + workspace picker

private struct OpenAllRow: View {
    var wide: Bool
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var tabs: TabManager

    var body: some View {
        let layout = wide ? AnyLayout(HStackLayout(spacing: 14)) : AnyLayout(VStackLayout(spacing: 12))
        layout {
            OpenAllButton()
            WorkspacePicker()
        }
    }
}

struct OpenAllButton: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var tabs: TabManager
    @State private var pulse = false

    var body: some View {
        let workspace = store.activeWorkspace
        let count = workspace.openAllCount
        Button {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { pulse.toggle() }
            tabs.openAll(workspace)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "square.stack.3d.up")
                    .font(.system(size: 18, weight: .semibold))
                Text("Open All Websites")
                Text("\(count)")
                    .font(.system(size: 12, weight: .bold))
                    .monospacedDigit()
                    .padding(.horizontal, 7)
                    .frame(minHeight: 20)
                    .background(Capsule().fill(Theme.onAccent.opacity(0.14)))
                Spacer(minLength: 0)
                Image(systemName: "play.fill")
                    .font(.system(size: 14, weight: .bold))
                    .scaleEffect(pulse ? 1.25 : 1)
            }
            .padding(.horizontal, 22)
        }
        .buttonStyle(PrimaryPillButtonStyle())
        .disabled(count == 0)
        .opacity(count == 0 ? 0.55 : 1)
        .accessibilityHint("Opens every selected website in \(workspace.name) in its own tab")
    }
}

struct WorkspacePicker: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var router: Router

    var body: some View {
        Menu {
            ForEach(store.workspaces) { ws in
                Button {
                    withAnimation(.easeInOut(duration: 0.25)) { store.setActiveWorkspace(ws.id) }
                    Haptics.light()
                } label: {
                    if ws.id == store.activeWorkspace.id {
                        Label(ws.name, systemImage: "checkmark")
                    } else {
                        Label(ws.name, systemImage: ws.icon)
                    }
                }
            }
            Divider()
            Button { router.present(.workspaces) } label: {
                Label("Manage Workspaces", systemImage: "slider.horizontal.3")
            }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "square.stack.3d.up")
                    .font(.system(size: 17, weight: .regular))
                    .foregroundStyle(Theme.textSecondary)
                (Text("Workspace: ").foregroundColor(Theme.textSecondary)
                 + Text(store.activeWorkspace.name).foregroundColor(Theme.textPrimary).fontWeight(.semibold))
                    .font(.starz(16, .medium))
                    .lineLimit(1)
                Spacer(minLength: 0)
                Image(systemName: "chevron.down")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.textSecondary)
            }
            .padding(.horizontal, 22)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(Capsule().fill(Theme.surface))
            .overlay(Capsule().strokeBorder(Theme.strokeStrong, lineWidth: 1))
            .contentShape(Capsule())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
    }
}

// MARK: - Recently visited

private struct RecentlyVisitedSection: View {
    @ObservedObject var tab: BrowserTab
    var wide: Bool
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var router: Router

    var body: some View {
        let recent = store.recentHistory(limit: wide ? 4 : 3)
        if !recent.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                SectionTitle(title: "Recently Visited", icon: "clock", actionTitle: "See All") {
                    router.present(.history)
                }
                VStack(spacing: 0) {
                    ForEach(Array(recent.enumerated()), id: \.element.id) { index, entry in
                        Button {
                            if let url = URL(string: entry.url) {
                                withAnimation(.easeInOut(duration: 0.25)) { tab.load(url) }
                            }
                        } label: {
                            RecentRow(entry: entry, showsChevron: wide)
                        }
                        .buttonStyle(PressableButtonStyle())
                        if index < recent.count - 1 {
                            Rectangle().fill(Theme.stroke).frame(height: 1).padding(.leading, 56)
                        }
                    }
                }
                .starzCard(radius: 16)
            }
        }
    }
}

private struct RecentRow: View {
    let entry: HistoryEntry
    var showsChevron: Bool

    var body: some View {
        let url = URL(string: entry.url)
        HStack(spacing: 14) {
            Image(systemName: IconGuess.symbol(for: url))
                .font(.system(size: 18, weight: .regular))
                .foregroundStyle(Theme.textSecondary)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(URLHelpers.displayHost(url))
                    .font(.starz(15, .medium))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                if !entry.title.isEmpty {
                    Text(entry.title)
                        .font(.starz(12, .regular))
                        .foregroundStyle(Theme.textTertiary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            Text(RelativeTime.string(from: entry.date))
                .font(.starz(13, .regular))
                .foregroundStyle(Theme.textSecondary)
            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.textTertiary)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
    }
}

private struct PrivateNotice: View {
    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: "eye.slash")
                .font(.system(size: 20, weight: .medium))
                .foregroundStyle(Theme.privateTint)
            VStack(alignment: .leading, spacing: 4) {
                Text("You're browsing privately")
                    .font(.starz(15, .semibold))
                    .foregroundStyle(Theme.textPrimary)
                Text("Private tabs don't save history, and their cookies and site data are erased when you close the last private tab.")
                    .font(.starz(13, .regular))
                    .foregroundStyle(Theme.textSecondary)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .starzCard(radius: 16)
    }
}
