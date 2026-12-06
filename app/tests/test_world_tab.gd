extends SceneTree
# Numbers only: build the World tab's panels and list their section titles (looking for script errors).
var main: Node
var frames := 0
func _init() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func titles(n: Node) -> Array:
	var out := []
	for c in n.find_children("*", "Button", true, false):
		var t := String((c as Button).text)
		if t.begins_with("▶") or t.begins_with("▼"):
			out.append(t)
	return out
func _process(_d: float) -> bool:
	frames += 1
	if frames == 5:
		main._build_world_quick()
		main._build_env_quick()
		print("world: ", titles(main.world_quick))
		print("env: ", titles(main.env_quick))
		var g: String = main._bg3_game()
		main._bg3_new_character("HUM_MS", g, {}, "t")
		main._rebuild_all_tabs()
	elif frames == 8:
		print("after char world: ", titles(main.world_quick))
		print("after char env: ", titles(main.env_quick))
		quit()
	return false
