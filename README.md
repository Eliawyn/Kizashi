# Kizashi, jalon C

Combat tactique en vue isométrique 2D, solo, hors ligne, en portrait. Une run enchaîne deux donjons, puis le Gardien du seuil. La progression — points, arbres, succès et connaissance — reste d'une run à l'autre.

## Lancer

Godot 4.8 stable. La suite passe aussi avec 4.5.2. Aucun plugin. Les illustrations des lots 0 à 4 sont dans `assets/` et s’importent à l’ouverture du projet.

- Dans l'éditeur : importer `project.godot`, puis F5.
- En ligne de commande, depuis ce dossier :

```bash
godot --path .
godot --path . --resolution 360x640
godot --path . --resolution 430x932
godot --path . -- --dossier=essai   # sauvegardes isolées dans user://essai/
```

La sauvegarde est dans `user://kizashi_combat.json`, avec sa copie `.bak`. Elle contient la run, le combat d'entraînement, le guide et la progression. Une sauvegarde du jalon B est migrée : la run en cours garde ses intentions complètes, la progression commence à zéro. Un bilan déjà atteint ne reçoit pas de points rétroactifs. Une sauvegarde du jalon A devient l'entraînement, sans run inventée.

## Tester

```bash
godot --headless --path . --script res://tests/run_tests.gd
godot --headless --path . --script res://tests/run_tests.gd -- --suite=progression
godot --headless --path . --script res://tests/equilibrage.gd
```

Suites : `projection`, `regles`, `ennemis`, `connaissance`, `reprise`, `audio`, `scene`, `marais`, `gardien`, `run`, `progression`, `cplus`. Le code de sortie vaut 0 si tout passe. Une erreur de script pendant un test compte comme un échec. Les sauvegardes des tests sont isolées des tiennes.

## Jouer

L'accueil propose une nouvelle run, la reprise, les arbres, et l'entraînement à part.

1. Au hub, choisis deux sorts parmi Braise, Onde, Rafale et Grappin, puis le premier donjon. Pas et Bâton restent toujours là. L'autre donjon suit. Chaque donjon a deux salles.
2. Touche une action, puis une dalle cernée de bleu. Rien n'est payé. La Rafale demande ensuite la case d'arrivée, à gauche ou à droite.
3. Lis l'aperçu : intention changée, silhouette d'arrivée, PV après le tour ennemi.
4. Confirme ou annule. Une autre dalle remplace l'aperçu, le doigt peut glisser.
5. Finis ton tour quand tu veux, même avec des PA.

Après la première salle : un bonus lié aux sorts équipés, jusqu'à la fin de ce donjon. À la sortie : +2 PV maximum avec un soin de 2, ou +1 au premier Bâton de chaque tour, pour le reste de la run. Ce bonus de Bâton ne se prend qu'une fois ; ensuite la sortie propose +1 bouclier au début de chaque salle.

Le Gardien reste invulnérable tant que ses deux vagues ne sont pas vaincues. Une défaite termine la run et ouvre le bilan.

Hors ciblage, touche une unité ou une dalle pour l'inspecter. Un appui maintenu ouvre la loupe. Les combats du jalon A restent dans le menu de test.

## Progression

- Un donjon terminé donne 1 point, crédité une seule fois au bilan. Le Seuil n'en donne pas. Avant le premier donjon terminé, seuls les succès et la connaissance persistent.
- Arbre commun : Souffle, +2 PV maximum, 1 point.
- Arbre personnel : Onde longue, +1 portée d'Onde, 1 point.
- Un nœud vaut pour la prochaine run, pas pour une run déjà commencée.
- Connaissance d'une famille : inconnue, puis type d'action après la première rencontre, puis intention complète après trois victoires. Les seuils sont dans `data/regles.tres`.
- À l'accueil, « Intentions visibles dès le début » sert à comparer. Le réglage vaut pour la prochaine salle.
- Le menu de test règle la connaissance à 0, 1 ou 2 sans prérequis. L'apprentissage reste au niveau 2.
- Le bilan montre les points, les succès nouveaux et les mesures de la run : tours, dégâts reçus, intentions modifiées, choix de Braise et d'Onde. Ces mesures restent sur l'appareil.

## Protocole de playtest

Trois testeurs, chacun sur une sauvegarde vierge, format portrait. Une personne anime, sans expliquer les intentions à l'avance.

1. Le testeur lance une run et choisit le Four en premier.
2. Avant chaque confirmation, il dit à voix haute ce qui va se passer : sa case d'arrivée, les PV, et ce que fera chaque ennemi visible.
3. L'animateur note la prédiction, puis le résultat réel. Une prédiction juste sur le type d'action, mais fausse sur la case ou les dégâts, compte comme un échec dès que ce détail était affiché.
4. Après la première salle, le testeur décrit la durée du bonus choisi.
5. En fin de séance, il ouvre le bilan et dit combien de points il a reçus, et pourquoi.
6. S'il a un point, il débloque un nœud et commence une seconde run. Il dit ce qui a changé.

À relever pour chaque testeur : prédictions justes et fausses, tours, dégâts reçus, intentions modifiées, sorts choisis, et le moment où il cesse de lire l'aperçu.

Si deux testeurs échouent sur la même interaction, revoir le signal de cette interaction avant d'ajouter du contenu. Les séances elles-mêmes ne font pas partie de cette livraison.

## Régler

| Quoi | Où |
| --- | --- |
| PV, résistances, PA, coûts, portées, dégâts, soin, bonus | `data/regles.tres`, dans l'inspecteur Godot |
| Seuils de connaissance, coût et effet des nœuds | même fichier, groupes Connaissance et Progression |
| Cartes d'entraînement | `scripts/core/scenarios.gd` |
| Cartes de la run et compositions | `scripts/core/dungeons.gd` |
| Délai et taille de la loupe | `HOLD_TIME` dans `scripts/ui/board_input.gd`, `RADIUS` et `ZOOM` dans `scripts/view/loupe.gd` |
| Taille des étiquettes | `TEXT_SIZE` et `HEIGHT` dans `scripts/view/label_layer.gd` |
| Couleurs | `scripts/view/palette.gd` |
| Sons et motifs | tables en tête de `scripts/audio/synth.gd` |
| Silhouettes | un script par visuel dans `scripts/view/painters/`, inscrit dans `scripts/view/visual_catalog.gd` |

Une run en cours garde ses PV et les nœuds figés à son départ. Les tests vérifient les valeurs de la spécification : en changer une fait échouer ceux qui en dépendent.

## Limites

- Sur téléphone, le jeu n'utilise pas les polices du système, et les images cuites restent dans la limite de 2048 px. Le toucher réel, l'encoche, la performance et le haut-parleur restent à vérifier sur l'appareil.
- La police dépend du système, avec repli sur celle de Godot.
- Dans une mêlée serrée, une étiquette peut s'éloigner de son unité. Un trait de rappel les relie.
- Les obstacles ont une propriété « destructible », mais rien ne les détruit.
- La vapeur ne gêne ni le Héron ni le Lotus : leur portée n'exige pas de ligne de vue.
- Les PV se conservent d'une salle à l'autre. Une défaite termine la run.
- Le motif des Marais est une esquisse sonore.
- Les playtests à trois testeurs restent à faire.

## Feuille de route

Reportés jusqu'à validation explicite : hardcore, perte de progression, cloud, boutique, héros supplémentaires, campagne complète.

### Variante du dernier sceau, à tester plus tard

Créer de la vapeur sur la case du Gardien pour lever le dernier sceau. Non implémentée.
