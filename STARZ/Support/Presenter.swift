import UIKit

/// Presents UIKit controllers (alerts, share sheets, Files export) above the SwiftUI hierarchy.
@MainActor
enum Presenter {
    static func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let windows = scenes.flatMap { $0.windows }
        let window = windows.first(where: { $0.isKeyWindow }) ?? windows.first
        var top = window?.rootViewController
        while let presented = top?.presentedViewController, !presented.isBeingDismissed {
            top = presented
        }
        return top
    }

    @discardableResult
    static func present(_ controller: UIViewController) -> Bool {
        guard let top = topViewController() else { return false }
        controller.overrideUserInterfaceStyle = .dark
        controller.view.tintColor = Theme.accentUI
        if let popover = controller.popoverPresentationController, popover.sourceView == nil {
            popover.sourceView = top.view
            popover.sourceRect = CGRect(x: top.view.bounds.midX, y: top.view.bounds.midY, width: 1, height: 1)
            popover.permittedArrowDirections = []
        }
        top.present(controller, animated: true)
        return true
    }

    static func share(_ items: [Any]) {
        let controller = UIActivityViewController(activityItems: items, applicationActivities: nil)
        present(controller)
    }

    /// Lets the user copy files anywhere in the Files app (iCloud Drive, On My iPhone, …).
    static func exportToFiles(_ urls: [URL]) {
        let picker = UIDocumentPickerViewController(forExporting: urls, asCopy: true)
        present(picker)
    }

    /// Opens the Files app at STARZ's Downloads folder.
    static func openDownloadsInFiles() {
        let path = FileLocations.downloads.path
        let encoded = path.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? path
        if let url = URL(string: "shareddocuments://" + encoded) {
            UIApplication.shared.open(url)
        }
    }

    static func alert(title: String, message: String?) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert)
    }
}
