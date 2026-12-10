extends Node
## Autoload `Settings`: user preferences in a ConfigFile (user://settings.cfg).
## Run saves use a different file and format; never store them here.

const DEFAULT_PATH: String = "user://settings.cfg"
const VERSION: int = 1
const WINDOW_MODES: Array[String] = ["windowed", "fullscreen", "borderless"]
const DEFAULT_WINDOW_MODE: String = "windowed"
const DEFAULT_LANGUAGE: String = "ko"
const PLAYBACK_SPEEDS: Array[int] = [1, 2, 4]
const DEFAULT_VOLUMES: Dictionary[String, int] = {"master": 80, "music": 70, "sfx": 80, "ui": 80}

var path: String = DEFAULT_PATH
var window_mode: String = DEFAULT_WINDOW_MODE
var language: String = DEFAULT_LANGUAGE
var volumes: Dictionary[String, int] = DEFAULT_VOLUMES.duplicate()
## Combat playback speed multiplier; one of PLAYBACK_SPEEDS.
var playback_speed: int = PLAYBACK_SPEEDS[0]


## Reads `path`. Missing file, bad keys, or an unknown version fall back to defaults; never fails.
func load_settings() -> void:
	reset_to_defaults()
	var cfg: ConfigFile = ConfigFile.new()
	var err: Error = cfg.load(path)
	if err == ERR_FILE_NOT_FOUND or err == ERR_CANT_OPEN:
		return
	if err != OK:
		push_warning("Settings: cannot parse '%s' (error %d); using defaults" % [path, err])
		return
	if cfg.get_value("meta", "version", 0) != VERSION:
		push_warning("Settings: unknown version in '%s'; using defaults" % path)
		return
	var mode: Variant = cfg.get_value("display", "window_mode", 0)
	if mode is String and WINDOW_MODES.has(mode):
		window_mode = mode
	var lang: Variant = cfg.get_value("locale", "language", 0)
	if lang is String and not lang.is_empty():
		language = lang
	var speed: Variant = cfg.get_value("combat", "playback_speed", 0)
	if speed is int and PLAYBACK_SPEEDS.has(speed):
		playback_speed = speed
	for key: String in DEFAULT_VOLUMES:
		var vol: Variant = cfg.get_value("audio", key, -1)
		if vol is int and vol >= 0 and vol <= 100:
			volumes[key] = vol


## Writes every key to `path`.
func save_settings() -> Error:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("meta", "version", VERSION)
	cfg.set_value("display", "window_mode", window_mode)
	for key: String in DEFAULT_VOLUMES:
		cfg.set_value("audio", key, volumes[key])
	cfg.set_value("locale", "language", language)
	cfg.set_value("combat", "playback_speed", playback_speed)
	return cfg.save(path)


func reset_to_defaults() -> void:
	window_mode = DEFAULT_WINDOW_MODE
	language = DEFAULT_LANGUAGE
	volumes = DEFAULT_VOLUMES.duplicate()
	playback_speed = PLAYBACK_SPEEDS[0]


## Pushes window mode, volumes, and locale to the engine.
func apply() -> void:
	match window_mode:
		"fullscreen":
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		"borderless":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
		_:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
	AudioSettings.apply(volumes)
	TranslationServer.set_locale(language)
