import SwiftUI

/// A centred confirmation panel over a dimmed page: label, content, then Cancel and the action.
struct ConsolePanel<Content: View>: View {
    let title: String
    let confirmTitle: String
    var confirmEnabled = true
    let onCancel: () -> Void
    let onConfirm: () -> Void
    @ViewBuilder let content: Content

    var body: some View {
        ZStack {
            Color.black.opacity(0.55)
                .ignoresSafeArea()
                .onTapGesture(perform: onCancel)
            VStack(alignment: .leading, spacing: 16) {
                ConsoleLabel(text: title, color: Theme.textSecondary)
                content
                HStack(spacing: 8) {
                    Button("Cancel", action: onCancel)
                        .buttonStyle(SecondaryPillButtonStyle(height: 40))
                    Button(confirmTitle, action: onConfirm)
                        .buttonStyle(PrimaryPillButtonStyle(height: 40))
                        .disabled(!confirmEnabled)
                }
            }
            .padding(20)
            .frame(maxWidth: 400)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Theme.strokeStrong))
            .padding(24)
            .transition(.opacity.combined(with: .offset(y: 8)))
        }
    }
}

/// Label and value in two aligned columns.
struct PanelRow: View {
    let label: String
    let value: String
    var valueColor: Color = Theme.textPrimary

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            ConsoleLabel(text: label, color: Theme.textTertiary, size: 10)
                .frame(width: 64, alignment: .leading)
            Text(value)
                .font(.starz(13, .regular))
                .foregroundStyle(valueColor)
                .lineLimit(2)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// "Open all 12 websites in ANIME?" with the list of what will open.
struct OpenAllConfirmPanel: View {
    let workspace: Workspace
    @EnvironmentObject private var tabs: TabManager
    @EnvironmentObject private var router: Router

    private var sites: [Shortcut] { workspace.shortcuts.filter(\.includeInOpenAll) }

    var body: some View {
        ConsolePanel(title: "Open all", confirmTitle: "Open All (\(sites.count))",
                     onCancel: { tabs.openAllRequest = nil },
                     onConfirm: {
                         tabs.confirmOpenAll()
                         router.showBrowser()
                     }) {
            Text("Open all \(sites.count) websites in “\(workspace.name)” collection?")
                .font(.starz(15, .medium))
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(Array(sites.enumerated()), id: \.element.id) { index, site in
                        HStack(spacing: 10) {
                            Text(String(format: "%02d", index + 1))
                                .font(.starzMono(11))
                                .foregroundStyle(Theme.textTertiary)
                            Image(systemName: site.icon)
                                .font(.system(size: 12, weight: .regular))
                                .foregroundStyle(Theme.textSecondary)
                                .frame(width: 16)
                            Text(site.title)
                                .font(.starz(13, .medium))
                                .foregroundStyle(Theme.textPrimary)
                                .lineLimit(1)
                            Spacer(minLength: 8)
                            Text(URLHelpers.webURL(from: site.url).map { URLHelpers.displayHost($0) } ?? site.url)
                                .font(.starzMono(11))
                                .foregroundStyle(Theme.textTertiary)
                                .lineLimit(1)
                        }
                        .frame(height: 32)
                    }
                }
            }
            .frame(maxHeight: 280)
            .fixedSize(horizontal: false, vertical: sites.count <= 8)
        }
    }
}

/// What a download is before it starts: name (editable), title, format, size and source.
struct DownloadConfirmPanel: View {
    let download: PendingDownload
    @EnvironmentObject private var tabs: TabManager

    private var name: Binding<String> {
        Binding(get: { tabs.pendingDownload?.filename ?? download.filename },
                set: { tabs.pendingDownload?.filename = $0 })
    }

    private var sizeText: String {
        if let size = download.size { return ByteFormat.string(size) }
        return download.isChecking ? "Checking…" : "Unknown"
    }

    var body: some View {
        ConsolePanel(title: "Download", confirmTitle: "Download",
                     confirmEnabled: !download.filename.trimmingCharacters(in: .whitespaces).isEmpty,
                     onCancel: { tabs.pendingDownload = nil },
                     onConfirm: { tabs.confirmDownload() }) {
            HStack(spacing: 12) {
                Image(systemName: FileKind(filename: download.filename).icon)
                    .font(.system(size: 18, weight: .light))
                    .foregroundStyle(Theme.accent)
                    .frame(width: 40, height: 40)
                    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Theme.stroke))
                TextField("File name", text: name)
                    .font(.starz(14, .medium))
                    .foregroundStyle(Theme.textPrimary)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .padding(.horizontal, 10)
                    .frame(height: 36)
                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.background))
                    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Theme.stroke))
            }
            VStack(alignment: .leading, spacing: 8) {
                PanelRow(label: "Title", value: download.title.isEmpty ? "Unknown" : download.title,
                         valueColor: download.title.isEmpty ? Theme.textTertiary : Theme.textPrimary)
                PanelRow(label: "Format", value: download.format)
                PanelRow(label: "Size", value: sizeText,
                         valueColor: download.size == nil ? Theme.textTertiary : Theme.textPrimary)
                PanelRow(label: "Source", value: download.url.host ?? download.url.absoluteString,
                         valueColor: Theme.textSecondary)
            }
        }
    }
}
