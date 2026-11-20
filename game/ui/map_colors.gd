## Terrain tile colors for map rendering (visual only; logic uses DataDB).
class_name MapColors
extends RefCounted

const TILE_PX := 48

static var PALETTE := {
	"plain": Color("#8b9a6b"),
	"road": Color("#6a6a6a"),
	"factory": Color("#7a5a4a"),
	"forest": Color("#2d5a2d"),
	"bridge": Color("#8a7a5a"),
	"sea": Color("#2a4a8a"),
	"mountain": Color("#5a5a5a"),
	"sky": Color("#6a8aaa"),
	"rock": Color("#333333"),
	"ship": Color("#4a3a3a"),
	"valley": Color("#4a6a5a"),
	"shallows": Color("#4a7aaa"),
	"hill": Color("#7a7a4a"),
	"gate": Color("#1a0a2a"),
}

static func color_for(terrain_id: String) -> Color:
	return PALETTE.get(terrain_id, Color("#555555"))