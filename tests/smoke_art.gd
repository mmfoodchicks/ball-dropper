extends RefCounted
## The hand-drawn pieces the game cuts or turns: the shots, the statues, the
## menu icons and the app icon (art_in/README.md).

const BulletS := preload("res://src/combat/bullet.gd")
const DecorS := preload("res://src/town_decor.gd")
const TownArtS := preload("res://src/ui/menu/town_art.gd")

const ICONS := [
	"account anvil camp campfire credits gold haptics help info lantern map music",
	"padlock privacy reset sfx shard stat_dmg stat_hp stat_level stat_rate stat_speed story sunrise",
	"tab_alliance tab_gear tab_settings tab_store terms trophy",
]

var _check: Callable


func run(report: Callable) -> void:
	## `report` is smoke.gd's _check(cond, msg).
	_check = report
	_shots()
	_statues()
	_icons()
	_app_icon()


func _shots() -> void:
	## Both sheets point right, so a shot is turned to where it flies.
	for sheet in ["bullet_player", "bullet_enemy"]:
		var tex: Texture2D = load("res://assets/sprites/%s.png" % sheet)
		_check.call(tex.get_size() == Vector2(48, 48), "%s is 12 px, 4 times" % sheet)
	var b := BulletS.new()
	for way: Vector2 in [Vector2.RIGHT, Vector2.DOWN, Vector2(-1, -1)]:
		b.vel = way * 300.0
		_check.call(is_equal_approx(b.heading(), way.angle()), "a shot points along %s" % way)
	b.orbit_angle = 0.0
	for mode in ["orbit", "lob_orbit"]:
		b.mode = mode
		_check.call(is_equal_approx(b.heading(), PI * 0.5), "round the hero it points ahead")
	b.free()


func _statues() -> void:
	## Each stands on the same plinth: 58 px wide, its front corner 30 px
	## below the anchor and at the bottom of the sprite, and low enough not to
	## hide the houses.
	for m: Dictionary in DecorS.MONUMENTS:
		for look in range(1, 4):
			for turn in 4:
				var key := "%s_%d_%d" % [m["id"], look, turn]
				var piece: Array = TownArtS.PIECES[key]
				var size: Vector2i = piece[0].size
				_check.call(size.x >= 58 and size.x <= 64, "%s is as wide as a plot" % key)
				_check.call(size.y <= 71, "%s is not too high: %d" % [key, size.y])
				_check.call(piece[4].y + 31 == size.y, "%s stands on the ground" % key)
	var stone: Rect2i = TownArtS.PIECES["bulwark_1_0"][0]
	var atlas: Image = load("res://assets/town/town_atlas.png").get_image()
	var seen := {}
	for look in range(1, 4):
		var at: Rect2i = TownArtS.PIECES["bulwark_%d_0" % look][0]
		_check.call(at.size == stone.size, "a statue keeps its shape as it rises")
		# The helmet's crown, and the plinth's front corner.
		seen[atlas.get_pixel(at.position.x + 28, at.position.y + 6)] = true
		var foot := Vector2i(24, stone.size.y - 6)
		var plinth := atlas.get_pixelv(at.position + foot)
		_check.call(plinth == atlas.get_pixelv(stone.position + foot), "its plinth stays stone")
	_check.call(seen.size() == 3, "stone, bronze and gold differ")


func _icons() -> void:
	var names := " ".join(ICONS).split(" ")
	_check.call(names.size() == 30, "30 menu icons")
	for id in names:
		var tex: Texture2D = load("res://assets/ui/icons/%s.png" % id)
		_check.call(tex != null and tex.get_size() == Vector2(96, 96), "icon %s" % id)


func _app_icon() -> void:
	## Android's own sizes, and the pieces the presets name are there.
	var main := str(ProjectSettings.get_setting("application/config/icon"))
	_check.call(ResourceLoader.exists(main), "the project's icon: %s" % main)
	var presets := ConfigFile.new()
	presets.load("res://export_presets.cfg")
	var layers := {
		"main_192x192": 216,
		"adaptive_foreground_432x432": 432,
		"adaptive_background_432x432": 432,
		"adaptive_monochrome_432x432": 432,
	}
	for key: String in layers:
		var path := str(presets.get_value("preset.0.options", "launcher_icons/" + key, ""))
		_check.call(ResourceLoader.exists(path), "%s: %s" % [key, path])
		if ResourceLoader.exists(path):
			var tex: Texture2D = load(path)
			_check.call(tex.get_width() == layers[key], "%s is %d px" % [key, tex.get_width()])
