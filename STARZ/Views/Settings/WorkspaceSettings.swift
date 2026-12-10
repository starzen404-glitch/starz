import SwiftUI

/// Settings › Workspaces & Open All.
struct WorkspacesSettingsView: View {
    @EnvironmentObject private var store: AppStore
    @State private var showNew = false
    @State private var newName = ""

    var body: some View {
        List {
            Section {
                Toggle(isOn: $store.settings.openAllReplacesTabs) {
                    SettingsRowLabel(icon: "arrow.triangle.2.circlepath", title: "Replace Open Tabs")
                }
                Toggle(isOn: $store.settings.openAllSwitchToFirst) {
                    SettingsRowLabel(icon: "1.square", title: "Show First Website")
                }
                Toggle(isOn: $store.settings.openAllLazyLoad) {
                    SettingsRowLabel(icon: "leaf", title: "Load Tabs When Opened")
                }
            } header: {
                Text("Open All Websites")
            } footer: {
                Text("Replace closes your current tabs before opening the workspace. Show First Website switches to the first tab instead of the last. Load Tabs When Opened saves battery and memory by loading background tabs only when you switch to them.")
            }
            .listRowBackground(Theme.surface)

            Section {
                ForEach(store.workspaces) { ws in
                    NavigationLink {
                        WorkspaceDetailView(workspaceID: ws.id)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: ws.icon)
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(Theme.accent)
                                .frame(width: 30, height: 30)
                                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.accent.opacity(0.14)))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(ws.name)
                                    .font(.starz(16, .medium))
                                    .foregroundStyle(Theme.textPrimary)
                                Text("\(ws.openAllCount) of \(ws.shortcuts.count) websites in Open All")
                                    .font(.starz(12, .regular))
                                    .foregroundStyle(Theme.textSecondary)
                            }
                            Spacer()
                            if ws.id == store.activeWorkspace.id {
                                Text("Active")
                                    .font(.starz(12, .semibold))
                                    .foregroundStyle(Theme.onAccent)
                                    .padding(.horizontal, 8)
                                    .frame(height: 22)
                                    .background(Capsule().fill(Theme.accent))
                            }
                        }
                    }
                }
                .onMove { store.moveWorkspaces(from: $0, to: $1) }
                .onDelete { store.deleteWorkspaces(at: $0) }
                .deleteDisabled(store.workspaces.count <= 1)

                Button {
                    newName = ""
                    showNew = true
                } label: {
                    Label("New Workspace", systemImage: "plus")
                        .font(.starz(16, .medium))
                        .foregroundStyle(Theme.accent)
                }
            } header: {
                Text("Workspaces")
            } footer: {
                Text("Each workspace is its own set of websites. Pick the active one from the homepage, then tap Open All Websites.")
            }
            .listRowBackground(Theme.surface)
        }
        .starzList()
        .navigationTitle("Workspaces")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { EditButton() }
        }
        .alert("New Workspace", isPresented: $showNew) {
            TextField("Name", text: $newName)
            Button("Create") { _ = store.addWorkspace(name: newName) }
            Button("Cancel", role: .cancel) {}
        }
    }
}

/// Edit one workspace: its name, icon and websites (and which ones Open All opens).
struct WorkspaceDetailView: View {
    let workspaceID: UUID

    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var tabs: TabManager
    @EnvironmentObject private var router: Router
    @Environment(\.dismiss) private var dismiss
    @State private var editorTarget: ShortcutEditorTarget? = nil
    @State private var confirmDelete = false

    var body: some View {
        if let workspace = store.workspace(workspaceID) {
            content(workspace)
        } else {
            EmptyStateView(icon: "square.stack.3d.up", title: "Workspace Deleted")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Theme.background.ignoresSafeArea())
        }
    }

    private func content(_ workspace: Workspace) -> some View {
        List {
            Section("Name") {
                TextField("Workspace name", text: Binding(
                    get: { store.workspace(workspaceID)?.name ?? "" },
                    set: { store.renameWorkspace(workspaceID, to: $0) }))
                    .font(.starz(16, .medium))
                NavigationLink {
                    IconPickerView(selection: Binding(
                        get: { store.workspace(workspaceID)?.icon ?? "square.stack.3d.up" },
                        set: { store.setWorkspaceIcon(workspaceID, icon: $0) }))
                } label: {
                    HStack {
                        Text("Icon").font(.starz(16, .medium))
                        Spacer()
                        Image(systemName: workspace.icon).foregroundStyle(Theme.accent)
                    }
                }
            }
            .listRowBackground(Theme.surface)

            Section {
                ForEach(workspace.shortcuts) { shortcut in
                    HStack(spacing: 12) {
                        Button {
                            editorTarget = ShortcutEditorTarget(workspaceID: workspaceID, shortcutID: shortcut.id)
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: shortcut.icon)
                                    .font(.system(size: 16))
                                    .foregroundStyle(Theme.textPrimary)
                                    .frame(width: 34, height: 34)
                                    .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Theme.surfaceRaised))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(shortcut.title)
                                        .font(.starz(15, .semibold))
                                        .foregroundStyle(Theme.textPrimary)
                                    Text(URLHelpers.displayHost(URL(string: shortcut.url)))
                                        .font(.starz(12, .regular))
                                        .foregroundStyle(Theme.textSecondary)
                                }
                                Spacer(minLength: 0)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.borderless)

                        Toggle("Include in Open All", isOn: Binding(
                            get: { store.shortcut(shortcut.id, in: workspaceID)?.includeInOpenAll ?? false },
                            set: { store.setIncludeInOpenAll($0, shortcut: shortcut.id, in: workspaceID) }))
                            .labelsHidden()
                    }
                }
                .onMove { store.moveShortcuts(in: workspaceID, from: $0, to: $1) }
                .onDelete { store.deleteShortcuts(in: workspaceID, at: $0) }

                Button {
                    editorTarget = ShortcutEditorTarget(workspaceID: workspaceID, shortcutID: nil)
                } label: {
                    Label("Add Website", systemImage: "plus")
                        .font(.starz(16, .medium))
                        .foregroundStyle(Theme.accent)
                }
            } header: {
                HStack {
                    Text("Websites")
                    Spacer()
                    Text("\(workspace.openAllCount) of \(workspace.shortcuts.count) in Open All")
                }
            } footer: {
                Text("Switch a website on to open it with Open All Websites. Tap a website to edit it, or use Edit to reorder and delete.")
            }
            .listRowBackground(Theme.surface)

            Section {
                Button("Include All") { store.setAllIncluded(true, in: workspaceID) }
                Button("Include None") { store.setAllIncluded(false, in: workspaceID) }
            }
            .listRowBackground(Theme.surface)

            Section {
                Button {
                    store.setActiveWorkspace(workspaceID)
                    tabs.openAll(workspace)
                    router.showBrowser()
                } label: {
                    Label("Open All Websites Now", systemImage: "square.stack.3d.up")
                }
                .disabled(workspace.openAllCount == 0)

                if store.activeWorkspace.id != workspaceID {
                    Button {
                        store.setActiveWorkspace(workspaceID)
                    } label: {
                        Label("Show on Homepage", systemImage: "house")
                    }
                }

                if store.workspaces.count > 1 {
                    Button(role: .destructive) { confirmDelete = true } label: {
                        Label("Delete Workspace", systemImage: "trash")
                    }
                }
            }
            .listRowBackground(Theme.surface)
        }
        .starzList()
        .navigationTitle(workspace.name.isEmpty ? "Workspace" : workspace.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { EditButton() }
        }
        .sheet(item: $editorTarget) { target in
            ShortcutEditorView(workspaceID: target.workspaceID, shortcutID: target.shortcutID)
                .presentationBackground(Theme.background)
                .preferredColorScheme(.dark)
                .tint(Theme.accent)
        }
        .confirmationDialog("Delete “\(workspace.name)”?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete Workspace", role: .destructive) {
                store.deleteWorkspace(workspaceID)
                dismiss()
            }
        } message: {
            Text("Its \(workspace.shortcuts.count) websites will be removed.")
        }
    }
}

struct ShortcutEditorTarget: Identifiable {
    let workspaceID: UUID
    let shortcutID: UUID?
    var id: String { "\(workspaceID.uuidString)-\(shortcutID?.uuidString ?? "new")" }
}

/// Add or edit one website shortcut.
struct ShortcutEditorView: View {
    let workspaceID: UUID
    let shortcutID: UUID?

    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var url = ""
    @State private var icon = "globe"
    @State private var include = true
    @State private var targetWorkspace = UUID()
    @State private var iconChosenByUser = false
    @State private var loaded = false
    @FocusState private var urlFocused: Bool

    private var isNew: Bool { shortcutID == nil }
    private var normalizedURL: String? { URLHelpers.normalizedShortcutURL(url) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Spacer()
                        ShortcutTile(shortcut: Shortcut(title: title.isEmpty ? "Website" : title,
                                                        url: url, icon: icon, includeInOpenAll: include))
                            .frame(width: 96)
                            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: icon)
                        Spacer()
                    }
                }
                .listRowBackground(Color.clear)

                Section {
                    TextField("Name", text: $title)
                        .font(.starz(16, .medium))
                    TextField("Website address (e.g. example.com)", text: $url)
                        .font(.starz(16, .medium))
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($urlFocused)
                        .onChange(of: url) { _, newValue in
                            if !iconChosenByUser { icon = IconGuess.symbol(forString: newValue) }
                        }
                } header: {
                    Text("Website")
                } footer: {
                    if !url.isEmpty && normalizedURL == nil {
                        Text("Enter a full website address, like example.com or https://example.com.")
                            .foregroundStyle(Theme.danger)
                    }
                }
                .listRowBackground(Theme.surface)

                Section {
                    Toggle("Include in Open All", isOn: $include)
                    Picker("Workspace", selection: $targetWorkspace) {
                        ForEach(store.workspaces) { ws in
                            Text(ws.name).tag(ws.id)
                        }
                    }
                }
                .listRowBackground(Theme.surface)

                Section("Icon") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 6), spacing: 8) {
                        ForEach(IconCatalog.all, id: \.self) { name in
                            Button {
                                icon = name
                                iconChosenByUser = true
                                Haptics.light()
                            } label: {
                                Image(systemName: name)
                                    .font(.system(size: 17))
                                    .foregroundStyle(icon == name ? Theme.accent : Theme.textPrimary)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 44)
                                    .background(RoundedRectangle(cornerRadius: 11, style: .continuous)
                                        .fill(icon == name ? Theme.accentMuted : Theme.surfaceRaised))
                                    .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous)
                                        .strokeBorder(icon == name ? Theme.accent : Color.clear, lineWidth: 1.5))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 6)
                }
                .listRowBackground(Theme.surface)

                if !isNew {
                    Section {
                        Button("Delete Website", role: .destructive) {
                            if let id = shortcutID { store.deleteShortcut(id, in: workspaceID) }
                            dismiss()
                        }
                    }
                    .listRowBackground(Theme.surface)
                }
            }
            .starzList()
            .navigationTitle(isNew ? "Add Website" : "Edit Website")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .fontWeight(.semibold)
                        .disabled(normalizedURL == nil)
                }
            }
            .onAppear(perform: load)
        }
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        targetWorkspace = workspaceID
        if let id = shortcutID, let existing = store.shortcut(id, in: workspaceID) {
            title = existing.title
            url = existing.url
            icon = existing.icon
            include = existing.includeInOpenAll
            iconChosenByUser = true
        } else {
            urlFocused = true
        }
    }

    private func save() {
        guard let normalized = normalizedURL else { return }
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = trimmedTitle.isEmpty
            ? URLHelpers.displayHost(URL(string: normalized)).capitalizedFirst
            : trimmedTitle
        let shortcut = Shortcut(id: shortcutID ?? UUID(), title: name, url: normalized,
                                icon: icon, includeInOpenAll: include)
        store.saveShortcut(shortcut, originalWorkspace: workspaceID, targetWorkspace: targetWorkspace)
        Haptics.success()
        dismiss()
    }
}

struct IconPickerView: View {
    @Binding var selection: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 56), spacing: 10)], spacing: 10) {
                ForEach(["square.stack.3d.up"] + IconCatalog.all, id: \.self) { name in
                    Button {
                        selection = name
                        dismiss()
                    } label: {
                        Image(systemName: name)
                            .font(.system(size: 19))
                            .foregroundStyle(selection == name ? Theme.accent : Theme.textPrimary)
                            .frame(width: 56, height: 56)
                            .background(RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(selection == name ? Theme.accentMuted : Theme.surface))
                    }
                    .buttonStyle(PressableButtonStyle())
                }
            }
            .padding(16)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle("Icon")
        .navigationBarTitleDisplayMode(.inline)
    }
}

extension String {
    var capitalizedFirst: String {
        guard let first else { return self }
        return first.uppercased() + dropFirst()
    }
}
