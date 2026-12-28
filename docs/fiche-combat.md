# Fiche de combat — jalon C

Valeurs actuelles de l’héroïne et des sept ennemis. Chaque ennemi joue une seule action par activation, dans l’ordre des identifiants.

Les résistances physique et magique sont à 0 partout. Le bâton et tous les coups ennemis sont physiques. Braise et Onde sont magiques. Aujourd’hui, ce partage ne change aucun chiffre.

Sources : `data/regles.tres`, `scripts/core/enemy_planner.gd`, `scripts/core/combat_rules.gd`, `scripts/core/dungeons.gd`.

## Héroïne

- 18 PV de départ
- 3 PA par tour en run (le menu de test peut lancer un combat à 4 PA)
- Résistance physique 0, résistance magique 0
- Les PV se conservent d’une salle à l’autre
- Grille 7 × 9, déplacement aux quatre directions
- Elle ne peut pas se cibler

| Action | PA | Dégâts | Type | Portée | Limite | Effet |
| --- | --- | --- | --- | --- | --- | --- |
| Pas | 1 par case | — | — | Chemin libre | Répétable | Contourne unités et rochers. Le coût est la longueur du chemin. |
| Bâton | 1 | 2 | Physique | 1, adjacente | Répétable | Un ennemi au contact. Refusé sur le Gardien scellé. |
| Braise | 2 | 4 | Magique | 1–6, en ligne | 1 fois par tour | Blesse l’ennemi ou pose du feu sur une case libre et nue. |
| Onde | 2 | 2 | Magique | 1–3, en ligne | 1 fois par tour | Blesse l’ennemi ou pose de l’eau sur une case libre et nue. |

Avec 3 PA, un tour typique est Braise + bâton (6 dégâts) ou Onde + bâton (4). Trois bâtons au contact font aussi 6. Finir le tour rend les PA et autorise à nouveau Braise et Onde.

### Sol, vue et bouclier

- Feu et eau ne blessent personne.
- Leur rencontre devient de la vapeur : elle coupe la vue et laisse marcher, puis disparaît à la fin du tour ennemi.
- Rocher, unité et vapeur coupent Braise, Onde, le tir du Bec et le soin de l’Encensoir.
- Le bouclier absorbe les dégâts après résistance, avant les PV.

### Bonus

| Source | Choix | Effet | Durée |
| --- | --- | --- | --- |
| Fin de première salle | Braise | +1 dégât (4 → 5) | Jusqu’à la fin de ce donjon |
| Fin de première salle | Onde | +1 portée (3 → 4) | Jusqu’à la fin de ce donjon |
| Sortie de donjon | PV | +2 PV maximum et soin de 2 | Reste de la run |
| Sortie de donjon | Bâton | +1 dégât (2 → 3, puis 4) | Reste de la run, cumulable |
| Arbre commun, 1 point | Souffle | +2 PV maximum | Runs suivantes |
| Arbre personnel, 1 point | Onde longue | +1 portée d’Onde | Runs suivantes |

## Ennemis, en une ligne

| Ennemi | Famille | Rôle | PV | Actions | Priorité |
| --- | --- | --- | --- | --- | --- |
| Bec de braise | Four | Tireur | 6 | Tir 4, sinon un pas | Ligne libre, portée 6 |
| Cloche-bélier | Four | Combattant | 8 | Charge 3, sinon un pas | Couloir libre, portée 3 |
| Encensoir | Four | Soutien | 5 | Soin 2, frappe 1, sinon un pas | Allié blessé en vue |
| Crabe plié | Marais | Combattant | 8 | Pousse 2 (+1 au mur), sinon un pas | Contact |
| Héron d’encre | Marais | Tireur | 6 | Marque, puis pique 5 | Distance 5, sans vue |
| Lotus flottant | Marais | Soutien | 5 | Bouclier 2, frappe 1, sinon un pas | Allié le plus bas |
| Gardien du seuil | Seuil | Boss | 12 | Scellé, puis croix 4 | Deux vagues d’abord |

Tous les coups ennemis sont physiques. Un pas ennemi coûte le tour entier. La cible prioritaire est l’Objectif s’il est vivant, sinon l’héroïne. Aucune salle actuelle ne place d’Objectif.

## Four des braises

Un seul candidat par rôle, donc pas de tirage.

- Salle 1 : Cloche en E3, Bec en D1, héroïne en D8
- Salle 2 : Cloche en E3, Bec en C1, Encensoir en D2, héroïne en D9

### Bec de braise — 6 PV

Résistances 0 / 0.

Tire pour 4 dégâts physiques si la cible est sur la même ligne ou colonne, à 1–6 cases, et si rien ne coupe la vue. Sinon il avance d’une case vers une dalle adjacente à la cible, ou attend s’il y est déjà. Vapeur, rocher et unité le forcent à marcher.

### Cloche-bélier — 8 PV

Résistances 0 / 0.

Charge pour 3 dégâts physiques sur un couloir cardinal libre, à 1–3 cases, et s’arrête sur la case juste avant la cible. La vapeur ne la gêne pas : seule une case impraticable coupe la charge. Hors couloir, elle avance d’une case comme les autres.

### Encensoir — 5 PV

Résistances 0 / 0.

Soigne d’abord l’allié le plus blessé, +2 PV, s’il est à 1–4 cases en ligne droite avec la vue libre. Au contact, et seulement s’il n’a personne à soigner, il frappe pour 1 dégât physique. Sinon il avance. Un allié en diagonale n’est pas soignable.

## Marais de papier

L’eau de ces salles est déjà posée. Elle ne blesse pas.

- Salle 1 : Crabe en C3, Héron en E2, héroïne en D8
- Salle 2 : Crabe en D4, Héron en C2, Lotus en D2, héroïne en D9

### Crabe plié — 8 PV

Résistances 0 / 0.

Au contact : 2 dégâts physiques et une poussée d’une case dans le prolongement du coup. Si cette case est libre, la cible y va. Sinon elle reste et subit 1 dégât de plus, donc 3. Hors contact, le Crabe avance d’une case. Il n’a pas de portée.

### Héron d’encre — 6 PV

Résistances 0 / 0.

À 1–5 cases, même en diagonale et à travers la vapeur, il marque la case actuelle de la cible. À sa prochaine activation, il pique cette case pour 5 dégâts physiques, qu’elle soit occupée ou non. Une seule case, pas une zone. S’il est trop loin, il avance et ne marque pas. Sortir de la marque avant sa pique annule le coup.

### Lotus flottant — 5 PV

Résistances 0 / 0.

Pose un bouclier de 2 sur l’allié aux PV les plus bas dans un rayon de 3, diagonales comprises, sans ligne de vue. L’allié peut être plein : le soin n’est pas une condition. Le bouclier tombe au début de la prochaine activation de ce Lotus, ou tout de suite s’il meurt. Sans allié à portée, il frappe au contact pour 1, sinon il avance.

## Gardien du seuil — 12 PV

Résistances 0 / 0.

Il commence en D1, invulnérable, et n’agit pas tant qu’une vague vit. Les deux vagues reprennent les rôles des donjons déjà visités, dans l’ordre choisi : combattant en C3, tireur en E2. La première vague est là dès le début. La suivante n’entre qu’à la fin du tour ennemi, et n’agit qu’au tour d’après.

Une fois ouvert, son premier tour se contente d’annoncer une croix : la case de la cible plus un pas dans les quatre directions, limité à la grille. Au tour suivant il frappe cette croix pour 4 dégâts physiques, sur tout le camp de l’héroïne présent, puis annonce tout de suite la croix suivante. Les autres ennemis ne sont pas touchés. La croix déjà posée reste visible même sans connaissance.

Tant qu’un sceau tient, bâton, Braise et Onde sont refusés sur lui et les dégâts calculés valent 0.
