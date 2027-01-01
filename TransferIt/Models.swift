import Foundation

struct HistoryItem: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var url: String
    var kind: String          // "Envoi" ou "Réception"
    var date: Date = Date()
    var note: String = ""
}

struct DownloadState: Identifiable, Equatable {
    var id: UUID = UUID()
    var fileName: String
    var fraction: Double = 0
    var finished: Bool = false
    var failedMessage: String? = nil
    var savedPath: String? = nil
}

enum TransferLink {
    /// Extrait un lien transfer.it valide d'un texte collé, ou nil.
    static func extract(from text: String) -> URL? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        // Code seul de 12 caractères
        if trimmed.count == 12,
           trimmed.allSatisfy({ $0.isLetter || $0.isNumber }) {
            return URL(string: "https://transfer.it/t/\(trimmed)")
        }
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else {
            return nil
        }
        let range = NSRange(trimmed.startIndex..., in: trimmed)
        for match in detector.matches(in: trimmed, range: range) {
            if let url = match.url, isTransferURL(url) { return normalized(url) }
        }
        if let url = URL(string: trimmed), isTransferURL(url) { return normalized(url) }
        return nil
    }

    static func isTransferURL(_ url: URL) -> Bool {
        guard let host = url.host?.lowercased() else { return false }
        return host == "transfer.it" || host.hasSuffix(".transfer.it")
    }

    /// Lien de transfert /t/<code>
    static func isTransferPage(_ url: URL) -> Bool {
        guard isTransferURL(url) else { return false }
        let parts = url.pathComponents.filter { $0 != "/" }
        return parts.count >= 2 && parts[0] == "t" && parts[1].count >= 6
    }

    static func normalized(_ url: URL) -> URL {
        var components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        components?.scheme = "https"
        return components?.url ?? url
    }
}
