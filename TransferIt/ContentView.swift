import SwiftUI
import UIKit

struct ContentView: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        TabView {
            SendView()
                .tabItem { Label("Envoyer", systemImage: "paperplane.fill") }
            ReceiveView()
                .tabItem { Label("Recevoir", systemImage: "tray.and.arrow.down.fill") }
            HistoryView()
                .tabItem { Label("Historique", systemImage: "clock.arrow.circlepath") }
            InfoView()
                .tabItem { Label("Infos", systemImage: "info.circle.fill") }
        }
        .alert("TransferIt", isPresented: Binding(
            get: { store.message != nil },
            set: { if !$0 { store.message = nil } }
        )) {
            Button("OK", role: .cancel) { store.message = nil }
        } message: {
            Text(store.message ?? "")
        }
    }
}

// MARK: - Envoyer

struct SendView: View {
    @EnvironmentObject private var store: AppStore
    @State private var loadRequest: URL? = nil
    @State private var reloadToken = 0
    @State private var isLoading = false
    @State private var loadError: String? = nil

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if let error = loadError {
                    errorBanner(error)
                }
                if let link = store.lastDetectedLink {
                    linkBanner(link)
                }
                ZStack {
                    TransferWebView(
                        initialURL: URL(string: "https://transfer.it/")!,
                        loadRequest: $loadRequest,
                        reloadToken: $reloadToken,
                        isLoading: $isLoading,
                        loadError: $loadError,
                        onTransferLink: { store.detectedTransferLink($0) },
                        store: store
                    )
                    if isLoading {
                        ProgressView("Chargement de transfer.it…")
                            .padding()
                            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
                    }
                }
            }
            .navigationTitle("Envoyer avec TransferIt")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        reloadToken += 1
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .accessibilityLabel("Recharger")
                }
            }
        }
    }

    private func errorBanner(_ error: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.red)
            Text(error).font(.footnote)
            Spacer()
            Button("Réessayer") { reloadToken += 1 }
                .font(.footnote.bold())
        }
        .padding(10)
        .background(Color.red.opacity(0.12))
    }

    private func linkBanner(_ link: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Ton lien de transfert").font(.headline)
            Text(link).font(.footnote).textSelection(.enabled)
            Text("Toute personne ayant le lien peut télécharger. Lien valable 90 jours par défaut.")
                .font(.caption).foregroundStyle(.secondary)
            HStack {
                Button {
                    store.copyLink(link)
                } label: {
                    Label("Copier le lien", systemImage: "doc.on.doc")
                }
                .buttonStyle(.borderedProminent)
                ShareLink(item: link) {
                    Label("Partager", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(.bordered)
                Button("Masquer") { store.lastDetectedLink = nil }
                    .buttonStyle(.bordered)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color.green.opacity(0.12))
    }
}

// MARK: - Recevoir

struct ReceiveView: View {
    @EnvironmentObject private var store: AppStore
    @State private var linkText = ""
    @State private var loadRequest: URL? = nil
    @State private var reloadToken = 0
    @State private var isLoading = false
    @State private var loadError: String? = nil
    @State private var opened = false
    @State private var inputError: String? = nil

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Colle un lien transfer.it reçu, ou son code de 12 caractères.")
                        .font(.footnote).foregroundStyle(.secondary)
                    TextField("https://transfer.it/t/…", text: $linkText)
                        .textFieldStyle(.roundedBorder)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    if let inputError {
                        Text(inputError).font(.footnote).foregroundStyle(.red)
                    }
                    HStack {
                        Button {
                            if let pasted = UIPasteboard.general.string {
                                linkText = pasted
                                inputError = nil
                            } else {
                                inputError = "Le presse-papiers est vide, rien à coller."
                            }
                        } label: {
                            Label("Coller", systemImage: "doc.on.clipboard")
                        }
                        .buttonStyle(.bordered)
                        Button {
                            openLink()
                        } label: {
                            Label("Ouvrir le transfert", systemImage: "arrow.down.circle.fill")
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(linkText.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
                .padding()

                if !store.downloads.isEmpty {
                    downloadsList
                }

                if let error = loadError {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.red)
                        Text(error).font(.footnote)
                        Spacer()
                        Button("Réessayer") { reloadToken += 1 }.font(.footnote.bold())
                    }
                    .padding(10)
                    .background(Color.red.opacity(0.12))
                }

                if opened {
                    ZStack {
                        TransferWebView(
                            initialURL: URL(string: "https://transfer.it/")!,
                            loadRequest: $loadRequest,
                            reloadToken: $reloadToken,
                            isLoading: $isLoading,
                            loadError: $loadError,
                            onTransferLink: { _ in },
                            store: store
                        )
                        if isLoading {
                            ProgressView("Ouverture du transfert…")
                                .padding()
                                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
                        }
                    }
                } else {
                    Spacer()
                    Text("Le téléchargement se fera dans Fichiers > TransferIt, avec la progression affichée ici.")
                        .font(.footnote).foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding()
                    Spacer()
                }
            }
            .navigationTitle("Recevoir un transfert")
        }
    }

    private var downloadsList: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Téléchargements").font(.headline)
            ForEach(store.downloads) { download in
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Image(systemName: download.finished ? "checkmark.circle.fill" : "arrow.down.circle")
                            .foregroundStyle(download.finished ? .green : .blue)
                        Text(download.fileName).font(.footnote).lineLimit(1)
                        Spacer()
                        Text("\(Int(download.fraction * 100)) %").font(.caption).foregroundStyle(.secondary)
                    }
                    ProgressView(value: download.fraction)
                    if let failure = download.failedMessage {
                        Text("Échec : \(failure)").font(.caption).foregroundStyle(.red)
                    } else if download.finished {
                        Text("Enregistré dans Fichiers > TransferIt.").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal)
        .padding(.bottom, 8)
    }

    private func openLink() {
        guard let url = TransferLink.extract(from: linkText) else {
            inputError = "Ce n'est pas un lien transfer.it valide. Vérifie le lien ou le code de 12 caractères, majuscules et minuscules comptent."
            return
        }
        inputError = nil
        store.addToHistory(url: url.absoluteString, kind: "Réception")
        opened = true
        loadRequest = url
    }
}

// MARK: - Historique

struct HistoryView: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        NavigationStack {
            Group {
                if store.history.isEmpty {
                    ContentUnavailableView(
                        "Aucun transfert enregistré",
                        systemImage: "clock.arrow.circlepath",
                        description: Text("Tes liens envoyés et reçus apparaîtront ici, sur ton iPhone uniquement.")
                    )
                } else {
                    List {
                        ForEach(store.history) { item in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Image(systemName: item.kind == "Envoi" ? "paperplane.fill" : "tray.and.arrow.down.fill")
                                    Text(item.kind).font(.headline)
                                    Spacer()
                                    Text(item.date, format: .dateTime.day().month().year().hour().minute())
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                                Text(item.url).font(.footnote).textSelection(.enabled)
                                HStack {
                                    Button("Copier") { store.copyLink(item.url) }
                                        .buttonStyle(.bordered)
                                    ShareLink(item: item.url) { Text("Partager") }
                                        .buttonStyle(.bordered)
                                    if let url = URL(string: item.url) {
                                        Link("Ouvrir", destination: url)
                                            .buttonStyle(.bordered)
                                    }
                                }
                                .font(.footnote)
                            }
                            .padding(.vertical, 4)
                        }
                        .onDelete { offsets in
                            for index in offsets { store.removeFromHistory(store.history[index]) }
                        }
                    }
                }
            }
            .navigationTitle("Historique")
            .toolbar {
                if !store.history.isEmpty {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Tout effacer", role: .destructive) { store.clearHistory() }
                    }
                }
            }
        }
    }
}

// MARK: - Infos

struct InfoView: View {
    var body: some View {
        NavigationStack {
            List {
                Section("Le service") {
                    Text("transfer.it est le service d'envoi de fichiers de MEGA. Envoi sans compte, sans limite de taille annoncée, autant de fichiers que tu veux dans un transfert.")
                    Text("Lien valable 90 jours par défaut, durée réglable avant l'envoi sur la page. Mot de passe possible. Toute personne ayant le lien peut télécharger, envoie le mot de passe par un autre canal.")
                    Text("Un transfert envoyé sans compte MEGA ne peut pas être supprimé avant son expiration. Connecte-toi à ton compte MEGA sur la page si tu veux pouvoir le supprimer.")
                }
                Section("Comment marche cette app") {
                    Text("transfer.it n'a pas d'API publique officielle. L'envoi se fait donc sur la page officielle intégrée, en anonyme, avec le sélecteur de fichiers, photos et vidéos de l'iPhone.")
                    Text("L'app ajoute l'historique local de tes liens, la copie et le partage du lien, et le téléchargement natif vers Fichiers > TransferIt avec progression.")
                    Text("Aucune clé, aucun mot de passe n'est demandé par l'app. Si tu te connectes à MEGA, c'est sur la page officielle uniquement.")
                }
                Section("À savoir") {
                    Text("App non officielle, sans lien avec MEGA. Icône propre à l'app.")
                    Text("Version 1.0, build 1. IPA non signé : signe-le avec Feather avant de l'installer.")
                }
            }
            .navigationTitle("Infos")
        }
    }
}
