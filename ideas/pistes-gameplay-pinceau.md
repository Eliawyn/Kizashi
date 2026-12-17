# Kizashi — Pistes de gameplay: le pinceau

Dec 17, 2026 · @Maxime Bosquet

## Pourquoi chercher un autre geste

Le geste « je choisis un sort, puis je vise une case » ressemble trop à Waven et Dofus. Le jeu perd son identité dès la première action.

Les jeux à couloirs (type Darkest Dungeon) sont plus lisibles sur mobile, mais trop simples pour le combat visé.

Le besoin: garder le roguelite, les donjons courts et l’arbre de compétences, mais trouver un geste de combat propre à Kizashi. Deux pistes sont décrites ici: A, le tracé au pinceau en tour par tour; B, une version isométrique à deux doigts.

## Piste A: le tracé au pinceau

Un tour = un geste. Le joueur trace un chemin au doigt sur la grille, et le personnage le suit.

- Le déplacement est l’action: pas de menu, pas de ciblage séparé.
- Sur son passage, le personnage laisse la trace de son élément: feu, eau, vent, terre.
- Passer à côté d’un ennemi le frappe.
- Fermer une boucle autour d’un ennemi déclenche un effet.
- Les kizashi (attaques ennemies annoncées) restent au cœur: la vraie question devient « quel chemin évite les signes tout en piégeant les monstres ».

La grille reste, mais elle se joue autrement que Waven. Le thème suit: le joueur dessine littéralement son destin, ce qui colle au présage et à la DA encre sumi-e, pinceau et papier washi.

## Les sorts deviennent des règles du tracé

On ne lance plus les sorts: on les équipe, et ils changent ce que fait le chemin. Les slots à la Hades restent, mais ce sont des règles, pas des boutons.

| Sort équipé | Effet sur le tracé |
| --- | --- |
| Feu | La trace brûle |
| Charge | Trois cases en ligne droite = une charge qui repousse |
| Tempête | Une boucle fermée crée une tempête au centre |

Le build, c’est la façon de jouer son tracé. Chaque sort garde son passif lié.

**L’ultime** garde son principe: tracer remplit les pastilles d’éléments. Quand le compteur est plein, le tracé suivant devient un rite.

## L’encre remplace le mana

Chaque tour, le joueur reçoit une réserve d’encre. Chaque case tracée en consomme.

- Les sorts puissants coûtent plus d’encre par case.
- Le dilemme de chaque tour: un grand trait qui fait le tour de la salle, ou un trait court, précis et fort.
- Quand l’encre est vide, le pinceau s’arrête.

La trace sèche peu à peu sur le papier. L’encre rouge du feu s’efface en quelques tours. L’encre bleue de l’eau coule un peu sur les cases voisines.

## Des gestes faciles à apprendre

Le risque: des joueurs qui tracent des formes bizarres ou immenses. La grille et l’encre le règlent.

- **Aimantation:** le tracé se colle de case en case. Un geste tordu devient un chemin propre.
- **Limite:** l’encre plafonne la longueur du trait.
- **Aperçu puis validation:** rien ne part tout de suite. Le joueur voit les effets, valide, ou efface et recommence.
- **Peu de formes spéciales:** seulement la ligne droite et la boucle.
- **Tutoriel narratif:** le shinigami montre ces formes une par une pendant les premières salles.

Objectif: n’importe qui comprend le geste en une minute.

## L’évolution: le pinceau grandit

La progression passe par le pinceau lui-même. Trois axes, qui peuvent devenir les branches de l’arbre.

| Axe | Ce qui progresse | Effet en jeu |
| --- | --- | --- |
| Encre | La réserve par tour | Des tracés plus longs |
| Largeur | Le trait touche aussi les cases voisines | Le feu devient une vraie zone |
| Éclaboussure | Un coup sec en fin de trait projette des gouttes | Portée à 3 ou 4 cases, mais coûteux en encre |

Les deux styles de jeu en découlent:

- **Corps à corps:** tracer au contact des ennemis, avec des passifs défensifs.
- **Distance:** rester loin et éclabousser, avec des passifs qui fragilisent.

Les capacités signature aux paliers de l’arbre peuvent ajouter de nouvelles formes de tracé ou de nouvelles encres.

## Piste B: isométrique à deux doigts

Une vue isométrique sur une carte générée. Un doigt déplace le personnage, l’autre dessine des signes. Les combos naissent de l’enchaînement des sorts et des gestes.

Ce que ça change:

- Le jeu bascule vers le temps réel, donc vers l’action, comme Hades. Le tour par tour disparaît.
- Les signes deviennent des formes dessinées (cercle, trait, zigzag) qu’il faut reconnaître: plus dur à coder et à rendre fiable.
- Deux pouces sur un téléphone en portrait, c’est serré. Le paysage serait plus naturel.
- L’isométrique et la carte générée demandent plus d’assets, ce qui pèse en solo.

Variante hybride possible: le temps ralentit fortement dès que le doigt commence à dessiner. On garde la lecture des kizashi, avec plus de nervosité.

## Comparaison et prochains tests

| Critère | A: tracé tour par tour | B: isométrique deux doigts |
| --- | --- | --- |
| Rythme | Réfléchi, sessions de 5 à 10 min | Nerveux, action |
| Kizashi lisibles | Oui, au cœur du jeu | Plus difficiles à lire en mouvement |
| Prise en main | Un doigt, en portrait | Deux pouces, plutôt en paysage |
| Effort solo | Grille 2D, peu d’assets | Rendu isométrique, carte générée, reconnaissance de formes |
| Proche de Waven | Non, geste original | Non |

La piste A colle mieux au document de design et au prototype déjà lancé. La piste B peut servir de seconde exploration.

- [ ] Mini-proto du geste: grille, personnage, un ennemi immobile, tracer et valider. Juste sentir si c’est agréable au doigt sur iPhone.
- [ ] Ajouter l’encre rouge du feu et la consommation d’encre.
- [ ] Si le geste plait, ajouter un ennemi qui annonce son attaque.
- [ ] Plus tard, tester la variante B en version très simple: un stick, un trait, temps ralenti.
