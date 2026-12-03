extends GutTest

const SettingsScript: GDScript = preload("res://app/settings.gd")
const TMP_PATH: String = "user://test_settings.cfg"

var _settings: Node


func before_each() -> void:
	_settings = SettingsScript.new()
	_settings.path = TMP_PATH
	_remove_file()


func after_each() -> void:
	_remove_file()
	_settings.free()


func _remove_file() -> void:
	if FileAccess.file_exists(TMP_PATH):
		DirAccess.remove_absolute(TMP_PATH)


func _write(text: String) -> void:
	var f: FileAccess = FileAccess.open(TMP_PATH, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _assert_defaults() -> void:
	assert_eq(_settings.window_mode, "windowed")
	assert_eq(_settings.language, "ko")
	assert_eq(_settings.volumes, {"master": 80, "music": 70, "sfx": 80, "ui": 80})


func test_missing_file_gives_defaults() -> void:
	_settings.load_settings()
	_assert_defaults()


func test_save_then_load_round_trip() -> void:
	_settings.window_mode = "borderless"
	_settings.language = "en"
	_settings.volumes["master"] = 10
	_settings.volumes["music"] = 0
	_settings.volumes["sfx"] = 100
	_settings.volumes["ui"] = 55
	assert_eq(_settings.save_settings(), OK)
	var other: Node = SettingsScript.new()
	other.path = TMP_PATH
	other.load_settings()
	assert_eq(other.window_mode, "borderless")
	assert_eq(other.language, "en")
	assert_eq(other.volumes, {"master": 10, "music": 0, "sfx": 100, "ui": 55})
	other.free()


func test_invalid_values_fall_back_per_key() -> void:
	_write(
		(
			'[meta]\nversion=1\n[display]\nwindow_mode="stretched"\n'
			+ '[audio]\nmaster=150\nmusic="loud"\nsfx=20\n[locale]\nlanguage=5\n'
		)
	)
	_settings.load_settings()
	assert_eq(_settings.window_mode, "windowed")
	assert_eq(_settings.language, "ko")
	assert_eq(_settings.volumes, {"master": 80, "music": 70, "sfx": 20, "ui": 80})


func test_unknown_version_gives_defaults() -> void:
	_write('[meta]\nversion=99\n[display]\nwindow_mode="fullscreen"\n')
	_settings.load_settings()
	_assert_defaults()


func test_unparseable_file_gives_defaults() -> void:
	_write("this is [[ not a config")
	_settings.load_settings()
	_assert_defaults()
