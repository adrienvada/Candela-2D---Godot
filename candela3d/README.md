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

| Action | Clavier et souris | Manette (PlayStation) |
|---|---|---|
| Se déplacer, viser | ZQSD, souris | stick gauche, stick droit |
| Torche | clic droit ou F | L2 : effleurée, elle éclaire tant qu'on la tient ; à fond, elle reste allumée |
| Tirer | clic gauche | R2 |
| Recharger | R | Carré |
| Changer de vue (yeux, dessus) | V | Triangle |
| Courir | Maj | L1 |
| Pas feutrés | Ctrl | L3, à bascule |
| Accélérer la fin de la manche | Espace | Rond |
| Pause | Échap | Options |

Ce sont les boutons de Candela 2D. Tout se change dans OPTIONS, TOUCHES. Dans les
menus : croix ou stick, Croix valide, Rond revient, L1 et R1 tournent les pages.

### Les cartes

Sept, de la plus simple à la plus grande : le Carré (par défaut : quatre murs,
quatre piliers, deux murets), la Rotonde, le Cloître, la Croisée, le Bunker,
l'Usine, le Dépôt. On les choisit dans SOLO, À DEUX ou au salon.

### À deux sur le même écran

Dans le menu, À DEUX SUR CET ÉCRAN. Chacun choisit sa classe et a sa moitié d'écran,
avec sa propre vue (yeux ou dessus), contre 0 à 6 adversaires ; à 0, c'est un duel.

- Joueur 1 : clavier et souris.
- Joueur 2 : la manette. Sans manette : flèches pour avancer et tourner, Entrée
  pour tirer, L torche, O vue, K recharger, P courir, J pas feutrés (positions
  d'un clavier QWERTY ; le menu affiche les vraies touches). Le canon se lève alors
  tout seul.
- Avec deux manettes, le joueur 1 peut aussi prendre la première.

L'écran d'un joueur abattu reste noir tant que l'autre vit : il le renseignerait.

### En ligne, à un contre un

- **Réseau local** : 1V1 AMICAL, HÉBERGER EN RÉSEAU LOCAL ; l'autre machine tape
  l'adresse affichée. Rien à configurer (port UDP 7777).
- **Par Internet** : recherche d'adversaire, salon à code de six caractères et
  1v1 classé. Le code est là, mais Epic et Supabase sont en sommeil : les écrans
  le disent, et rien n'est simulé.

L'hôte décide de tout ; l'autre joueur voit ses propres gestes sans attendre, et ses
tirs sont jugés sur ce qu'il voyait.

### Réveiller Epic et Supabase

1. Copier `addons/epic-online-services-godot` (à la racine du dépôt) dans
   `candela3d/addons/`, et déclarer dans `project.godot`, avant `Reseau`, les
   autoloads `EOSGRuntime`, `HPlatform`, `HAuth`, `HLobbies` et `HP2P`, comme dans
   le `project.godot` de la racine.
2. Copier `eos_credentials.example.gd` en `eos_credentials.gd` et
   `supabase_config.example.gd` en `supabase_config.gd`, puis les remplir. Git
   ignore ces deux copies : ne jamais les versionner.
3. Le classement a aussi besoin des fonctions de `supabase/`, à la racine.

Ce chemin a été chargé avec le module d'Epic, mais jamais joué contre les vrais
serveurs depuis cette version.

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
- `scripts/cartes.gd` : le catalogue, une carte par entrée (plan, massifs, décor,
  lampes). `scripts/carte.gd` les construit. `scripts/bot.gd` : les adversaires.
- `scripts/jeu.gd` : réglages, touches et manette, gardés dans `user://candela.cfg`.
- `scripts/interface.gd` : tous les menus ; un écran est une fonction `_e_<nom>`.
- `scripts/reseau.gd` : le duel en réseau. `epic.gd` et `matchmaking.gd` : salons et
  recherche. `classement.gd` : Supabase.
- `tests/`, sans fenêtre, code de sortie 1 si échec. Ni les tests ni les photos ne
  touchent aux réglages et à l'historique du joueur.
  - `godot --headless --path candela3d --fixed-fps 60 res://tests/tests.tscn` : les
    règles, les sept cartes, la manette, puis un match entier. Par morceaux :
    `-- regles`, `-- match depot`.
  - `res://tests/parcours.tscn` (mêmes options) : les menus à la manette et une partie
    jusqu'à l'écran de fin. `res://tests/duo.tscn` : l'écran partagé.
  - `tests/reseau.sh` : un duel entre deux jeux. `tests/reseau.sh 60 15 3` ajoute 60 ms
    à l'aller, 15 ms de gigue et 3 % de pertes ; `BRUTAL=1 tests/reseau.sh` fait
    disparaître l'adversaire sans prévenir.
  - `res://tests/photo.tscn -- <dossier> [noms…]` écrit des images ; il faut une
    fenêtre.
- `outils/` : les scripts qui ont produit modèles, sons et textures.

Un projecteur de torche est 1,9 fois plus ouvert que son faisceau utile : le
reste est une nappe faible. Le même facteur est dans `outils/fabrique.py` et
dans `Lumiere.nappe()`.

## Pas encore là

Le jeu par Internet et le classement, tant qu'Epic et Supabase dorment. L'éditeur de
cartes de l'ancien jeu.

## Origine des ressources

Décor, armes et matières : [Poly Haven](https://polyhaven.com) (CC0). Corps :
MakeHuman (CC0). Police : Barlow Condensed (OFL, voir `polices/OFL.txt`). Sons :
ceux de Candela 2D et synthèse.
