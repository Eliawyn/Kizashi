# Équilibrage — Jalon E

Valeurs réellement lues dans `data/regles.tres`. Les tableaux E sont déjà à l’échelle ; aucun second ×3 n’est appliqué. Choix confirmés : échelle ×3 et vol de vie à 50 %.

Moteur utilisé pour les essais : Godot 4.8.stable.

## Constantes conservées

- Grille 7 × 9, marche cardinale
- 3 PA par tour en run, 4 PA en mode test
- PV persistants, Pas et une arme toujours disponibles
- Deux sorts distincts avant chaque donjon, troisième emplacement via S6
- Ennemis mobiles : 2 PM et une action principale, ordre stable des identifiants
- Intentions déterministes, connaissance 0–2, six cases candidates, pas de retirage à l’aperçu

## Échelle

| Personnage | PV | Attaque de référence |
|---|---:|---|
| Héroïne | 54 | Bâton 6, Braise 12 |
| Bec de braise | 21 | Tir 9, tir puissant 15, étincelle 3 |
| Cloche-bélier | 30 | Frappe 9, brise-arbre 12 |
| Encensoir | 18 | Encens 6, soin 6 |
| Crabe plié | 30 | Pince 6 |
| Héron d’encre | 21 | Simple 15, ligne/croix 9, éclaboussure 3 |
| Lotus flottant | 18 | Tir 6, bouclier 6 ou 12 |
| Gardien du seuil | 48 | Croix ouverte 12, anneau 9, fissure 15, scellé 6, phase 2 à 24 PV |

Bonus de sortie : +6 PV max et soin 6, premier Bâton +3, garde de salle 3.

Étalon vérifié : Onde contre un mur = 6 + 6 = 12. Collision de poussée 6 par case restante, Rafale 3, collatéral 3. Poussée contre un arbre : 3 par case bloquée.

## Sorts, états, terrain

Visée : axe ou Manhattan libre. LdV symétrique ; un coin bloque seulement si les deux côtés sont opaques. Averse et Éboulis ignorent les écrans. Givre exige la vue. Menhir exige un axe, distance 2–4.

| État | Pulsation | Durée |
|---|---:|---:|
| Poison | 2 | 3 |
| Brûlure | 3 | 2 |
| Gel | 1 et −1 PM | 2 |

Les pulsations ont lieu à la fin de l’activation du porteur, jamais à la pose. Feu et Gel s’annulent. L’eau retire Brûlure. Sur l’héroïne, le premier Pas payant gelé coûte 1 PA de plus.

Arbres : 12 PV, visuel abîmé à 6, plafond 2, 2 créations par action. Flaque + Terre = arbre si la case est libre. Aucun soin ni vol de vie en frappant un arbre.

## Armes

| Arme | PA | Dégâts | Limite |
|---|---:|---|---|
| Bâton | 1 | 6 | répétable |
| Katana | 1 | 7, critique 11 après déplacement réel | 1/tour |
| Naginata | 2 | 8, 10 sur la seconde si la première case est vide | 1/tour |
| Maillet | 2 | 9 au centre, 4 sur les côtés, puis poussée de 1 | 1/tour |

Grappin 9 puis Katana critique : 20 sans défense ni passif.

## Défenses

P4 : 2 PV réellement retirés rendent 1 PV. Reliquat impair conservé dans le tour, remis à zéro au changement de tour. Exclus : bouclier, armure, surplus, pulsations, collisions, arbres.

A1 : plafond 12, 18 avec A2. Bouclier puis armure puis PV. Combos : vapeur +3, arbre +4, Grappin au contact puis arme +3, une fois par famille et par tour. P4 et A1 exclusifs à l’équipement.

## Gardien et vagues

Le Gardien reste en D1, actif et invulnérable tant que le sceau tient. Fin de manche 1 : annonce scellée. Manche 2 : résolution. Vague 2 : vague 1 vide, ou fin de manche 5, verrou unique. En chevauchement à l’échéance, une case légale et une réponse possible priment sur l’ouverture sans perte de PV. L’aperçu de placement n’enchaîne pas une seconde simulation de vague.

Ouvert : 48 PV. À 24 PV ou moins, une zone secondaire de 6 peut s’ajouter. Victoire seulement à la mort du Gardien.

## Arbre

42 nœuds, cinq onglets Héros · Sorts · Mobilité · Support · Corps à corps. Budget actif 8. W0 gratuit. Graphe contrôlé par `Talents.graph_issues()`.

## Migration

Sauvegarde version 5, drapeau `scaled_e`. Une sauvegarde v4 à 11/18 PV devient 33/54. Un second chargement conserve 33/54. PA et PM inchangés. Les nœuds D restent acquis sans nouveau paiement.

## Ressources

Les 31 PNG du manifeste sont dans `res://assets/kizashi_e/`. Arbres, flaques et vapeur utilisent ces fichiers. Les sorts historiques restent sur `shared/spell_*.png`.

## Commandes exécutées

```
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script res://tests/run_tests.gd
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script res://tests/equilibrage.gd
```

Suite complète : 162 tests, 162 réussis, 0 échec, 37805 vérifications.

## Simulation d’équilibrage

IA prudente limitée à Pas, Bâton, Braise et Onde, graine 1, connaissance 2. Aucune valeur n’a été modifiée pour embellir ces résultats.

| Salle | Prudent | Négligent | Tours | PV restants |
|---|---|---|---:|---:|
| Four 1 (four d’abord) | gagnée | perdue | 9 | 54 |
| Four 2 | trop longue | perdue | 25 | 48, Cloche 24 |
| Marais 1 | gagnée | perdue | 9 | 48 |
| Marais 2 | gagnée | perdue | 11 | 48 |
| Seuil (four d’abord) | trop longue | perdue | 25 | 36, Gardien 48 |
| Marais 1 (marais d’abord) | gagnée | perdue | 9 | 48 |
| Marais 2 | gagnée | perdue | 11 | 48 |
| Four 1 (marais d’abord) | gagnée | perdue | 9 | 54 |
| Four 2 | trop longue | perdue | 25 | 48, Cloche 24 |
| Seuil (marais d’abord) | perdue | perdue | 18 | 0 |
| Gardien, entrée 18 PV, four | perdue | — | 16 | 0 |
| Gardien, entrée 18 PV, marais | perdue | — | 6 | 0 |

Les passes P4 puis A1 demandées par la fiche n’ont pas été simulées : le script actuel ne les active pas.

## Écarts et vérifications encore manuelles

- L’arbre mobile liste les nœuds par rang ; les arcs graphiques derrière les nœuds ne sont pas encore tracés.
- Les icônes d’état sont dans l’inspection et l’aperçu, pas encore en pastilles sur les silhouettes.
- Contrôle tactile 360 × 800, 390 × 844 et paysage de l’arbre à cinq onglets : non rejoué à la main dans cette passe.
- Lisibilité des PNG à 48 px et marges des arbres : à confirmer à l’écran.
- Rejouer les mêmes graines sans amélioration, puis P4, puis A1, avec mesures de soins et d’armure : non exécuté.
