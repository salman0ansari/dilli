extends RefCounted
## Two tested in-game traces, not a live route planner or street directions.
## Local metres, X east / Z south. © OpenStreetMap contributors, ODbL 1.0.
## See docs/pocket-walks.md and the independent controller fixtures for
## B–D–E north and the separate west walk from B to the F Block plaza.
# Hash the already parsed layouts, not a second JSON parse on the first M.
# Godot 4.7.2 var_to_bytes: the standard ring, then the Palika extension.
# An engine serialization change must be reviewed rather than guessing.
const RINGS := [
	"48e22234b7f51a50cdd229ce7f70407afed9eef315b2597c7a9f3a4b29f7b363",
	"c4e20559127d959953ae33748b93d4a47148ac4b75f1f7ea12d6d9f0be1b2f18"
]
const COMMON := [
	Vector2(267.04883, -317.314), Vector2(266.0, -302.0), Vector2(265.43, -282.78), Vector2(266.51, -277.75),
	Vector2(267.58, -271.45)
]
const EAST := [
	Vector2(275.2, -273.13), Vector2(287.46, -273.94), Vector2(306.88, -273.16), Vector2(331.93, -267.39),
	Vector2(347.75, -260.8), Vector2(362.85, -251.33), Vector2(367.28, -247.83), Vector2(371.24, -244.25),
	Vector2(375.18, -240.73), Vector2(378.66, -236.42), Vector2(383.4, -241.33), Vector2(390.2, -245.83),
	Vector2(395.33, -249.23), Vector2(403.3, -254.39), Vector2(410.44, -260.41), Vector2(412.92, -261.39),
	Vector2(418.81, -254.29), Vector2(422.13, -248.7), Vector2(423.81, -245.09), Vector2(425.82, -240.77),
	Vector2(432.03, -243.46), Vector2(436.78, -234.89), Vector2(440.95, -227.37), Vector2(445.51, -219.15),
	Vector2(441.72, -214.84), Vector2(442.93, -212.35), Vector2(446.58, -202.73), Vector2(449.11, -192.15),
	Vector2(451.26, -177.61), Vector2(451.5, -164.15)
]
const WEST := [
	Vector2(245.89, -263.77), Vector2(227.64, -253.5), Vector2(209.07, -239.58), Vector2(192.33, -215.84),
	Vector2(181.73, -194.26), Vector2(176.76, -170.01), Vector2(176.07, -140.09), Vector2(178.62, -123.95),
	Vector2(185.99, -103.67), Vector2(198.38, -83.31), Vector2(205.22, -72.47), Vector2(211.89, -64.39),
	Vector2(224.43, -54.62), Vector2(245.71, -43.59), Vector2(243.65, -38.52), Vector2(241.28, -32.52),
	Vector2(242.05, -23.58), Vector2(239.0, -15.18), Vector2(243.52, -13.25), Vector2(245.44, -12.67),
	Vector2(264.28, -7.22), Vector2(267.66, -9.77), Vector2(276.13, -7.55), Vector2(272.6, 8.04),
	Vector2(279.74, 8.45), Vector2(283.96, 8.66), Vector2(288.59, 8.88), Vector2(318.38, 6.68),
	Vector2(351.2, -1.92), Vector2(364.36, -7.57), Vector2(374.09, -11.75), Vector2(378.76, -14.4),
	Vector2(376.49, -17.97), Vector2(389.35, -26.13), Vector2(400.48, -35.46), Vector2(411.5, -46.75),
	Vector2(415.16, -51.61), Vector2(419.59, -57.48), Vector2(423.3, -54.75)
]
const D := Vector2(412.92, -261.39)

static func fits(data: Dictionary, street: Node) -> bool:
	# No planner, file I/O or save calls. Do not trust a layout marker
	# alone: the rendered blocks and the in-memory geometry must agree.
	if not street or not street.has_node("Gate3Exterior") or not street.has_node("EBlockWalk") or not street.has_node("FBlockPlaza"):
		return false
	var digest := HashingContext.new()
	if digest.start(HashingContext.HASH_SHA256) != OK or digest.update(var_to_bytes(data)) != OK:
		return false
	return digest.finish().hex_encode() in RINGS
