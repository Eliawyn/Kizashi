# Kizashi

Roguelite tactique au tour par tour pour mobile, en portrait. On descend dans un donjon combat après combat, sur une petite grille. Les ennemis annoncent leurs attaques à l'avance (les *kizashi*, les présages), et il n'y a aucun hasard caché.

Le jeu est fait avec **Godot 4.7** (GDScript), pour iPhone et Android. Pour l'instant c'est un prototype.

## Ce qu'il faut installer

| Outil | Pourquoi | Où |
|---|---|---|
| **Godot 4.7.x**, version *standard* (pas .NET) | Éditer et lancer le jeu | [godotengine.org/download](https://godotengine.org/download) |
| **Modèles d'export Godot 4.7.x** | Exporter vers iOS ou Android | Dans Godot : *Éditeur > Gérer les modèles d'export… > Télécharger et installer* |
| **Xcode** (Mac uniquement) | Installer le jeu sur un iPhone | Mac App Store |
| **Git** | Récupérer le projet | Déjà présent sur macOS (`git --version`) |

Sur Mac, glisse `Godot.app` dans le dossier **Applications**. Le jeu n'utilise aucun plugin ni aucune dépendance externe.

## Récupérer le projet

```bash
git clone git@github.com:Eliawyn/Kizashi.git kizashi
```

## Ouvrir et lancer le jeu

1. Ouvre Godot. Dans le gestionnaire de projets, clique sur **Importer**, choisis le fichier `project.godot` du dossier `kizashi`, puis **Importer et éditer**.
2. Au premier lancement, Godot importe les ressources. Ça prend quelques secondes.
3. Appuie sur **F5**, ou sur le bouton ▶ en haut à droite. Une fenêtre au format téléphone (540×960) s'ouvre, et la souris remplace le doigt.

**Commandes en jeu**
- **Se déplacer :** appuie sur ton personnage, glisse jusqu'à une case bleue, puis relâche.
- **Lancer un sort :** appuie sur une carte de sort, glisse sur une case en surbrillance, puis relâche.
- Relâcher ailleurs annule l'action.
- **Fin de tour** laisse jouer l'ennemi.

## Lancer les tests

La logique de combat a ses propres tests, sans interface. Depuis le dossier du projet :

```bash
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script res://tests/test_grid_state.gd
```

```bash
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script res://tests/test_combat_state.gd
```

Chaque test affiche `all passed` quand tout va bien. Sous Windows ou Linux, remplace le chemin par celui de ton exécutable Godot.

## Tester sur iPhone

En résumé :
1. Une seule fois, il faut configurer Xcode, ton compte Apple et le mode développeur de l'iPhone.
2. Ensuite, dans Godot : *Projet > Exporter… > iOS > Exporter le projet*. Le projet Xcode est créé dans `export/`.
3. Ouvre `export/kizashi.xcodeproj`, choisis ton équipe dans *Signing & Capabilities*, sélectionne l'iPhone branché, puis lance ▶ (Run).

Avec un compte Apple gratuit, l'app cesse de s'ouvrir au bout de 7 jours : il suffit de relancer Run depuis Xcode.

Toutes les étapes en détail sont dans [docs/TESTING.md](docs/TESTING.md).

Le dossier `export/` est ignoré par git, les exports ne finissent donc jamais dans les commits.

## Organisation du projet

```
project.godot        Réglages du projet (portrait 1080×1920, rendu Mobile)
main.tscn            Scène principale : l'écran de combat
src/combat/          Règles du jeu, sans affichage : grille, unités, tours, ennemis
src/spells/          Définition d'un sort (SpellData)
src/battle/          Affichage et interactions : plateau, cases, personnages, cartes, écrans
data/spells/         Sorts gagnables en récompense, un fichier .tres par sort
data/starters/       Sorts de départ
data/ultimates/      Sort ultime
data/enemies/        Types d'ennemis (EnemyData)
tests/               Tests de la logique de combat
docs/                Documentation (tester sur Mac et iPhone)
export_presets.cfg   Préréglage d'export iOS
```

**Principes à garder**
- **L'état du combat est séparé de l'affichage.** `CombatState` (dans `src/combat/`) ne connaît aucun nœud. Il renvoie des événements que `src/battle/battle.gd` rejoue à l'écran. Les règles restent ainsi testables sans lancer le jeu.
- **Les sorts et les ennemis sont des données.** Pour en ajouter un, crée un fichier `.tres` dans `data/`, sans toucher au code. Tu peux l'éditer dans l'inspecteur de Godot.
- **Rien n'est caché ni aléatoire dans les intentions ennemies :** toute attaque est annoncée sur la grille avant de tomber.
