class_name AudioSettings
extends RefCounted
## Applies per-bus volume. Settings store integer percent 0-100; dB is computed only here.

## Settings key -> audio bus name.
const BUSES: Dictionary[String, StringName] = {
	"master": &"Master",
	"music": &"Music",
	"sfx": &"SFX",
	"ui": &"UI",
}


## 0 -> silence (-80 dB), 100 -> 0 dB.
static func percent_to_db(percent: int) -> float:
	if percent <= 0:
		return -80.0
	return linear_to_db(float(clampi(percent, 0, 100)) / 100.0)


## `volumes` maps settings keys (master, music, sfx, ui) to percent.
static func apply(volumes: Dictionary[String, int]) -> void:
	for key: String in BUSES:
		var idx: int = AudioServer.get_bus_index(BUSES[key])
		if idx < 0 or not volumes.has(key):
			continue
		var percent: int = volumes[key]
		AudioServer.set_bus_mute(idx, percent <= 0)
		AudioServer.set_bus_volume_db(idx, percent_to_db(percent))
