# Kizashi — Écrire son présage: le combat programmé

Dec 17, 2026 · @Maxime Bosquet

## Le cœur: écrire son présage

Le joueur écrit ses prochaines actions à l’avance, puis tout se joue d’un coup, ennemis compris. Il ne réagit plus tour après tour: il écrit son destin et regarde s’il tient.

- Les ennemis ont leur présage: leurs signes (kizashi) sont visibles pour les prochains instants.
- Le joueur écrit sa réponse: trois actions sur un rouleau en bas de l’écran.
- Il valide, et la scène se déroule, joueur et ennemis en même temps.

Le thème devient la mécanique. C’est un jeu de planification, proche d’un auto-battler, où l’on écrit le plan au lieu de composer une équipe.

## Un tour en détail

1. **Lire les signes.** Chaque ennemi affiche ses intentions pour les trois prochains temps: où il frappe, où il se déplace.
2. **Écrire le plan.** Le joueur trace son chemin au pinceau en trois étapes. Sur chaque étape, il pose une action: bouger, frapper, lancer un sort.
3. **Valider.** Le plan est scellé.
4. **Résolution.** Les trois temps se jouent comme une courte scène animée, tous les acteurs en même temps.
5. **Bilan.** Le joueur voit ce qui a tenu et ce qui a échoué, puis écrit les trois temps suivants.

Un combat dure quelques cycles de ce type, ce qui garde des salles de une à deux minutes.

## Sorts, pinceau et rembobinage

Les systèmes du document de design restent, mais servent le plan.

- **Sorts et slots:** les sorts équipés définissent les actions possibles sur chaque étape du plan. Chaque sort garde son passif lié.
- **Éléments et combos:** poser du feu au temps 1 pour qu’un ennemi le traverse au temps 2 devient le cœur des combos. Feu et eau donnent la vapeur, etc.
- **Ultime:** les pastilles d’éléments se remplissent au fil des plans. Pleines, elles permettent d’écrire un rite sur une étape.
- **Encre:** elle limite la longueur du plan, en cases tracées et en sorts posés.
- **Arbre de compétences:** il ouvre d’autres façons de planifier, par exemple un quatrième temps, voir les signes un temps plus loin, ou réordonner une action en cours.
- **Rembobinage:** pouvoir du premier personnage, prêté par le shinigami. Il permet de réécrire un plan raté, deux ou trois fois par run. Les autres personnages ont d’autres pouvoirs.

## Le donjon-défi: le moins de tours possible

Certains donjons sont fixes et conçus à la main: mêmes salles, mêmes ennemis, mêmes signes. Le but est de les réussir en le moins de tours possible.

Chaque salle a un **par**, comme au golf: le nombre de tours de référence.

| Résultat | Sceau | Récompense |
| --- | --- | --- |
| Sous le par | Sceau doré | Récompense rare |
| Au par | Sceau d’argent | Récompense normale |
| Au-dessus du par | Sceau d’encre | Récompense de base |

Un combat gagné donne donc envie d’être rejoué en mieux. Comme tout est visible et sans hasard, l’optimisation repose sur la réflexion, pas sur la chance.

Les donjons déjà terminés restent accessibles sur une carte. Le joueur peut y revenir pour améliorer le sceau de chaque salle et débloquer les meilleures récompenses. Avec un personnage plus évolué, une salle impossible en sceau doré peut le devenir.

## Objectifs et statistiques

Chaque donjon-défi affiche des objectifs secondaires. Chacun pousse vers un style de plan différent.

| Objectif | Ce qu’il récompense |
| --- | --- |
| Moins de tours | Plans agressifs et combos |
| Plus de dégâts infligés | Builds offensifs, enchaînements d’éléments |
| Moins de dégâts reçus | Lecture fine des signes, esquive |
| Aucun rembobinage | Plan juste du premier coup |
| Moins d’encre dépensée | Plans courts et précis |
| Combo le plus long | Préparation du terrain sur plusieurs temps |

En fin de donjon, un écran de bilan montre ces statistiques et les records personnels. Les objectifs peuvent changer d’un donjon à l’autre pour varier les approches.

## Endgame: les donjons difficiles

Une fois l’histoire terminée, le mode ++ propose d’enchaîner des donjons difficiles.

- Plusieurs ennemis par salle, dont les signes se croisent.
- Ennemis dont le présage change selon ce que fait le joueur, à lire sur plusieurs temps.
- Donjons enchaînés sans soin complet entre eux: les dégâts reçus comptent sur toute la série.
- Pars plus serrés et objectifs combinés, par exemple moins de tours et aucun dégât reçu.
- Classement des meilleurs scores par donjon.

C’est là que les arbres de compétences de chaque personnage montrent leurs différences de style.

## Jouer à deux: les codes de donjon

Chaque run peut se partager par un code. Un ami qui entre le code tombe sur exactement le même donjon: mêmes salles, mêmes ennemis, mêmes récompenses.

- Comparer les plans: qui a trouvé le chemin le plus court, qui a fait le plus gros combo.
- Comparer les statistiques de l’écran de bilan.
- Option plus tard: rejouer le plan d’un ami pour voir comment il a fait.

Techniquement, c’est simple: tout le contenu d’une run dépend d’une graine (seed). Le code, c’est cette graine.

## La timeline: lire le plan temps par temps

Pour rester lisible sur un téléphone, une timeline verticale s'affiche sur la droite de l'écran. Chaque élément correspond à un temps du plan.

- Toucher un élément montre l'action de ce temps sur la grille: celle du joueur et celles des ennemis.
- À la résolution, les actions se jouent une par une, et la timeline avance avec elles. On ne voit qu'une action à la fois.
- Les temps déjà joués restent dans la timeline: on garde l'historique et on peut revenir voir ce qui s'est passé.

C'est la réponse au risque de lisibilité: au lieu de tout afficher en même temps, on lit le plan un temps après l'autre.

## Planifier loin: risque et récompense

La longueur du plan devient un choix du joueur. Plus il écrit de temps à l'avance, plus il prend de risques, car les ennemis peuvent le surprendre en route. Mais plus il risque, plus il est récompensé: celui qui ose planifier loin va plus loin.

Question ouverte: quelle récompense pour un plan long?

- Plus d'encre pour les tours suivants.
- Un multiplicateur de dégâts sur les actions du plan.
- Une meilleure récompense de fin de salle.

## Risques et premier prototype

Risques à surveiller:

- **Lisibilité:** trois temps d’avance avec plusieurs ennemis, c’est beaucoup d’information sur un petit écran. Commencer à deux temps si besoin. La timeline (voir plus haut) doit y répondre.
- **Frustration:** un plan raté peut sembler injuste. L’aperçu avant validation et le rembobinage doivent l’atténuer.
- **Durée:** planifier prend du temps. Garder des salles courtes pour tenir les sessions de 5 à 10 minutes.

Prototype minimal:

- [ ] Grille 5x7, un personnage, un ennemi qui affiche ses intentions sur trois temps.
- [ ] Écrire trois actions (bouger, frapper), valider, voir la résolution simultanée.
- [ ] Compter les tours et afficher le par de la salle.
- [ ] Ajouter la case de feu pour tester un premier combo sur plusieurs temps.
- [ ] Faire tester à un ami: a-t-il envie de rejouer la salle pour faire mieux?
