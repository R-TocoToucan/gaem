class_name PresentationConfig
extends Resource
## Every timing, distance, and color of the combat playback (combat-presentation). Edit the
## resource, not the code.

## One beat of the playback, in seconds at speed x1.
@export var beat_seconds: float = 0.5
## How long a floating number or callout lasts.
@export var float_seconds: float = 0.9
@export var float_distance: float = 56.0
## Horizontal gap between floats shown in the same beat.
@export var float_spread: float = 80.0
@export var float_font_size: int = 26
## Target panel flash on damage.
@export var flash_seconds: float = 0.25
## Extra freeze after a hit of at least `hitstop_min_percent`% of the target's max HP.
@export var hitstop_seconds: float = 0.2
@export var hitstop_min_percent: int = 25
@export var damage_color: Color = Color(1.0, 0.35, 0.3)
@export var blocked_color: Color = Color(0.7, 0.75, 0.85)
@export var shield_color: Color = Color(0.45, 0.7, 1.0)
@export var heal_color: Color = Color(0.45, 0.9, 0.5)
@export var status_color: Color = Color(0.85, 0.6, 1.0)
@export var callout_color: Color = Color(1.0, 0.9, 0.5)
@export var flash_color: Color = Color(1.0, 0.45, 0.4)
