# Équilibrage — Jalon D

Valeurs réellement lues dans `data/regles.tres`. Playtest initial, sans adaptation secrète au niveau de vie.

## Constantes conservées

- Grille 7 × 9, déplacements cardinaux
- 18 PV de départ, PV persistants entre salles
- 3 PA par tour en run, 4 PA séparés en mode test
- Pas et Bâton fixes, deux sorts distincts parmi quatre, troisième emplacement si S6
- Ordre d'activation par identifiant
- Connaissance 0–2 pour les intentions conditionnelles ; dangers déjà posés toujours visibles

## Héroïne

| Action | PA | Portée | Effet |
|---|---:|---|---|
| Pas | 1 par case | chemin libre | répétable |
| Bâton | 1 | 1 | 2 physiques, bonus du premier coup conservé |
| Braise | 2 | 1–6 | 4 magiques ou feu |
| Onde | 2 | 1–4 | 2 magiques puis poussée de 1, ou eau |
| Rafale | 1 | 1–3 | décalage latéral de 1, y compris vers un obstacle |
| Grappin | 2 | 2–6 | 3 physiques puis attraction de 3 maximum |

Collision : cases restantes × 2 pour une poussée, × 1 pour Rafale. Collatéral : 1 par case restante. La collision ignore les résistances. Les boucliers absorbent avant les PV.

## Ennemis

| Ennemi | PV | PM | Action |
|---|---:|---:|---|
| Bec de braise | 7 | 2 | tir 3 à 1–6 ; tir puissant 5 annoncé puis résolu, recharge 3 |
| Cloche-bélier | 10 | 2 | frappe 3 ; charge 3 à 2–3, poussée 1, marche préalable ≤ 1, recharge 2 |
| Encensoir | 6 | 2 | soin 2 à 1–4 ; frappe 2 ; encens 2 à 1–3, recharge 2 |
| Crabe plié | 10 | 2 | pince 2 poussée 1 ; pince lourde poussée 2, recharge 2 |
| Héron d'encre | 7 | 2 | marque 5, éventail 3, croix 3, portée 5, croix recharge 3 |
| Lotus flottant | 6 | 2 | bouclier 2 ou 4, portée 3 diagonales ; trait 2 ; +1 PM sur l'eau |
| Gardien du seuil | 16 | 0 | croix 4, anneau 3, fissure 5 ; phase 2 à 8 PV, zone secondaire 2 |

Une recharge de N rend la compétence indisponible pendant les N activations suivantes. Les PM ne se stockent pas.

## Départs

Listes finales, après contrôle des décors :

| Salle | Cases candidates | Secours historique |
|---|---|---|
| Four 1 | B2 D1 F2 C3 E3 D4 | Cloche E3, Bec D1 |
| Four 2 | B2 C1 D2 F2 C3 E3 | Cloche E3, Bec C1, Encensoir D2 |
| Marais 1 | B2 D1 E2 C3 F3 D4 | Crabe C3, Héron E2 |
| Marais 2 | B3 C2 D2 F2 **E2** D4 | Crabe D4, Héron C2, Lotus D2 |
| Seuil vagues | B2 E2 F2 C3 D3 E3 | Combattant C3, tireur E2 |

Écart : Marais 2 proposait E3, occupé par un rocher. E2 le remplace.

Tirage : graine locale `hash(run/donjon/salle/visite/vague)`, ennemis triés par identifiant, cases par coordonnées, affectations injectives mélangées, première ouverture sans perte de PV. Repli historique seulement s'il passe les mêmes contrôles. Une vague bloquée reste en attente. Le Gardien reste en D1. Les cartes d'entraînement restent fixes.

Rejouer restaure l'état initial enregistré. Une reprise restaure les positions courantes. Un nouveau tirage de test ne change que la graine de placement.

## Arbre

27 nœuds V1–V5, P1–P5, M1–M5, I1–I6, S1–S6. Budget actif 8. Souffle → V1, Onde longue → I2. Sauvegarde version 4, copie avant migration, seconde lecture sans gain.

M1 : coûts cumulés 1, 1, 2, 3 PA pour 1 à 4 cases. M3 avant M1. Les cases gratuites et les poussées ne consomment pas M1.

P1 ne se cumule pas avec le bonus temporaire du Bâton. P4 ignore boucliers, collisions, brûlures. P5 une fois par élimination multiple, deux fois par combat.

## Écarts assumés

- Marais 2 : E3 est un rocher, remplacé par E2.
- Le Bec annonce le tir puissant seulement s'il commence déjà à 4–5 cases, sans marche préalable. Un tir immédiat reste prioritaire.
- M5 s'active en confirmant un Pas de 1 ou 2 cases tant qu'il n'a pas servi.
- Le tirage s'arrête à la première affectation jouable après mélange, pour garder l'ouverture fluide. Le nombre affiché en test est donc un minimum.
- Les cartes d'entraînement restent fixes.

## Paramètres à surveiller

- Durée des salles : viser 3–6 tours en salle normale, 5–8 en salle difficile
- Pression cumulée avec 18 PV
- Variété des ouvertures ; si une salle n'a qu'une disposition, élargir `starts`
- Fréquence du tir puissant, de la pince lourde et de la phase 2
- M1 + 0 PA, S5, V5

## Assets provisoires

Les nœuds réutilisent `mastery/tree.png` et les estampes `shared/spell_*.png`. Illustrations dédiées encore à produire, 256×256, encre sur papier :

- `assets/mastery/v2.png` … `v5.png`
- `assets/mastery/p1.png` … `p5.png`
- `assets/mastery/m1.png` … `m5.png`
- `assets/mastery/i1.png`, `i3.png` … `i6.png`
- `assets/mastery/s1.png` … `s6.png`
