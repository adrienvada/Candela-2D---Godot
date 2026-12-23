# Candela

Un jeu de tir dans le noir. Votre torche est allumée ou éteinte, rien d'autre :
allumée, vous voyez et on vous voit ; éteinte, vous disparaissez et vos yeux se
font lentement à l'obscurité.

Ce dossier est un projet Godot 4.7 autonome. Il ne dépend de rien à la racine du
dépôt, où l'ancien jeu 2D reste intact.

## Jouer

```bash
GODOT=/Applications/Godot.app/Contents/MacOS/Godot
$GODOT --path candela3d --import   # une seule fois : prépare modèles et textures
$GODOT --path candela3d
```

| Action | Clavier et souris | Manette |
|---|---|---|
| Allumer, éteindre la torche | clic droit ou F | L1 ou L2 |
| Tirer | clic gauche | R1 ou R2 |
| Passer de la vue des yeux à la vue de dessus | V, Tab ou clic molette | Y / triangle |
| Se déplacer | ZQSD (WASD) ou flèches | stick gauche |
| Courir, s'accroupir, recharger | Maj, Ctrl ou C, R | L3, B, X |
| Pause | Échap | Start |

### À deux sur le même écran

Dans le menu, JOUEURS : À DEUX. Chacun choisit sa classe et a sa moitié d'écran,
avec sa propre vue (yeux ou dessus), contre 0 à 6 adversaires ; à 0, c'est un duel.

- Joueur 1 : clavier et souris.
- Joueur 2 : la manette. Sans manette : flèches pour avancer et tourner, Entrée
  pour tirer, L torche, O vue, K recharger, P courir, J pas feutrés (positions
  d'un clavier QWERTY ; le menu affiche les vraies touches). Le canon se lève alors
  tout seul.
- Avec deux manettes, le joueur 1 peut aussi prendre la première.

L'écran d'un joueur abattu reste noir tant que l'autre vit : il le renseignerait.

## Règles

Chacun pour soi, une seule vie par manche, premier à trois manches, contre un à
sept adversaires. Après 70 secondes de noir, les pièces se rallument une à une,
toutes les 7 secondes : on ne peut pas se cacher indéfiniment.

L'œil en bas de l'écran dit si vous êtes invisible, deviné ou exposé. Les
adversaires sont soumis à la même règle que vous (`scripts/lumiere.gd`) : ils ne
voient que ce qui est éclairé et découvert, et n'entendent que ce qui porte.

La vue de dessus n'est pas un avantage : elle ne montre que ce que les yeux du
personnage voient. Murs et dos restent noirs.

| Classe | Arme | Torche | Force | Faiblesse |
|---|---|---|---|---|
| Éclaireur | pistolet silencieux | 20 m | pas feutrés, tir presque muet et sans éclair, yeux vite faits au noir | fragile |
| Assaut | pistolet-mitrailleur | 26 m | polyvalent | chaque rafale le désigne |
| Brèche | fusil à pompe | 15 m, très large | blindé, dévastateur de près | lent et bruyant |
| Tireur | fusil à verrou | 46 m, très étroite | une balle suffit souvent | un tir manqué le trahit |

## Travailler dessus

- `scripts/donnees.gd` : tout l'équilibrage (armes, classes, difficulté).
- `scripts/lumiere.gd` : qui voit qui. L'image, l'œil de l'interface et les
  adversaires s'y réfèrent ; modifier l'un sans l'autre rend le jeu injuste.
- `scripts/joueur.gd` et `scripts/hud.gd` : une paire par joueur devant l'écran ;
  `Principal._installer()` monte une ou deux vues sur le même monde. Ce qui ne doit
  se voir que d'un joueur va sur son calque (`Joueur.couche`).
- `scripts/carte.gd` : le bâtiment. `scripts/bot.gd` : les adversaires.
- `tests/` : `godot --headless --path candela3d --fixed-fps 60 res://tests/tests.tscn`
  joue les règles et un match entier (une minute, code de sortie 1 si échec).
  `res://tests/parcours.tscn` joue une partie avec les vraies touches, du menu à
  l'écran de fin.
  `res://tests/duo.tscn` fait de même en écran partagé.
  `res://tests/photo.tscn -- <dossier>` écrit des images ; il faut une fenêtre.
- `outils/` : les scripts qui ont produit modèles, sons et textures.

Un projecteur de torche est 1,9 fois plus ouvert que son faisceau utile : le
reste est une nappe faible. Le même facteur est dans `outils/fabrique.py` et
dans `Lumiere.nappe()`.

## Pas encore là

Pas de multijoueur en ligne. Une seule carte.

## Origine des ressources

Décor, armes et matières : [Poly Haven](https://polyhaven.com) (CC0). Corps :
MakeHuman (CC0). Police : Barlow Condensed (OFL, voir `polices/OFL.txt`). Sons :
ceux de Candela 2D et synthèse.
