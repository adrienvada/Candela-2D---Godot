class_name Cartes
## Le catalogue des cartes. Une carte simple tient en un plan dessiné au clavier : un caractère par
## mètre carré, « # » pour un mur plein, « . » pour le sol. Le reste (lampes, zones qui se rallument,
## navigation) s'en déduit. Le Dépôt, lui, est décrit pièce par pièce.
##
## Clés facultatives d'une carte simple :
##   massifs : [forme, x, z, largeur, profondeur ou 0, hauteur, matière], en mètres
##   decor   : [modèle, x, z, rotation (°), hauteur (facultatif)]
##   lunes   : clartés permanentes ; vide = noir absolu

const DEFAUT := &"carre"
const ORDRE: Array[StringName] = [&"carre", &"rotonde", &"cloitre", &"croisee", &"bunker", &"usine", &"depot"]

const TOUTES := {
	&"carre": {nom = "Le Carré", taille = "22 × 22 m", conseil = "1 à 3 adversaires", phrase = "Quatre murs, quatre piliers, deux murets. Rien d'autre, et rien n'éclaire.",
		plan = PLAN_CARRE, mur = &"beton", sol = &"beton",
		massifs = [["boite", 5.5, 5.5, 0.9, 0.9, 3.6, &"beton"], ["boite", 16.5, 5.5, 0.9, 0.9, 3.6, &"beton"], ["boite", 5.5, 16.5, 0.9, 0.9, 3.6, &"beton"], ["boite", 16.5, 16.5, 0.9, 0.9, 3.6, &"beton"], ["boite", 11.0, 8.4, 4.0, 0.35, 1.1, &"beton"], ["boite", 11.0, 13.6, 4.0, 0.35, 1.1, &"beton"]],
		decor = [["old_military_crate", 1.0, 11.4, 90], ["old_military_crate", 1.0, 11.4, 84, 0.3], ["old_military_crate", 21.0, 10.6, 90], ["Barrel_01", 21.2, 0.9, 20], ["Barrel_02", 0.8, 21.1, 140]]},
	&"rotonde": {nom = "La Rotonde", taille = "20 × 20 m", conseil = "1 à 3 adversaires", phrase = "Un noyau plein au milieu : on se tourne autour sans jamais se voir.", plan = PLAN_ROTONDE, mur = &"platre", sol = &"use"},
	&"cloitre": {nom = "Le Cloître", taille = "24 × 24 m", conseil = "2 à 4 adversaires", phrase = "Huit blocs autour d'un cœur : chaque angle peut cacher quelqu'un.", plan = PLAN_CLOITRE, mur = &"brique", sol = &"use"},
	&"croisee": {nom = "La Croisée", taille = "22 × 22 m", conseil = "1 à 4 adversaires", phrase = "Quatre blocs, deux allées qui se croisent. Le centre appartient au plus patient.", plan = PLAN_CROISEE, mur = &"beton", sol = &"carreaux"},
	&"bunker": {nom = "Le Bunker", taille = "20 × 20 m", conseil = "1 à 4 adversaires", phrase = "Une salle fermée dans la salle. Deux entrées, et on vous entend dedans.", plan = PLAN_BUNKER, mur = &"usine", sol = &"acier"},
	&"usine": {nom = "L'Usine", taille = "26 × 20 m", conseil = "2 à 5 adversaires", phrase = "De longs murs, de longues lignes de tir. La torche du Tireur y règne.", plan = PLAN_USINE, mur = &"usine", sol = &"beton"},
	&"depot": {nom = "Le Dépôt", taille = "46 × 34 m", conseil = "4 à 7 adversaires", phrase = "Onze pièces, des portes, des étagères. Le grand bâtiment, à garder pour quand vous connaîtrez le noir.",
		L = 46.0, P = 34.0, ancre = Vector2(26.5, 11.5), salles = SALLES, ouvertures = OUVERTURES, massifs = MASSIFS, decor = DECOR, lunes = LUNES, secours = SECOURS, gaines = GAINES, rallumage = RALLUMAGE},
}

const PLAN_CARRE := [
		"......................",
		"......................",
		"......................",
		"......................",
		"......................",
		"......................",
		"......................",
		"......................",
		"......................",
		"......................",
		"......................",
		"......................",
		"......................",
		"......................",
		"......................",
		"......................",
		"......................",
		"......................",
		"......................",
		"......................",
		"......................",
		"......................",
	]
const PLAN_ROTONDE := [
		"....................",
		"....................",
		"....................",
		"....................",
		"....................",
		"....................",
		".........##.........",
		".......######.......",
		".......######.......",
		"......########......",
		"......########......",
		".......######.......",
		".......######.......",
		".........##.........",
		"....................",
		"....................",
		"....................",
		"....................",
		"....................",
		"....................",
	]
const PLAN_CLOITRE := [
		"........................",
		"........................",
		"........................",
		"........................",
		"........................",
		"........................",
		"......###......###......",
		"......###......###......",
		"......###......###......",
		"...........##...........",
		"...........##...........",
		"...........##...........",
		"...........##...........",
		"...........##...........",
		"...........##...........",
		"......###......###......",
		"......###......###......",
		"......###......###......",
		"........................",
		"........................",
		"........................",
		"........................",
		"........................",
		"........................",
	]
const PLAN_CROISEE := [
		"......................",
		"......................",
		"......................",
		"......................",
		"....####......####....",
		"....####......####....",
		"....####......####....",
		"......................",
		"......................",
		".........#..#.........",
		".........####.........",
		".........####.........",
		".........#..#.........",
		"......................",
		"......................",
		"....####......####....",
		"....####......####....",
		"....####......####....",
		"......................",
		"......................",
		"......................",
		"......................",
	]
const PLAN_BUNKER := [
		"....................",
		"....................",
		"....................",
		"....................",
		"....................",
		".....##########.....",
		".....#........#.....",
		".....#........#.....",
		".....#........#.....",
		".........##.........",
		".........##.........",
		".....#........#.....",
		".....#........#.....",
		".....#........#.....",
		".....##########.....",
		"....................",
		"....................",
		"....................",
		"....................",
		"....................",
	]
const PLAN_USINE := [
		"..........................",
		"..........................",
		"..........................",
		".....##............##.....",
		".....##............##.....",
		".....##............##.....",
		".....##....####....##.....",
		"...........####...........",
		"..........................",
		".........########.........",
		".........########.........",
		"..........................",
		"...........####...........",
		".....##....####....##.....",
		".....##............##.....",
		".....##............##.....",
		".....##............##.....",
		"..........................",
		"..........................",
		"..........................",
	]

# --- Le Dépôt -----------------------------------------------------------------
## Les murs se déduisent des pièces ; portes et baies se posent sur les arêtes. x va vers l'est, z vers le sud.
const SALLES := [
	{nom = "Entrepôt", r = Rect2(0, 0, 20, 20), mur = &"usine", sol = &"beton", lampes = [Vector2(5, 5), Vector2(15, 5), Vector2(5, 15), Vector2(15, 15)]},
	{nom = "Quai", r = Rect2(20, 0, 13, 10), mur = &"beton", sol = &"beton", lampes = [Vector2(23.5, 5), Vector2(29.5, 5)]},
	{nom = "Garage", r = Rect2(33, 0, 13, 13), mur = &"brique", sol = &"use", lampes = [Vector2(36.5, 6.5), Vector2(42.5, 6.5)]},
	{nom = "Couloir nord", r = Rect2(20, 10, 13, 3), mur = &"platre", sol = &"use", lampes = [Vector2(26.5, 11.5)]},
	{nom = "Bureau A", r = Rect2(20, 13, 7, 7), mur = &"platre", sol = &"carreaux", lampes = [Vector2(23.5, 16.5)]},
	{nom = "Bureau B", r = Rect2(27, 13, 6, 7), mur = &"platre", sol = &"carreaux", lampes = [Vector2(30, 16.5)]},
	{nom = "Machines", r = Rect2(33, 13, 13, 10), mur = &"beton", sol = &"acier", lampes = [Vector2(36.5, 18), Vector2(42.5, 18)]},
	{nom = "Couloir sud", r = Rect2(0, 20, 33, 3), mur = &"platre", sol = &"use", lampes = [Vector2(5, 21.5), Vector2(16, 21.5), Vector2(27, 21.5)]},
	{nom = "Vestiaires", r = Rect2(0, 23, 14, 11), mur = &"carreaux", sol = &"carreaux", lampes = [Vector2(4, 28.5), Vector2(10, 28.5)]},
	{nom = "Chaufferie", r = Rect2(14, 23, 14, 11), mur = &"usine", sol = &"beton", lampes = [Vector2(18, 28.5), Vector2(24.5, 28.5)]},
	{nom = "Archives", r = Rect2(28, 23, 18, 11), mur = &"beton", sol = &"use", lampes = [Vector2(32, 28.5), Vector2(37.5, 28.5), Vector2(43, 28.5)]},
]
## [axe constant, coordonnée, de, à, type] — "x" : mur nord-sud à x = coordonnée.
const OUVERTURES := [
	["x", 20, 3, 6, "porte"], ["x", 20, 10.5, 12.5, "porte"], ["x", 33, 4, 7, "porte"], ["x", 33, 10.5, 12.5, "porte"], ["x", 27, 15, 16.5, "porte"], ["x", 33, 20.5, 22.5, "porte"],
	["x", 14, 28.5, 30.5, "porte"], ["x", 28, 27.5, 29.5, "porte"],
	["z", 20, 4, 6, "porte"], ["z", 20, 14, 16, "porte"], ["z", 10, 26, 28, "porte"], ["z", 13, 21.5, 23, "porte"], ["z", 13, 30.5, 32, "porte"], ["z", 20, 24.5, 26, "porte"], ["z", 20, 28, 29.5, "porte"],
	["z", 13, 38, 41, "porte"], ["z", 23, 40, 42, "porte"], ["z", 23, 2.5, 4, "porte"], ["z", 23, 10.5, 12, "porte"], ["z", 23, 18, 20, "porte"], ["z", 23, 30, 31.5, "porte"],
	["z", 13, 24, 26, "baie"], ["z", 13, 28, 29.5, "baie"], ["z", 20, 21, 23.5, "baie"], ["z", 20, 30.5, 32.5, "baie"], ["z", 20, 8, 11, "baie"], ["z", 10, 21.5, 24, "baie"], ["x", 33, 15, 18, "baie"], ["z", 23, 23, 26, "baie"],
]
const DECOR := [
	# Entrepôt : trois travées d'étagères, une allée centrale, des caisses
	["steel_frame_shelves_03", 3.6, 4.2, 0], ["steel_frame_shelves_03", 6.1, 4.2, 180], ["steel_frame_shelves_03", 8.6, 4.2, 0], ["steel_frame_shelves_03", 13.4, 4.2, 180], ["steel_frame_shelves_03", 15.9, 4.2, 0],
	["steel_frame_shelves_03", 3.6, 8.6, 180], ["steel_frame_shelves_03", 6.1, 8.6, 0], ["steel_frame_shelves_03", 13.4, 8.6, 0], ["steel_frame_shelves_03", 15.9, 8.6, 180],
	["steel_frame_shelves_03", 3.6, 13.0, 0], ["steel_frame_shelves_03", 8.6, 13.0, 180], ["steel_frame_shelves_03", 13.4, 13.0, 0], ["steel_frame_shelves_03", 15.9, 13.0, 0],
	["old_military_crate", 10.9, 17.2, 12], ["old_military_crate", 10.9, 17.2, 4, 0.3], ["old_military_crate", 10.95, 17.2, -8, 0.6], ["wooden_military_crate", 9.3, 16.7, 80], ["wooden_crate_01", 9.3, 16.7, 95, 0.46],
	["industrial_storage_cart", 18.2, 17.6, 90], ["hand_truck", 1.0, 17.6, 60], ["Barrel_01", 0.8, 0.9, 20], ["Barrel_02", 1.5, 0.8, 140], ["barrel_03", 0.9, 1.7, 0], ["cement_bag", 18.6, 1.2, 80], ["cement_bag", 18.6, 1.2, 95, 0.17], ["cement_bag", 18.55, 1.25, 70, 0.34],
	["power_box_01", 0.35, 11.0, 90, 1.3], ["trashbag", 19.3, 13.6, 10], ["cardboard_box_01", 11.2, 9.0, 25], ["cardboard_box_01", 11.6, 9.4, 70],
	# Quai
	["rideau", 23.0, 0.17, 0], ["rideau_tag", 24.3, 0.17, 0], ["rideau", 28.6, 0.17, 0], ["rideau", 29.9, 0.17, 0],
	["concrete_road_barrier_02", 24.2, 4.6, 0], ["concrete_road_barrier_02", 25.8, 4.7, 4], ["concrete_road_barrier_02", 29.6, 6.6, 90], ["wooden_crate_01", 21.2, 8.6, 10], ["wooden_crate_01", 21.2, 8.6, 95, 0.35], ["wooden_military_crate", 21.4, 7.8, 0],
	["hand_truck", 32.2, 1.0, -40], ["Barrel_02", 31.9, 8.9, 50], ["Barrel_01", 31.2, 9.2, 10], ["old_tyre", 26.4, 1.2, 0], ["old_tyre", 26.45, 1.15, 40, 0.16], ["plastic_crate_01", 23.0, 9.4, 15], ["trashbag", 20.7, 1.0, 70],
	# Garage
	["covered_car", 39.0, 6.0, 24], ["old_tyre", 34.2, 1.0, 0], ["old_tyre", 34.25, 1.05, 30, 0.16], ["old_tyre", 34.2, 0.98, 70, 0.32], ["old_tyre", 34.9, 1.3, 10], ["metal_tool_chest", 36.2, 0.6, 0], ["industrial_storage_cart", 44.6, 3.2, 90], ["Barrel_01", 45.2, 11.9, 0], ["Barrel_02", 44.5, 12.2, 30], ["barrel_03", 45.2, 11.1, 60],
	["metal_jerrycan", 37.0, 0.6, 15], ["worn_metal_rack", 45.4, 6.8, 90], ["worn_metal_rack", 45.4, 7.8, 90], ["portable_generator", 34.0, 9.3, 70], ["korean_fire_extinguisher_01", 33.5, 7.7, 90], ["rideau_tag", 41.0, 0.17, 0], ["rideau", 42.2, 0.17, 0], ["concrete_road_barrier_02", 42.4, 9.8, 60],
	# Couloirs
	["drawer_cabinet", 28.6, 10.5, 0], ["utility_box_01", 20.6, 13.0, 0], ["trashbag", 32.4, 10.6, 0], ["utility_box_01", 9.2, 22.6, 180], ["drawer_cabinet", 17.8, 20.5, 0], ["cardboard_box_01", 21.6, 22.5, 20], ["cardboard_box_01", 22.0, 22.6, 80], ["korean_fire_extinguisher_01", 0.5, 21.4, 90], ["SchoolChair_01", 13.0, 22.4, 200], ["plastic_crate_01", 32.3, 23.0, 5],
	# Bureaux
	["metal_office_desk", 22.0, 16.8, 90], ["SchoolChair_01", 23.0, 16.9, 80], ["metal_office_desk", 25.6, 18.2, 0], ["SchoolChair_01", 25.4, 17.3, 200], ["drawer_cabinet", 26.5, 14.2, -90], ["drawer_cabinet", 20.6, 19.0, 90], ["trashbag", 26.3, 19.3, 0], ["cardboard_box_01", 21.2, 14.0, 12],
	["metal_office_desk", 30.0, 16.4, 0], ["SchoolChair_01", 30.1, 15.5, 10], ["SchoolChair_01", 29.0, 17.4, 150], ["drawer_cabinet", 32.4, 19.0, -90], ["drawer_cabinet", 27.6, 18.6, 90], ["cardboard_box_01", 31.9, 14.0, 40],
	# Machines
	["old_military_compressor", 36.0, 16.2, 90], ["old_military_compressor", 36.0, 19.6, 95], ["portable_generator", 43.6, 14.2, 0], ["portable_generator", 44.8, 14.2, 5], ["utility_box_01", 45.4, 16.4, -90], ["utility_box_01", 45.4, 17.1, -90], ["utility_box_01", 45.4, 17.8, -90], ["industrial_storage_cart", 40.2, 18.0, 5], ["metal_tool_chest", 44.9, 21.6, -60], ["Barrel_02", 33.9, 22.2, 0], ["Barrel_01", 34.6, 22.4, 80],
	["tuyau_vanne", 45.8, 19.4, -90, 0.0], ["tuyau_droit", 45.8, 20.0, -90], ["tuyau_droit", 45.8, 20.3, -90],
	# Vestiaires
	["worn_metal_rack", 6.6, 24.0, 0], ["worn_metal_rack", 7.6, 24.0, 0], ["drawer_cabinet", 13.5, 25.6, -90], ["drawer_cabinet", 13.5, 26.8, -90], ["steel_frame_shelves_01", 6.0, 28.6, 90], ["steel_frame_shelves_01", 6.0, 29.7, 90], ["steel_frame_shelves_01", 6.52, 28.6, -90], ["steel_frame_shelves_01", 6.52, 29.7, -90], ["SchoolChair_01", 9.4, 29.8, 40], ["trashbag", 0.8, 24.0, 0], ["plastic_crate_01", 9.0, 33.3, 30],
	# Chaufferie
	["old_military_compressor", 26.4, 25.6, 180], ["portable_generator", 15.0, 24.3, 90], ["Barrel_01", 27.2, 33.2, 0], ["Barrel_01", 26.5, 33.4, 90], ["barrel_03", 27.3, 32.4, 40], ["metal_jerrycan", 15.0, 25.4, 70], ["metal_tool_chest", 14.6, 32.4, 90], ["cement_bag", 20.6, 33.2, 0], ["cement_bag", 20.62, 33.25, 12, 0.17],
	["tuyau_droit", 16.4, 33.8, 180], ["tuyau_droit", 16.8, 33.8, 180], ["tuyau_vanne", 17.3, 33.8, 180, 0.3], ["tuyau_droit", 23.0, 33.8, 180], ["tuyau_droit", 23.4, 33.8, 180], ["tuyau_vanne", 23.9, 33.8, 180, 0.3], ["power_box_01", 14.35, 27.0, 90, 1.3],
	# Archives
	["steel_frame_shelves_01", 32.0, 26.2, 90], ["steel_frame_shelves_01", 32.0, 27.3, 90], ["steel_frame_shelves_01", 32.0, 30.2, 90], ["steel_frame_shelves_01", 32.0, 31.3, 90], ["steel_frame_shelves_01", 34.8, 26.2, 90], ["steel_frame_shelves_01", 34.8, 27.3, 90], ["steel_frame_shelves_01", 34.8, 30.2, 90], ["steel_frame_shelves_01", 34.8, 31.3, 90],
	["steel_frame_shelves_01", 37.6, 27.3, 90], ["steel_frame_shelves_01", 37.6, 28.4, 90], ["steel_frame_shelves_01", 37.6, 31.3, 90], ["steel_frame_shelves_03", 42.6, 29.0, 0], ["steel_frame_shelves_03", 42.6, 29.75, 180], ["old_military_crate", 44.6, 32.6, 0], ["old_military_crate", 44.6, 32.6, 6, 0.3], ["wooden_military_crate", 42.9, 33.2, 0], ["cardboard_box_01", 29.0, 33.0, 0], ["cardboard_box_01", 29.5, 33.2, 40], ["cardboard_box_01", 29.2, 33.1, 20, 0.34], ["drawer_cabinet", 36.0, 23.6, 0], ["wooden_crate_01", 40.4, 32.4, 70],
]
## Cloisons, piliers et cuves : [forme, x, z, largeur, profondeur ou 0, hauteur, matière]
const MASSIFS := [
	["boite", 10.9, 6.4, 0.5, 0.5, 3.6, &"beton"], ["boite", 10.9, 10.8, 0.5, 0.5, 3.6, &"beton"], ["boite", 10.9, 14.6, 0.5, 0.5, 3.6, &"beton"],
	["boite", 2.2, 31.0, 0.14, 2.6, 2.1, &"carreaux"], ["boite", 4.0, 31.0, 0.14, 2.6, 2.1, &"carreaux"], ["boite", 9.8, 31.9, 0.14, 1.8, 2.1, &"carreaux"], ["boite", 11.8, 31.9, 0.14, 1.8, 2.1, &"carreaux"], ["boite", 10.0, 26.2, 2.6, 0.45, 1.1, &"carreaux"],
	["cuve", 19.0, 30.6, 2.0, 0, 2.7, &"rouille"], ["cuve", 22.0, 30.6, 2.0, 0, 2.7, &"rouille"], ["cuve", 38.9, 15.6, 1.5, 0, 2.4, &"rouille"], ["boite", 23.6, 26.4, 1.6, 0.9, 1.15, &"beton"],
]
## Clartés permanentes : la lune par les lanterneaux, et deux blocs de secours.
const LUNES := [Vector2(10.9, 2.2), Vector2(3.0, 16.6), Vector2(40.5, 10.6), Vector2(40.0, 25.4)]
const SECOURS := [[19.0, 22.85, 0.0], [45.85, 21.0, 90.0]]
const RALLUMAGE := [2, 8, 10, 0, 1, 6, 9, 7, 5, 4, 3]
const GAINES := [[1.2, 0.3, 1.2, 19.7, 0.42], [20.3, 12.4, 32.7, 12.4, 0.34], [0.3, 20.6, 32.7, 20.6, 0.36], [45.2, 0.3, 45.2, 12.7, 0.42], [14.4, 24.0, 27.7, 24.0, 0.5]]

static func def(id: StringName) -> Dictionary: return TOUTES[id] if TOUTES.has(id) else TOUTES[DEFAUT]

## Rectangles pleins d'un plan : [x, z, largeur, profondeur], les murs voisins fusionnés.
static func pleins(plan: Array) -> Array[Rect2]:
	var pris := {}; var out: Array[Rect2] = []
	for z in plan.size():
		for x in str(plan[z]).length():
			if plan[z][x] != "#" or pris.has(Vector2i(x, z)): continue
			var l := 1
			while x + l < str(plan[z]).length() and plan[z][x + l] == "#" and not pris.has(Vector2i(x + l, z)): l += 1
			var h := 1
			while z + h < plan.size() and range(l).all(func(i: int) -> bool: return plan[z + h][x + i] == "#" and not pris.has(Vector2i(x + i, z + h))): h += 1
			for i in l:
				for j in h: pris[Vector2i(x + i, z + j)] = true
			out.append(Rect2(x, z, l, h))
	return out

## La carte complétée : mêmes clés pour un plan et pour le Dépôt.
static func complete(id: StringName) -> Dictionary:
	var d := def(id).duplicate(); d.id = id
	for k: String in ["ouvertures", "massifs", "decor", "lunes", "secours", "gaines"]: if not d.has(k): d[k] = []
	if not d.has("plan"): d.zones = d.salles; return d
	d.L = float(str(d.plan[0]).length()); d.P = float(d.plan.size()); d.massifs = d.massifs.duplicate()
	d.salles = [{nom = d.nom, r = Rect2(0, 0, d.L, d.P), mur = d.mur, sol = d.sol, lampes = []}]
	var murs := pleins(d.plan)
	for r in murs: d.massifs.append(["boite", r.get_center().x, r.get_center().y, r.size.x, r.size.y, 3.6, d.mur])
	# Quatre quartiers, une lampe chacun, posée au plus près du centre du quartier sans être dans un mur
	var zones := []; var q := Vector2(d.L, d.P) / 2.0
	for k: Array in [["Nord-ouest", 0, 0], ["Sud-est", 1, 1], ["Nord-est", 1, 0], ["Sud-ouest", 0, 1]]:
		var r := Rect2(Vector2(k[1], k[2]) * q, q); var c := r.get_center(); var best := c; var bd := INF
		for i in 9:
			for j in 9:
				var p := c + Vector2(i - 4, j - 4) * 0.75; var e := p.distance_to(c)
				if e < bd and r.has_point(p) and not murs.any(func(m: Rect2) -> bool: return m.grow(0.8).has_point(p)): bd = e; best = p
		zones.append({nom = k[0], r = r, lampes = [best]})
	d.zones = zones; d.rallumage = [0, 1, 2, 3]; return d
