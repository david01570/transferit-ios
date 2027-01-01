import SwiftUI
import WebKit

/// Page officielle transfer.it intégrée.
/// transfer.it n'a pas d'API publique : l'envoi anonyme se fait sur la page
/// officielle, l'app ajoute l'historique, la copie du lien et le
/// téléchargement natif vers Fichiers avec progression.
struct TransferWebView: UIViewRepresentable {
    let initialURL: URL
    @Binding var loadRequest: URL?
    @Binding var reloadToken: Int
    @Binding var isLoading: Bool
    @Binding var loadError: String?
    var onTransferLink: (URL) -> Void
    var store: AppStore

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.allowsInlineMediaPlayback = true
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.customUserAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1"
        context.coordinator.webView = webView
        webView.load(URLRequest(url: initialURL))
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        context.coordinator.parent = self
        if let url = loadRequest {
            DispatchQueue.main.async { loadRequest = nil }
            webView.load(URLRequest(url: url))
        }
        if reloadToken != context.coordinator.lastReloadToken {
            context.coordinator.lastReloadToken = reloadToken
            webView.reload()
        }
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKDownloadDelegate {
        var parent: TransferWebView
        weak var webView: WKWebView?
        var lastReloadToken = 0
        private var downloadIDs: [ObjectIdentifier: UUID] = [:]
        private var progressObservations: [ObjectIdentifier: NSKeyValueObservation] = [:]

        init(parent: TransferWebView) { self.parent = parent }

        // MARK: Navigation

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            DispatchQueue.main.async {
                self.parent.isLoading = true
                self.parent.loadError = nil
            }
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            DispatchQueue.main.async { self.parent.isLoading = false }
            if let url = webView.url, TransferLink.isTransferPage(url) {
                DispatchQueue.main.async { self.parent.onTransferLink(url) }
            }
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            reportLoadError(error)
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            reportLoadError(error)
        }

        private func reportLoadError(_ error: Error) {
            let nsError = error as NSError
            // Annulation normale quand un téléchargement prend le relais.
            if nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled { return }
            DispatchQueue.main.async {
                self.parent.isLoading = false
                self.parent.loadError = "La page transfer.it n'a pas pu se charger : \(error.localizedDescription). Vérifie ta connexion puis réessaie."
            }
        }

        func webView(_ webView: WKWebView,
                     decidePolicyFor navigationAction: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            if navigationAction.shouldPerformDownload {
                decisionHandler(.download)
            } else {
                decisionHandler(.allow)
            }
        }

        func webView(_ webView: WKWebView,
                     decidePolicyFor navigationResponse: WKNavigationResponse,
                     decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
            if navigationResponse.canShowMIMEType {
                decisionHandler(.allow)
            } else {
                decisionHandler(.download)
            }
        }

        func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
            start(download)
        }

        func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
            start(download)
        }

        // MARK: Téléchargement natif vers Fichiers

        private func start(_ download: WKDownload) {
            download.delegate = self
            let name = download.originalRequest?.url?.lastPathComponent ?? "fichier"
            let id = parent.store.downloadStarted(fileName: name.isEmpty ? "fichier" : name)
            let key = ObjectIdentifier(download)
            downloadIDs[key] = id
            progressObservations[key] = download.progress.observe(\.fractionCompleted, options: [.new]) { [weak self] progress, _ in
                guard let self, let downloadID = self.downloadIDs[key] else { return }
                let fraction = progress.fractionCompleted
                DispatchQueue.main.async {
                    self.parent.store.downloadProgress(id: downloadID, fraction: fraction)
                }
            }
        }

        func download(_ download: WKDownload,
                      decideDestinationUsing response: URLResponse,
                      suggestedFilename: String,
                      completionHandler: @escaping (URL?) -> Void) {
            let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            let folder = documents.appendingPathComponent("TransferIt", isDirectory: true)
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            var destination = folder.appendingPathComponent(suggestedFilename)
            var counter = 1
            while FileManager.default.fileExists(atPath: destination.path) {
                let base = (suggestedFilename as NSString).deletingPathExtension
                let ext = (suggestedFilename as NSString).pathExtension
                let name = ext.isEmpty ? "\(base) (\(counter))" : "\(base) (\(counter)).\(ext)"
                destination = folder.appendingPathComponent(name)
                counter += 1
            }
            if let id = downloadIDs[ObjectIdentifier(download)] {
                DispatchQueue.main.async {
                    self.parent.store.downloadProgress(id: id, fraction: 0)
                }
            }
            completionHandler(destination)
        }

        func downloadDidFinish(_ download: WKDownload) {
            let key = ObjectIdentifier(download)
            progressObservations[key]?.invalidate()
            progressObservations[key] = nil
            guard let id = downloadIDs[key] else { return }
            downloadIDs[key] = nil
            DispatchQueue.main.async {
                self.parent.store.downloadFinished(id: id, savedPath: "Fichiers > TransferIt")
            }
        }

        func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
            let key = ObjectIdentifier(download)
            progressObservations[key]?.invalidate()
            progressObservations[key] = nil
            guard let id = downloadIDs[key] else { return }
            downloadIDs[key] = nil
            DispatchQueue.main.async {
                self.parent.store.downloadFailed(id: id, reason: error.localizedDescription)
            }
        }
    }
}
