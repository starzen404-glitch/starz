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
            VStack(alignment: .leading, spacing: 24) {
                HomeHeader(tab: tab, wide: wide)
                HomeSearchField(tab: tab, wide: wide)
                CollectionsSection()
                OpenAllButton()
                QuickAccessSection(tab: tab, wide: wide)
                if store.settings.showRecentlyVisited && !tab.isPrivate {
                    RecentlyVisitedSection(tab: tab, wide: wide)
                }
                if tab.isPrivate {
                    PrivateNotice()
                }
            }
            .frame(maxWidth: wide ? 720 : .infinity)
            .padding(.horizontal, wide ? 32 : 16)
            .padding(.top, wide ? 24 : 8)
            .padding(.bottom, 32)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.background.ignoresSafeArea())
    }
}

// MARK: - Header

private struct HomeHeader: View {
    @ObservedObject var tab: BrowserTab
    var wide: Bool
    @EnvironmentObject private var router: Router

    var body: some View {
        HStack(spacing: 8) {
            StarLogo(size: 16)
            Text("STARZ")
                .font(.starz(15, .semibold))
                .tracking(3)
                .foregroundStyle(Theme.textPrimary)
            if tab.isPrivate {
                ConsoleLabel(text: "Private", color: Theme.privateTint, size: 10)
            }
            Spacer()
            if tab.url != nil || tab.pendingURL != nil {
                Button {
                    withAnimation(.easeOut(duration: 0.2)) { tab.returnToPage() }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "chevron.backward")
                            .font(.system(size: 11, weight: .semibold))
                        Text(URLHelpers.displayHost(tab.currentOrPendingURL))
                            .font(.starz(12, .medium))
                            .lineLimit(1)
                    }
                    .foregroundStyle(Theme.textSecondary)
                    .padding(.horizontal, 10)
                    .frame(height: 32 * Theme.density)
                    .frame(maxWidth: 160)
                    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Theme.stroke))
                }
                .buttonStyle(PressableButtonStyle())
            }
            if !wide {
                ToolbarIconButton(systemName: "gearshape", size: 36, iconSize: 17,
                                  iconColor: Theme.textSecondary) { router.present(.settings) }
                    .accessibilityLabel("Settings")
            }
        }
        .frame(minHeight: 40)
    }
}

// MARK: - Search

private struct HomeSearchField: View {
    @ObservedObject var tab: BrowserTab
    var wide: Bool
    @State private var query = ""
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 15, weight: .regular))
                .foregroundStyle(Theme.textSecondary)
            TextField("", text: $query,
                      prompt: Text(wide ? "Search the web or enter a URL" : "Search or enter a URL")
                        .foregroundColor(Theme.textTertiary))
                .font(.starz(15, .regular))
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
                        .font(.system(size: 15, weight: .regular))
                        .foregroundStyle(Theme.textSecondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Paste and Go")
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 44 * Theme.density)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.surface))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
            .strokeBorder(focused ? Theme.accent.opacity(0.6) : Theme.strokeStrong, lineWidth: 1))
        .animation(.easeOut(duration: 0.15), value: focused)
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
        Array(repeating: GridItem(.flexible(), spacing: 8), count: wide ? 6 : 4)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                SectionTitle(title: workspace.name, actionTitle: editing ? "Done" : "Edit") {
                    withAnimation(.easeOut(duration: 0.2)) { editing.toggle() }
                }
            }
            if editing {
                Text("Tap a website to edit it. Drag to reorder. The check marks the websites Open All opens.")
                    .font(.starz(12, .regular))
                    .foregroundStyle(Theme.textSecondary)
                    .transition(.opacity)
            }

            LazyVGrid(columns: columns, spacing: 8) {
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
                                    withAnimation(.easeOut(duration: 0.2)) {
                                        store.deleteShortcut(shortcut.id, in: workspace.id)
                                    }
                                } label: {
                                    Image(systemName: "minus.circle.fill")
                                        .font(.system(size: 17))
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
                                        .font(.system(size: 16))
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
            .animation(.easeOut(duration: 0.2), value: workspace.shortcuts)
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
        VStack(spacing: 6) {
            Image(systemName: shortcut.icon)
                .font(.system(size: 18, weight: .light))
                .foregroundStyle(Theme.textPrimary)
                .frame(height: 22)
            Text(shortcut.title)
                .font(.starz(11, .medium))
                .foregroundStyle(Theme.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.horizontal, 4)
        .frame(maxWidth: .infinity)
        .frame(height: (compact ? 64 : 72) * Theme.density)
        .starzCard(radius: 10, fill: Theme.surface)
        .opacity(editing && !shortcut.includeInOpenAll ? 0.5 : 1)
        .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

private struct AddShortcutTile: View {
    var compact: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: "plus")
                    .font(.system(size: 18, weight: .light))
                    .foregroundStyle(Theme.textTertiary)
                    .frame(height: 22)
                Text("Add")
                    .font(.starz(11, .medium))
                    .foregroundStyle(Theme.textTertiary)
            }
            .frame(maxWidth: .infinity)
            .frame(height: (compact ? 64 : 72) * Theme.density)
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Theme.strokeStrong, style: StrokeStyle(lineWidth: 1, dash: [3, 3])))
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
        withAnimation(.easeOut(duration: 0.2)) {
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

// MARK: - Collections and Open All

/// Every collection with its website count; tapping one makes it the active collection.
private struct CollectionsSection: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var router: Router

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                ConsoleLabel(text: "Collections")
                BracketCount(count: store.workspaces.count, color: Theme.textTertiary, size: 11)
                Spacer()
                Button { router.present(.workspaces) } label: {
                    ConsoleLabel(text: "Manage", color: Theme.accent)
                }
                .buttonStyle(.plain)
            }
            VStack(spacing: 0) {
                ForEach(Array(store.workspaces.enumerated()), id: \.element.id) { index, ws in
                    CollectionRow(workspace: ws, isActive: ws.id == store.activeWorkspace.id) {
                        withAnimation(.easeOut(duration: 0.15)) { store.setActiveWorkspace(ws.id) }
                        Haptics.light()
                    }
                    if index < store.workspaces.count - 1 {
                        Rectangle().fill(Theme.stroke).frame(height: 1).padding(.leading, 40)
                    }
                }
            }
            .starzCard(radius: 12)
        }
    }
}

private struct CollectionRow: View {
    let workspace: Workspace
    let isActive: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: workspace.icon)
                    .font(.system(size: 14, weight: .regular))
                    .foregroundStyle(isActive ? Theme.accent : Theme.textSecondary)
                    .frame(width: 18)
                Text(workspace.name.uppercased())
                    .font(.starz(13, isActive ? .semibold : .medium))
                    .tracking(0.8)
                    .foregroundStyle(isActive ? Theme.textPrimary : Theme.textSecondary)
                    .lineLimit(1)
                Spacer(minLength: 8)
                BracketCount(count: workspace.shortcuts.count,
                             color: isActive ? Theme.accent : Theme.textTertiary, size: 11)
            }
            .padding(.horizontal, 12)
            .frame(height: 40 * Theme.density)
            .background(isActive ? Theme.surfaceHighlight : Color.clear)
            .overlay(alignment: .leading) {
                if isActive { Rectangle().fill(Theme.accent).frame(width: 2) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isActive ? .isSelected : [])
    }
}

/// Opens every selected website of the active collection, after a confirmation.
struct OpenAllButton: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var tabs: TabManager

    var body: some View {
        let workspace = store.activeWorkspace
        let count = workspace.openAllCount
        Button {
            tabs.requestOpenAll(workspace)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "square.stack.3d.up")
                    .font(.system(size: 14, weight: .regular))
                Text("Open All Websites (\(count))")
            }
        }
        .buttonStyle(PrimaryPillButtonStyle())
        .disabled(count == 0)
        .opacity(count == 0 ? 0.5 : 1)
        .accessibilityHint("Opens every selected website in \(workspace.name) in its own tab")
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
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(title: "Recent", actionTitle: "History") {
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
                            Rectangle().fill(Theme.stroke).frame(height: 1).padding(.leading, 40)
                        }
                    }
                }
                .starzCard(radius: 12)
            }
        }
    }
}

private struct RecentRow: View {
    let entry: HistoryEntry
    var showsChevron: Bool

    var body: some View {
        let url = URL(string: entry.url)
        HStack(spacing: 12) {
            Image(systemName: IconGuess.symbol(for: url))
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(Theme.textSecondary)
                .frame(width: 18)
            VStack(alignment: .leading, spacing: 2) {
                Text(URLHelpers.displayHost(url))
                    .font(.starz(14, .medium))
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
                .font(.starzMono(11))
                .foregroundStyle(Theme.textTertiary)
            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .regular))
                    .foregroundStyle(Theme.textTertiary)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .contentShape(Rectangle())
    }
}

private struct PrivateNotice: View {
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "eye.slash")
                .font(.system(size: 15, weight: .regular))
                .foregroundStyle(Theme.privateTint)
            VStack(alignment: .leading, spacing: 4) {
                Text("Browsing privately")
                    .font(.starz(14, .semibold))
                    .foregroundStyle(Theme.textPrimary)
                Text("Private tabs don't save history, and their cookies and site data are erased when you close the last private tab.")
                    .font(.starz(13, .regular))
                    .foregroundStyle(Theme.textSecondary)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .starzCard(radius: 12)
    }
}
