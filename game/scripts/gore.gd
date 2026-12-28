class_name Gore extends Node3D
## Blood and parting bodies. Contract: docs/LIMBS.md
static var me: Gore
static var wet := 0.0
func _ready() -> void: me = self
static func hit(_at: Vector3, _dir: Vector3, _amount := 1.0) -> void: pass
static func strain(_man: Clockman, _k: float) -> void: pass
static func cut(_man: Clockman, _how: String, _normal: Vector3, _dir: Vector3) -> bool: return false
