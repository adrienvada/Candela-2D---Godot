class_name Donnees
## Tout l'équilibrage du jeu tient ici : armes, classes, difficulté.

## degats par projectile ; cadence en tirs/s ; dispersion et recul en degrés ;
## bruit = distance (m) à laquelle un tir s'entend ; flash = intensité de l'éclair.
const ARMES := {
	&"pistolet": {nom = "Pistolet silencieux", degats = 34.0, cadence = 5.0, auto = false, chargeur = 9, reserve = 45, recharge = 1.5,
		dispersion = 0.5, recul = 1.5, plombs = 1, portee = 45.0, bruit = 8.0, flash = 0.12, culasse = 0.035},
	&"mitraillette": {nom = "Pistolet-mitrailleur", degats = 23.0, cadence = 11.5, auto = true, chargeur = 30, reserve = 120, recharge = 2.2,
		dispersion = 1.1, recul = 0.75, plombs = 1, portee = 55.0, bruit = 40.0, flash = 1.0, culasse = 0.03},
	&"pompe": {nom = "Fusil à pompe", degats = 14.0, cadence = 1.15, auto = false, chargeur = 6, reserve = 30, recharge = 2.9,
		dispersion = 3.6, recul = 5.0, plombs = 9, portee = 26.0, bruit = 45.0, flash = 1.6, culasse = 0.09},
	&"verrou": {nom = "Fusil à verrou", degats = 96.0, cadence = 0.8, auto = false, chargeur = 5, reserve = 25, recharge = 3.0,
		dispersion = 0.12, recul = 5.5, plombs = 1, portee = 90.0, bruit = 55.0, flash = 1.8, culasse = 0.07},
}

## torche : angle = demi-ouverture (degrés), portee (m), energie (rendu).
## pas = facteur de bruit des pas ; yeux = vitesse d'accoutumance au noir.
const CLASSES := {
	&"eclaireur": {nom = "Éclaireur", arme = &"pistolet", pv = 80.0, vitesse = 1.12, pas = 0.45, yeux = 1.8,
		torche = {angle = 20.0, portee = 20.0, energie = 48.0, teinte = Color(1.0, 0.86, 0.68)},
		phrase = "Entre, tue, ressort. Personne n'a rien vu.", atouts = "Pas feutrés · tir presque muet et sans éclair · yeux vite faits au noir",
		faille = "Fragile, torche courte", tenue = Color(0.09, 0.095, 0.11), sangle = Color(0.05, 0.05, 0.055), pieces = [&"ceinture"]},
	&"assaut": {nom = "Assaut", arme = &"mitraillette", pv = 100.0, vitesse = 1.0, pas = 1.0, yeux = 1.0,
		torche = {angle = 27.0, portee = 26.0, energie = 80.0, teinte = Color(0.93, 0.96, 1.0)},
		phrase = "Allume, tire, éteins, bouge.", atouts = "Tir automatique · torche équilibrée",
		faille = "Chaque rafale le désigne", tenue = Color(0.15, 0.17, 0.12), sangle = Color(0.12, 0.115, 0.08), pieces = [&"casque", &"gilet", &"poches", &"ceinture", &"genouilleres"]},
	&"breche": {nom = "Brèche", arme = &"pompe", pv = 140.0, vitesse = 0.87, pas = 1.35, yeux = 0.8,
		torche = {angle = 42.0, portee = 15.0, energie = 80.0, teinte = Color(1.0, 0.95, 0.86)},
		phrase = "Une pièce, une porte, un coup.", atouts = "Blindé · torche qui inonde toute une pièce · dévastateur de près",
		faille = "Lent, bruyant, aveugle de loin", tenue = Color(0.055, 0.06, 0.07), sangle = Color(0.035, 0.035, 0.04), pieces = [&"casque", &"gilet", &"poches", &"ceinture", &"genouilleres", &"sac"]},
	&"tireur": {nom = "Tireur", arme = &"verrou", pv = 90.0, vitesse = 0.95, pas = 0.8, yeux = 1.4,
		torche = {angle = 12.0, portee = 46.0, energie = 170.0, teinte = Color(0.86, 0.93, 1.0)},
		phrase = "Un trait de lumière. Une balle.", atouts = "Torche-pinceau très longue portée · une balle au torse suffit souvent",
		faille = "Un tir manqué, et tout le monde sait où il est", tenue = Color(0.20, 0.17, 0.11), sangle = Color(0.10, 0.085, 0.055), pieces = [&"poches", &"ceinture", &"sac"]},
}
const ORDRE: Array[StringName] = [&"eclaireur", &"assaut", &"breche", &"tireur"]

const ZONES := {&"tete": 2.4, &"torse": 1.0, &"jambes": 0.65}

const DIFFICULTES := [
	{nom = "Recrue", reaction = 0.75, erreur = 5.5, vue = 0.65, sang_froid = 0.45},
	{nom = "Aguerri", reaction = 0.45, erreur = 3.2, vue = 1.0, sang_froid = 0.7},
	{nom = "Vétéran", reaction = 0.26, erreur = 1.9, vue = 1.35, sang_froid = 0.9},
]
const INDICATIFS := ["Corbeau", "Vasseur", "Mirador", "Lynx", "Cendre", "Ferro", "Milan", "Sorgue", "Ténor", "Brume"]

static func classe(id: StringName) -> Dictionary: return CLASSES[id]
static func arme(id: StringName) -> Dictionary: return ARMES[id]
