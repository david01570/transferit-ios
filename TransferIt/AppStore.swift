import Foundation
import UIKit

@MainActor
final class AppStore: ObservableObject {
    @Published var history: [HistoryItem] = []
    @Published var downloads: [DownloadState] = []
    @Published var lastDetectedLink: String? = nil
    @Published var message: String? = nil

    private var historyURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("historique-transferit.json")
    }

    init() { loadHistory() }

    // MARK: Historique local

    private func loadHistory() {
        guard let data = try? Data(contentsOf: historyURL),
              let items = try? JSONDecoder().decode([HistoryItem].self, from: data) else { return }
        history = items.sorted { $0.date > $1.date }
    }

    private func saveHistory() {
        if let data = try? JSONEncoder().encode(history) {
            try? data.write(to: historyURL, options: .atomic)
        }
    }

    func addToHistory(url: String, kind: String) {
        if history.contains(where: { $0.url == url }) { return }
        history.insert(HistoryItem(url: url, kind: kind), at: 0)
        saveHistory()
    }

    func removeFromHistory(_ item: HistoryItem) {
        history.removeAll { $0.id == item.id }
        saveHistory()
    }

    func clearHistory() {
        history = []
        saveHistory()
    }

    // MARK: Lien détecté pendant un envoi

    func detectedTransferLink(_ url: URL) {
        let link = url.absoluteString
        guard lastDetectedLink != link else { return }
        lastDetectedLink = link
        addToHistory(url: link, kind: "Envoi")
        message = "Lien de transfert prêt et enregistré dans l'historique."
    }

    func copyLink(_ link: String) {
        UIPasteboard.general.string = link
        message = "Lien copié. Toute personne ayant le lien peut télécharger."
    }

    // MARK: Téléchargements

    func downloadStarted(fileName: String) -> UUID {
        let state = DownloadState(fileName: fileName)
        downloads.insert(state, at: 0)
        return state.id
    }

    func downloadProgress(id: UUID, fraction: Double) {
        guard let index = downloads.firstIndex(where: { $0.id == id }) else { return }
        downloads[index].fraction = fraction
    }

    func downloadFinished(id: UUID, savedPath: String) {
        guard let index = downloads.firstIndex(where: { $0.id == id }) else { return }
        downloads[index].fraction = 1
        downloads[index].finished = true
        downloads[index].savedPath = savedPath
        message = "Téléchargement terminé, fichier dans Fichiers > TransferIt."
    }

    func downloadFailed(id: UUID, reason: String) {
        guard let index = downloads.firstIndex(where: { $0.id == id }) else { return }
        downloads[index].failedMessage = reason
        message = "Échec du téléchargement : \(reason)"
    }
}
