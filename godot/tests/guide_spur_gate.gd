extends "res://tests/guidance_checks.gd"
## Run against the reviewed map. Advice responds to gate state without
## opening a real gate or moving the player.
const Story = preload("res://regal_walk.gd")

func _access(guide: Guide, arcade: Vector2, park: Vector2, metro: Vector2) -> void:
	super._access(guide, arcade, park, metro)
	var p := Story.LIC
	if not _require(guide._on_spur(p), "Fixture is not on the west spur"): return
	for gate in [park, metro]:
		_require(guide.hint(p, gate, false, false).is_empty(), "Closed spur goal had advice")
		var live := guide.hint(p, gate, true, true)
		_require(not live.is_empty(), "Open spur goal had no route")
		_require(guide.hint(p, gate, true, true) == live, "Stationary spur advice changed")
		_require(guide.hint(p, gate, false, false).is_empty(), "Relocked spur goal reused cached route")
		_require(guide.hint(p, gate, true, true) == live, "Reopen changed valid spur advice")
	_require(not _is_open("central-park") and not _is_open("rajiv-chowk"), "Advice changed mission access")
	if failure == 0: print("GUIDE_SPUR_GATE_OK")
