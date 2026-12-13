extends AudioStreamPlayer
## Optional first-person foley. No polling, terrain queries, or gameplay RNG.
const RATE := 22050
const SPACING := [1.02, 0.96, 1.04, 0.98]
var _clips: Array[AudioStreamWAV] = []
var _phase := 0.5
var _steps := 0
var _focused := false
var _headless := DisplayServer.get_name() == "headless"


func _ready() -> void:
	var window := get_window()
	_focused = _headless or window.has_focus()
	window.focus_exited.connect(_focus.bind(false))
	window.focus_entered.connect(_focus.bind(true))
	for i in SPACING.size():
		_clips.append(_synthesize(i))


func _focus(active: bool) -> void:
	_focused = active
	if not active:
		_quiet()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_quiet()


func _quiet() -> void:
	_phase = 0.5
	stop()
	stream = null


# Called after collision resolution and mission gates, never from raw input.
func travel(motion: Vector3, grounded: bool, delta: float) -> void:
	if not grounded or not _focused or not can_process() or delta <= 0.0 or delta > 0.1:
		_phase = 0.5
		return
	var metres := Vector2(motion.x, motion.z).length()
	var speed := metres / delta
	# Ignore solver jitter and discontinuities, including large position changes.
	if not is_finite(speed) or speed < 0.3 or speed > 6.5:
		_phase = 0.5
		return
	var running := speed > 4.5
	var index := _advance(metres, running)
	if index >= 0:
		stream = _clips[index]
		volume_db = -5.0 if running else -10.0
		pitch_scale = 1.07 if running else 1.0
		# A headless simulation can run much faster than the audio thread.
		# Keep its cue decisions observable without flooding the mixer.
		if not _headless:
			play()


# Preserve fractional cadence when changing speed midway through a step.
func _advance(metres: float, running: bool) -> int:
	var index := _steps % SPACING.size()
	_phase += metres / ((1.78 if running else 1.56) * SPACING[index])
	if _phase < 1.0:
		return -1
	_phase -= 1.0
	_steps += 1
	return index


# A short, low heel impact and a softer, slightly delayed brush of the sole.
# Precompute four mono PCM variants; no per-sample work during a walk.
static func _synthesize(index: int) -> AudioStreamWAV:
	var noise := RandomNumberGenerator.new()
	noise.seed = 0xD1111 + index
	var pitch := noise.randf_range(93.0, 116.0)
	var delay := noise.randf_range(0.030, 0.055)
	var scuff := noise.randf_range(0.11, 0.20)
	var frame_count := int(RATE * 0.20)
	var pcm := PackedByteArray()
	pcm.resize(frame_count * 2)
	var grit := 0.0
	var low := 0.0
	var body := 0.0
	for i in frame_count:
		var t := float(i) / RATE
		grit += 0.4 * (noise.randf_range(-1.0, 1.0) - grit)
		low += 0.070 * (grit - low)
		body += 0.045 * (low - body)
		var heel := 0.14 * sin(TAU * (pitch - 160.0 * t) * t) + body + 0.13 * grit
		var sample := heel * minf(t * 500.0, 1.0) * exp(-49.0 * t)
		var toe := maxf(t - delay, 0.0)
		var brush := 0.83 * low + scuff * (grit - low)
		sample += brush * minf(toe * 120.0, 1.0) * exp(-23.0 * toe)
		sample *= minf(float(frame_count - 1 - i) / 90.0, 1.0)
		pcm.encode_s16(i * 2, roundi(clampf(sample, -0.94, 0.94) * 32767.0))
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = RATE
	clip.data = pcm
	return clip
