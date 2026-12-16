# Alto, assistant vocal iPhone

Version native SwiftUI du prototype « Mon app de rêve ». Étape 1 : Alto 100 % vocal.

## Ce qui marche dans cette version
- Menu suisse noir et blanc (heure géante, index des modules en « bientôt »).
- Alto : micro direct (s'arrête seul après un silence), réponse de Claude Haiku 5.5, voix lue par l'iPhone (Thomas Premium si installée), mode mains libres (Alto réécoute après avoir parlé), champ « Écrire » en secours.
- Recherche web (météo, trafic, sorties) et date/heure.
- « Dis Siri, Alto » et le bouton Action ouvrent Alto en écoute.
- Vraie icône : le cercle blanc d'Alto.

## Fabriquer l'app sans Mac
1. Apple Developer Program actif (99 USD/an).
2. Dans App Store Connect : créer l'app avec l'identifiant `ch.monappdereve.alto` (ou en choisir un autre et le remplacer dans `project.yml` et `codemagic.yaml`).
3. Dans App Store Connect > Utilisateurs et accès > Intégrations : créer une clé API (rôle App Manager), l'ajouter dans Codemagic > Teams > Integrations sous le nom `Alto ASC`.
4. Codemagic : ajouter le dépôt GitHub, lancer « Vérifier que ça compile », puis « Envoyer sur TestFlight ».
5. Sur l'iPhone : app TestFlight, installer Alto.
6. Dans Alto > réglages : coller la clé API Claude, choisir la voix.

## Structure
- `project.yml` : projet Xcode décrit en texte (XcodeGen), généré dans le cloud.
- `codemagic.yaml` : compilation et envoi TestFlight.
- `Alto/Design` : jetons du design system (papier, encre, gris, Helvetica Neue, courbes).
- `Alto/Alto` : moteur Alto (micro, voix, API Claude, registre d'outils).
- `Alto/Intents` : Siri et raccourcis.
- `Alto/Settings` : réglages et trousseau sécurisé.

Aucune clé ni secret dans ce dépôt.
