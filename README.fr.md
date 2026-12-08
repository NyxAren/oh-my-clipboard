<p align="center">
  <img src="assets/logo.png" width="128" height="128" alt="icône d’oh-my-clipboard">
</p>

<h1 align="center">oh-my-clipboard</h1>

<p align="center">
  Un gestionnaire de presse-papiers pour macOS léger, gratuit et open source.<br>
  <a href="README.md">English</a> · <a href="README.zh-TW.md">繁體中文</a> · <a href="README.zh-CN.md">简体中文</a> · <a href="README.ja.md">日本語</a> · <a href="README.ko.md">한국어</a> · <a href="README.es.md">Español</a> · <b>Français</b> · <a href="README.de.md">Deutsch</a>
</p>

> Cette traduction a été générée automatiquement. Si quelque chose sonne faux ou est incorrect, dites-le-nous dans un issue ou un pull request.

---

Appuyez sur ⇧⌘V pour afficher en bas de l’écran tout ce que vous avez copié, puis choisissez une carte pour la coller dans l’app que vous utilisiez. Votre historique reste sur votre Mac.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/shots/shelf-en-dark.jpg">
    <img src="docs/shots/shelf-en-light.jpg" width="860" alt="La rangée de cartes en bas de l’écran">
  </picture>
</p>

[Site web](https://nyxaren.github.io/oh-my-clipboard/)

## Moins, c’est mieux

oh-my-clipboard ne fait qu’une chose : il retient ce que vous copiez et vous permet de le coller à nouveau. Il a juste ce qu’il faut de fonctions pour servir tous les jours, et rien dont vous ne vous servirez jamais.

- **Gratuit et open source** : pas de compte, pas d’abonnement, pas de publicité
- **Minuscule** : un téléchargement d’environ 3 Mo, construit avec les frameworks d’Apple ; le seul composant tiers est Sparkle, qui gère les mises à jour
- **Privé** : pas de synchronisation dans le cloud, pas de statistiques ; votre historique ne quitte jamais votre Mac

## Fonctions

- **Étagère de cartes** en bas de l’écran, colorées selon l’app d’où vient la copie
- **Votre propre raccourci** : ⇧⌘V par défaut ; enregistrez n’importe quelle autre combinaison dans les Réglages
- **Recollez** avec ↩, en texte brut avec ⇧↩, ou les neuf premières cartes avec ⌘1–⌘9
- **Recherche** pendant la saisie, avec des filtres comme `app:safari`, `type:image` (`text`, `rich`, `link`, `image`, `file`) et `date:today` (`yesterday`, `7d`, `30d`, `2026-05`)
- **Aperçu** avec la barre d’espace ; copier sans coller avec ⌘C ; supprimer avec ⌫ et annuler avec ⌘Z
- **La confidentialité d’abord** : ignore les gestionnaires de mots de passe et le contenu marqué comme masqué, vous laisse exclure n’importe quelle app et supprime automatiquement les entrées après la durée de conservation choisie
- **Sons** quand une copie réussit et quand vous collez depuis l’étagère (désactivables)
- **Mises à jour automatiques** : affiche les nouveautés, puis télécharge et installe en un clic ; peut inclure les préversions
- **Huit langues** : English, 繁體中文, 简体中文, 日本語, 한국어, Español, Français et Deutsch. Suit la langue de votre Mac par défaut ; choisissez-en une autre dans **Réglages › Général › Langue**

## Configuration requise

- macOS 26 ou version ultérieure
- Pour compiler depuis les sources : Command Line Tools (`xcode-select --install`) ; Xcode complet n’est pas nécessaire

## Installation

Choisissez **une seule** méthode par Mac (voir [Ne mélangez pas les méthodes d’installation](#mixing)).

### A. Télécharger une version publiée

1. Téléchargez le dernier `.dmg` depuis [Releases](https://github.com/NyxAren/oh-my-clipboard/releases) et faites glisser oh-my-clipboard dans Applications.
2. L’app n’est pas encore notarisée par Apple, donc Gatekeeper la bloque la première fois. Ouvrez **Réglages Système › Confidentialité et sécurité**, faites défiler vers le bas et cliquez sur **Ouvrir quand même**.

### B. Compiler depuis les sources

```zsh
scripts/make-cert.sh   # crée un certificat de signature local (une fois par Mac)
scripts/bundle.sh      # compile, installe dans ~/Applications et lance l’app ; relancez-le après avoir récupéré des modifications
```

### Après l’installation

Activez oh-my-clipboard dans **Réglages Système › Confidentialité et sécurité › Accessibilité**. Sans cela, choisir une carte ne peut pas coller dans l’app que vous utilisiez.

## Mises à jour

Une fois par jour, l’app vérifie si une nouvelle version existe. Si c’est le cas, une fenêtre présente les nouveautés ; cliquez sur **Installer la mise à jour** et l’app la télécharge, se remplace et se relance. Votre historique et vos réglages sont conservés. Vous pouvez aussi choisir **Rechercher des mises à jour…** dans le menu de la barre des menus à tout moment.

Pour essayer les préversions, activez **Inclure les préversions** dans **Réglages › À propos**.

Les mises à jour sont distribuées avec [Sparkle](https://sparkle-project.org), et chacune est vérifiée par une signature avant d’être installée. La vérification télécharge la liste des mises à jour depuis `nyxaren.github.io` et la mise à jour elle-même depuis GitHub, et n’envoie rien d’autre que le nom et la version de l’app. Aucun contenu du presse-papiers ni aucune donnée personnelle ne quitte votre Mac. Vous pouvez désactiver **Rechercher automatiquement les mises à jour** au même endroit.

<a id="mixing"></a>
## Ne mélangez pas les méthodes d’installation

- L’autorisation d’Accessibilité est liée au **certificat de signature** de l’app, pas à son nom. Les versions publiées et vos propres compilations sont signées avec des certificats différents.
- Si vous passez d’une version publiée à votre propre compilation (ou l’inverse), macOS la considère comme une autre app : l’interrupteur d’Accessibilité peut sembler activé, mais le collage ne fonctionnera pas.
- `bundle.sh` installe dans `~/Applications`, alors que le `.dmg` va dans `/Applications`. Si les deux existent, c’est peut-être l’ancienne copie qui s’ouvre à la connexion.
- Si vous changez de méthode : **retirez** oh-my-clipboard de l’Accessibilité, ajoutez-la à nouveau et supprimez l’app de l’autre emplacement.

## Transférer l’historique et les réglages vers un autre Mac

1. Quittez oh-my-clipboard depuis la barre des menus sur les deux Mac.
2. Historique : copiez tout le dossier `~/Library/Application Support/OhMyClipboard/` (`clips.sqlite`, `clips.sqlite-wal` et `clips.sqlite-shm` doivent être déplacés ensemble).
3. Réglages :

   ```zsh
   defaults export com.ohmyclipboard.OhMyClipboard ~/Desktop/omc.plist   # sur l’ancien Mac
   defaults import com.ohmyclipboard.OhMyClipboard ~/Desktop/omc.plist   # sur le nouveau Mac
   ```

Votre historique peut contenir des mots de passe. Transférez-le par AirDrop ou avec une clé USB plutôt que par un stockage en ligne, et supprimez ensuite les fichiers intermédiaires.

## Contribuer

Les signalements de bugs et les idées sont les bienvenus dans [Issues](https://github.com/NyxAren/oh-my-clipboard/issues). Avant d’ouvrir un pull request :

- Pour tout ce qui dépasse une petite correction, ouvrez d’abord un issue pour vous mettre d’accord sur l’approche.
- Ajoutez ou mettez à jour les tests du comportement que vous modifiez et vérifiez que `scripts/test.sh` réussit.
- Limitez chaque pull request à une seule modification et décrivez ce qu’elle fait et comment vous l’avez vérifiée.
- Pour les modifications d’interface, joignez des captures avant et après en mode clair et sombre (`scripts/shelf-snapshot.sh` les génère dans toutes les langues).
- Les traductions autres que l’anglais et le chinois traditionnel, dans l’app et dans les README, ont été générées automatiquement. Les corrections de locuteurs natifs sont les bienvenues.

## Développement

```zsh
scripts/test.sh                        # tests unitaires (ajoutez --filter <nom> pour en lancer certains)
scripts/e2e-capture.sh                 # test de bout en bout avec un presse-papiers privé et une base de données temporaire
scripts/shelf-snapshot.sh <dossier>    # dessine l’étagère et la fenêtre de Réglages avec des données d’exemple, dans toutes les langues
```

Les textes de l’interface sont écrits en anglais dans le code ; les traductions se trouvent dans `Sources/ClipMac/Resources/<langue>.lproj/`. Quand vous ajoutez ou modifiez un texte, mettez aussi à jour `Localizable.strings` dans chaque dossier de langue ; les tests vérifient que chaque texte est traduit dans toutes les langues. Si vous ne pouvez pas en traduire un, ouvrez quand même la pull request en le précisant, et nous le compléterons.

Lancé avec `--watch-pasteboard`, l’exécutable de l’app refuse de démarrer sans un `--db` temporaire, afin que les tests n’écrivent jamais dans votre véritable historique.

## Licence

[MIT](LICENSE). Les mises à jour utilisent [Sparkle](https://sparkle-project.org), également sous licence MIT.
