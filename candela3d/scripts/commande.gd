class_name Commande
extends RefCounted
## Ce qu'un cerveau (joueur ou bot) demande à son corps pour une image. Rien d'autre ne passe.
var dir := Vector2.ZERO      ## direction voulue dans le monde (x, z), longueur 0..1
var lacet := 0.0             ## orientation demandée
var tangage := 0.0
var tir := false
var torche := false          ## front : bascule la torche
var recharger := false
var accroupi := false
var sprint := false
