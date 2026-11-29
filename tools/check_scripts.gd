extends Node
## 모든 .gd 스크립트를 불러 문법 오류를 찾는다: godot --headless --path . res://tools/check_scripts.tscn
func _ready() -> void:
	var bad := 0
	for f in _files("res://"):
		var s = load(f)
		if s == null or (s is GDScript and not s.can_instantiate() and not f.contains("autoload")):
			print("BAD ", f); bad += 1
	print("checked, bad=", bad)
	get_tree().quit()

func _files(dir: String) -> Array:
	var out := []
	for d in DirAccess.get_directories_at(dir):
		if d.begins_with(".") or d in ["play", "assets"]: continue
		out += _files(dir.path_join(d))
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"): out.append(dir.path_join(f))
	return out
