import SwiftUI
import WebKit
import UIKit

/// Hosts a tab's WKWebView. Swapping tabs moves the web view in, so pages stay alive.
struct WebViewContainer: UIViewRepresentable {
    let webView: WKWebView

    func makeUIView(context: Context) -> WebHostView {
        let host = WebHostView()
        host.backgroundColor = Theme.backgroundUI
        host.host(webView)
        return host
    }

    func updateUIView(_ uiView: WebHostView, context: Context) {
        uiView.host(webView)
    }
}

final class WebHostView: UIView {
    func host(_ webView: WKWebView) {
        guard webView.superview !== self else { return }
        subviews.forEach { $0.removeFromSuperview() }
        webView.removeFromSuperview()
        webView.frame = bounds
        webView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addSubview(webView)
    }
}

/// The address / search field used in the browser toolbars.
struct AddressField: View {
    @ObservedObject var tab: BrowserTab
    var placeholder: String = "Search or enter a URL"
    var height: CGFloat = 44
    var showsReload = false
    var showsBookmark = false

    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var tabs: TabManager
    @State private var text = ""
    @FocusState private var focused: Bool

    private var hasPage: Bool { !tab.showingHome && tab.url != nil }

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: leadingIcon)
                .font(.system(size: 12, weight: .regular))
                .foregroundStyle(leadingColor)
                .frame(width: 18)

            TextField("", text: $text, prompt: Text(placeholder).foregroundColor(Theme.textTertiary))
                .font(.starz(14, .regular))
                .foregroundStyle(Theme.textPrimary)
                .focused($focused)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.webSearch)
                .submitLabel(.go)
                .onSubmit { submit() }

            if focused && !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(Theme.textTertiary)
                }
                .buttonStyle(.plain)
            } else if !focused {
                if hasPage && tab.blockedCount > 0 {
                    HStack(spacing: 3) {
                        Image(systemName: "shield.lefthalf.filled")
                            .font(.system(size: 11, weight: .regular))
                        Text("\(tab.blockedCount)")
                            .font(.starzMono(11))
                            .monospacedDigit()
                    }
                    .foregroundStyle(Theme.accent)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(tab.blockedCount) blocked on this page")
                }
                if showsBookmark && hasPage {
                    Button(action: toggleBookmark) {
                        Image(systemName: store.isBookmarked(tab.url) ? "star.fill" : "star")
                            .font(.system(size: 14, weight: .regular))
                            .foregroundStyle(store.isBookmarked(tab.url) ? Theme.accent : Theme.textSecondary)
                            .contentTransition(.symbolEffect(.replace))
                    }
                    .buttonStyle(.plain)
                }
                if showsReload && hasPage {
                    Button {
                        tab.isLoading ? tab.stop() : tab.reload()
                    } label: {
                        Image(systemName: tab.isLoading ? "xmark" : "arrow.clockwise")
                            .font(.system(size: 13, weight: .regular))
                            .foregroundStyle(Theme.textSecondary)
                            .frame(width: 24, height: 24)
                            .contentTransition(.symbolEffect(.replace))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal, 12)
        .frame(height: height * 0.82 * Theme.density)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.surface))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(focused ? Theme.accent.opacity(0.6) : Theme.stroke, lineWidth: 1)
        )
        .animation(.easeOut(duration: 0.15), value: focused)
        .onAppear { text = displayText }
        .onChange(of: focused) { _, isFocused in
            if isFocused {
                text = hasPage ? (tab.url?.absoluteString ?? "") : ""
                selectAllSoon()
            } else {
                text = displayText
            }
        }
        .onChange(of: tab.url) { _, _ in if !focused { text = displayText } }
        .onChange(of: tab.showingHome) { _, _ in if !focused { text = displayText } }
        .onChange(of: tab.id) { _, _ in text = displayText }
    }

    private var displayText: String {
        guard hasPage, let url = tab.url else { return "" }
        if url.scheme == "about" { return "" }
        return URLHelpers.displayHost(url)
    }

    private var leadingIcon: String {
        if focused || !hasPage { return "magnifyingglass" }
        if tab.isPrivate { return "eye.slash" }
        return tab.isSecure ? "lock.fill" : "exclamationmark.triangle"
    }

    private var leadingColor: Color {
        if focused || !hasPage { return Theme.textSecondary }
        if tab.isPrivate { return Theme.privateTint }
        return tab.isSecure ? Theme.textSecondary : Theme.danger
    }

    private func submit() {
        let input = text
        focused = false
        guard !input.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        tab.loadInput(input)
    }

    private func toggleBookmark() {
        guard let url = tab.url else { return }
        let added = store.toggleBookmark(url: url, title: tab.title)
        Haptics.light()
        tabs.showToast(added ? "Added to Bookmarks" : "Removed from Bookmarks",
                       icon: added ? "star.fill" : "star.slash")
    }

    private func selectAllSoon() {
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 80_000_000)
            UIApplication.shared.sendAction(#selector(UIResponder.selectAll(_:)), to: nil, from: nil, for: nil)
        }
    }
}

/// Small round button showing how many downloadable files were found on the page.
struct MediaFoundButton: View {
    @ObservedObject var tab: BrowserTab
    @EnvironmentObject private var router: Router

    var body: some View {
        if !tab.detectedMedia.isEmpty && !tab.showingHome {
            Button { router.present(.media) } label: {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: "arrow.down.circle")
                        .font(.system(size: 17, weight: .regular))
                        .foregroundStyle(Theme.accent)
                        .frame(width: 36 * Theme.density, height: 36 * Theme.density)
                    CountBadge(count: tab.detectedMedia.count)
                        .offset(x: 4, y: 0)
                }
            }
            .buttonStyle(PressableButtonStyle())
            .transition(.opacity)
        }
    }
}
