# TransferIt iOS

App iOS non officielle pour transfer.it, le service d'envoi de fichiers de MEGA.
SwiftUI, en français, iOS 17 minimum, bundle `com.muse.transferit`, version 1.0 build 1.

## Ce que fait l'app

- **Envoyer** : page officielle transfer.it intégrée, envoi anonyme sans compte,
  fichiers, photos et vidéos via le sélecteur de l'iPhone, sélection multiple,
  lien de partage détecté, copiable et partageable, enregistré dans l'historique.
  Toute personne ayant le lien peut télécharger.
- **Recevoir** : coller un lien transfer.it ou son code de 12 caractères,
  ouvrir le transfert, télécharger avec progression vers Fichiers > TransferIt.
- **Historique** : liens envoyés et reçus, stockés localement sur l'iPhone.
- **Infos** : limites du service, lien valable 90 jours par défaut,
  aucune limite de taille annoncée, mot de passe possible.

## Limite réelle

transfer.it n'a pas d'API publique officielle, l'envoi passe par le protocole
chiffré interne de MEGA. L'app utilise donc la page officielle intégrée pour
l'envoi anonyme, sans clé et sans contournement, et ajoute les fonctions
natives autour : historique, copie du lien, téléchargement vers Fichiers.

## Build

IPA non signé via GitHub Actions `macos-latest`, XcodeGen, archive Release
`CODE_SIGNING_ALLOWED=NO`, `Payload` zippé en `.ipa`.
Signer avec Feather avant d'installer.
