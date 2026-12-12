import SafariServices
import SwiftUI

public struct SafariSheetView: UIViewControllerRepresentable {
    public let url: URL

    public init(url: URL) {
        self.url = url
    }

    public func makeUIViewController(context: Context) -> SFSafariViewController {
        let config = SFSafariViewController.Configuration()
        config.entersReaderIfAvailable = false
        let vc = SFSafariViewController(url: url, configuration: config)
        vc.preferredControlTintColor = UIColor(IcePalette.sky)
        return vc
    }

    public func updateUIViewController(_ uiViewController: SFSafariViewController, context: Context) {}
}

public struct IdentifiableURL: Identifiable, Equatable {
    public let url: URL
    public var id: String { url.absoluteString }

    public init(_ url: URL) {
        self.url = url
    }
}
