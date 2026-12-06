extends Node3D
## Reference Studio — place, pose and light characters for painting reference.

const OrbitCam := preload("res://scripts/orbit_camera.gd")
const Props := preload("res://scripts/props.gd")
const Poses := preload("res://scripts/poses.gd")
const ObjLoader := preload("res://scripts/obj_loader.gd")
const Builder := preload("res://scripts/builder.gd")
const PoseLibrary := preload("res://scripts/pose_library.gd")
const Face := preload("res://scripts/face.gd")
const CrossFit := preload("res://scripts/crossfit.gd")
const GameFx := preload("res://scripts/game_fx.gd")

const MODEL_EXTS := ["glb", "gltf", "fbx", "obj"]
const IMAGE_EXTS := ["hdr", "exr", "png", "jpg", "jpeg", "webp"]
const ASPECTS := [["Free (window)", 0.0], ["1:1", 1.0], ["4:5 portrait", 0.8], ["2:3 portrait", 2.0 / 3.0],
	["3:4 portrait", 0.75], ["9:16 tall", 9.0 / 16.0], ["3:2 landscape", 1.5], ["4:3 landscape", 4.0 / 3.0],
	["16:9 wide", 16.0 / 9.0], ["2.39:1 cinema", 2.39], ["5:3 painting", 5.0 / 3.0]]
const DEFAULT_CANVAS_WIDTH_IN := 16.0
const DEFAULT_CANVAS_HEIGHT_IN := 20.0
const MIN_CANVAS_IN := 0.1
const MAX_CANVAS_IN := 1000.0
const GUIDES := ["None", "Rule of thirds", "Center cross", "Golden ratio"]
const TONEMAPS := ["Linear", "Reinhard", "Filmic", "ACES", "AgX"]
const CAPTURE_SCALES := [1, 2, 3, 4]
const PRESETS := ["Three-point", "Rembrandt", "Split", "Rim / silhouette", "Overhead", "Under-light", "Outdoor sun", "Clear all"]

# --- scene graph
var view_container: SubViewportContainer
var view_vp: SubViewport
var cap_vp: SubViewport
var cap_cam: Camera3D
var world_root: Node3D
var cam: Camera3D
var env: Environment
var sky: Sky
var proc_sky := ProceduralSkyMaterial.new()
var pano_sky := PanoramaSkyMaterial.new()
var hdri_tex: Texture2D
var cam_attr := CameraAttributesPractical.new()
var backdrop: MeshInstance3D
var cyc_mesh: ArrayMesh
var floor_mesh: PlaneMesh
var clay_mat: StandardMaterial3D
var focus_marker: MeshInstance3D

# --- UI
var ui_layer: CanvasLayer
var panel: PanelContainer
var tabs: TabContainer
var overlay: Control
var status_label: Label
var file_dialog: FileDialog
var pending_file_cb: Callable
var models_box: VBoxContainer
var pose_box: VBoxContainer
var lights_box: VBoxContainer
var env_box: VBoxContainer
var cam_box: VBoxContainer
var bone_tree: Tree
var bone_filter: LineEdit
var bone_editor: VBoxContainer
var tree_items := {}
var library_box: VBoxContainer
var parts_box: VBoxContainer
const TAB_SCENE := 0
const TAB_POSE := 1
const TAB_PROPS := 2
const TAB_LIGHT := 3
const TAB_CAMERA := 4
const TAB_LIBRARY := 5
const TAB_BETA := 6
const WORLD_VIEW := 6   # quick-panel identifier for Scene's World subtab
const SCENE_CHARACTER := 0
const SCENE_WORLD := 1
var props_quick: VBoxContainer
var scene_tabs: TabContainer
var scene_adjustment: VBoxContainer
var scene_model_options: VBoxContainer
var scene_color: VBoxContainer
var scene_builder: VBoxContainer
var adjusted_model_id := 0
var quick_box: VBoxContainer      # Character subtab
var pose_quick: VBoxContainer
var light_quick: VBoxContainer
var cam_quick: VBoxContainer
var env_quick: VBoxContainer
var fine_open := {}
var fine_boxes := {}
var pose_category := 0
var tool_mode := 0          # 0 orbit, 1 move, 2 turn
var tool_buttons: Array = []
var drag_model := -1
var drag_offset := Vector3.ZERO
var pose_mirror := false
var tint_target := 0
var library_dir := ""
var library_files: Array = []
var library_filter := ""
var library_origin_filter := "All games"
var model_picker_panel: PanelContainer
var model_picker_search: LineEdit
var model_picker_title: Label
var model_picker_list: Tree
var model_picker_paths: Array = []
var parts_filter := ""

# --- state
var models: Array = []      # {node, path, name, skeletons:Array, anim:AnimationPlayer, anim_name, anim_time}
var lights: Array = []      # {node, type, name, az, el, dist, height, soft}
var sel_model := -1
var sel_skel := 0
var sel_bone := -1
var sel_light := -1
var fit_height := 1.8
var game_scale := {}   # library game folder -> scale applied to its models this session
var press_pos := Vector2.ZERO
var hand_pose := false          # "Pose by hand": drag joint dots in the view
var joint_drag := {}            # {"m": model dict, "skel", "b": bone, "twist": bool}
var dragging := false
var drag_button := 0
var capturing := false

var env_state := {
	"sky_source": 0,            # 0 gradient, 1 HDRI
	"show_sky": false,
	"bg_color": Color(0.11, 0.11, 0.12),
	"sky_top": Color(0.32, 0.36, 0.42),
	"sky_horizon": Color(0.62, 0.62, 0.64),
	"sky_ground": Color(0.18, 0.17, 0.16),
	"hdri_path": "",
	"sky_rotation": 0.0,
	"sky_energy": 1.0,
	"ambient": 0.3,
	"tonemap": 4,
	"exposure": 1.0,
	"glow": false,
	"ssao": true,
	"ssil": false,
	"sdfgi": false,
	"fog": false,
	"fog_density": 0.02,
	"fog_color": Color(0.6, 0.62, 0.66),
	"backdrop": 0,              # 0 cyc, 1 floor, 2 none
	"backdrop_color": Color(0.55, 0.55, 0.56),
	"backdrop_rough": 0.85,
	"ground_y": 0.0,            # height of the floor / cyc (metres)
	"space": 0,                 # space backdrop preset when sky_source == 2
	"grayscale": false,
	"contrast": 1.0,
	"saturation": 1.0,
}
var view_state := {
	"aspect": 2, "guide": 1, "show_joints": false, "show_lights": true,
	"clay": false, "capture_scale": 1,
	"dof": false, "focus": 3.4, "blur": 0.08, "dof_depth": 0.6,
	"canvas_width_in": DEFAULT_CANVAS_WIDTH_IN, "canvas_height_in": DEFAULT_CANVAS_HEIGHT_IN,
}
var custom_canvas_index := ASPECTS.size()
var canvas_controls := {}


func _ready() -> void:
	# Laptop-friendly: draw only when something changes, cap the frame rate, lighter view
	# settings (captures still render at full quality off-screen).
	OS.low_processor_usage_mode = true
	OS.low_processor_usage_mode_sleep_usec = 8000
	Engine.max_fps = 60
	RenderingServer.directional_shadow_atlas_set_size(4096, true)
	_build_world()
	_build_ui()
	get_window().files_dropped.connect(_on_files_dropped)
	_load_settings()
	_apply_light_preset(0)
	_apply_env()
	_apply_camera()
	_rebuild_all_tabs()
	tabs.current_tab = 0
	_status("Add a model from Scene → Character, or drop a model or an HDRI onto the window.")


# =========================================================================
# World
# =========================================================================

func _build_world() -> void:
	view_container = SubViewportContainer.new()
	view_container.stretch = true
	view_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	view_vp = SubViewport.new()
	view_vp.msaa_3d = Viewport.MSAA_2X
	view_vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	view_vp.positional_shadow_atlas_size = 4096
	view_container.add_child(view_vp)

	world_root = Node3D.new()
	world_root.name = "World"
	view_vp.add_child(world_root)

	cam = OrbitCam.new()
	cam.attributes = cam_attr
	world_root.add_child(cam)
	cam.current = true

	var we := WorldEnvironment.new()
	env = Environment.new()
	sky = Sky.new()
	sky.sky_material = proc_sky
	env.sky = sky
	we.environment = env
	world_root.add_child(we)

	cyc_mesh = Props.build_cyc_mesh(80.0, 30.0, 4.0, 3.0, 16.0)
	floor_mesh = PlaneMesh.new()
	floor_mesh.size = Vector2(60, 60)
	backdrop = MeshInstance3D.new()
	backdrop.name = "Backdrop"
	world_root.add_child(backdrop)

	clay_mat = StandardMaterial3D.new()
	clay_mat.albedo_color = Color(0.62, 0.62, 0.62)
	clay_mat.roughness = 0.8

	var fm := SphereMesh.new()
	fm.radius = 0.02
	fm.height = 0.04
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(1, 0.3, 0.2)
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.no_depth_test = true
	fm.material = fmat
	focus_marker = MeshInstance3D.new()
	focus_marker.mesh = fm
	focus_marker.visible = false
	focus_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world_root.add_child(focus_marker)
	# gold ring on the floor under the selected model (hidden in captures)
	var tor := TorusMesh.new()
	tor.inner_radius = 0.96
	tor.outer_radius = 1.0
	tor.rings = 48
	tor.ring_segments = 4
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(1, 0.82, 0.25, 0.9)
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.no_depth_test = true
	tor.material = rmat
	sel_ring = MeshInstance3D.new()
	sel_ring.mesh = tor
	sel_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sel_ring.visible = false
	world_root.add_child(sel_ring)

	# Off-screen viewport for high-resolution captures (shares the same World3D).
	cap_vp = SubViewport.new()
	cap_vp.msaa_3d = Viewport.MSAA_8X
	cap_vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	cap_vp.positional_shadow_atlas_size = 8192
	cap_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	cap_cam = Camera3D.new()
	cap_cam.cull_mask &= ~GIZMO_LAYER
	cap_vp.add_child(cap_cam)
	add_child(cap_vp)


# =========================================================================
# UI shell
# =========================================================================

func _build_ui() -> void:
	ui_layer = CanvasLayer.new()
	add_child(ui_layer)
	var root := HBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 0)
	ui_layer.add_child(root)

	panel = PanelContainer.new()
	panel.custom_minimum_size.x = 480
	root.add_child(panel)
	var pv := VBoxContainer.new()
	panel.add_child(pv)

	var top := HBoxContainer.new()
	pv.add_child(top)
	var scene_dir := _studio_data_dir().path_join("app")
	UIKit.button(top, "Save scene", func() -> void: _open_dialog(FileDialog.FILE_MODE_SAVE_FILE, ["*.json ; Studio scene"], _save_scene, scene_dir))
	UIKit.button(top, "Load scene", func() -> void: _open_dialog(FileDialog.FILE_MODE_OPEN_FILE, ["*.json ; Studio scene"], _load_scene, scene_dir))
	var cap_btn := UIKit.button(top, "Capture", _capture)
	cap_btn.tooltip_text = "Save a PNG of the framed view (F12)"

	tabs = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs.add_theme_font_size_override("font_size", 14)
	pv.add_child(tabs)
	tabs.add_theme_font_size_override("font_size", 12)
	scene_tabs = TabContainer.new()
	scene_tabs.name = "1 Scene"
	scene_tabs.add_theme_font_size_override("font_size", 12)
	tabs.add_child(scene_tabs)
	var t := _make_tab("Character", scene_tabs)
	quick_box = _sub_box(t)
	scene_adjustment = _sub_box(t)
	scene_adjustment.hide()
	var adjustment := _fine_section(scene_adjustment, "adjustment", "Adjustment")
	scene_model_options = _sub_box(adjustment)
	models_box = _fine_section(adjustment, "models", "Fine-tune: models, transforms & animation")
	parts_box = _fine_section(adjustment, "parts", "Fine-tune: parts & pieces")
	scene_color = _fine_section(adjustment, "color", "Color")
	scene_builder = _sub_box(t)
	t = _make_tab("World", scene_tabs)
	world_quick = _sub_box(t)
	env_quick = _sub_box(t)
	env_box = _fine_section(t, "env", "Fine-tune: backdrop, sky, atmosphere & render")
	t = _make_tab("2 Pose", tabs)
	pose_quick = _sub_box(t)
	pose_box = _fine_section(t, "pose", "Fine-tune: individual joints")
	t = _make_tab("3 Props", tabs)
	props_quick = _sub_box(t)
	t = _make_tab("4 Light", tabs)
	light_quick = _sub_box(t)
	lights_box = _fine_section(t, "lights", "Fine-tune: every light")
	t = _make_tab("5 Camera", tabs)
	cam_quick = _sub_box(t)
	cam_box = _fine_section(t, "camera", "Fine-tune: lens, focus, guides & capture")
	library_box = _make_tab("Library", tabs)
	beta_box = _make_tab("Beta", tabs)
	tabs.tab_changed.connect(func(i: int) -> void:
		_dismiss_model_picker()
		if i == TAB_BETA:
			_build_beta_tab()
		if i != TAB_LIBRARY:
			_build_quick_for(_active_quick_view())
		overlay.queue_redraw())
	scene_tabs.tab_changed.connect(func(_i: int) -> void:
		if tabs.current_tab == TAB_SCENE:
			_dismiss_model_picker()
			_build_quick_for(_active_quick_view())
			overlay.queue_redraw())

	status_label = Label.new()
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.add_theme_font_size_override("font_size", 12)
	status_label.add_theme_color_override("font_color", Color(0.6, 0.85, 0.65))
	status_label.custom_minimum_size.y = 34
	pv.add_child(status_label)

	# 3D view + overlay
	var view_holder := Control.new()
	view_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view_holder.clip_contents = true
	root.add_child(view_holder)
	view_holder.add_child(view_container)
	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.focus_mode = Control.FOCUS_CLICK
	overlay.draw.connect(_draw_overlay)
	overlay.gui_input.connect(_on_view_input)
	view_holder.add_child(overlay)
	ref_holder = Control.new()
	ref_holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	ref_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view_holder.add_child(ref_holder)
	_build_view_toolbar(view_holder)
	_build_pip(view_holder)
	_nav_build(view_holder)

	file_dialog = FileDialog.new()
	file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	file_dialog.use_native_dialog = true
	file_dialog.size = Vector2i(900, 600)
	file_dialog.dir_selected.connect(func(p: String) -> void:
		if pending_file_cb.is_valid():
			pending_file_cb.call(p))
	file_dialog.file_selected.connect(func(p: String) -> void:
		if pending_file_cb.is_valid():
			pending_file_cb.call(p))
	add_child(file_dialog)


func _make_tab(title: String, parent: TabContainer) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.name = title
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	sc.add_child(margin)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_child(v)
	parent.add_child(sc)
	return v


func _sub_box(parent: Control) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(v)
	return v


## A "▶ Fine-tune" toggle with a box under it; open/closed state survives rebuilds.
func _fine_section(parent: Control, key: String, title: String, populate := Callable()) -> VBoxContainer:
	var spacer := Control.new()
	spacer.custom_minimum_size.y = 10
	parent.add_child(spacer)
	var tb := Button.new()
	tb.alignment = HORIZONTAL_ALIGNMENT_LEFT
	tb.add_theme_font_size_override("font_size", 14)
	parent.add_child(tb)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(box)
	var upd := func() -> void:
		var open: bool = fine_open.get(key, false)
		tb.text = ("▼  " if open else "▶  ") + title
		box.visible = open
		if open and populate.is_valid() and box.get_child_count() == 0:
			populate.call(box)
	tb.pressed.connect(func() -> void:
		fine_open[key] = not fine_open.get(key, false)
		upd.call())
	upd.call()
	fine_boxes[key] = [tb, box, upd]
	return box


func _open_fine(key: String) -> void:
	if fine_boxes.has(key):
		fine_open[key] = true
		(fine_boxes[key][2] as Callable).call()


func _open_dialog(mode: int, filters: Array, cb: Callable, directory := "") -> void:
	file_dialog.file_mode = mode
	file_dialog.filters = PackedStringArray(filters)
	if directory != "" and DirAccess.dir_exists_absolute(directory):
		file_dialog.current_dir = directory
	pending_file_cb = cb
	file_dialog.popup_centered()


func _status(t: String) -> void:
	if status_label:
		status_label.text = t
	print("[studio] ", t)


func _rebuild_model_tabs() -> void:
	_build_quick_tab()
	_build_models_tab()
	_build_parts_tab()
	_build_pose_tab()


func _rebuild_all_tabs() -> void:
	_build_quick_tab()
	_build_library_tab()
	_build_parts_tab()
	_rebuild_model_tabs()
	_build_lights_tab()
	_build_env_tab()
	_build_cam_tab()


# =========================================================================
# Models
# =========================================================================

## Library game folder a file lives in ("" if outside the library).
func _library_game_of(path: String) -> String:
	if library_dir == "":
		return ""
	var rest := _rel_lib(path)
	if rest == path.replace("\\", "/"):
		return ""
	return rest.get_slice("/", 0) if rest.contains("/") else ""


func _load_model_file(path: String) -> void:
	var ext := path.get_extension().to_lower()
	if ext == "obj":
		_load_obj_file(path)
		return
	var doc: GLTFDocument
	var state: GLTFState
	if ext == "fbx":
		if not ClassDB.class_exists("FBXDocument"):
			_status("This Godot build can't load FBX at runtime. Convert to .glb in Blender.")
			return
		doc = ClassDB.instantiate("FBXDocument")
		state = ClassDB.instantiate("FBXState")
	else:
		doc = GLTFDocument.new()
		state = GLTFState.new()
	var err := OK
	var ue_buf := _glb_with_ue_colours(path) if ext == "glb" and _library_game_of(path).contains("tokon") else PackedByteArray()
	if not ue_buf.is_empty():
		err = doc.append_from_buffer(ue_buf, path.get_base_dir(), state)
	else:
		err = doc.append_from_file(path, state)
	if err != OK:
		_status("Couldn't load %s (error %d)" % [path.get_file(), err])
		return
	var scene := doc.generate_scene(state)
	if scene == null:
		_status("Model loaded but produced no scene: " + path.get_file())
		return
	_normalize_imported_mesh_nodes(scene)
	_bake_skeleton_offsets(scene)
	_strip_lods(scene)
	_hide_flagged_parts(scene, state)
	# Keep the original node names from the file (Godot strips characters like ':').
	var orig := {}
	for gn in state.get_nodes():
		if gn.original_name != "" and gn.original_name != gn.resource_name:
			orig[gn.resource_name] = gn.original_name
	if not orig.is_empty():
		for n in scene.find_children("*", "", true, false):
			if orig.has(String(n.name)):
				n.set_meta("orig_name", orig[String(n.name)])
	var n := _add_model_node(scene, path, _model_label(path))
	var m: Dictionary = models[n]
	_apply_bg3_textures(m)
	_apply_tokon_materials(m)
	_sanitize_materials(m)
	_fix_loose_pieces(m)
	_add_skin_follow(m)
	var b := _model_aabb(m)
	var note := ""
	# Models from one game keep their sizes relative to each other: the first one loaded from a
	# game folder sets that game's scale (a rider and their bike, a hero and their weapon).
	var gk := _library_game_of(path)
	# These libraries already use meters across characters, vehicles, and props.
	var preserve_scale := no_autoscale or gk in ["dune-awakening", "fortnite", "space-marine-2", "spider-man-2", "star-wars-battlefront-ii", "spider-man-remastered"]
	# a separate head / hair / hand piece is small on purpose: never blow it up to full height
	if not preserve_scale and _companion_kind(path) != "":
		preserve_scale = true
	# MTG Arena card models each come at their own scale (a dragon can be 6 cm, a cat 1 m): size each one.
	if not no_autoscale and gk == "mtg-arena" and b.size.length() > 0.0001:
		var f := 1.9 / maxf(b.size.y, 0.55 * maxf(b.size.x, b.size.z))
		m.node.scale *= f
		note = " (sized ×%s to fit the view)" % String.num(f, 3)
		preserve_scale = true
	if not preserve_scale and gk != "" and game_scale.has(gk):
		var gf: float = game_scale[gk]
		if absf(gf - 1.0) > 0.0001:
			m.node.scale *= gf
			note = " (scaled ×%s like the other %s models)" % [String.num(gf, 3), _game_label(gk)]
	elif not preserve_scale and (b.size.y > 3.5 or (b.size.y < 0.4 and b.size.y > 0.0001)):
		var f := 1.9 / b.size.y
		m.node.scale *= f
		note = " (auto-scaled ×%s to 1.9 m tall; use Advanced → Models to change)" % String.num(f, 3)
		if gk != "":
			game_scale[gk] = f
	elif not preserve_scale and gk != "":
		game_scale[gk] = 1.0
	_place_new(m)
	# Always start with the model's own textures. (It used to switch dark-textured models to
	# Solid paint automatically, which hid perfectly good textures — e.g. many Smite skins.)
	if (m.parts as Array).size() > 1:
		_clean_loadout(m)
		_rebuild_model_tabs()
	if not loading_parts_guard and not m.get("prop", false):
		var comp := _companions_for(m)
		var kinds := []
		for it in comp:
			var lab := String(COMPANION_LABELS.get(String(it.kind), "")).to_lower()
			if lab != "" and lab != "outfit" and not (lab in kinds):
				kinds.append(lab)
		if not kinds.is_empty():
			note += " — found its %s: add it under Scene → Goes with %s" % [" and ".join(PackedStringArray(kinds)), m.name]
	_status("Loaded %s%s" % [path.get_file(), note])
	if not loading_parts_guard and gk == "star-wars-battlefront-ii" and path.replace("\\", "/").contains("/Characters/") and not path.contains("/Parts/"):
		call_deferred("_bf2_auto_equip", m)

func _normalize_imported_mesh_nodes(root: Node) -> void:
	# GLTFDocument can return importer-only mesh nodes when loading files at runtime.
	# Convert them to regular MeshInstance3D nodes so bounds, rendering, and tools work.
	for imported in root.find_children("*", "ImporterMeshInstance3D", true, false):
		var source := imported as ImporterMeshInstance3D
		var importer_mesh := source.mesh
		if importer_mesh == null:
			continue
		var regular := MeshInstance3D.new()
		regular.name = source.name
		regular.transform = source.transform
		regular.visible = source.visible
		regular.mesh = importer_mesh.get_mesh()
		regular.skin = source.skin
		regular.skeleton = source.skeleton_path
		regular.cast_shadow = source.cast_shadow
		regular.layers = source.layers
		regular.material_override = source.material_override
		source.replace_by(regular, true)

## Some exported rigs hang their skeleton below a transformed node that isn't a bone (the
## Vi-O-La's bones sit under "cycle_main_bind", 0.86 up). Godot then draws the skinned mesh
## offset from where its bounds say it is, so it sinks into the floor. Fold that offset into the
## skeleton's root bones and put the skeleton at the scene root: same bone positions, mesh drawn
## exactly where it is measured.
func _bake_skeleton_offsets(scene: Node) -> void:
	if not (scene is Node3D):
		return
	var root_g: Transform3D = (scene as Node3D).global_transform if (scene as Node3D).is_inside_tree() else Transform3D.IDENTITY
	for sk in scene.find_children("*", "Skeleton3D", true, false):
		var skel: Skeleton3D = sk
		# skeleton transform relative to the scene root, from local transforms (works before entering the tree)
		var rel := Transform3D.IDENTITY
		var n: Node = skel
		while n != null and n != scene:
			if n is Node3D:
				rel = (n as Node3D).transform * rel
			n = n.get_parent()
		if rel.is_equal_approx(Transform3D.IDENTITY):
			continue
		for b in skel.get_parentless_bones():
			var r := rel * skel.get_bone_rest(b)
			skel.set_bone_rest(b, r)
			skel.set_bone_pose_position(b, r.origin)
			skel.set_bone_pose_rotation(b, r.basis.get_rotation_quaternion())
			skel.set_bone_pose_scale(b, r.basis.get_scale())
		# parent chain transform without the skeleton's own local transform
		var parent_rel := rel * skel.transform.affine_inverse()
		skel.transform = parent_rel.affine_inverse()
		# meshes / attachments directly under the skeleton keep their local transform; meshes
		# elsewhere that use this skeleton are fine because skinning ignores their own transform


func _add_model_node(scene: Node, path: String, model_name: String) -> int:
	var holder := Node3D.new()
	holder.name = model_name.validate_node_name()
	holder.add_child(scene)
	world_root.add_child(holder)
	var skels: Array = []
	for s in holder.find_children("*", "Skeleton3D", true, false):
		if s.get_bone_count() > 0:
			skels.append(s)
	var players := holder.find_children("*", "AnimationPlayer", true, false)
	var m := {
		"node": holder, "path": path, "name": model_name, "skeletons": skels,
		"anim": players[0] if players.size() > 0 else null, "anim_name": "", "anim_time": 0.0,
		"parts": _collect_parts(holder) if not path.begins_with("builtin:") else [], "part_mode": 0, "part_open": {},
	}
	if m.anim:
		(m.anim as AnimationPlayer).stop()
	models.append(m)
	if view_state.clay:
		_set_clay_for(m, true)
	sel_model = models.size() - 1
	sel_skel = 0
	sel_bone = -1
	_rebuild_model_tabs()
	return sel_model


## While a map is loaded, a character you add lands on the floor where you are, facing you:
## a couple of metres ahead in explore mode (never inside a wall), at the orbit point otherwise.
## Scenes, templates, duplicates and maps keep their own positions.
func _place_near_me(m: Dictionary) -> void:
	var n: Node3D = m.node
	_ensure_map_collision()
	var fwd := -cam.global_basis.z
	fwd = Vector3(fwd.x, 0, fwd.z)
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3(0, 0, -1)
	var p: Vector3
	if explore:
		var eye := cam.global_position
		var want := 2.5
		var wall = _physics_ray(eye, eye + fwd * want)
		if wall != null:
			want = maxf(0.6, eye.distance_to(wall) - 0.6)
		p = eye + fwd * want
	else:
		p = cam.target
	var ground = _physics_ray(p + Vector3.UP * 1.0, p + Vector3.DOWN * 30.0)
	var floor_pt: Vector3 = ground if ground != null else Vector3(p.x, p.y - (explore_eye if explore else 1.0), p.z)
	var bb := _model_aabb(m)
	n.global_position += floor_pt - Vector3(bb.get_center().x, bb.position.y, bb.get_center().z)
	var to_cam := cam.global_position - floor_pt
	n.global_rotation.y = atan2(to_cam.x, to_cam.z)
	_status("Placed %s where you are." % m.name)


func _select_model(i: int) -> void:
	sel_model = i
	sel_skel = 0
	sel_bone = -1
	_rebuild_model_tabs()


## Scale control for anything from a giant rip to a tiny one: the slider is logarithmic (each notch
## multiplies), the number box takes any value (0.000001 … 100000), and ÷10 / ×10 step through sizes.
func _scale_row(parent: Control, label: String, n: Node3D) -> void:
	var r := UIKit.row(parent)
	var l := Label.new()
	l.text = label
	l.custom_minimum_size.x = 96
	r.add_child(l)
	var s := HSlider.new()
	s.min_value = 0.000001
	s.max_value = 100000.0
	s.exp_edit = true
	s.step = 0.0
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.value = maxf(n.scale.x, 0.000001)
	r.add_child(s)
	var sp := LineEdit.new()
	sp.custom_minimum_size.x = 96
	sp.text = _fmt_scale(n.scale.x)
	sp.select_all_on_focus = true
	r.add_child(sp)
	var set_v := func(v: float) -> void:
		v = clampf(v, 0.000001, 100000.0)
		n.scale = Vector3.ONE * v
		s.set_value_no_signal(v)
		sp.text = _fmt_scale(v)
		_bump_live()
	s.value_changed.connect(func(v: float) -> void: set_v.call(v))
	sp.text_submitted.connect(func(t: String) -> void:
		if t.strip_edges().is_valid_float():
			set_v.call(float(t.strip_edges()))
		else:
			sp.text = _fmt_scale(n.scale.x))
	sp.focus_exited.connect(func() -> void:
		if sp.text.strip_edges().is_valid_float() and absf(float(sp.text) - n.scale.x) > n.scale.x * 0.0001:
			set_v.call(float(sp.text.strip_edges())))
	var r2 := UIKit.row(parent)
	for f in [0.1, 0.5, 2.0, 10.0]:
		var ff: float = f
		UIKit.button(r2, ("÷%d" % int(1.0 / ff)) if ff < 1.0 else ("×%d" % int(ff)), func() -> void: set_v.call(n.scale.x * ff))


static func _fmt_scale(v: float) -> String:
	if v >= 1.0:
		return String.num(v, 3)
	var digits := clampi(int(ceil(-log(maxf(v, 1e-9)) / log(10.0))) + 3, 3, 9)
	return String.num(v, digits)


func _delete_model(i: int) -> void:
	var m: Dictionary = models[i]
	for other in models.duplicate():
		if other.get("bg3_slot_of") == m:   # its BG3 head / hair go with it
			var oi := models.find(other)
			if oi >= 0 and oi != i:
				_delete_model(oi)
	i = models.find(m)
	_detach_props_of(m)
	if m.has("attach") and is_instance_valid(m.attach.get("mount")) and not (m.attach.mount as Node).is_ancestor_of(m.node):
		(m.attach.mount as Node).queue_free()
	if m.has("attach") and m.attach.has("sync_cb"):
		var ss = m.attach.get("sync_skel")
		if ss != null and is_instance_valid(ss) and (ss as Skeleton3D).skeleton_updated.is_connected(m.attach.sync_cb):
			(ss as Skeleton3D).skeleton_updated.disconnect(m.attach.sync_cb)
	_grave_model(m, i)
	models.remove_at(i)
	sel_model = mini(sel_model, models.size() - 1)
	sel_bone = -1
	_rebuild_model_tabs()


## Deleted models and pieces are kept off-screen (not freed) so Ctrl+Z can bring them back.
var model_grave := {}       # node instance id -> {m, node, parent, index, order}
var grave_order := 0
const GRAVE_MAX := 40


func _grave_model(m: Dictionary, i: int) -> void:
	var n := m.node as Node
	var keep := n
	if m.has("attach") and is_instance_valid(m.attach.get("mount")) and (m.attach.mount as Node).is_ancestor_of(n):
		keep = m.attach.mount   # a prop on a socket lives under its mount
	var par := keep.get_parent()
	var e := {"m": m, "node": keep, "parent": par, "index": keep.get_index() if par else -1, "pos": i, "order": grave_order}
	grave_order += 1
	if par:
		par.remove_child(keep)
	if m.get("map", false):
		_flush_grave_maps()   # a whole level is big: keep only the last deleted one
	model_grave[n.get_instance_id()] = e
	if model_grave.size() > GRAVE_MAX:   # forget the oldest
		var oldest = null
		for k in model_grave:
			if oldest == null or int(model_grave[k].order) < int(model_grave[oldest].order):
				oldest = k
		var o: Dictionary = model_grave[oldest]
		model_grave.erase(oldest)
		if is_instance_valid(o.node):
			(o.node as Node).queue_free()


## Free deleted levels for good (before another level loads, so two never sit in graphics memory).
func _flush_grave_maps() -> void:
	for k in model_grave.keys():
		var o: Dictionary = model_grave[k]
		if (o.m as Dictionary).get("map", false):
			model_grave.erase(k)
			if is_instance_valid(o.node):
				(o.node as Node).queue_free()


func _revive_model(id: int) -> bool:
	var e = model_grave.get(id)
	if e == null or not is_instance_valid(e.node):
		return false
	model_grave.erase(id)
	var par: Node = e.parent if is_instance_valid(e.parent) else self
	par.add_child(e.node)
	if int(e.index) >= 0 and int(e.index) < par.get_child_count():
		par.move_child(e.node, int(e.index))
	var m: Dictionary = e.m
	if m.has("attach") and m.attach.has("sync_cb"):
		var ss = m.attach.get("sync_skel")
		if ss != null and is_instance_valid(ss) and not (ss as Skeleton3D).skeleton_updated.is_connected(m.attach.sync_cb):
			(ss as Skeleton3D).skeleton_updated.connect(m.attach.sync_cb)
	models.insert(clampi(int(e.pos), 0, models.size()), m)
	return true


func _duplicate_model(i: int) -> void:
	var m: Dictionary = models[i]
	var poses := _capture_poses(m)
	var xf: Transform3D = m.node.transform
	if m.has("kit"):
		var ni := _new_character(m.kit, (m.build as Dictionary).duplicate(), m.name, m.game)
		if ni >= 0:
			models[ni]["solid"] = m.get("solid", false)
			models[ni]["tints"] = (m.get("tints", {}) as Dictionary).duplicate()
			_repaint(models[ni])
	elif (m.path as String).begins_with("builtin:"):
		_add_builtin(m.path)
	else:
		_load_model_file(m.path)
	if models.size() > 0 and models[-1] != m:
		var nm: Dictionary = models[-1]
		nm.node.transform = xf.translated(Vector3(0.8, 0, 0))
		_apply_poses(nm, poses)
		_build_models_tab()


func _model_aabb(m: Dictionary) -> AABB:
	var box := AABB()
	var first := true
	for mi in (m.node as Node).find_children("*", "MeshInstance3D", true, false):
		var gi := mi as MeshInstance3D
		if gi.mesh == null:
			continue
		var b: AABB = gi.global_transform * gi.get_aabb()
		if first:
			box = b
			first = false
		else:
			box = box.merge(b)
	return box


func _drop_to_floor(m: Dictionary) -> void:
	var b := _model_aabb(m)
	m.node.position.y += float(env_state.get("ground_y", 0.0)) - b.position.y


func _fit_height(m: Dictionary) -> void:
	var b := _model_aabb(m)
	if b.size.y <= 0.0001:
		return
	var f := fit_height / b.size.y
	m.node.scale *= f
	_drop_to_floor(m)


func _focus_on_model(m: Dictionary) -> void:
	var b := _model_aabb(m)
	cam.target = b.get_center()
	cam.distance = maxf(b.size.y, 0.3) * 1.9
	cam.apply()


func _set_clay_for(m: Dictionary, on: bool) -> void:
	for mi in (m.node as Node).find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = clay_mat if on else null
	if not on and not (m.get("material_fx", {}) as Dictionary).is_empty():
		_apply_material_fx(m)


func _build_models_tab() -> void:
	UIKit.clear(models_box)
	UIKit.header(models_box, "Models")
	var list := ItemList.new()
	list.custom_minimum_size.y = 110
	for m in models:
		list.add_item(m.name)
	if sel_model >= 0:
		list.select(sel_model)
	list.item_selected.connect(_select_model)
	models_box.add_child(list)

	if sel_model < 0 or sel_model >= models.size():
		UIKit.note(models_box, "Load a model, or drag a .glb/.gltf/.fbx file onto the window.")
		return
	var m: Dictionary = models[sel_model]
	var n: Node3D = m.node
	var r := UIKit.row(models_box)
	UIKit.button(r, "Duplicate", func() -> void: _duplicate_model(sel_model))
	UIKit.button(r, "Delete", func() -> void: _delete_model(sel_model))
	UIKit.button(r, "Frame", func() -> void: _focus_on_model(m))
	UIKit.button(r, "Diagnose", func() -> void: _diagnose_model(m))

	UIKit.header(models_box, "Transform")
	UIKit.slider(models_box, "Position X", -10, 10, 0.01, n.position.x, func(v: float) -> void: n.position.x = v)
	UIKit.slider(models_box, "Position Y", -5, 5, 0.01, n.position.y, func(v: float) -> void: n.position.y = v)
	UIKit.slider(models_box, "Position Z", -10, 10, 0.01, n.position.z, func(v: float) -> void: n.position.z = v)
	UIKit.slider(models_box, "Turn (Y)", -180, 180, 0.5, n.rotation_degrees.y, func(v: float) -> void: n.rotation_degrees.y = v)
	UIKit.slider(models_box, "Tilt (X)", -180, 180, 0.5, n.rotation_degrees.x, func(v: float) -> void: n.rotation_degrees.x = v)
	UIKit.slider(models_box, "Roll (Z)", -180, 180, 0.5, n.rotation_degrees.z, func(v: float) -> void: n.rotation_degrees.z = v)
	_scale_row(models_box, "Scale", n)
	r = UIKit.row(models_box)
	UIKit.button(r, "Drop to floor", func() -> void:
		_drop_to_floor(m)
		_build_models_tab())
	UIKit.button(r, "×100", func() -> void:
		n.scale *= 100.0
		_build_models_tab())
	UIKit.button(r, "÷100", func() -> void:
		n.scale /= 100.0
		_build_models_tab())
	UIKit.slider(models_box, "Fit to height m", 0.1, 10, 0.01, fit_height, func(v: float) -> void: fit_height = v)
	UIKit.button(models_box, "Scale to that height + drop to floor", func() -> void:
		_fit_height(m)
		_focus_on_model(m)
		_build_models_tab())
	UIKit.note(models_box, "Game rips often come in odd units — use Fit to height to normalise (1.8 m ≈ human).")

	UIKit.header(models_box, "Starting pose from animation")
	var ap: AnimationPlayer = m.anim
	if ap == null:
		UIKit.note(models_box, "This model has no animations.")
		return
	var names := ap.get_animation_list()
	var items := ["— rest pose —"]
	items.append_array(names)
	var cur := names.find(m.anim_name) + 1
	UIKit.option(models_box, "Animation", items, cur, func(i: int) -> void:
		if i == 0:
			ap.stop()
			m.anim_name = ""
			for s in m.skeletons:
				(s as Skeleton3D).reset_bone_poses()
		else:
			m.anim_name = names[i - 1]
			m.anim_time = 0.0
			ap.play(m.anim_name)
			ap.seek(0.0, true)
			ap.pause()
		_build_models_tab())
	if m.anim_name != "":
		var length := ap.get_animation(m.anim_name).length
		UIKit.slider(models_box, "Frame (sec)", 0, length, 0.01, m.anim_time, func(v: float) -> void:
			m.anim_time = v
			ap.seek(v, true))
		UIKit.note(models_box, "Scrub to a good frame, then refine joints in the Pose tab. (Picking a new frame overwrites joint edits.)")


# =========================================================================
# Pose
# =========================================================================

func _cur_skel() -> Skeleton3D:
	if sel_model < 0 or sel_model >= models.size():
		return null
	var sk: Array = models[sel_model].skeletons
	if sk.is_empty():
		return null
	return sk[clampi(sel_skel, 0, sk.size() - 1)]


func _build_pose_tab() -> void:
	UIKit.clear(pose_box)
	bone_tree = null
	bone_editor = null
	UIKit.header(pose_box, "Pose")
	var skel := _cur_skel()
	if skel == null:
		UIKit.note(pose_box, "Select a model with a skeleton (Models tab).")
		return
	var m: Dictionary = models[sel_model]
	UIKit.note(pose_box, "Click a joint dot in the view to select it. Drag in empty space to orbit.")
	if m.skeletons.size() > 1:
		var names := []
		for s in m.skeletons:
			names.append("%s (%d bones)" % [s.name, s.get_bone_count()])
		UIKit.option(pose_box, "Skeleton", names, sel_skel, func(i: int) -> void:
			sel_skel = i
			sel_bone = -1
			_build_pose_tab())
	UIKit.check(pose_box, "Show joints in view", view_state.show_joints, func(b: bool) -> void:
		view_state.show_joints = b)
	var r := UIKit.row(pose_box)
	UIKit.button(r, "Reset whole pose", func() -> void:
		skel.reset_bone_poses()
		_build_bone_editor())
	UIKit.button(r, "Mirror L↔R", func() -> void: _mirror_pose(skel))

	bone_filter = LineEdit.new()
	bone_filter.placeholder_text = "Filter bones (e.g. hand, spine)…"
	bone_filter.clear_button_enabled = true
	bone_filter.text_changed.connect(func(_t: String) -> void: _populate_bone_tree())
	pose_box.add_child(bone_filter)
	bone_tree = Tree.new()
	bone_tree.custom_minimum_size.y = 260
	bone_tree.hide_root = true
	bone_tree.item_selected.connect(func() -> void:
		var it := bone_tree.get_selected()
		if it:
			sel_bone = it.get_metadata(0)
			_build_bone_editor())
	pose_box.add_child(bone_tree)
	bone_editor = VBoxContainer.new()
	pose_box.add_child(bone_editor)
	_populate_bone_tree()
	_build_bone_editor()


func _populate_bone_tree() -> void:
	var skel := _cur_skel()
	if bone_tree == null or skel == null:
		return
	bone_tree.clear()
	tree_items.clear()
	var root := bone_tree.create_item()
	var f := bone_filter.text.strip_edges().to_lower()
	if f != "":
		for b in skel.get_bone_count():
			if skel.get_bone_name(b).to_lower().contains(f):
				_tree_add(root, skel, b)
	else:
		for b in skel.get_parentless_bones():
			_tree_add_recursive(root, skel, b)
	if tree_items.has(sel_bone):
		var it: TreeItem = tree_items[sel_bone]
		it.select(0)
		bone_tree.scroll_to_item(it)


func _tree_add(parent: TreeItem, skel: Skeleton3D, b: int) -> TreeItem:
	var it := bone_tree.create_item(parent)
	it.set_text(0, skel.get_bone_name(b))
	it.set_metadata(0, b)
	tree_items[b] = it
	return it


func _tree_add_recursive(parent: TreeItem, skel: Skeleton3D, b: int) -> void:
	var it := _tree_add(parent, skel, b)
	for c in skel.get_bone_children(b):
		_tree_add_recursive(it, skel, c)


func _build_bone_editor() -> void:
	if bone_editor == null:
		return
	UIKit.clear(bone_editor)
	var skel := _cur_skel()
	if skel == null or sel_bone < 0 or sel_bone >= skel.get_bone_count():
		UIKit.note(bone_editor, "No joint selected.")
		return
	var b := sel_bone
	UIKit.header(bone_editor, "Joint: " + skel.get_bone_name(b))
	if sel_model >= 0 and sel_model < models.size() and skel == _main_skeleton(models[sel_model]):
		var bm: Dictionary = models[sel_model]
		if not bm.has("pose_map"):
			bm["pose_map"] = Poses.map_skeleton(skel)
		var role := _bone_role(bm, b)
		var done := false
		if role in Poses.AIM_ORDER:
			done = _joint_direction_ui(bone_editor, bm, skel, b, role)
		if not done:
			_joint_rotation_ui(bone_editor, bm, skel, b, role)
		UIKit.note(bone_editor, "Raw bone axes (advanced):")
	var e := skel.get_bone_pose_rotation(b).get_euler()
	var ang := [rad_to_deg(e.x), rad_to_deg(e.y), rad_to_deg(e.z)]
	var setter := func() -> void:
		skel.set_bone_pose_rotation(b, Quaternion.from_euler(Vector3(deg_to_rad(ang[0]), deg_to_rad(ang[1]), deg_to_rad(ang[2]))))
	UIKit.slider(bone_editor, "Bend (X)", -180, 180, 0.5, ang[0], func(v: float) -> void:
		ang[0] = v
		setter.call())
	UIKit.slider(bone_editor, "Twist (Y)", -180, 180, 0.5, ang[1], func(v: float) -> void:
		ang[1] = v
		setter.call())
	UIKit.slider(bone_editor, "Swing (Z)", -180, 180, 0.5, ang[2], func(v: float) -> void:
		ang[2] = v
		setter.call())
	var p := skel.get_bone_pose_position(b)
	var pos := [p.x, p.y, p.z]
	var psetter := func() -> void: skel.set_bone_pose_position(b, Vector3(pos[0], pos[1], pos[2]))
	var rng := maxf(p.length() * 2.0, 1.0)
	UIKit.note(bone_editor, "Joint offset (mostly for hips/root):")
	for i in 3:
		UIKit.slider(bone_editor, ["Offset X", "Offset Y", "Offset Z"][i], -rng, rng, 0.001, pos[i], func(v: float) -> void:
			pos[i] = v
			psetter.call())
	var r := UIKit.row(bone_editor)
	UIKit.button(r, "Reset joint", func() -> void:
		skel.reset_bone_pose(b)
		_build_bone_editor())
	UIKit.button(r, "Parent", func() -> void:
		var pb := skel.get_bone_parent(b)
		if pb >= 0:
			_select_bone(sel_model, sel_skel, pb))
	UIKit.button(r, "Focus here", func() -> void:
		cam.target = skel.global_transform * skel.get_bone_global_pose(b).origin
		cam.apply())


func _select_bone(mi: int, si: int, b: int) -> void:
	var model_changed := mi != sel_model or si != sel_skel
	sel_model = mi
	sel_skel = si
	sel_bone = b
	if model_changed or bone_tree == null:
		_rebuild_model_tabs()
	else:
		if tree_items.has(b):
			var it: TreeItem = tree_items[b]
			it.select(0)
			bone_tree.scroll_to_item(it)
		_build_bone_editor()


## Swap left/right joint rotations by name (L_/R_, Left/Right, .L/.R, _l/_r).
func _mirror_pose(skel: Skeleton3D) -> void:
	var done := {}
	var pairs := [["left", "right"], ["l_", "r_"], ["_l", "_r"], [".l", ".r"], ["l ", "r "]]
	var flip := func(q: Quaternion) -> Quaternion: return Quaternion(q.x, -q.y, -q.z, q.w)
	for b in skel.get_bone_count():
		if done.has(b):
			continue
		var nm := skel.get_bone_name(b)
		var low := nm.to_lower()
		var other := -1
		for pr in pairs:
			for k in 2:
				var a: String = pr[k]
				var c: String = pr[1 - k]
				var at := low.find(a)
				if at >= 0:
					var cand := nm.substr(0, at) + _match_case(nm.substr(at, a.length()), c) + nm.substr(at + a.length())
					other = skel.find_bone(cand)
					if other >= 0:
						break
			if other >= 0:
				break
		var qa := skel.get_bone_pose_rotation(b)
		if other >= 0 and other != b:
			var qb := skel.get_bone_pose_rotation(other)
			skel.set_bone_pose_rotation(b, flip.call(qb))
			skel.set_bone_pose_rotation(other, flip.call(qa))
			done[other] = true
		else:
			skel.set_bone_pose_rotation(b, flip.call(qa))
		done[b] = true
	_build_bone_editor()
	_status("Mirrored pose (works best on rigs with symmetric bone names and axes).")


func _match_case(src: String, repl: String) -> String:
	var out := ""
	for i in repl.length():
		var ch := repl[i]
		var s_ch := src[mini(i, src.length() - 1)]
		out += ch.to_upper() if s_ch == s_ch.to_upper() and s_ch != s_ch.to_lower() else ch
	return out


# =========================================================================
# Lights
# =========================================================================

func _add_light(type: String, light_name: String, az: float, el: float, dist: float, col: Color,
		energy: float, height := 1.45, angle := 30.0, soft := 0.15) -> Dictionary:
	var l: Light3D
	match type:
		"Directional":
			l = DirectionalLight3D.new()
			(l as DirectionalLight3D).directional_shadow_max_distance = 30.0
		"Spot":
			l = SpotLight3D.new()
			(l as SpotLight3D).spot_angle = angle
			(l as SpotLight3D).spot_angle_attenuation = 0.6
		_:
			l = OmniLight3D.new()
	l.light_color = col
	l.light_energy = maxf(0.0, energy)
	l.shadow_enabled = true
	l.shadow_bias = 0.03
	world_root.add_child(l)
	var d := {"node": l, "type": type, "name": light_name, "az": az, "el": el, "dist": dist, "height": height, "soft": soft,
		"reach": dist * 6.0, "glow_size": 0.0, "glow_opacity": 0.65}
	lights.append(d)
	_place_light(d)
	return d


func _light_orbit_pose(d: Dictionary) -> Transform3D:
	var az := deg_to_rad(d.az)
	var el := deg_to_rad(d.el)
	var tgt := Vector3(0, d.height, 0)
	var dir := Vector3(cos(el) * sin(az), sin(el), cos(el) * cos(az))
	var dist: float = 10.0 if d.type == "Directional" else d.dist
	var up := Vector3.UP if absf(d.el) < 89.0 else Vector3.FORWARD
	return Transform3D(Basis.looking_at(-dir, up), tgt + dir * dist)


func _place_light(d: Dictionary) -> void:
	_bump_live()
	var l: Light3D = d.node
	var offset: Transform3D = d.get("pose_offset", Transform3D.IDENTITY)
	l.global_transform = _light_orbit_pose(d) * offset
	if l is SpotLight3D:
		(l as SpotLight3D).spot_range = d.reach
		l.light_size = d.soft
	elif l is OmniLight3D:
		(l as OmniLight3D).omni_range = d.reach
		l.light_size = d.soft
	elif l is DirectionalLight3D:
		l.light_angular_distance = d.soft * 10.0
	_update_light_glow(d)


var light_glow_texture: ImageTexture


func _light_glow_image() -> ImageTexture:
	if light_glow_texture == null:
		const SIZE := 64
		var image := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
		for y in SIZE:
			for x in SIZE:
				var uv := (Vector2(x, y) + Vector2.ONE * 0.5) * (2.0 / SIZE) - Vector2.ONE
				var falloff := 1.0 - smoothstep(0.0, 1.0, uv.length())
				image.set_pixel(x, y, Color(1.0, 1.0, 1.0, falloff * falloff))
		light_glow_texture = ImageTexture.create_from_image(image)
	return light_glow_texture


func _update_light_glow(d: Dictionary) -> void:
	var l: Light3D = d.node
	if l is DirectionalLight3D:
		return
	var glow := d.get("glow_node") as MeshInstance3D
	if d.glow_size <= 0.0 or d.glow_opacity <= 0.0 or l.light_energy <= 0.0:
		if glow != null:
			glow.hide()
		return
	if glow == null:
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		material.billboard_keep_scale = true
		material.albedo_texture = _light_glow_image()
		glow = MeshInstance3D.new()
		glow.name = "Light glow"
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE
		glow.mesh = quad
		glow.material_override = material
		glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		l.add_child(glow)
		d["glow_node"] = glow
	var tint := l.light_color
	tint.a = d.glow_opacity * l.light_energy / (1.0 + l.light_energy)
	(glow.material_override as StandardMaterial3D).albedo_color = tint
	glow.scale = Vector3.ONE * float(d.glow_size)
	glow.show()


func _set_light_energy(d: Dictionary, energy: float) -> void:
	var l: Light3D = d.node
	l.light_energy = maxf(0.0, energy)
	_update_light_glow(d)
	_bump_live()


func _set_light_color(d: Dictionary, color: Color) -> void:
	(d.node as Light3D).light_color = color
	_update_light_glow(d)
	_bump_live()


func _clear_lights() -> void:
	_leave_light_view()
	for d in lights:
		(d.node as Node).queue_free()
	lights.clear()
	sel_light = -1


## Light setups as data: [type, name, az, el, dist, color, energy, height, angle, soft] + ambient.
func _light_preset_specs(i: int) -> Dictionary:
	var warm := Color(1.0, 0.93, 0.84)
	var cool := Color(0.78, 0.86, 1.0)
	match i:
		0:
			return {"ambient": 0.3, "lights": [["Spot", "Key", 40, 30, 3.0, warm, 7.0, 1.45, 40, 0.15],
				["Spot", "Fill", -55, 10, 3.5, cool, 1.6, 1.3, 55, 0.15], ["Spot", "Rim", 160, 35, 3.0, Color.WHITE, 9.0, 1.45, 40, 0.15]]}
		1:
			return {"ambient": 0.12, "lights": [["Spot", "Key", 45, 40, 2.8, warm, 8.0, 1.5, 28, 0.1], ["Spot", "Fill", -60, 5, 4.0, cool, 0.6, 1.3, 45, 0.15]]}
		2:
			return {"ambient": 0.08, "lights": [["Spot", "Key", 90, 5, 2.6, warm, 8.0, 1.45, 30, 0.08]]}
		3:
			return {"ambient": 0.05, "lights": [["Spot", "Rim L", 135, 20, 2.8, Color.WHITE, 11.0, 1.45, 30, 0.15],
				["Spot", "Rim R", -135, 20, 2.8, Color(0.85, 0.9, 1.0), 11.0, 1.45, 30, 0.15]]}
		4:
			return {"ambient": 0.1, "lights": [["Spot", "Top", 0, 82, 2.8, Color.WHITE, 9.0, 1.2, 35, 0.15]]}
		5:
			return {"ambient": 0.06, "lights": [["Spot", "Under", 0, -35, 2.0, Color(1.0, 0.75, 0.55), 7.0, 1.4, 35, 0.15]]}
		6:
			return {"ambient": 0.6, "lights": [["Directional", "Sun", 35, 42, 10, Color(1.0, 0.94, 0.85), 1.6, 1.2, 0, 0.05]]}
	return {"ambient": 0.3, "lights": []}


func _apply_light_preset(i: int) -> void:
	_clear_lights()
	var spec := _light_preset_specs(i)
	for l in spec.lights:
		_add_light(l[0], l[1], l[2], l[3], l[4], l[5], l[6], l[7], l[8], l[9])
	env_state.ambient = spec.ambient
	env_state["amb_color_on"] = false
	sel_light = 0 if lights.size() > 0 else -1
	_apply_env()
	live_gen += 1


func _build_lights_tab() -> void:
	UIKit.clear(lights_box)
	light_edit_view_btn = null
	UIKit.header(lights_box, "Presets")
	var preset_idx := [0]
	var r := UIKit.row(lights_box)
	var o := OptionButton.new()
	for p in PRESETS:
		o.add_item(p)
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	o.item_selected.connect(func(i: int) -> void: preset_idx[0] = i)
	r.add_child(o)
	UIKit.button(r, "Apply (replaces lights)", func() -> void:
		_apply_light_preset(preset_idx[0])
		_build_lights_tab()
		_build_env_tab())
	UIKit.note(lights_box, "Lights orbit the subject: azimuth 0° = from the front, 90° = from the subject's left, 180° = behind.")

	UIKit.header(lights_box, "Lights")
	r = UIKit.row(lights_box)
	for t in ["Spot", "Omni", "Directional"]:
		UIKit.button(r, "+ " + t, func() -> void:
			_add_light(t, "%s %d" % [t, lights.size() + 1], 30, 25, 3.0, Color.WHITE, 4.0 if t != "Directional" else 1.0)
			_select_light_for_view(lights.size() - 1))
	var list := ItemList.new()
	list.custom_minimum_size.y = 100
	for d in lights:
		list.add_item("%s  (%s)" % [d.name, d.type])
	if sel_light >= 0 and sel_light < lights.size():
		list.select(sel_light)
	list.item_selected.connect(_select_light_for_view)
	lights_box.add_child(list)
	UIKit.check(lights_box, "Show light markers and selected light guide", view_state.show_lights, func(b: bool) -> void:
		view_state.show_lights = b
		overlay.queue_redraw())

	if sel_light < 0 or sel_light >= lights.size():
		_sync_light_view_controls()
		return
	var d: Dictionary = lights[sel_light]
	var l: Light3D = d.node
	UIKit.header(lights_box, "Edit: " + d.name)
	light_edit_view_btn = UIKit.button(lights_box, "Look through light", _toggle_light_view)
	light_speed_slider = UIKit.slider(lights_box, "Travel speed (m/s)", 0.2, 60.0, 0.1, light_view_speed, func(v: float) -> void:
		light_view_speed = clampf(v, 0.2, 200.0))
	light_speed_slider.tooltip_text = "How fast the light moves while you look through it (WASD / Q E, dragging). The mouse wheel changes it too."
	if d.has("pose_offset"):
		UIKit.button(lights_box, "Reset to orbit position", func() -> void:
			d.erase("pose_offset")
			_place_light(d)
			_build_lights_tab())
	if l is DirectionalLight3D:
		UIKit.note(lights_box, "Aiming changes where this light shines. Moving changes the view position.")
	elif l is OmniLight3D:
		UIKit.note(lights_box, "Moving changes where this light shines from. It lights in all directions.")
	_sync_light_view_controls()
	var nm := LineEdit.new()
	nm.text = d.name
	nm.text_submitted.connect(func(t: String) -> void:
		d.name = t
		_build_lights_tab())
	lights_box.add_child(nm)
	UIKit.slider(lights_box, "Azimuth °", -180, 180, 1, d.az, func(v: float) -> void:
		d.az = v
		_place_light(d))
	UIKit.slider(lights_box, "Elevation °", -89, 89, 1, d.el, func(v: float) -> void:
		d.el = v
		_place_light(d))
	if d.type != "Directional":
		UIKit.slider(lights_box, "Distance m", 0.3, 20, 0.05, d.dist, func(v: float) -> void:
			d.dist = v
			_place_light(d))
	UIKit.slider(lights_box, "Aim height m", -1, 4, 0.01, d.height, func(v: float) -> void:
		d.height = v
		_place_light(d))
	UIKit.color(lights_box, "Color", l.light_color, func(c: Color) -> void: _set_light_color(d, c))
	_light_color_tools(d)
	var r2 := UIKit.row(lights_box)
	for k in [["Candle", Color(1.0, 0.62, 0.32)], ["Tungsten", Color(1.0, 0.8, 0.6)], ["Day", Color(1, 0.97, 0.94)], ["Sky", Color(0.7, 0.82, 1.0)], ["Moon", Color(0.55, 0.65, 0.95)]]:
		UIKit.button(r2, k[0], func() -> void:
			_set_light_color(d, k[1])
			_build_lights_tab())
	var intensity := UIKit.slider(lights_box, "Intensity", 0, 40, 0.001, l.light_energy, func(v: float) -> void:
		_set_light_energy(d, v))
	intensity.allow_lesser = false
	var intensity_value := intensity.get_meta("spin") as SpinBox
	intensity_value.allow_lesser = false
	intensity_value.tooltip_text = "Type an exact value or use the arrows for 0.001 steps."
	if not l is DirectionalLight3D:
		UIKit.slider(lights_box, "Reach m", 0.01, 30, 0.01, d.reach, func(v: float) -> void:
			d.reach = maxf(v, 0.01)
			_place_light(d))
		UIKit.slider(lights_box, "Glow size m", 0, 2, 0.01, d.glow_size, func(v: float) -> void:
			d.glow_size = maxf(v, 0.0)
			_update_light_glow(d)
			_bump_live())
		UIKit.slider(lights_box, "Glow opacity", 0, 1, 0.01, d.glow_opacity, func(v: float) -> void:
			d.glow_opacity = clampf(v, 0.0, 1.0)
			_update_light_glow(d)
			_bump_live())
	if l is SpotLight3D:
		UIKit.slider(lights_box, "Cone angle °", 1, 89, 0.5, (l as SpotLight3D).spot_angle, func(v: float) -> void:
			(l as SpotLight3D).spot_angle = v)
		UIKit.slider(lights_box, "Cone feather", 0.01, 4, 0.01, (l as SpotLight3D).spot_angle_attenuation, func(v: float) -> void:
			(l as SpotLight3D).spot_angle_attenuation = v)
	var source_label := "Shadow softness" if l is DirectionalLight3D else "Source size m"
	UIKit.slider(lights_box, source_label, 0, 1, 0.001, d.soft, func(v: float) -> void:
		d.soft = maxf(v, 0.0)
		_place_light(d))
	UIKit.check(lights_box, "Cast shadows", l.shadow_enabled, func(b: bool) -> void: l.shadow_enabled = b)
	UIKit.check(lights_box, "Enabled", l.visible, func(b: bool) -> void: l.visible = b)
	r = UIKit.row(lights_box)
	UIKit.button(r, "Duplicate", func() -> void:
		var nd := _add_light(d.type, d.name + " copy", d.az + 20, d.el, d.dist, l.light_color, l.light_energy, d.height,
			(l as SpotLight3D).spot_angle if l is SpotLight3D else 30.0, d.soft)
		for key in ["reach", "glow_size", "glow_opacity", "pose_offset"]:
			if d.has(key):
				nd[key] = d[key]
		_place_light(nd)
		_select_light_for_view(lights.find(nd)))
	UIKit.button(r, "Delete", func() -> void:
		_leave_light_view()
		l.queue_free()
		lights.remove_at(sel_light)
		sel_light = mini(sel_light, lights.size() - 1)
		_build_lights_tab())


var light_view_cam: Camera3D
var light_view_node: Light3D
var light_view_speed := 4.0
var light_speed_slider: HSlider
var light_view_edited := false
var light_quick_picker: OptionButton
var light_quick_view_btn: Button
var light_edit_view_btn: Button
var light_view_return: Button
var light_guide: MeshInstance3D
var light_guide_mesh: ImmediateMesh
var light_guide_material: StandardMaterial3D
var light_guide_key := []
const LIGHT_GUIDE_SEGMENTS := 32


func _light_view_active() -> bool:
	return is_instance_valid(light_view_node)


func _sync_light_view_controls() -> void:
	if is_instance_valid(light_quick_picker):
		light_quick_picker.clear()
		for d in lights:
			light_quick_picker.add_item("%s (%s)" % [d.name, d.type])
		light_quick_picker.select(sel_light)
		light_quick_picker.disabled = lights.is_empty()
	var title := "Exit light view" if _light_view_active() else "Look through light"
	for b in [light_quick_view_btn, light_edit_view_btn]:
		if is_instance_valid(b):
			b.text = title
			b.disabled = sel_light < 0 or sel_light >= lights.size()
	if is_instance_valid(light_view_return):
		light_view_return.visible = _light_view_active()
	if is_instance_valid(fly_button):
		fly_button.disabled = _light_view_active()


func _select_light_for_view(i: int) -> void:
	sel_light = i
	if _light_view_active():
		_look_through_light()
	_build_lights_tab()
	overlay.queue_redraw()


func _toggle_light_view() -> void:
	if _light_view_active():
		_close_light_view()
	else:
		_look_through_light()


func _look_through_light() -> void:
	if sel_light < 0 or sel_light >= lights.size():
		return
	if not is_instance_valid(light_view_cam):
		light_view_cam = Camera3D.new()
		light_view_cam.name = "LightView"
		light_view_cam.cull_mask = cam.cull_mask & ~GIZMO_LAYER
		world_root.add_child(light_view_cam)
	light_view_node = lights[sel_light].node
	_sync_light_view_camera()
	light_view_cam.make_current()
	_sync_light_view_controls()
	overlay.grab_focus()
	overlay.queue_redraw()
	_status("Light view: drag to aim, WASD to move, Q/E down/up, arrow keys circle the subject (Ctrl+↑↓ closer/further), scroll for speed, Esc to return. Capture uses %s." % shots[shot_i].name)


func _leave_light_view() -> void:
	if not _light_view_active():
		return
	light_view_node = null
	cam.make_current()
	if light_view_edited:
		light_view_edited = false
		_bump_live()
	_sync_light_view_controls()
	overlay.queue_redraw()


func _close_light_view() -> void:
	_leave_light_view()
	_build_lights_tab()
	_status("Returned to the %s camera." % cam_mode)


func _sync_light_view_camera() -> void:
	light_view_cam.global_transform = light_view_node.global_transform
	light_view_cam.near = cam.near
	light_view_cam.far = cam.far
	light_view_cam.keep_aspect = Camera3D.KEEP_HEIGHT if view_vp.size.x >= view_vp.size.y else Camera3D.KEEP_WIDTH
	var spot := light_view_node as SpotLight3D
	var fov := 60.0
	if spot:
		fov = clampf(rad_to_deg(2.0 * atan(tan(deg_to_rad(spot.spot_angle)) * 1.10)), 14.0, 178.9)
	light_view_cam.fov = fov


func _move_light_view(pose: Transform3D) -> void:
	var d: Dictionary = lights[sel_light]
	d["pose_offset"] = _light_orbit_pose(d).affine_inverse() * pose
	light_view_node.global_transform = pose
	light_view_edited = true


func _process_light_view(dt: float) -> void:
	if not _typing() and not file_dialog.visible:
		var pose := light_view_node.global_transform
		var motion := Vector3.ZERO
		motion.x = float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A))
		motion.y = float(Input.is_key_pressed(KEY_E)) - float(Input.is_key_pressed(KEY_Q))
		motion.z = float(Input.is_key_pressed(KEY_S) and not Input.is_key_pressed(KEY_CTRL)) - float(Input.is_key_pressed(KEY_W))
		var movement := pose.basis.x * motion.x + Vector3.UP * motion.y + pose.basis.z * motion.z
		if not movement.is_zero_approx():
			var speed := light_view_speed
			if Input.is_key_pressed(KEY_SHIFT):
				speed *= 4.0
			if Input.is_key_pressed(KEY_ALT):
				speed *= 0.2
			pose.origin += movement.normalized() * speed * dt
			_move_light_view(pose)
		# Arrow keys: circle the subject while staying aimed at it (left/right around, up/down over the top,
		# Ctrl+up/down closer/further) -- moves where you're not looking without losing the light's aim.
		var orb := Vector3(float(Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_LEFT)),
			float(Input.is_key_pressed(KEY_UP)) - float(Input.is_key_pressed(KEY_DOWN)), 0.0)
		if not orb.is_zero_approx():
			var subj := _light_subject_point()
			pose = light_view_node.global_transform
			var off := pose.origin - subj
			var rate := 0.9 * (3.0 if Input.is_key_pressed(KEY_SHIFT) else 1.0) * (0.25 if Input.is_key_pressed(KEY_ALT) else 1.0)
			if Input.is_key_pressed(KEY_CTRL):
				off *= maxf(0.2, 1.0 - orb.y * rate * dt)
			else:
				off = off.rotated(Vector3.UP, orb.x * rate * dt)
				var side := off.cross(Vector3.UP)
				if side.length() > 0.001:
					var cand := off.rotated(side.normalized(), orb.y * rate * dt)
					if absf(cand.normalized().y) < 0.985:
						off = cand
			pose.origin = subj + off
			var up := Vector3.UP if absf(off.normalized().y) < 0.98 else Vector3.FORWARD
			pose = pose.looking_at(subj, up)
			_move_light_view(pose)
	_sync_light_view_camera()


## What the arrow keys circle: the selected character's chest, else the orbit point.
func _light_subject_point() -> Vector3:
	if sel_model >= 0 and sel_model < models.size() and not models[sel_model].get("map", false):
		var b := _model_aabb(models[sel_model])
		return b.position + Vector3(b.size.x * 0.5, b.size.y * 0.62, b.size.z * 0.5)
	return cam.target


func _light_view_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed:
		overlay.grab_focus()
		if ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			light_view_speed = clampf(light_view_speed * (1.15 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.15), 0.2, 200.0)
			_status("Light movement speed %.1f m/s" % light_view_speed)
			if is_instance_valid(light_speed_slider):
				UIKit.set_slider(light_speed_slider, light_view_speed)
	if not ev is InputEventMouseMotion:
		return
	var rel: Vector2 = ev.relative * (0.25 if ev.shift_pressed else 1.0)
	var pose := light_view_node.global_transform
	var left: bool = (ev.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0
	if (ev.button_mask & MOUSE_BUTTON_MASK_MIDDLE) != 0 or (left and tool_mode == 1):
		pose.origin += (-pose.basis.x * rel.x + pose.basis.y * rel.y) * light_view_speed * 0.002
	elif (ev.button_mask & MOUSE_BUTTON_MASK_RIGHT) != 0 or left:
		var angles := pose.basis.get_euler()
		angles.x = clampf(angles.x + rel.y * 0.004, -1.56, 1.56)
		angles.y -= rel.x * 0.004
		pose.basis = Basis.from_euler(angles)
	else:
		return
	_move_light_view(pose)
	_sync_light_view_camera()


func _draw_light_view_overlay() -> void:
	var font := ThemeDB.fallback_font
	var title := "Light view · %s  |  Capture uses %s" % [lights[sel_light].name, shots[shot_i].name]
	var at := Vector2(14, 64)
	var ink := Color(0.64, 0.93, 1.0)
	overlay.draw_string_outline(font, at, title, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color.BLACK)
	overlay.draw_string(font, at, title, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ink)
	var center := overlay.size * 0.5
	for axis in [Vector2.RIGHT, Vector2.DOWN]:
		overlay.draw_line(center - axis * 9, center + axis * 9, Color.BLACK, 3.0)
		overlay.draw_line(center - axis * 8, center + axis * 8, ink, 1.0)


func _update_light_guide() -> void:
	if not view_state.show_lights or capturing or _light_view_active() or sel_light < 0 or sel_light >= lights.size():
		if light_guide:
			light_guide.hide()
		return
	var l: Light3D = lights[sel_light].node
	if light_guide == null:
		light_guide_mesh = ImmediateMesh.new()
		light_guide_material = StandardMaterial3D.new()
		light_guide_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		light_guide_material.no_depth_test = true
		light_guide = MeshInstance3D.new()
		light_guide.mesh = light_guide_mesh
		light_guide.material_override = light_guide_material
		light_guide.layers = GIZMO_LAYER
		light_guide.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world_root.add_child(light_guide)
		cam.cull_mask |= GIZMO_LAYER
	if light_guide.global_transform != l.global_transform:
		light_guide.global_transform = l.global_transform
	var color := l.light_color.lerp(Color(0.5, 0.9, 1.0), 0.55) if l.visible else Color(0.45, 0.52, 0.56)
	if light_guide_material.albedo_color != color:
		light_guide_material.albedo_color = color
	light_guide.show()

	var spot := l as SpotLight3D
	var omni := l as OmniLight3D
	var reach := 3.0
	if spot:
		reach = spot.spot_range
	elif omni:
		reach = omni.omni_range
	var angle := spot.spot_angle if spot else 0.0
	var key := [l.get_class(), reach, angle]
	if key == light_guide_key:
		return
	light_guide_key = key
	light_guide_mesh.clear_surfaces()
	light_guide_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	if spot:
		var radians := deg_to_rad(angle)
		var end := Vector3.FORWARD * reach * cos(radians)
		var radius := reach * sin(radians)
		_light_guide_ring(end, Vector3.RIGHT * radius, Vector3.UP * radius)
		for axis in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN]:
			_light_guide_line(Vector3.ZERO, end + axis * radius)
		_light_guide_arrow(Vector3.ZERO, end)
	elif omni:
		_light_guide_ring(Vector3.ZERO, Vector3.RIGHT * reach, Vector3.UP * reach)
		_light_guide_ring(Vector3.ZERO, Vector3.RIGHT * reach, Vector3.BACK * reach)
		_light_guide_ring(Vector3.ZERO, Vector3.UP * reach, Vector3.BACK * reach)
	else:
		for x in [-0.35, 0.0, 0.35]:
			var origin := Vector3(x, 0, 0)
			_light_guide_arrow(origin, origin + Vector3.FORWARD * reach)
	light_guide_mesh.surface_end()


func _light_guide_ring(center: Vector3, a: Vector3, b: Vector3) -> void:
	var prev := center + a
	for i in range(1, LIGHT_GUIDE_SEGMENTS + 1):
		var angle := TAU * float(i) / LIGHT_GUIDE_SEGMENTS
		var next := center + a * cos(angle) + b * sin(angle)
		_light_guide_line(prev, next)
		prev = next


func _light_guide_arrow(origin: Vector3, tip: Vector3) -> void:
	var size := clampf(origin.distance_to(tip) * 0.13, 0.05, 0.35)
	_light_guide_line(origin, tip)
	_light_guide_line(tip, tip + Vector3(size * 0.55, 0, size))
	_light_guide_line(tip, tip + Vector3(-size * 0.55, 0, size))


func _light_guide_line(a: Vector3, b: Vector3) -> void:
	light_guide_mesh.surface_add_vertex(a)
	light_guide_mesh.surface_add_vertex(b)


# =========================================================================
# Set / environment
# =========================================================================

func _load_hdri(path: String) -> bool:
	var img := Image.load_from_file(path)
	if img == null or img.is_empty():
		_status("Couldn't read image: " + path.get_file())
		return false
	hdri_tex = ImageTexture.create_from_image(img)
	env_state.hdri_path = path
	env_state.sky_source = 1
	env_state.show_sky = true
	_apply_env()
	_build_env_tab()
	_status("Loaded HDRI %s" % path.get_file())
	return true


func _apply_env() -> void:
	_bump_live()
	var es := env_state
	if es.sky_source == 1 and hdri_tex:
		pano_sky.panorama = hdri_tex
		pano_sky.energy_multiplier = es.sky_energy
		sky.sky_material = pano_sky
	elif es.sky_source == 2:
		sky.sky_material = _space_sky(int(es.get("space", 0)))
	else:
		proc_sky.sky_top_color = es.sky_top
		proc_sky.sky_horizon_color = es.sky_horizon
		proc_sky.ground_horizon_color = es.sky_horizon
		proc_sky.ground_bottom_color = es.sky_ground
		proc_sky.energy_multiplier = es.sky_energy
		proc_sky.sun_angle_max = 0.0
		sky.sky_material = proc_sky
	env.background_mode = Environment.BG_SKY if es.show_sky else Environment.BG_COLOR
	env.background_color = es.bg_color
	env.sky_rotation = Vector3(0, deg_to_rad(es.sky_rotation), 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 1.0
	env.ambient_light_energy = es.ambient
	if es.get("amb_color_on", false):
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = es.get("amb_color", Color.WHITE)
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = es.tonemap
	env.tonemap_exposure = es.exposure
	env.glow_enabled = es.glow
	env.ssao_enabled = es.ssao
	env.ssil_enabled = es.ssil
	env.sdfgi_enabled = es.sdfgi
	env.fog_enabled = es.fog
	env.fog_density = es.fog_density
	env.fog_light_color = es.fog_color
	env.adjustment_enabled = es.grayscale or es.contrast != 1.0 or es.saturation != 1.0
	env.adjustment_saturation = 0.0 if es.grayscale else es.saturation
	env.adjustment_contrast = es.contrast
	match int(es.backdrop):
		0:
			backdrop.mesh = cyc_mesh
			backdrop.visible = true
		1:
			backdrop.mesh = floor_mesh
			backdrop.visible = true
		_:
			backdrop.visible = false
	backdrop.material_override = Props.backdrop_material(es.backdrop_color, es.backdrop_rough)
	backdrop.position.y = float(es.get("ground_y", 0.0))


func _env_set(key: String, v) -> void:
	env_state[key] = v
	_apply_env()


func _build_env_tab() -> void:
	UIKit.clear(env_box)
	var es := env_state
	UIKit.header(env_box, "Backdrop")
	UIKit.option(env_box, "Type", ["Studio cyc (curved wall)", "Floor only", "None"], es.backdrop, func(i: int) -> void: _env_set("backdrop", i))
	UIKit.color(env_box, "Backdrop color", es.backdrop_color, func(c: Color) -> void: _env_set("backdrop_color", c))
	UIKit.slider(env_box, "Roughness", 0, 1, 0.01, es.backdrop_rough, func(v: float) -> void: _env_set("backdrop_rough", v))
	UIKit.color(env_box, "Background", es.bg_color, func(c: Color) -> void: _env_set("bg_color", c))

	UIKit.header(env_box, "Sky & ambient light")
	UIKit.slider(env_box, "Ground height (m)", -20.0, 20.0, 0.01, float(es.get("ground_y", 0.0)), func(v: float) -> void: _env_set("ground_y", v))
	UIKit.option(env_box, "Sky source", ["Gradient", "HDRI image", "Space"], es.sky_source, func(i: int) -> void:
		if i == 1 and hdri_tex == null:
			_status("Load an HDRI first (.hdr, .exr, .png or .jpg panorama).")
		_env_set("sky_source", i))
	UIKit.button(env_box, "Load HDRI panorama…", func() -> void:
		_open_dialog(FileDialog.FILE_MODE_OPEN_FILE, ["*.hdr, *.exr, *.png, *.jpg, *.jpeg, *.webp ; Panorama"], func(p: String) -> void: _load_hdri(p)))
	if es.hdri_path != "":
		UIKit.note(env_box, "HDRI: " + str(es.hdri_path).get_file())
	UIKit.check(env_box, "Show sky behind subject", es.show_sky, func(b: bool) -> void: _env_set("show_sky", b))
	UIKit.slider(env_box, "Sky rotation °", -180, 180, 1, es.sky_rotation, func(v: float) -> void: _env_set("sky_rotation", v))
	UIKit.slider(env_box, "Sky brightness", 0, 8, 0.01, es.sky_energy, func(v: float) -> void: _env_set("sky_energy", v))
	UIKit.slider(env_box, "Ambient fill", 0, 4, 0.01, es.ambient, func(v: float) -> void: _env_set("ambient", v))
	UIKit.color(env_box, "Gradient top", es.sky_top, func(c: Color) -> void: _env_set("sky_top", c))
	UIKit.color(env_box, "Gradient horizon", es.sky_horizon, func(c: Color) -> void: _env_set("sky_horizon", c))
	UIKit.color(env_box, "Gradient ground", es.sky_ground, func(c: Color) -> void: _env_set("sky_ground", c))

	UIKit.header(env_box, "Atmosphere")
	UIKit.check(env_box, "Fog / haze", es.fog, func(b: bool) -> void: _env_set("fog", b))
	UIKit.slider(env_box, "Fog density", 0, 0.5, 0.001, es.fog_density, func(v: float) -> void: _env_set("fog_density", v))
	UIKit.color(env_box, "Fog color", es.fog_color, func(c: Color) -> void: _env_set("fog_color", c))
	UIKit.check(env_box, "Glow / bloom", es.glow, func(b: bool) -> void: _env_set("glow", b))

	UIKit.header(env_box, "Render quality")
	UIKit.option(env_box, "Tonemapper", TONEMAPS, es.tonemap, func(i: int) -> void: _env_set("tonemap", i))
	UIKit.button(env_box, "Anime / game colours (Linear, no bloom)", func() -> void:
		env_state["tonemap"] = 0
		env_state["exposure"] = 1.0
		env_state["glow"] = false
		_apply_env()
		_build_env_tab()
		_status("Linear tonemapping: cel-shaded characters (Tokon) show their exact game colours."))
	UIKit.slider(env_box, "Exposure", 0.05, 8, 0.01, es.exposure, func(v: float) -> void: _env_set("exposure", v))
	UIKit.check(env_box, "Ambient occlusion (SSAO)", es.ssao, func(b: bool) -> void: _env_set("ssao", b))
	UIKit.check(env_box, "Bounce light (SSIL)", es.ssil, func(b: bool) -> void: _env_set("ssil", b))
	UIKit.check(env_box, "Global illumination (SDFGI, heavier)", es.sdfgi, func(b: bool) -> void: _env_set("sdfgi", b))


# =========================================================================
# Camera, painter tools, capture
# =========================================================================

func _apply_camera() -> void:
	var vs := view_state
	cam_attr.dof_blur_far_enabled = vs.dof
	cam_attr.dof_blur_near_enabled = vs.dof
	var f: float = vs.focus
	var depth: float = maxf(vs.dof_depth, 0.01)
	cam_attr.dof_blur_far_distance = f + depth * 0.5
	cam_attr.dof_blur_far_transition = maxf(f * 0.6, 0.05)
	cam_attr.dof_blur_near_distance = maxf(f - depth * 0.5, 0.01)
	cam_attr.dof_blur_near_transition = maxf(f * 0.3, 0.02)
	cam_attr.dof_blur_amount = vs.blur


func _set_clay(on: bool) -> void:
	view_state.clay = on
	for m in models:
		_set_clay_for(m, on)


func _build_cam_tab() -> void:
	UIKit.clear(cam_box)
	var vs := view_state
	UIKit.header(cam_box, "Lens")
	var focal := UIKit.slider(cam_box, "Focal length mm", 10, 300, 1, cam.focal_mm, func(v: float) -> void: cam.set_focal(v))
	var r := UIKit.row(cam_box)
	for mm in [24, 35, 50, 85, 135]:
		UIKit.button(r, str(mm), func() -> void:
			cam.set_focal(mm)
			UIKit.set_slider(focal, mm))
	UIKit.note(cam_box, "35–50 mm ≈ natural, 85–135 mm flattens features (portrait), 24 mm exaggerates (dramatic/heroic).")

	UIKit.header(cam_box, "Angle")
	r = UIKit.row(cam_box)
	UIKit.button(r, "Front", func() -> void: cam.preset(0, -3))
	UIKit.button(r, "¾", func() -> void: cam.preset(35, -6))
	UIKit.button(r, "Side", func() -> void: cam.preset(90, -3))
	UIKit.button(r, "Back", func() -> void: cam.preset(180, -3))
	r = UIKit.row(cam_box)
	UIKit.button(r, "Hero (low)", func() -> void: cam.preset(cam.yaw * 180 / PI, 22))
	UIKit.button(r, "High", func() -> void: cam.preset(cam.yaw * 180 / PI, -35))
	UIKit.button(r, "Eye level", func() -> void: cam.preset(cam.yaw * 180 / PI, 0))
	UIKit.button(cam_box, "Frame selected model", func() -> void:
		if sel_model >= 0:
			_focus_on_model(models[sel_model]))
	UIKit.note(cam_box, "Orbit with left-drag, pan with right/middle-drag, or use Fly above the view to move through the scene.")

	UIKit.header(cam_box, "Depth of field")
	UIKit.check(cam_box, "Enable depth of field", vs.dof, func(b: bool) -> void:
		vs.dof = b
		_apply_camera())
	var fs := UIKit.slider(cam_box, "Focus distance m", 0.05, 50, 0.01, vs.focus, func(v: float) -> void:
		vs.focus = v
		_apply_camera())
	UIKit.button(cam_box, "Focus on selected joint (or orbit point)", func() -> void:
		var p: Vector3 = cam.target
		var sk := _cur_skel()
		if sk and sel_bone >= 0:
			p = sk.global_transform * sk.get_bone_global_pose(sel_bone).origin
		vs.focus = cam.global_position.distance_to(p)
		UIKit.set_slider(fs, vs.focus)
		_apply_camera())
	UIKit.slider(cam_box, "Sharp zone depth m", 0.01, 10, 0.01, vs.dof_depth, func(v: float) -> void:
		vs.dof_depth = v
		_apply_camera())
	UIKit.slider(cam_box, "Blur amount", 0, 1, 0.005, vs.blur, func(v: float) -> void:
		vs.blur = v
		_apply_camera())

	UIKit.header(cam_box, "Painter tools")
	UIKit.check(cam_box, "Grayscale (value check)  [G]", env_state.grayscale, func(b: bool) -> void: _env_set("grayscale", b))
	UIKit.check(cam_box, "Clay mode (plain grey materials)  [C]", vs.clay, func(b: bool) -> void: _set_clay(b))
	UIKit.slider(cam_box, "Contrast", 0.2, 3, 0.01, env_state.contrast, func(v: float) -> void: _env_set("contrast", v))
	UIKit.slider(cam_box, "Saturation", 0, 2, 0.01, env_state.saturation, func(v: float) -> void: _env_set("saturation", v))

	UIKit.header(cam_box, "Framing & capture")
	_build_canvas_controls(cam_box)
	UIKit.option(cam_box, "Guides", GUIDES, vs.guide, func(i: int) -> void: vs.guide = i)
	var scales := []
	for s in CAPTURE_SCALES:
		scales.append("%d× view resolution" % s)
	UIKit.option(cam_box, "Capture size", scales, vs.capture_scale, func(i: int) -> void: vs.capture_scale = i)
	r = UIKit.row(cam_box)
	UIKit.button(r, "Capture  [F12]", _capture)
	UIKit.button(r, "Open shots folder", _open_shots_folder)
	UIKit.note(cam_box, "Captures crop to the canvas frame and hide all guides. H hides the side panel.")


func _build_canvas_controls(parent: Control) -> void:
	var names := []
	for preset in ASPECTS:
		names.append(preset[0])
	names.append("Custom (inches)")
	var selector := UIKit.option(parent, "Canvas", names, view_state.aspect, _select_canvas_aspect)
	var row := UIKit.row(parent)
	var width := _canvas_dimension_input(row, "Width", "canvas_width_in")
	var height := _canvas_dimension_input(row, "Height", "canvas_height_in")
	canvas_controls[parent] = [selector, row, width, height]
	row.visible = view_state.aspect == custom_canvas_index


func _canvas_dimension_input(parent: Control, label: String, key: String) -> SpinBox:
	var caption := Label.new()
	caption.text = label
	parent.add_child(caption)
	var input := SpinBox.new()
	input.min_value = MIN_CANVAS_IN
	input.max_value = MAX_CANVAS_IN
	input.step = 0.01
	input.suffix = "in"
	input.value = view_state[key]
	input.select_all_on_focus = true
	input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	input.value_changed.connect(func(value: float) -> void:
		view_state[key] = value
		_update_canvas_controls())
	parent.add_child(input)
	return input


func _select_canvas_aspect(index: int) -> void:
	view_state.aspect = index
	_update_canvas_controls()


func _update_canvas_controls() -> void:
	for controls in canvas_controls.values():
		var selector: OptionButton = controls[0]
		if not is_instance_valid(selector):
			continue
		selector.select(view_state.aspect)
		(controls[1] as HBoxContainer).visible = view_state.aspect == custom_canvas_index
		(controls[2] as SpinBox).set_value_no_signal(view_state.canvas_width_in)
		(controls[3] as SpinBox).set_value_no_signal(view_state.canvas_height_in)
	overlay.queue_redraw()


func _valid_canvas_inches(value: Variant, fallback: float) -> float:
	if (value is float or value is int) and is_finite(float(value)) and float(value) > 0.0:
		return clampf(float(value), MIN_CANVAS_IN, MAX_CANVAS_IN)
	return fallback


func _canvas_aspect() -> float:
	if view_state.aspect == custom_canvas_index:
		return float(view_state.canvas_width_in) / float(view_state.canvas_height_in)
	return ASPECTS[view_state.aspect][1]


func _frame_rect(sz: Vector2) -> Rect2:
	var a := _canvas_aspect()
	if a <= 0.0:
		return Rect2(Vector2.ZERO, sz)
	var w := sz.x
	var h := w / a
	if h > sz.y:
		h = sz.y
		w = h * a
	return Rect2((sz - Vector2(w, h)) * 0.5, Vector2(w, h))


func _capture() -> void:
	var k: int = CAPTURE_SCALES[view_state.capture_scale]
	var sz := Vector2i(view_vp.size) * k
	sz = sz.clamp(Vector2i(16, 16), Vector2i(16384, 16384))
	var frame := _frame_rect(Vector2(sz))
	cap_vp.size = sz
	var shot_xf := _shot_xf()
	cap_cam.global_transform = shot_xf[0]
	cap_cam.fov = shot_xf[1]
	cap_cam.cull_mask = cap_cam.cull_mask & ~GIZMO_LAYER
	cap_cam.near = cam.near
	cap_cam.far = cam.far
	cap_cam.attributes = cam_attr
	cap_cam.current = true
	capturing = true
	if sel_ring: sel_ring.visible = false
	focus_marker.visible = false
	RenderingServer.directional_shadow_atlas_set_size(8192, true)
	cap_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := cap_vp.get_texture().get_image()
	cap_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	RenderingServer.directional_shadow_atlas_set_size(4096, true)
	capturing = false
	if img == null or img.is_empty():
		_status("Capture failed (renderer returned no image).")
		return
	var crop_size := Vector2i(frame.size.round()).max(Vector2i.ONE)
	var crop_position := Vector2i(frame.position.round()).min(sz - crop_size)
	img = img.get_region(Rect2i(crop_position, crop_size))
	img = await _filter_image(img)
	_save_capture_image(img)


func _ensure_shots_folder() -> String:
	var folder := _studio_data_dir().path_join("Shots")
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		_status("Couldn't create the Shots folder: " + folder)
		return ""
	return folder


func _open_shots_folder() -> void:
	var folder := _ensure_shots_folder()
	if folder != "" and OS.shell_open(folder) != OK:
		_status("Couldn't open the Shots folder: " + folder)


func _save_capture_image(img: Image) -> void:
	var folder := _ensure_shots_folder()
	if folder == "":
		return
	var stamp := Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var path := folder.path_join("ref_%s.png" % stamp)
	var err := img.save_png(path)
	if err == OK:
		_status("Saved %d×%d → %s" % [img.get_width(), img.get_height(), path])
	else:
		_status("Couldn't save capture (error %d)" % err)


# =========================================================================
# Viewport input & overlay
# =========================================================================

func _on_view_input(ev: InputEvent) -> void:
	if _light_view_active():
		if ev is InputEventKey and (ev as InputEventKey).keycode in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]:
			overlay.accept_event()   # keep arrow keys for the light, not UI focus hopping
			return
		_light_view_input(ev)
		return
	if ev is InputEventKey and (ev as InputEventKey).keycode in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]:
		overlay.accept_event()   # arrow keys move the camera (_orbit_keys / _arrow_move), not the UI focus
		return
	# Ctrl + left drag moves the perspective warp's point
	if _warp_on() and ev is InputEventMouse and (ev as InputEventWithModifiers).ctrl_pressed and \
			(ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and (ev as InputEventMouseButton).pressed \
			or ev is InputEventMouseMotion and ((ev as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT) != 0):
		var fr := _frame_rect(overlay.size)
		var f := ((ev as InputEventMouse).position - fr.position) / fr.size
		warp.vx = clampf(f.x, 0.0, 1.0)
		warp.vy = clampf(f.y, 0.0, 1.0)
		_apply_warp()
		overlay.accept_event()
		if ev is InputEventMouseButton:
			_build_cam_quick.call_deferred()
		return
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if explore and mb.pressed and mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			explore_speed = clampf(explore_speed * (1.15 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 0.87), 0.2, 200.0)
			_status("Fly speed %.1f m/s" % explore_speed)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			cam.zoom(0.9 if not mb.shift_pressed else 0.98)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			cam.zoom(1.11 if not mb.shift_pressed else 1.02)
		elif mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and mb.double_click and _nav_has_map() and tool_mode == 0 and not hand_pose:
			_nav_go_screen(mb.position)
		elif mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			if mb.pressed:
				overlay.grab_focus()
				press_pos = mb.position
				dragging = false
				drag_button = mb.button_index
				drag_model = -1
				joint_drag = {}
				if hand_pose and tool_mode == 0 and mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT] and not mb.alt_pressed:
					var hit := _hand_joint_at(mb.position)
					if not hit.is_empty():
						joint_drag = hit
						joint_drag["twist"] = mb.button_index == MOUSE_BUTTON_RIGHT
						sel_model = models.find(hit.m)
						sel_bone = hit.b
						dragging = true
				if mb.button_index == MOUSE_BUTTON_LEFT and tool_mode != 0 and not mb.alt_pressed:
					var hit := _model_under(mb.position)
					if hit < 0 and sel_model >= 0 and sel_model < models.size():
						hit = sel_model
					if hit >= 0:
						if hit != sel_model:
							_select_model(hit)
						drag_model = hit
						var n: Node3D = models[hit].node
						var fp = _floor_point(mb.position, n.global_position.y)
						drag_offset = (fp - n.global_position) if fp != null else Vector3.ZERO
			elif not joint_drag.is_empty():
				_remember_manual(joint_drag.m, joint_drag.get("touched", {}))
				joint_drag = {}
				drag_button = 0
				dragging = false
				_build_quick_tab()
			else:
				if mb.button_index == MOUSE_BUTTON_LEFT and not dragging and eyedrop_cb.is_valid():
					_eyedrop_view(mb.position)
				elif mb.button_index == MOUSE_BUTTON_LEFT and not dragging and erase_pick:
					_erase_bit(mb.position)
				elif mb.button_index == MOUSE_BUTTON_LEFT and not dragging and paint_pick:
					_paint_bit(mb.position)
				elif mb.button_index == MOUSE_BUTTON_LEFT and not dragging and piece_pick:
					_pick_piece(mb.position)
				elif mb.button_index == MOUSE_BUTTON_LEFT and not dragging:
					if tool_mode == 0 and not _pick_joint(mb.position):
						var hit := _model_under(mb.position)
						if hit >= 0 and hit != sel_model:
							_select_model(hit)
				if drag_model >= 0 and dragging:
					if tool_mode == 2 and drag_model < models.size():
						_drop_to_floor(models[drag_model])
					_build_models_tab()
				drag_button = 0
				dragging = false
				drag_model = -1
	elif ev is InputEventMouseMotion and drag_button != 0:
		var mm := ev as InputEventMouseMotion
		if not dragging and mm.position.distance_to(press_pos) > 4.0:
			dragging = true
		if dragging:
			var slow := 0.25 if mm.shift_pressed else 1.0
			if not joint_drag.is_empty():
				_drag_joint(mm, slow)
			elif drag_button == MOUSE_BUTTON_LEFT and drag_model >= 0 and drag_model < models.size():
				var n: Node3D = models[drag_model].node
				if tool_mode == 1:
					var fp = _floor_point(mm.position, n.global_position.y)
					if fp != null:
						var np: Vector3 = fp - drag_offset
						n.global_position = Vector3(np.x, n.global_position.y, np.z)
				else:
					n.rotation.y += mm.relative.x * 0.01 * slow
					if absf(mm.relative.y) > 0.0:
						_tilt_about_center(n, cam.global_basis.x.slide(Vector3.UP).normalized(), mm.relative.y * 0.01 * slow)
			elif explore and (drag_button == MOUSE_BUTTON_RIGHT or drag_button == MOUSE_BUTTON_LEFT):
				_explore_look(mm.relative * slow)
			elif drag_button == MOUSE_BUTTON_LEFT:
				cam.orbit(mm.relative * slow)
			else:
				cam.pan(mm.relative * slow)


func _unhandled_input(ev: InputEvent) -> void:
	if not (ev is InputEventKey) or not ev.pressed or ev.echo:
		return
	var k := ev as InputEventKey
	if _light_view_active() and k.keycode in [KEY_ESCAPE, KEY_V]:
		_close_light_view()
		get_viewport().set_input_as_handled()
		return
	match k.keycode:
		KEY_1:
			_set_tool(0)
		KEY_2:
			_set_tool(1)
		KEY_3:
			_set_tool(2)
		KEY_DELETE:
			if piece_pick:
				_pick_act(true)
			elif sel_model >= 0 and sel_model < models.size():
				_delete_model(sel_model)
		KEY_H:
			if piece_pick:
				_pick_act(false)
			else:
				panel.visible = not panel.visible
		KEY_ESCAPE:
			if eyedrop_cb.is_valid():
				eyedrop_cb = Callable()
				_status("Eyedropper cancelled.")
			elif erase_pick:
				erase_pick = false
				_status("Trimming off.")
				_build_quick_tab()
			elif paint_pick:
				paint_pick = false
				_status("Paint brush off.")
				_build_quick_tab()
			elif piece_pick:
				_set_piece_pick(false)
				_build_quick_tab()
			elif explore:
				_set_explore(false)
		KEY_B:
			if explore:
				_save_spot()
		KEY_BRACKETLEFT, KEY_BRACKETRIGHT:
			if not bookmarks.is_empty():
				var cur := int(get_meta("bm_i", -1))
				cur = (cur + (1 if k.keycode == KEY_BRACKETRIGHT else -1) + bookmarks.size()) % bookmarks.size()
				set_meta("bm_i", cur)
				_go_spot(bookmarks[cur])
				_status("Spot: " + String(bookmarks[cur].name))
		KEY_M:
			if _nav_has_map():
				nav_on = true
				_nav_set_big(not nav_big)
		KEY_N:
			nav_on = not nav_on
			_status("Minimap " + ("on (N hides it, M = big map)" if nav_on else "hidden (N shows it)"))
		KEY_PAGEUP, KEY_PAGEDOWN:
			if _nav_has_map():
				_nav_floor_step(1 if k.keycode == KEY_PAGEUP else -1)
		KEY_F12, KEY_P:
			_capture()
		KEY_T:
			_drop_here()
		KEY_V:
			_set_cam_mode("shot" if cam_mode == "work" else "work")
		KEY_F:
			if sel_model >= 0:
				_focus_on_model(models[sel_model])
		KEY_G:
			_env_set("grayscale", not env_state.grayscale)
			_build_cam_tab()
		KEY_C:
			_set_clay(not view_state.clay)
			_build_cam_tab()
		KEY_S:
			if k.ctrl_pressed:
				_open_dialog(FileDialog.FILE_MODE_SAVE_FILE, ["*.json ; Studio scene"], _save_scene)
		KEY_Z:
			if k.ctrl_pressed:
				if k.shift_pressed:
					_redo()
				elif erase_pick and not erase_undo.is_empty():
					_erase_undo_last()   # while trimming, Ctrl+Z puts back the last erased bit
				else:
					_undo()
		KEY_Y:
			if k.ctrl_pressed:
				_redo()


func _joint_screen_positions(skel: Skeleton3D) -> Array:
	var out := []
	var xf := skel.global_transform
	for b in skel.get_bone_count():
		var wp := xf * skel.get_bone_global_pose(b).origin
		if cam.is_position_behind(wp):
			out.append(null)
		else:
			out.append(cam.unproject_position(wp))
	return out


func _pick_joint(pos: Vector2) -> bool:
	if not view_state.show_joints:
		return false
	var best := 18.0
	var hit := [-1, -1, -1]
	for mi in models.size():
		var sks: Array = models[mi].skeletons
		for si in sks.size():
			var pts := _joint_screen_positions(sks[si])
			for b in pts.size():
				if pts[b] == null:
					continue
				var d: float = (pts[b] as Vector2).distance_to(pos)
				if mi == sel_model:
					d *= 0.8  # prefer the already-selected model
				if d < best:
					best = d
					hit = [mi, si, b]
	if hit[0] >= 0:
		_select_bone(hit[0], hit[1], hit[2])
		tabs.current_tab = TAB_POSE
		_open_fine("pose")
		return true
	return false


var overlay_sig := ""
var sel_ring: MeshInstance3D
var sel_ring_sig := ""
var sel_ring_on := true    # viewport toolbar "Ring" toggle
var overlay_t := 0.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		Engine.max_fps = 12
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		Engine.max_fps = 60


func _process(_dt: float) -> void:
	_beast_drive_all()
	# Redraw the 2D overlay (guides, joint dots, light markers) only when what it shows can have
	# changed; an every-frame redraw kept the GPU busy even with nothing happening.
	overlay_t += _dt
	var sig := "%s|%s|%d|%d|%d|%s|%s|%d|%s|%s" % [cam.global_transform, overlay.size, sel_model, sel_bone, models.size(),
		hand_pose, view_state.show_joints, live_gen, str(view_state.get("guide", 0)) + cam_mode + str(capturing), _canvas_aspect()]
	_update_sel_ring()
	if sig != overlay_sig or dragging or overlay_t > 2.0:
		overlay_sig = sig
		overlay_t = 0.0
		overlay.queue_redraw()
	_update_bg()
	_tokon_play_tick(_dt)
	_process_preview(_dt)
	if _light_view_active():
		_process_light_view(_dt)
	else:
		_process_explore(_dt)
	_update_light_guide()
	_nav_process(_dt)
	_process_cams()
	_fx_follow()
	_process_performers()
	_gfx_tick()
	_bf2_weapon_vis_tick()
	var sk := _cur_skel()
	if sk and sel_bone >= 0 and sel_bone < sk.get_bone_count() and view_state.show_joints and not capturing:
		focus_marker.global_position = sk.global_transform * sk.get_bone_global_pose(sel_bone).origin
		focus_marker.visible = true
	else:
		focus_marker.visible = false


func _draw_overlay() -> void:
	if _light_view_active():
		_draw_light_view_overlay()
		return
	var sz := overlay.size
	var r := _frame_rect(sz)
	_draw_warp_overlay(r)
	var dim := Color(0, 0, 0, 0.6)
	var work := cam_mode == "work" and not capturing
	if work:
		var font := ThemeDB.fallback_font
		overlay.draw_string_outline(font, Vector2(14, 64), "WORK CAMERA - Capture still takes " + String(shots[shot_i].name) + "  (V = look through it)",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color.BLACK)
		overlay.draw_string(font, Vector2(14, 64), "WORK CAMERA - Capture still takes " + String(shots[shot_i].name) + "  (V = look through it)",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 0.82, 0.2))
		var sp: Vector3 = (_shot_xf()[0] as Transform3D).origin
		if not cam.is_position_behind(sp):
			var p2 := cam.unproject_position(sp)
			overlay.draw_string_outline(font, p2 + Vector2(8, -8), String(shots[shot_i].name), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color.BLACK)
			overlay.draw_string(font, p2 + Vector2(8, -8), String(shots[shot_i].name), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 0.82, 0.2))
	if r.size != sz and not work:
		overlay.draw_rect(Rect2(0, 0, sz.x, r.position.y), dim)
		overlay.draw_rect(Rect2(0, r.end.y, sz.x, sz.y - r.end.y), dim)
		overlay.draw_rect(Rect2(0, r.position.y, r.position.x, r.size.y), dim)
		overlay.draw_rect(Rect2(r.end.x, r.position.y, sz.x - r.end.x, r.size.y), dim)
		overlay.draw_rect(r, Color(1, 1, 1, 0.45), false, 1.0)
	var gc := Color(1, 1, 1, 0.22)
	match (0 if work else int(view_state.guide)):
		1, 3:
			var t := 1.0 / 3.0 if view_state.guide == 1 else 0.382
			for f in [t, 1.0 - t]:
				overlay.draw_line(Vector2(r.position.x + r.size.x * f, r.position.y), Vector2(r.position.x + r.size.x * f, r.end.y), gc)
				overlay.draw_line(Vector2(r.position.x, r.position.y + r.size.y * f), Vector2(r.end.x, r.position.y + r.size.y * f), gc)
		2:
			var c := r.get_center()
			overlay.draw_line(Vector2(c.x, r.position.y), Vector2(c.x, r.end.y), gc)
			overlay.draw_line(Vector2(r.position.x, c.y), Vector2(r.end.x, c.y), gc)

	if hand_pose and not capturing:
		_draw_hand_joints()
	elif view_state.show_joints and ((tabs.current_tab == TAB_POSE and fine_open.get("pose", false)) or sel_bone >= 0):
		for mi in models.size():
			var sks: Array = models[mi].skeletons
			for si in sks.size():
				var skel: Skeleton3D = sks[si]
				var pts := _joint_screen_positions(skel)
				var active := mi == sel_model and si == sel_skel
				var lc := Color(0.35, 0.8, 1.0, 0.55) if active else Color(0.6, 0.6, 0.6, 0.25)
				for b in pts.size():
					if pts[b] == null:
						continue
					var pb := skel.get_bone_parent(b)
					if pb >= 0 and pts[pb] != null:
						overlay.draw_line(pts[pb], pts[b], lc, 1.0)
				for b in pts.size():
					if pts[b] == null:
						continue
					if active and b == sel_bone:
						overlay.draw_circle(pts[b], 7.0, Color(1, 0.85, 0.2))
						overlay.draw_circle(pts[b], 7.0, Color(0, 0, 0), false, 1.5)
					else:
						overlay.draw_circle(pts[b], 3.5 if active else 2.5, lc.lightened(0.3))

	if view_state.show_lights:
		var font := ThemeDB.fallback_font
		for i in lights.size():
			var d: Dictionary = lights[i]
			var l: Light3D = d.node
			if not is_instance_valid(l) or d.type == "Directional":
				continue
			if cam.is_position_behind(l.global_position):
				continue
			var p := cam.unproject_position(l.global_position)
			overlay.draw_circle(p, 8.0, l.light_color if l.visible else Color(0.3, 0.3, 0.3))
			overlay.draw_circle(p, 8.0, Color(1, 1, 1) if i == sel_light else Color(0, 0, 0), false, 2.0)
			overlay.draw_string(font, p + Vector2(11, 5), d.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.8))


# =========================================================================
# Builtins, placement, tint
# =========================================================================

func _add_builtin(path: String) -> int:
	if path.begins_with("builtin:map:"):
		return _load_map(path.trim_prefix("builtin:map:"))
	if path.begins_with("builtin:image:"):
		return _add_image_plane(path.trim_prefix("builtin:image:"), false, false)
	var kind := path.trim_prefix("builtin:")
	var node: Node3D
	var nm := kind
	if kind == "mannequin":
		node = Props.build_mannequin()
		nm = "Mannequin"
	elif kind.begins_with("nature:"):
		kind = kind.trim_prefix("nature:")
		node = Props.build_nature(kind, models.size())
		nm = kind
	else:
		kind = kind.trim_prefix("block:")
		node = Props.build_block(kind)
		nm = kind
	var i := _add_model_node(node, path, nm)
	if models.size() > 1:
		_place_new(models[i])
	return i


## Put a new model on the floor where the camera is looking, nudged so it doesn't overlap.
func _place_new(m: Dictionary) -> void:
	var n: Node3D = m.node
	if _nav_has_map() and not m.get("map", false):
		_place_near_me(m)
		return
	var spot := Vector3(cam.target.x, 0, cam.target.z)
	for tries in 12:
		var clash := false
		for o in models:
			if o != m and (o.node as Node3D).position.distance_to(spot) < 0.6:
				clash = true
				break
		if not clash:
			break
		spot += cam.global_basis.x.slide(Vector3.UP).normalized() * 0.9
	n.position = Vector3(spot.x, n.position.y, spot.z)
	_drop_to_floor(m)


const SWATCHES := [["Steel", Color(0.78, 0.8, 0.84)], ["Black", Color(0.22, 0.22, 0.24)],
	["White", Color(1, 1, 1)], ["Red", Color(0.8, 0.16, 0.12)], ["Blue", Color(0.2, 0.36, 0.85)],
	["Olive", Color(0.48, 0.52, 0.3)], ["Green", Color(0.25, 0.6, 0.28)], ["Gold", Color(0.95, 0.75, 0.3)],
	["Orange", Color(0.98, 0.5, 0.15)], ["Purple", Color(0.52, 0.3, 0.75)], ["Teal", Color(0.2, 0.62, 0.62)],
	["Pink", Color(0.95, 0.5, 0.68)], ["Tan", Color(0.82, 0.72, 0.52)], ["Brown", Color(0.48, 0.32, 0.2)],
	["Cobalt", Color(0.25, 0.3, 0.6)], ["Crimson", Color(0.55, 0.08, 0.12)]]


func _meshes_for_tint(m: Dictionary, target: String) -> Array:
	var out := []
	if target == "" or (m.get("parts", []) as Array).is_empty():
		for mi in (m.node as Node).find_children("*", "MeshInstance3D", true, false):
			out.append(mi)
		return out
	for g in _part_groups(m):
		if g[0] == target:
			for i in g[1]:
				out.append(m.parts[i].node)
	return out


const SOLID_BASE := Color(0.62, 0.64, 0.68)


## Per-surface override material that remembers the original texture and color.
func _surface_mat(node: MeshInstance3D, si: int, create_missing := false) -> BaseMaterial3D:
	var mat := node.get_surface_override_material(si)
	if mat is BaseMaterial3D and mat.has_meta("base_albedo"):
		return mat
	var base := mat if mat is BaseMaterial3D else node.mesh.surface_get_material(si)
	if base == null and create_missing:
		base = StandardMaterial3D.new()
	if not (base is BaseMaterial3D):
		return null
	var dup := (base as BaseMaterial3D).duplicate() as BaseMaterial3D
	dup.set_meta("base_albedo", (base as BaseMaterial3D).albedo_color)
	dup.set_meta("base_tex", (base as BaseMaterial3D).albedo_texture)
	dup.set_meta("base_rough", (base as BaseMaterial3D).roughness)
	dup.set_meta("base_metal", (base as BaseMaterial3D).metallic)
	node.set_surface_override_material(si, dup)
	return dup


func _paint_mesh(node: MeshInstance3D, col: Color, solid: bool) -> void:
	if node.mesh == null:
		return
	for si in node.mesh.get_surface_count():
		var sm := node.get_surface_override_material(si)
		if sm is ShaderMaterial and sm.has_meta("bg3"):
			var base_tint: Color = sm.get_meta("bg3_tint")
			sm.set_shader_parameter("tint", (SOLID_BASE if col == SOLID_BASE else base_tint * col) if solid else base_tint * (col if col != SOLID_BASE else Color.WHITE))
			sm.set_shader_parameter("use_albedo", (not solid) and bool(sm.get_meta("bg3_has_albedo")))
			if sm.has_meta("bg3_dye_def"):
				sm.set_shader_parameter("use_dye", not solid)
			continue
		var mat := _surface_mat(node, si)
		if mat == null:
			continue
		var see_through: bool = mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
		if solid and not see_through:
			mat.albedo_texture = null
			mat.albedo_color = col
			mat.roughness = 0.42
			mat.metallic = 0.25
		else:
			mat.albedo_texture = mat.get_meta("base_tex") if mat.has_meta("base_tex") else null
			mat.albedo_color = (mat.get_meta("base_albedo") as Color) * (col if col != SOLID_BASE else Color.WHITE)
			mat.roughness = mat.get_meta("base_rough")
			mat.metallic = mat.get_meta("base_metal")


## Re-apply surface mode + all tints for a model.
func _repaint(m: Dictionary) -> void:
	_bump_live()
	call_deferred("_apply_material_fx", m)
	var solid: bool = m.get("solid", false)
	var tints: Dictionary = m.get("tints", {})
	var whole: Color = tints.get("", SOLID_BASE if solid else Color.WHITE)
	for mi in (m.node as Node).find_children("*", "MeshInstance3D", true, false):
		_paint_mesh(mi, whole, solid)
	for k in tints:
		if k == "":
			continue
		for mi in _meshes_for_tint(m, k):
			_paint_mesh(mi, tints[k], solid)


func _tint(m: Dictionary, target: String, col: Color) -> void:
	if not m.has("tints") or target == "":
		m["tints"] = {}
	m.tints[target] = col
	_repaint(m)


func _clear_tint(m: Dictionary) -> void:
	m["tints"] = {}
	_repaint(m)


func _set_solid(m: Dictionary, on: bool) -> void:
	m["solid"] = on
	_repaint(m)


## Average brightness of a model's color textures (0..1), or -1 if it has none.
func _texture_brightness(m: Dictionary) -> float:
	var total := 0.0
	var count := 0
	var seen := {}
	for mi in (m.node as Node).find_children("*", "MeshInstance3D", true, false):
		var node := mi as MeshInstance3D
		if node.mesh == null:
			continue
		for si in node.mesh.get_surface_count():
			var mat := node.mesh.surface_get_material(si)
			if not (mat is BaseMaterial3D):
				continue
			var tex: Texture2D = (mat as BaseMaterial3D).albedo_texture
			if tex == null or seen.has(tex):
				continue
			seen[tex] = true
			var img := tex.get_image()
			if img == null or img.is_empty():
				continue
			img = img.duplicate()
			if img.is_compressed():
				img.decompress()
			img.resize(8, 8, Image.INTERPOLATE_BILINEAR)
			for y in 8:
				for x in 8:
					total += img.get_pixel(x, y).get_luminance()
					count += 1
	return total / count if count > 0 else -1.0


## A small hand prop that comes with a preset pose (e.g. "Book, one moment"): built in, laid flat on
## the left palm in the character's own frame, then pinned to the hand bone so later tweaks carry it.
func _pose_prop(m: Dictionary, kind: String) -> void:
	var old = m.get("pose_prop")
	if old is Node and is_instance_valid(old):
		(old as Node).queue_free()
	m.erase("pose_prop")
	if kind == "":
		return
	var skel := _main_skeleton(m)
	if skel == null:
		return
	var mp: Dictionary = m.get("pose_map", {})
	var hb: int = mp.get("hand_r" if pose_mirror else "hand_l", -1)
	if hb < 0:
		return
	var node3 := m.node as Node3D
	var height := maxf(_model_aabb(m).size.y, 0.5)
	var k := height / 1.75   # book sized for the character
	var book := Node3D.new()
	book.name = "Book (pose prop)"
	var cover := StandardMaterial3D.new()
	cover.albedo_color = Color(0.36, 0.12, 0.1)
	cover.roughness = 0.7
	var paper := StandardMaterial3D.new()
	paper.albedo_color = Color(0.93, 0.9, 0.82)
	paper.roughness = 0.95
	for side in [-1.0, 1.0]:   # an open book: two halves angled up from the spine
		var half := Node3D.new()
		half.rotation_degrees.z = 7.0 * side
		book.add_child(half)
		var cb := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(0.16, 0.008, 0.235) * k
		cb.mesh = cm
		cb.material_override = cover
		cb.position = Vector3(0.08 * side, 0, 0) * k
		half.add_child(cb)
		var pg := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.15, 0.016, 0.22) * k
		pg.mesh = pm
		pg.material_override = paper
		pg.position = Vector3(0.076 * side, 0.012, 0) * k
		half.add_child(pg)
	var att := BoneAttachment3D.new()
	att.bone_idx = hb
	skel.add_child(att)
	var hand_g := skel.global_transform * skel.get_bone_global_pose(hb)
	var basis := node3.global_transform.basis.orthonormalized()   # character frame: +Y up, +Z facing
	var pos := hand_g.origin + basis.y * (0.035 * k) + basis.z * (0.03 * k)
	var want := Transform3D(basis, pos) * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-25)), Vector3.ZERO)   # tilted toward the reader
	book.transform = hand_g.affine_inverse() * want   # the attachment sits exactly on the hand bone
	att.add_child(book)
	m["pose_prop"] = att


func _main_skeleton(m: Dictionary) -> Skeleton3D:
	var best: Skeleton3D = null
	for s in m.skeletons:
		if best == null or (s as Skeleton3D).get_bone_count() > best.get_bone_count():
			best = s
	return best


func _apply_preset_pose(m: Dictionary, pose: Dictionary, pose_name := "") -> void:
	if _main_skeleton(m) == null:
		_status("This model has no skeleton to pose.")
		return
	m["pose_dict"] = pose
	m["pose_name"] = pose_name
	m.erase("manual_pose")
	m.erase("anim_frame")
	m.erase("base_pose")
	var n := _repose(m)
	_pose_prop(m, String(pose.get("prop_l", "")))
	if n == 0 and not pose.is_empty():
		_status("Couldn't recognise this rig's joint names, so the preset poses can't be applied. Use the Pose tab's fine-tune section instead.")
	elif pose_name != "":
		_status("Pose: " + pose_name)


## Re-apply the model's pose, hand, head and face settings from scratch.
func _repose(m: Dictionary) -> int:
	var skel := _main_skeleton(m)
	if skel == null:
		return 0
	if m.anim:
		(m.anim as AnimationPlayer).stop()
		m.anim_name = ""
	if not m.has("pose_map"):
		m["pose_map"] = Poses.map_skeleton(skel)
	if not m.has("finger_map"):
		m["finger_map"] = Poses.map_fingers(skel)
	var mp: Dictionary = m.pose_map
	var pose: Dictionary = m.get("pose_dict", {})
	var fit: bool = m.get("fit", true) and not pose.is_empty()
	if fit and not m.has("radii"):
		m["radii"] = Poses.estimate_radii(skel, mp, m.node)
	var opts := {
		"mirror": pose_mirror, "fit": fit, "radii": m.get("radii", {}), "fingers": m.finger_map,
		"hand_l": m.get("hand_l", ""), "hand_r": m.get("hand_r", ""), "hand_amount": m.get("hand_amt", 1.0),
		"head_add": m.get("head_add", Vector3.ZERO),
	}
	if m.get("look_cam", false):
		opts["look_target"] = cam.global_position
	if pose.is_empty() and m.has("base_pose"):
		_apply_poses(m, m.base_pose)   # the loaded / hand-made pose: tweaks go on top of it
		opts["keep"] = true
	var n := Poses.apply(skel, mp, pose, m.node, opts)
	if m.has("ride"):
		_ride_fit(m)
	_apply_manual(m, skel)
	if not pose.is_empty() and m.get("cloth_drape", true):
		if not m.has("cloth_chains"):
			m["cloth_chains"] = Poses.cloth_chains(skel)
		if not (m.cloth_chains as Array).is_empty():
			if not m.has("radii"):
				m["radii"] = Poses.estimate_radii(skel, mp, m.node)
			var hh: float = maxf(_model_aabb(m).size.y, 0.5) / 1.75
			Poses.drape_cloth(skel, mp, m.cloth_chains, m.radii, hh)
	if m.has("wep_follow"):
		_apply_wep_follow(m, skel)
	if not m.get("anim_frame", false):
		_apply_prop_grip(m, skel)
	_apply_face(m)
	return n


## SMITE-style rigs hold their weapon on "prop1" / "prop2" bones under the hands, which sit far from the
## hand in the rest pose (the game's animations bring them in). Put them where the game's idle animation
## has them, so a posed character actually holds the staff / weapon.
const PROP_GRIP_BONES := ["prop1", "prop2"]
## Loose hair chains (Nissa's ponytail) are modelled sticking up and are only brought down by the
## game's animations / physics, so they also take their pose from the game's animation.
const LOOSE_HAIR_KEYS := ["ponytail", "pigtail", "braid"]


func _apply_prop_grip(m: Dictionary, skel: Skeleton3D) -> void:
	if (m.get("prop_grip", {}) as Dictionary).is_empty():
		if not m.get("anim_sets_auto", false) and not _anim_set_files(m).is_empty() \
				and (skel.find_bone("prop1") >= 0 or skel.find_bone("prop2") >= 0):
			_auto_load_anim_sets(m)   # the game's own idle has the grip: load it now, not only when Pose is opened
		m["prop_grip"] = _find_prop_grip(m, skel)
	var g: Dictionary = m.prop_grip
	for b in g:
		if int(b) < skel.get_bone_count():
			skel.set_bone_pose_position(int(b), g[b][0])
			skel.set_bone_pose_rotation(int(b), g[b][1])


func _find_prop_grip(m: Dictionary, skel: Skeleton3D) -> Dictionary:
	var out := {}
	var bones := {}
	for nm in PROP_GRIP_BONES:
		var b := skel.find_bone(nm)
		if b >= 0:
			bones[nm] = b
	for bi in skel.get_bone_count():
		var low := String(skel.get_bone_name(bi)).to_lower()
		for k in LOOSE_HAIR_KEYS:
			if low.contains(k):
				bones[String(skel.get_bone_name(bi))] = bi
				break
	if bones.is_empty():
		return out
	var ap = m.get("anim")
	if not (ap is AnimationPlayer):
		return out
	var names: PackedStringArray = (ap as AnimationPlayer).get_animation_list()
	if names.is_empty():
		return {}   # animations not loaded yet: try again on the next re-pose
	# idle animations first, then every other one (the skin's own override set is listed first)
	var order: Array = []
	for want in ["idle_com", "idle_noncom", "idle"]:
		for an in names:
			var low := String(an).to_lower()
			if (low.get_file().begins_with(want) or low.contains("/" + want)) and not order.has(an):
				order.append(an)
	for an in names:
		if not order.has(an):
			order.append(an)
	for nm in bones:
		var b: int = bones[nm]
		for an in order:
			var a: Animation = (ap as AnimationPlayer).get_animation(an)
			var pos := skel.get_bone_rest(b).origin
			var rot := skel.get_bone_rest(b).basis.get_rotation_quaternion()
			var found := false
			for t in a.get_track_count():
				var path := String(a.track_get_path(t))
				if not path.ends_with(":" + String(nm)):
					continue
				if a.track_get_type(t) == Animation.TYPE_POSITION_3D:
					pos = a.position_track_interpolate(t, 0.0)
					found = true
				elif a.track_get_type(t) == Animation.TYPE_ROTATION_3D:
					rot = a.rotation_track_interpolate(t, 0.0)
					found = true
			if found:
				out[b] = [pos, rot]
				break
	return out


func _face_info(m: Dictionary) -> Dictionary:
	if not m.has("face_info"):
		m["face_info"] = Face.scan(m.node, _main_skeleton(m))
	return m.face_info


func _apply_face(m: Dictionary) -> void:
	# A frame from a game animation already has its own face (an open roaring jaw, lips, eyes):
	# keep it unless the user has picked an expression, jaw or eye direction on top.
	if (m.get("anim_frame", false) or m.has("base_pose")) and String(m.get("expr", "Neutral")) in ["Neutral", ""] \
			and float(m.get("jaw", 0.0)) == 0.0 and Vector2(m.get("eye", Vector2.ZERO)) == Vector2.ZERO:
		return
	var skel := _main_skeleton(m)
	var info := _face_info(m)
	if (info.targets as Dictionary).is_empty() and int(info.jaw) < 0 and not Face.supports_eyes(info) and (info.get("bone_ch", {}) as Dictionary).is_empty():
		return
	var fs := Basis()
	if skel and m.has("pose_map"):
		var node3d: Node3D = m.node
		var rel_basis: Basis = (node3d.global_transform.affine_inverse() * skel.global_transform).basis.orthonormalized()
		fs = rel_basis.inverse() * Poses.char_frame(skel, m.pose_map, m.node)
	var eye: Vector2 = m.get("eye", Vector2.ZERO)
	Face.custom_spec = m.get("expr_custom", {})
	Face.apply(info, m.get("expr", "Neutral"), m.get("expr_amt", 1.0), m.get("jaw", 0.0), eye.x, eye.y, fs)


func _reset_pose_state(m: Dictionary) -> void:
	for k in ["pose_dict", "pose_name", "pose_mix", "hand_l", "hand_r", "hand_amt", "look_cam", "head_add", "expr", "expr_amt", "jaw", "eye", "manual_pose", "anim_frame", "base_pose"]:
		m.erase(k)
	for s in m.skeletons:
		(s as Skeleton3D).reset_bone_poses()
	_apply_face(m)


# ---- Pose tab (quick part) ------------------------------------------------

func _posable_models() -> Array:
	var out := []
	for i in models.size():
		if not (models[i].skeletons as Array).is_empty() and not models[i].get("is_performer", false):
			out.append(i)
	return out


func _build_pose_quick() -> void:
	if pose_quick == null:
		return
	UIKit.clear(pose_quick)
	var posable := _posable_models()
	if posable.is_empty():
		UIKit.header(pose_quick, "Pose")
		UIKit.note(pose_quick, "Add a character with a skeleton in the Scene tab to pose it. Blocks and static props can be moved and turned there instead.")
		_fine_section(pose_quick, "pose_presets", "Poses", _pose_thumb_grid.bind(null))
		return
	var pmi: int = sel_model if sel_model in posable else posable[0]
	var m: Dictionary = models[pmi]
	var fortnite := _is_fortnite_pose_model(m)
	if posable.size() > 1:
		var names := []
		for i in posable:
			names.append(_scene_name(i))
		UIKit.option(pose_quick, "Character", names, posable.find(pmi), func(i: int) -> void:
			_select_model(posable[i])
			_build_quick_tab())
	var from_tag := ""
	if fortnite:
		_fine_section(pose_quick, "pose_fortnite", "Fortnite emotes and animations" + from_tag, _fortnite_animation_picker.bind(m))
	elif not _tokon_anim_list(_anim_path_of(m)).is_empty():
		_fine_section(pose_quick, "pose_game_animations", "Game animations" + from_tag, func(box: Control) -> void:
			_tokon_anim_section(m, box, _build_pose_quick))
	var anim_sets := _anim_set_files(m)
	if not anim_sets.is_empty():
		_auto_load_anim_sets(m)
		fine_open["pose_game_animations"] = fine_open.get("pose_game_animations", true)
	var embedded: bool = m.get("anim") is AnimationPlayer and not (m.anim as AnimationPlayer).get_animation_list().is_empty() and not fortnite
	if embedded:
		# animations that came inside the model file (ManaStrike heroes, many FBX/glTF rips)
		if not fine_open.has("pose_game_animations"):
			fine_open["pose_game_animations"] = true
		_fine_section(pose_quick, "pose_game_animations", "Game animations (%d)%s" % [_anim_entries(m).size(), from_tag],
			_anim_section.bind(m))

	if not _gfx_index().is_empty():
		_fine_section(pose_quick, "pose_game_fx", "Game effects (%d)" % (m.get("gfx", []) as Array).size(), _gfx_ui.bind(m))

	var hand_edit := _fine_section(pose_quick, "pose_by_hand", "Pose by hand")
	var hb := Button.new()
	hb.toggle_mode = true
	hb.button_pressed = hand_pose
	hb.text = "Stop posing by hand" if hand_pose else "Drag joints in the view"
	hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.toggled.connect(func(b: bool) -> void:
		hand_pose = b
		if b:
			_set_tool(0)
		_build_pose_quick())
	hand_edit.add_child(hb)
	if hand_pose:
		UIKit.note(hand_edit, "Left-drag a dot to move that part: a hand or foot pulls its whole arm or leg (the elbow/knee keeps bending the same way); any other dot swings the bone above it. Right-drag a dot to twist it. Hold Shift for fine moves. Drag empty space to orbit as usual. Picking a preset pose clears hand edits.")
		var r0 := UIKit.row(hand_edit)
		UIKit.button(r0, "Undo hand edits", func() -> void:
			m.erase("manual_pose")
			m.erase("anim_frame")
			_repose(m)
			_build_pose_quick())
		UIKit.button(r0, "Mirror L↔R", func() -> void:
			var sk := _main_skeleton(m)
			if sk:
				_mirror_pose(sk)
				var all := {}
				for bb in sk.get_bone_count():
					all[bb] = true
				_remember_manual(m, all))

	# ---- poses
	_fine_section(pose_quick, "pose_presets", "Poses", _pose_preset_section.bind(m))
	if not embedded:
		_fine_section(pose_quick, "pose_animation", "Pose from an animation", _anim_section.bind(m))
	_fine_section(pose_quick, "pose_other_game", "Animations from another game", _other_game_anim_ui.bind(m))
	_fine_section(pose_quick, "pose_daz", "DAZ Studio poses", _daz_section.bind(m))
	_fine_section(pose_quick, "pose_hands", "Hands", _pose_hands_section.bind(m))
	_fine_section(pose_quick, "pose_face", "Head & face", _pose_face_section.bind(m))


func _pose_preset_section(box: Control, m: Dictionary) -> void:
	_pose_mix_controls(box, m)
	_pose_thumb_grid(box, m)
	var r := UIKit.row(box)
	var mir := CheckBox.new()
	mir.text = "Mirror"
	mir.tooltip_text = "Swap left and right"
	mir.button_pressed = pose_mirror
	mir.toggled.connect(func(b: bool) -> void:
		pose_mirror = b
		_repose(m))
	r.add_child(mir)
	var fit := CheckBox.new()
	fit.text = "Fit to body"
	fit.tooltip_text = "Push arms and legs out of the body so bulky or armored models don't clip into themselves"
	fit.button_pressed = m.get("fit", true)
	fit.toggled.connect(func(b: bool) -> void:
		m["fit"] = b
		_repose(m))
	r.add_child(fit)
	UIKit.button(r, "Reset pose", func() -> void:
		_reset_pose_state(m)
		_build_pose_quick())
	if m.get("pose_name", "") != "":
		UIKit.note(box, "Current: " + String(m.pose_name) + ("  (mirrored)" if pose_mirror else ""))


func _pose_hands_section(box: Control, m: Dictionary) -> void:
	if not m.has("finger_map"):
		m["finger_map"] = Poses.map_fingers(_main_skeleton(m))
	var fl := Poses.has_fingers(m.finger_map, "l")
	var fr := Poses.has_fingers(m.finger_map, "r")
	if not fl and not fr:
		UIKit.note(box, "This model has no finger bones, so hand shapes aren't available. (Common for low-detail or mitten-style rigs.)")
	else:
		var hand_opts := ["From pose"]
		for h in Poses.HAND_NAMES:
			hand_opts.append((h as String).capitalize())
		_live_refresh_row(box)
		var g := _grid(box, 3)
		var vside := "r" if fr else "l"
		for h in Poses.HAND_NAMES:
			var b := _tile(g, (h as String).capitalize(), func() -> void:
				m["hand_l"] = h
				m["hand_r"] = h
				_repose(m)
				_build_pose_quick(), 150)
			b.tooltip_text = (h as String).capitalize() + " (both hands)"
			b.toggle_mode = true
			b.button_pressed = m.get("hand_l", "") == h and m.get("hand_r", "") == h
			_request_live(b, _live_key("hand", h, "|%s|%s" % [m.get("hand_amt", 1.0), live_gen]), TAB_POSE, _hand_preview_job(m, h, vside))
		if fl:
			UIKit.option(box, "Left hand", hand_opts, maxi(0, Poses.HAND_NAMES.find(m.get("hand_l", "")) + 1), func(i: int) -> void:
				m["hand_l"] = "" if i == 0 else Poses.HAND_NAMES[i - 1]
				_repose(m))
		if fr:
			UIKit.option(box, "Right hand", hand_opts, maxi(0, Poses.HAND_NAMES.find(m.get("hand_r", "")) + 1), func(i: int) -> void:
				m["hand_r"] = "" if i == 0 else Poses.HAND_NAMES[i - 1]
				_repose(m))
		UIKit.slider(box, "Curl strength", 0.0, 1.3, 0.01, m.get("hand_amt", 1.0), func(v: float) -> void:
			m["hand_amt"] = v
			_repose(m))
		if not (fl and fr):
			UIKit.note(box, "Only the %s hand has finger bones." % ("left" if fl else "right"))


func _pose_face_section(box: Control, m: Dictionary) -> void:
	var r := UIKit.row(box)
	var look := CheckBox.new()
	look.text = "Look at camera"
	look.button_pressed = m.get("look_cam", false)
	look.toggled.connect(func(b: bool) -> void:
		m["look_cam"] = b
		_repose(m))
	r.add_child(look)
	UIKit.button(r, "Straighten head", func() -> void:
		m["head_add"] = Vector3.ZERO
		m["look_cam"] = false
		_repose(m)
		_build_pose_quick())
	var ha: Vector3 = m.get("head_add", Vector3.ZERO)
	UIKit.slider(box, "Turn ←→", -70, 70, 1, ha.x, func(v: float) -> void:
		var h: Vector3 = m.get("head_add", Vector3.ZERO)
		m["head_add"] = Vector3(v, h.y, h.z)
		_repose(m))
	UIKit.slider(box, "Look up/down", -40, 40, 1, -ha.y, func(v: float) -> void:
		var h: Vector3 = m.get("head_add", Vector3.ZERO)
		m["head_add"] = Vector3(h.x, -v, h.z)
		_repose(m))
	UIKit.slider(box, "Tilt", -35, 35, 1, ha.z, func(v: float) -> void:
		var h: Vector3 = m.get("head_add", Vector3.ZERO)
		m["head_add"] = Vector3(h.x, h.y, v)
		_repose(m))

	var info := _face_info(m)
	var beast_item := _beast_head_item(m)   # a Beastren lion head with its own face rig: its face is the face
	if not beast_item.is_empty() and beast_item.has("beast_face"):
		info = beast_item.beast_face
	if Face.supports_expressions(info):
		var cur: String = m.get("expr", "Neutral")
		var eg := _grid(box, 3)
		for e in Face.EXPRESSION_NAMES:
			var b := _tile(eg, e, func() -> void:
				m["expr"] = e
				m.erase("lion_game_expr")
				_apply_face(m)
				_build_pose_quick(), 150)
			b.toggle_mode = true
			b.button_pressed = e == cur
			_request_live(b, _live_key("face", e, "|%s|%s|%s" % [m.get("expr_amt", 1.0), m.get("jaw", 0.0), m.get("head_add", Vector3.ZERO)]), TAB_POSE, _face_preview_job(m, e))
		var game: Dictionary = (info.get("game", {}) as Dictionary) if not beast_item.is_empty() else {}
		if not game.is_empty():
			UIKit.note(box, "The lion's own expressions and face animations from Assassin's Creed Origins (▶ = plays on a loop):")
			var lg := _grid(box, 3)
			var cur_g := String(m.get("lion_game_expr", ""))
			var gnames := ["Off"] + (game.poses as Dictionary).keys()
			for k in (game.clips as Dictionary).keys():
				gnames.append("▶ " + String(k))
			for gn in gnames:
				var key := String(gn).trim_prefix("▶ ")
				var gb := UIKit.button(lg, gn, func() -> void:
					if key == "Off":
						m.erase("lion_game_expr")
					else:
						m["lion_game_expr"] = key
					_build_pose_quick())
				gb.toggle_mode = true
				gb.button_pressed = (key == cur_g) or (key == "Off" and cur_g == "")
		UIKit.slider(box, "Intensity", 0.0, 1.5, 0.01, m.get("expr_amt", 1.0), func(v: float) -> void:
			m["expr_amt"] = v
			_apply_face(m))
		if (info.targets as Dictionary).size() >= 3:
			UIKit.note(box, "Face controls found: %d of %d expression channels (blend shapes)." % [(info.targets as Dictionary).size(), Face.CHANNELS.size()])
		else:
			UIKit.note(box, "Expressions are driven by this model's face bones (%s) — subtler than blend shapes; use Intensity to push them." % ", ".join((info.get("bone_ch", {}) as Dictionary).keys()))
	else:
		UIKit.note(box, "No facial blend shapes found on this model, so expressions aren't available. (Typical for game models with baked faces, helmets or separate head files.)")
	if Face.supports_jaw(info):
		UIKit.slider(box, "Open mouth", 0.0, 1.0, 0.01, m.get("jaw", 0.0), func(v: float) -> void:
			m["jaw"] = v
			_apply_face(m))
	if Face.supports_eyes(info):
		var eye: Vector2 = m.get("eye", Vector2.ZERO)
		UIKit.slider(box, "Eyes ←→", -30, 30, 1, eye.x, func(v: float) -> void:
			var e2: Vector2 = m.get("eye", Vector2.ZERO)
			m["eye"] = Vector2(v, e2.y)
			_apply_face(m))
		UIKit.slider(box, "Eyes up/down", -25, 25, 1, eye.y, func(v: float) -> void:
			var e2: Vector2 = m.get("eye", Vector2.ZERO)
			m["eye"] = Vector2(e2.x, v)
			_apply_face(m))


func _pose_thumb_grid(box: Control, m) -> void:
	var cats := _pose_categories()
	var cat_names := []
	for c in cats:
		cat_names.append("%s  (%d)" % [c[0], (c[1] as Array).size()])
	pose_category = clampi(pose_category, 0, cats.size() - 1)
	UIKit.option(box, "Pose type", cat_names, pose_category, func(i: int) -> void:
		pose_category = i
		_build_pose_quick())
	if cats[pose_category][0] == "My poses":
		_my_poses_manage(box)
	var find := LineEdit.new()
	find.placeholder_text = "Find a pose in every category (name or #tag)…"
	find.text = pose_find
	find.clear_button_enabled = true
	find.text_submitted.connect(func(t: String) -> void:
		pose_find = t.strip_edges()
		_build_pose_quick())
	box.add_child(find)
	var g := _grid(box, 3)
	var cur: String = "" if m == null else String(m.get("pose_name", ""))
	var shown_poses: Array = cats[pose_category][1]
	if pose_find != "":
		shown_poses = []
		for c in cats:
			for pe2 in c[1]:
				if _tag_search_hit("pose:" + String(pe2[0]), String(c[0]) + " " + String(pe2[0]), pose_find.to_lower()):
					shown_poses.append(pe2)
		UIKit.note(box, "%d poses match \"%s\" (clear the box to browse categories)." % [shown_poses.size(), pose_find])
	if cur != "" and m != null:
		_tags_ui(box, "pose:" + cur, "Tags for " + cur.get_slice(": ", 1) if cur.contains(": ") else "Tags for " + cur)
	for pe in shown_poses:
		var pname: String = pe[0]
		var pose: Dictionary = pe[1]
		var b := Button.new()
		b.custom_minimum_size = Vector2(124, 172)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.text = pname.get_slice(": ", 1) if pname.contains(": ") else pname
		b.tooltip_text = pname
		b.clip_text = true
		b.toggle_mode = true
		b.button_pressed = pname == cur
		b.add_theme_font_size_override("font_size", 11)
		b.disabled = m == null
		if m != null:
			b.pressed.connect(func() -> void:
				_apply_pose_click(m, pose, pname)
				_build_pose_quick())
		g.add_child(b)
		_request_thumb(pose, b)


# ---- pose thumbnails (rendered offscreen on a mannequin, cached to disk) -----

const THUMB_VERSION := "v2"
const THUMB_SIZE := Vector2i(120, 160)
var thumb_rig := {}
var thumb_tex := {}          # key -> Texture2D
var thumb_waiting := {}      # key -> Array[Button]
var thumb_queue: Array = []  # [key, pose]
var thumb_busy := false


func _thumb_key(pose: Dictionary) -> String:
	return "%s_%x" % [THUMB_VERSION, var_to_str(pose).hash()]


func _thumb_dir() -> String:
	var d := _profile_path("pose_thumbs")
	DirAccess.make_dir_recursive_absolute(d)
	return d


func _request_thumb(pose: Dictionary, b: Button) -> void:
	var key := _thumb_key(pose)
	if thumb_tex.has(key):
		b.icon = thumb_tex[key]
		return
	var fp := _thumb_dir() + "/" + key + ".png"
	if FileAccess.file_exists(fp):
		var img := Image.load_from_file(fp)
		if img:
			thumb_tex[key] = ImageTexture.create_from_image(img)
			b.icon = thumb_tex[key]
			return
	if not thumb_waiting.has(key):
		thumb_waiting[key] = []
		thumb_queue.append([key, pose])
	thumb_waiting[key].append(b)
	if not thumb_busy:
		_pump_thumbs()


func _ensure_thumb_rig() -> void:
	if not thumb_rig.is_empty():
		return
	var vp := SubViewport.new()
	vp.size = THUMB_SIZE
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	var w := Node3D.new()
	vp.add_child(w)
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.16, 0.17, 0.19)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.5, 0.5, 0.55)
	e.ambient_light_energy = 0.6
	var we := WorldEnvironment.new()
	we.environment = e
	w.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 30, 0)
	sun.light_energy = 1.3
	w.add_child(sun)
	var c := Camera3D.new()
	c.fov = 30
	w.add_child(c)
	var yaw := deg_to_rad(28.0)
	c.position = Vector3(sin(yaw) * 4.3, 1.0, cos(yaw) * 4.3)
	var holder := Node3D.new()
	w.add_child(holder)
	var man := Props.build_mannequin()
	holder.add_child(man)
	var skel: Skeleton3D = man.get_node("Skeleton3D")
	thumb_rig = {"vp": vp, "cam": c, "holder": holder, "man": man, "skel": skel,
		"map": Poses.map_skeleton(skel), "fingers": Poses.map_fingers(skel), "radii": {}}


func _pump_thumbs() -> void:
	thumb_busy = true
	_ensure_thumb_rig()
	var vp: SubViewport = thumb_rig.vp
	(thumb_rig.cam as Camera3D).look_at_from_position((thumb_rig.cam as Camera3D).position, Vector3(0, 0.82, 0))
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	await get_tree().process_frame
	if (thumb_rig.radii as Dictionary).is_empty():
		thumb_rig.radii = Poses.estimate_radii(thumb_rig.skel, thumb_rig.map, thumb_rig.man)
	while not thumb_queue.is_empty():
		var item: Array = thumb_queue.pop_front()
		var key: String = item[0]
		Poses.apply(thumb_rig.skel, thumb_rig.map, item[1], thumb_rig.holder,
			{"fit": true, "radii": thumb_rig.radii, "fingers": thumb_rig.fingers})
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		if img == null or img.is_empty():
			continue
		img.convert(Image.FORMAT_RGBA8)
		img.save_png(_thumb_dir() + "/" + key + ".png")
		var tex := ImageTexture.create_from_image(img)
		thumb_tex[key] = tex
		for b in thumb_waiting.get(key, []):
			if is_instance_valid(b):
				(b as Button).icon = tex
		thumb_waiting.erase(key)
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	thumb_busy = false


# =========================================================================
# Nicknames: your own labels for model files (the files are never renamed).
# Shown as "Name (nickname)" and matched by search.
# =========================================================================

var nicknames := {}
var nick_loaded := false


func _load_nicknames() -> void:
	nick_loaded = true
	var f := FileAccess.open(_profile_path("nicknames.json"), FileAccess.READ)
	if f:
		var d = JSON.parse_string(f.get_as_text())
		if d is Dictionary:
			nicknames = d


func _nick(path: String) -> String:
	if not nick_loaded:
		_load_nicknames()
	if path == "" or path.begins_with("builtin:"):
		return ""
	return String(nicknames.get(_rel_lib(path), ""))


func _set_nick(path: String, nick: String) -> void:
	if not nick_loaded:
		_load_nicknames()
	var key := _rel_lib(path)
	nick = nick.strip_edges()
	if nick == "":
		nicknames.erase(key)
	else:
		nicknames[key] = nick
	var f := FileAccess.open(_profile_path("nicknames.json"), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(nicknames, "\t"))
	for m in models:
		if m.path == path:
			m.name = _model_label(path)
	_status("Nickname saved." if nick != "" else "Nickname removed.")


func _with_nick(base: String, path: String) -> String:
	var n := _nick(path)
	return base if n == "" else "%s (%s)" % [base, n]


func _model_label(path: String) -> String:
	return _with_nick(path.get_file().get_basename(), path)


## Animation nicknames: your own names for game clips (e.g. "ch00_005_atk_NA_normal_short1" -> "Overhead
## slash"). Kept with the file nicknames under "anim:<clip>", so a clip keeps its name in every set
## and on every character that has it.
func _anim_nick(full: String) -> String:
	if not nick_loaded:
		_load_nicknames()
	var clip := full.get_slice("/", 1) if full.contains("/") else full
	return String(nicknames.get("anim:" + clip, ""))


func _anim_nick_dialog(full: String) -> void:
	var clip := full.get_slice("/", 1) if full.contains("/") else full
	var dlg := ConfirmationDialog.new()
	dlg.title = "Nickname for animation " + clip
	var v := VBoxContainer.new()
	var l := Label.new()
	l.text = "Shown in the animation list before the game's name.\nLeave empty to remove."
	v.add_child(l)
	var e := LineEdit.new()
	e.text = _anim_nick(full)
	e.custom_minimum_size.x = 360
	e.select_all_on_focus = true
	v.add_child(e)
	dlg.add_child(v)
	add_child(dlg)
	var done := func() -> void:
		var nick := e.text.strip_edges()
		if nick == "":
			nicknames.erase("anim:" + clip)
		else:
			nicknames["anim:" + clip] = nick
		var f := FileAccess.open(_profile_path("nicknames.json"), FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(nicknames, "\t"))
		_status("Animation nickname saved." if nick != "" else "Animation nickname removed.")
		_build_pose_quick()
		dlg.queue_free()
	dlg.confirmed.connect(done)
	e.text_submitted.connect(func(_t: String) -> void:
		done.call()
		dlg.hide())
	dlg.canceled.connect(func() -> void: dlg.queue_free())
	dlg.popup_centered()
	e.grab_focus()


## Small "✎ Nickname" popup.
func _nick_dialog(path: String, after: Callable = Callable()) -> void:
	var dlg := ConfirmationDialog.new()
	dlg.title = "Nickname for " + path.get_file()
	var v := VBoxContainer.new()
	var l := Label.new()
	l.text = "Shown in brackets after the file name and searchable.\nLeave empty to remove. The file itself isn't renamed."
	v.add_child(l)
	var e := LineEdit.new()
	e.text = _nick(path)
	e.custom_minimum_size.x = 360
	e.select_all_on_focus = true
	v.add_child(e)
	dlg.add_child(v)
	add_child(dlg)
	var done := func() -> void:
		_set_nick(path, e.text)
		if after.is_valid():
			after.call()
		_build_quick_tab()
		dlg.queue_free()
	dlg.confirmed.connect(done)
	e.text_submitted.connect(func(_t: String) -> void:
		done.call()
		dlg.hide())
	dlg.canceled.connect(func() -> void: dlg.queue_free())
	dlg.popup_centered()
	e.grab_focus()


# =========================================================================
# Pose mixing: take one body region from a pose and keep the rest.
# =========================================================================

const MIX_REGIONS := {
	"Whole body": [],
	"Upper body": ["spine", "chest", "neck", "head_turn", "head_nod", "head_tilt", "chest_turn", "chest_tilt", "chest_pitch",
		"upper_arm_l", "lower_arm_l", "palm_l", "hand_l", "upper_arm_r", "lower_arm_r", "palm_r", "hand_r"],
	"Lower body": ["upper_leg_l", "lower_leg_l", "upper_leg_r", "lower_leg_r", "hips_turn", "hips_tilt", "hips_pitch", "lift"],
	"Head & neck": ["neck", "head_turn", "head_nod", "head_tilt"],
	"Torso": ["spine", "chest", "chest_turn", "chest_tilt", "chest_pitch", "hips_turn", "hips_tilt", "hips_pitch"],
	"Both arms": ["upper_arm_l", "lower_arm_l", "palm_l", "hand_l", "upper_arm_r", "lower_arm_r", "palm_r", "hand_r"],
	"Left arm": ["upper_arm_l", "lower_arm_l", "palm_l", "hand_l"],
	"Right arm": ["upper_arm_r", "lower_arm_r", "palm_r", "hand_r"],
	"Both legs": ["upper_leg_l", "lower_leg_l", "upper_leg_r", "lower_leg_r", "lift"],
	"Left leg": ["upper_leg_l", "lower_leg_l"],
	"Right leg": ["upper_leg_r", "lower_leg_r"],
	"Hands only": ["hand_l", "hand_r", "palm_l", "palm_r"],
}
const MIX_ORDER := ["Whole body", "Upper body", "Lower body", "Head & neck", "Torso", "Both arms", "Left arm", "Right arm",
	"Both legs", "Left leg", "Right leg", "Hands only"]
var mix_region := "Whole body"
var mix_swap := false


func _apply_pose_click(m: Dictionary, pose: Dictionary, pname: String) -> void:
	if mix_region == "Whole body":
		m["pose_mix"] = []
		_apply_preset_pose(m, pose, pname)
		return
	var src := pose
	if mix_swap:
		src = Poses.mirror_pose(pose)
	var cur: Dictionary = (m.get("pose_dict", {}) as Dictionary).duplicate()
	if cur.is_empty():
		cur = PoseLibrary.base()
	for k in MIX_REGIONS[mix_region]:
		if src.has(k):
			cur[k] = src[k]
		else:
			cur.erase(k)
	var mix: Array = m.get("pose_mix", [])
	var label := "%s ← %s%s" % [mix_region, pname, " (other side)" if mix_swap else ""]
	# replace an earlier pick for the same region
	mix = mix.filter(func(e) -> bool: return not String(e).begins_with(mix_region + " ←"))
	mix.append(label)
	m["pose_mix"] = mix
	var base_name: String = m.get("pose_name", "")
	if base_name == "" or base_name.contains(" + "):
		base_name = base_name.get_slice(" + ", 0) if base_name != "" else "Relaxed stand"
	_apply_preset_pose(m, cur, base_name + " + mix")
	_status("Mixed in: " + label)


func _pose_mix_controls(box: Control, m: Dictionary) -> void:
	var r := UIKit.row(box)
	UIKit.option(r, "Clicks set", MIX_ORDER, maxi(0, MIX_ORDER.find(mix_region)), func(i: int) -> void:
		mix_region = MIX_ORDER[i]
		_build_pose_quick())
	if mix_region != "Whole body":
		var sw := CheckBox.new()
		sw.text = "Other side"
		sw.tooltip_text = "Take the mirrored side (e.g. use a pose's left arm as your right arm)"
		sw.button_pressed = mix_swap
		sw.toggled.connect(func(b: bool) -> void: mix_swap = b)
		r.add_child(sw)
		UIKit.note(box, "Mixing: clicking a pose now changes only the %s and keeps everything else." % mix_region.to_lower())
	var mix: Array = m.get("pose_mix", [])
	if not mix.is_empty():
		for e in mix:
			UIKit.note(box, "• " + String(e))
		var r2 := UIKit.row(box)
		UIKit.button(r2, "Back to whole-body clicks", func() -> void:
			mix_region = "Whole body"
			_build_pose_quick())
		UIKit.button(r2, "Clear mix list", func() -> void:
			m["pose_mix"] = []
			_build_pose_quick())


# =========================================================================
# Environment tab: scenery (built-in nature stand-ins + your scenery models)
# =========================================================================

var world_quick: VBoxContainer
const GROUNDS := [["Studio", Color(0.55, 0.55, 0.56), 0.85], ["Grass", Color(0.3, 0.42, 0.2), 0.95], ["Dirt", Color(0.4, 0.31, 0.22), 0.95],
	["Sand", Color(0.76, 0.68, 0.5), 0.9], ["Snow", Color(0.9, 0.92, 0.95), 0.6], ["Stone", Color(0.42, 0.42, 0.42), 0.8],
	["Mud", Color(0.25, 0.2, 0.15), 0.35], ["Wet street", Color(0.1, 0.1, 0.11), 0.15], ["Ash", Color(0.22, 0.21, 0.21), 0.95]]


func _scenery_models() -> Array:
	var out := []
	for i in models.size():
		if models[i].get("scenery", false):
			out.append(i)
	return out


func _add_scenery(path: String) -> int:
	var i := -1
	if path.begins_with("builtin:"):
		i = _add_builtin(path)
	else:
		var before := models.size()
		_load_model_file(path)
		if models.size() > before:
			i = models.size() - 1
	if i >= 0:
		models[i]["scenery"] = true
		_bump_live()
	return i


func _scatter(i: int, count: int, radius: float) -> void:
	var src: Dictionary = models[i]
	var p0: Vector3 = (src.node as Node3D).global_position
	for k in count:
		var before := models.size()
		_duplicate_model(i)
		if models.size() > before:
			var nm: Dictionary = models[-1]
			nm["scenery"] = true
			var n: Node3D = nm.node
			var a := randf() * TAU
			var r := sqrt(randf()) * radius
			n.global_position = p0 + Vector3(cos(a) * r, 0, sin(a) * r)
			n.rotation.y = randf() * TAU
			n.scale = (src.node as Node3D).scale * randf_range(0.75, 1.25)
	_bump_live()


func _build_world_quick() -> void:
	if world_quick == null:
		return
	UIKit.clear(world_quick)
	_fine_section(world_quick, "w_shot", "Shot setup & map display", _shot_setup_section)
	_fine_section(world_quick, "w_refs", "Reference images", func(box: Control) -> void:
		_ref_images_ui(box, _build_world_quick)
		_image_planes_ui(box))
	_fine_section(world_quick, "w_games", "Game maps", func(box: Control) -> void: _game_maps_browser(box))
	_fine_section(world_quick, "w_explore", "Maps & explore", func(box: Control) -> void: _explore_section(box))
	_fine_section(world_quick, "w_add", "Add scenery", _world_add_ui)
	_fine_section(world_quick, "w_ground", "Ground", _world_ground_ui)
	_fine_section(world_quick, "w_placed", "Placed scenes (%d)" % placed_groups.size(), _placed_scenes_ui)
	_fine_section(world_quick, "w_scene", "Move, tilt & scale scenery, maps & images (%d)" % _scenery_models().size(), _scenery_list_ui)


func _world_add_ui(box: Control) -> void:
	var r := UIKit.row(box)
	var pick := Button.new()
	pick.text = "Add scenery model…"
	pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pick.tooltip_text = "Pick any model from your library (trees, ruins, rocks, buildings…) and add it as scenery"
	pick.pressed.connect(func() -> void:
		scenery_pick = true
		_show_model_picker(pick))
	r.add_child(pick)
	UIKit.note(box, "Built-in stand-ins (simple shapes for blocking in a scene):")
	var g := _grid(box, 3)
	for k in Props.NATURE:
		UIKit.button(g, k, func() -> void:
			var i := _add_scenery("builtin:nature:" + k)
			if i >= 0:
				_select_model(i)
			_build_quick_tab())
	var bg := _grid(box, 3)
	for k in Props.BLOCKS.keys():
		UIKit.button(bg, k, func() -> void:
			var i := _add_scenery("builtin:block:" + k)
			if i >= 0:
				_select_model(i)
			_build_quick_tab())


func _world_ground_ui(box: Control) -> void:
	var gg := _grid(box, 3)
	for gr in GROUNDS:
		UIKit.button(gg, gr[0], func() -> void:
			env_state.backdrop_color = gr[1]
			env_state.backdrop_rough = gr[2]
			if gr[0] != "Studio" and env_state.backdrop == 2:
				env_state.backdrop = 1
			_apply_env()
			_build_env_tab()
			_build_env_quick())
	UIKit.option(box, "Ground shape", ["Studio cyc (curved wall)", "Open ground (floor only)", "None"], env_state.backdrop, func(i: int) -> void:
		_env_set("backdrop", i)
		_build_env_quick())


## Scenery, loaded maps and image planes: pick one, then move / tilt / scale / stretch it.
func _scenery_list_ui(box: Control) -> void:
	var sc := _scenery_models()
	if sc.is_empty():
		UIKit.note(box, "Nothing yet. Load a map, add scenery or put an image in the scene; it shows up here to move, tilt and scale.")
		return
	var names := []
	for i in sc:
		names.append(("🗺 " if models[i].get("map", false) else ("🖼 " if models[i].has("image_plane") else "")) + String(models[i].name))
	var cur_i: int = sel_model if sel_model in sc else sc[-1]
	UIKit.option(box, "Selected", names, sc.find(cur_i), func(k: int) -> void:
		_select_model(sc[k])
		_build_quick_tab())
	var m: Dictionary = models[cur_i]
	_world_transform_ui(box, m)
	if m.has("image_plane"):
		_image_plane_ui(box, m)
	UIKit.header(box, "More")
	var r := UIKit.row(box)
	UIKit.button(r, "Random turn", func() -> void:
		(m.node as Node3D).rotation.y = randf() * TAU
		_bump_live())
	UIKit.button(r, "Duplicate", func() -> void:
		_duplicate_model(cur_i)
		models[-1]["scenery"] = true
		if m.has("image_plane"):
			var nm: Dictionary = models[-1]
			nm["image_plane"] = (m.image_plane as Dictionary).duplicate(true)
			_image_plane_rebuild(nm)
		_build_quick_tab())
	UIKit.button(r, "Delete", func() -> void:
		_delete_model(cur_i)
		_build_quick_tab())
	if not m.get("map", false):
		r = UIKit.row(box)
		UIKit.button(r, "Scatter 5 around it", func() -> void:
			_scatter(cur_i, 5, maxf(_model_aabb(m).size.x * 3.0, 2.0))
			_build_quick_tab())
		UIKit.button(r, "Scatter 15", func() -> void:
			_scatter(cur_i, 15, maxf(_model_aabb(m).size.x * 5.0, 4.0))
			_build_quick_tab())
	r = UIKit.row(box)
	UIKit.button(r, "Remove all scenery", func() -> void:
		var idx := _scenery_models()
		idx.reverse()
		for i in idx:
			_delete_model(i)
		_build_quick_tab())


## Position (with nudges), tilt / turn / roll, uniform size and per-axis stretch.
func _world_transform_ui(box: Control, m: Dictionary) -> void:
	var n: Node3D = m.node
	var reb := func() -> void:
		_bump_live()
		_rebuild_fine("w_scene")
	UIKit.header(box, "Move")
	var span := maxf(50.0, maxf(absf(n.position.x), maxf(absf(n.position.y), absf(n.position.z))) * 2.0)
	UIKit.slider(box, "Left / right (X)", -span, span, 0.01, n.position.x, func(v: float) -> void:
		n.position.x = v
		_bump_live())
	UIKit.slider(box, "Up / down (Y)", -span * 0.5, span * 0.5, 0.01, n.position.y, func(v: float) -> void:
		n.position.y = v
		_bump_live())
	UIKit.slider(box, "Back / forward (Z)", -span, span, 0.01, n.position.z, func(v: float) -> void:
		n.position.z = v
		_bump_live())
	var r := UIKit.row(box)
	for st in [-10.0, -1.0, -0.1, 0.1, 1.0, 10.0]:
		var d: float = st
		UIKit.button(r, ("▲ " if d > 0 else "▼ ") + String.num(absf(d)) + " m", func() -> void:
			n.position.y += d
			reb.call())
	r = UIKit.row(box)
	UIKit.button(r, "Bring here (where I'm looking)", func() -> void:
		n.global_position = Vector3(cam.target.x, n.global_position.y, cam.target.z)
		reb.call())
	if not m.get("map", false):
		UIKit.button(r, "Drop to floor", func() -> void:
			_drop_to_floor(m)
			reb.call())
	UIKit.header(box, "Turn & tilt")
	UIKit.slider(box, "Turn (Y) °", -180, 180, 0.5, n.rotation_degrees.y, func(v: float) -> void:
		n.rotation_degrees.y = v
		_bump_live())
	UIKit.slider(box, "Tilt fwd/back (X) °", -180, 180, 0.5, n.rotation_degrees.x, func(v: float) -> void:
		n.rotation_degrees.x = v
		_bump_live())
	UIKit.slider(box, "Tilt sideways (Z) °", -180, 180, 0.5, n.rotation_degrees.z, func(v: float) -> void:
		n.rotation_degrees.z = v
		_bump_live())
	r = UIKit.row(box)
	UIKit.button(r, "Tilt +90°", func() -> void:
		n.rotation_degrees.x += 90.0
		reb.call())
	UIKit.button(r, "Tilt −90°", func() -> void:
		n.rotation_degrees.x -= 90.0
		reb.call())
	UIKit.button(r, "Level it", func() -> void:
		n.rotation_degrees = Vector3(0, n.rotation_degrees.y, 0)
		reb.call())
	UIKit.header(box, "Size")
	_scale_row(box, "Size", n)
	r = UIKit.row(box)
	for f in [0.01, 0.1, 0.5, 2.0, 10.0, 100.0]:
		var k: float = f
		UIKit.button(r, "×" + String.num(k), func() -> void:
			n.scale *= k
			reb.call())
	var base := maxf(absf(n.scale.x), 0.000001)
	UIKit.slider(box, "Stretch wide (X)", 0.05, 10.0, 0.01, n.scale.x / base, func(v: float) -> void:
		n.scale.x = base * v
		_bump_live())
	UIKit.slider(box, "Stretch tall (Y)", 0.05, 10.0, 0.01, n.scale.y / base, func(v: float) -> void:
		n.scale.y = base * v
		_bump_live())
	UIKit.slider(box, "Stretch deep (Z)", 0.05, 10.0, 0.01, n.scale.z / base, func(v: float) -> void:
		n.scale.z = base * v
		_bump_live())
	UIKit.button(box, "Reset tilt, stretch & height", func() -> void:
		n.rotation_degrees = Vector3(0, n.rotation_degrees.y, 0)
		n.scale = Vector3.ONE * base
		n.position.y = 0.0
		reb.call())


var scenery_pick := false


# =========================================================================
# Background image (behind everything, follows the camera, shows in captures)
# and reference images (floating over the view, never captured).
# =========================================================================

var bg_quad: MeshInstance3D
var bg_mat: StandardMaterial3D
var bg_state := {"path": "", "show": true, "fit": 0, "bright": 1.0}
var ref_holder: Control
var refs: Array = []   # {path, panel, tex_rect, opacity, width}


func _ensure_bg() -> void:
	if bg_quad:
		return
	bg_mat = StandardMaterial3D.new()
	bg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bg_mat.disable_fog = true
	bg_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	bg_quad = MeshInstance3D.new()
	bg_quad.name = "BackgroundImage"
	bg_quad.mesh = q
	bg_quad.material_override = bg_mat
	bg_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bg_quad.visible = false
	world_root.add_child(bg_quad)


func _load_bg(path: String, adjust_backdrop := true) -> bool:
	var img := Image.load_from_file(path)
	if img == null or img.is_empty():
		_status("Couldn't open " + path.get_file())
		return false
	_ensure_bg()
	bg_mat.albedo_texture = ImageTexture.create_from_image(img)
	bg_state.path = path
	bg_state.show = true
	if adjust_backdrop:
		if env_state.backdrop == 0:
			_env_set("backdrop", 2)   # the curved wall would hide the picture
		_status("Background: " + path.get_file() + ". Switch the backdrop to 'Floor only' for shadows on a floor.")
	return true


## Keep the picture filling the view, just inside the far plane.
func _update_bg() -> void:
	if bg_quad == null:
		return
	bg_quad.visible = bg_state.show and bg_state.path != "" and not live_busy
	if not bg_quad.visible:
		return
	var tex := bg_mat.albedo_texture
	var d := minf(cam.far * 0.8, 800.0)
	var h := 2.0 * d * tan(deg_to_rad(cam.fov) * 0.5)
	var vs := Vector2(view_vp.size)
	var view_aspect := vs.x / maxf(vs.y, 1.0)
	var w := h * view_aspect
	var img_aspect := float(tex.get_width()) / maxf(float(tex.get_height()), 1.0)
	var size := Vector2(w, h)
	match int(bg_state.fit):
		0:  # cover
			size = Vector2(maxf(w, h * img_aspect), maxf(h, w / img_aspect))
		1:  # fit whole picture
			size = Vector2(minf(w, h * img_aspect), minf(h, w / img_aspect))
	bg_quad.global_transform = Transform3D(cam.global_basis.scaled(Vector3(size.x, size.y, 1.0)), cam.global_position - cam.global_basis.z * d)
	bg_mat.albedo_color = Color(bg_state.bright, bg_state.bright, bg_state.bright)


func _add_ref(path: String) -> void:
	var img := Image.load_from_file(path)
	if img == null or img.is_empty():
		_status("Couldn't open " + path.get_file())
		return
	var tex := ImageTexture.create_from_image(img)
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.1, 0.11, 0.9)
	sb.border_color = Color(0.96, 0.78, 0.45, 0.8)
	sb.set_border_width_all(1)
	sb.set_content_margin_all(3)
	p.add_theme_stylebox_override("panel", sb)
	var tr := TextureRect.new()
	tr.texture = tex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(tr)
	ref_holder.add_child(p)
	var aspect := float(img.get_width()) / maxf(float(img.get_height()), 1.0)
	var r := {"path": path, "panel": p, "rect": tr, "opacity": 1.0, "width": 260.0, "aspect": aspect, "img": img}
	p.position = Vector2(20 + 30 * refs.size(), 60 + 30 * refs.size())
	p.tooltip_text = path.get_file() + "  (drag to move, scroll to resize)"
	p.gui_input.connect(func(ev: InputEvent) -> void:
		if eyedrop_cb.is_valid() and ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_eyedrop_ref(r, ev.position)
			p.accept_event()
			return
		if ev is InputEventMouseMotion and (ev.button_mask & MOUSE_BUTTON_MASK_LEFT):
			p.position += ev.relative
		elif ev is InputEventMouseButton and ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			r.width = clampf(r.width * (1.1 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 0.9), 80, 1400)
			_layout_ref(r)
			p.accept_event())
	refs.append(r)
	_layout_ref(r)


func _layout_ref(r: Dictionary) -> void:
	var p: PanelContainer = r.panel
	p.custom_minimum_size = Vector2(r.width, r.width / r.aspect) + Vector2(6, 6)
	p.size = p.custom_minimum_size
	p.modulate.a = r.opacity


func _bg_ref_section(box: Control) -> void:
	var r := UIKit.row(box)
	UIKit.button(r, "Load background…", func() -> void:
		_open_dialog(FileDialog.FILE_MODE_OPEN_FILE, ["*.png, *.jpg, *.jpeg, *.webp, *.bmp ; Images"], func(p: String) -> void:
			_load_bg(p)
			_build_env_quick()))
	if bg_state.path != "":
		UIKit.check(r, "Show", bg_state.show, func(b: bool) -> void: bg_state.show = b)
		UIKit.note(box, String(bg_state.path).get_file() + " — appears in captures, follows the camera.")
		UIKit.option(box, "Fit", ["Fill the frame", "Show whole picture", "Stretch"], bg_state.fit, func(i: int) -> void: bg_state.fit = i)
		UIKit.slider(box, "Brightness", 0.0, 2.0, 0.01, bg_state.bright, func(v: float) -> void: bg_state.bright = v)
		UIKit.button(box, "Remove background", func() -> void:
			bg_state.path = ""
			_build_env_quick())


func _ref_images_ui(parent: Control, rebuild: Callable) -> void:
	UIKit.header(parent, "Floating over the view")
	UIKit.note(parent, "For comparison only: never included in captures. Drag to move, scroll wheel to resize. \"In scene\" turns one into a picture in the 3D scene you can move, tilt, scale and warp.")
	UIKit.button(parent, "Add reference image…", func() -> void:
		_open_dialog(FileDialog.FILE_MODE_OPEN_FILE, ["*.png, *.jpg, *.jpeg, *.webp, *.bmp ; Images"], func(p: String) -> void:
			_add_ref(p)
			rebuild.call()))
	for r2 in refs.duplicate():
		var row := UIKit.row(parent)
		var l := Label.new()
		l.text = String(r2.path).get_file()
		l.clip_text = true
		l.custom_minimum_size.x = 120
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var vis := CheckBox.new()
		vis.text = "Show"
		vis.button_pressed = (r2.panel as Control).visible
		vis.toggled.connect(func(b: bool) -> void: (r2.panel as Control).visible = b)
		row.add_child(vis)
		var ins := Button.new()
		ins.text = "In scene"
		ins.tooltip_text = "Put this image into the 3D scene as a picture you can move, tilt, scale and warp"
		ins.pressed.connect(func() -> void:
			_add_image_plane(String(r2.path), true)
			_build_quick_tab())
		row.add_child(ins)
		var x := Button.new()
		x.text = "Remove"
		x.pressed.connect(func() -> void:
			(r2.panel as Node).queue_free()
			refs.erase(r2)
			rebuild.call())
		row.add_child(x)
		UIKit.slider(parent, "  Opacity", 0.1, 1.0, 0.01, r2.opacity, func(v: float) -> void:
			r2.opacity = v
			_layout_ref(r2))


# =========================================================================
# Props: weapons, vehicles, gear. Free-standing, or held / worn by a character
# (attached to a bone so they follow the pose).
# =========================================================================

const MOUNTS := [["Right hand", "hand_r"], ["Left hand", "hand_l"], ["Back", "chest"], ["Hip", "hips"], ["Head", "head"]]
const PROP_SIZES := [["Knife", 0.3], ["Pistol", 0.25], ["Sword", 1.0], ["Rifle", 0.95], ["Heavy weapon", 1.4], ["Polearm", 2.0], ["Shield", 0.8]]
var prop_pick := false


func _prop_models() -> Array:
	var out := []
	for i in models.size():
		if models[i].get("prop", false):
			out.append(i)
	return out


func _character_models() -> Array:
	var out := []
	for i in models.size():
		if not models[i].get("prop", false) and not models[i].get("scenery", false) and not (models[i].skeletons as Array).is_empty():
			out.append(i)
	return out


func _add_prop(path: String, wearer: Dictionary = {}) -> int:
	var i := -1
	if path.begins_with("builtin:"):
		i = _add_builtin(path)
	else:
		var before := models.size()
		_load_model_file(path)
		if models.size() > before:
			i = models.size() - 1
	if i >= 0:
		var item: Dictionary = models[i]
		item["prop"] = true
		if not wearer.is_empty():
			sel_model = models.find(wearer)
		_auto_relate(i)
		i = models.find(item)
		_bump_live()
	return i


func _attach_prop(p: Dictionary, ch: Dictionary, key: String) -> bool:
	var skel := _main_skeleton(ch)
	if skel == null:
		_status(ch.name + " has no skeleton to hold props.")
		return false
	if not ch.has("pose_map"):
		ch["pose_map"] = Poses.map_skeleton(skel)
	var mp: Dictionary = ch.pose_map
	if not mp.has(key):
		_status("Couldn't find a %s bone on %s." % [key.replace("_", " "), ch.name])
		return false
	_detach_prop(p)
	var att := BoneAttachment3D.new()
	att.name = "PropMount"
	skel.add_child(att)
	att.bone_name = skel.get_bone_name(mp[key])
	var n: Node3D = p.node
	var keep_scale := n.scale
	# A prop made for this character's game goes on the game's own socket bone (Dune's
	# primary_attach_r, weapon_r…), exactly where the game holds it.
	var same_game := _library_game_of(String(p.get("path", ""))) != "" and _library_game_of(String(p.get("path", ""))) == _library_game_of(String(ch.get("path", "")))
	# Battlefront: a piece named for the left hand (Ahsoka's, Grievous's second saber) goes in the left
	if same_game and key == "hand_r" and String(p.get("path", "")).get_file().to_lower().contains("left") and _game_socket(skel, "hand_l") != "":
		key = "hand_l"
	if same_game and key in ["hand_r", "hand_l"]:
		_bg3_hand_dummies(skel)
	var sock := _game_socket(skel, key) if same_game else ""
	if sock != "":
		att.bone_name = sock
		n.get_parent().remove_child(n)
		att.add_child(n)
		n.transform = Transform3D.IDENTITY
		p["attach"] = {"to": ch, "key": key, "mount": att, "socket": sock}
		if sock.to_lower() in ["wep_root", "wep2_root"]:
			_bf2_weapon_frame(p)
		_status("%s is in %s's %s, as in the game." % [p.name, ch.name, "right hand" if key == "hand_r" else ("left hand" if key == "hand_l" else key.replace("_", " "))])
		_bump_live()
		return true
	n.get_parent().remove_child(n)
	att.add_child(n)
	# start in the palm: a little along the hand toward the fingers
	var off := Vector3.ZERO
	if key.begins_with("hand_"):
		var fm: Dictionary = ch.get("finger_map", {})
		var side := key.substr(5)
		var mid: Array = (fm.get(side, {}) as Dictionary).get("middle", [])
		if not mid.is_empty():
			var hb: int = mp[key]
			var local: Vector3 = skel.get_bone_global_rest(hb).affine_inverse() * skel.get_bone_global_rest(mid[0]).origin
			off = local * 0.6
	n.transform = Transform3D(Basis.from_scale(keep_scale), off)
	p["attach"] = {"to": ch, "key": key, "mount": att}
	_status("%s is now held/worn by %s (%s)." % [p.name, ch.name, key.replace("_", " ")])
	_bump_live()
	return true


# ---- Battlefront II weapons --------------------------------------------------------------------
# Every animation moves the rig's Wep_Root (right hand) and Wep2_Root (left hand) bones exactly where
# the game draws the weapon, in the weapon's own frame (barrel / blade along +Z). The library's weapon
# files carry an extra display turn on their mesh node, so it's undone when the weapon goes in a hand.
# Lightsaber hilts get their blade lit (the game draws blades as an effect, not as part of the hilt).

func _bf2_weapon_frame(p: Dictionary) -> void:
	var n: Node3D = p.node
	var low := String(p.get("path", "")).get_file().to_lower()
	var saber := low.contains("saber") and not low.contains("projectile")
	# Lightsaber hilts already sit in the effect frame the game uses (blade along +Y from Wep_Root: each
	# blade effect starts exactly at its hilt's emitter end), so only guns lose their display turn.
	if not saber:
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var par := (mi as Node3D).get_parent()
			var up := Transform3D.IDENTITY if par == n else _rel_xform(par as Node3D, n)
			(mi as Node3D).transform = up.affine_inverse()
	p.erase("gfx_axis")
	if saber and n.find_child("SaberBlade*", true, false) == null:
		_bf2_light_saber(p)


## The game's own blade effect for a hilt (Models\_effects\Lightsabers\FX_LightSaber_*.fx.json, or a
## mod's own blade effects in _effects\Mods\<mod>\ made by "Export Battlefront mod effects.bat").
const BF2_SABER_FX := [
	["lightsaberanakin", "FX_LightSaber_Anakin_Blue"], ["lightsaberdarthvader", "FX_LightSaber_DarthVader_Red"],
	["lightsaberdooku", "FX_LightSaber_Dooku_Red"], ["lightsabergrievous_02", "FX_LightSaber_Grievous_Green"],
	["lightsabergrievous02", "FX_LightSaber_Grievous_Green"], ["lightsabergrievous", "FX_LightSaber_Grievous_Blue"],
	["lightsaberkyloren", "FX_LightSaber_KyloRen"], ["lightsaberlukerod", "FX_LightSaber_Luke_Green"],
	["lightsaberlukehoth", "FX_LightSaber_Luke_Blue"], ["lightsaberlukeskywalker", "FX_LightSaber_Luke_Blue"],
	["lightsabermaul", "FX_LightSaber_DarthMaul_Red"], ["lightsaberobiwan", "FX_LightSaber_ObiWan_Blue"],
	["lightsaberreyyellow", "FX_LightSaber_Rey_Yellow"], ["lightsaberrey_truejedi", "FX_LightSaber_Rey_Blue"],
	["lightsaberreytruejedi", "FX_LightSaber_Rey_Blue"], ["lightsaberyoda", "FX_LightSaber_Yoda_Green"],
]


func _bf2_saber_fx_file(p: Dictionary) -> String:
	var path := String(p.get("path", ""))
	var fxd := _game_dir("star-wars-battlefront-ii").path_join("_effects")
	var stem := path.get_file().get_basename().to_lower().replace(" ", "").replace("meshp_", "").replace("_meshp", "").replace("meshp", "")
	var holder = p.get("attach", {}).get("to", {})
	var who := String(holder.get("path", "")).get_file().to_lower() if holder is Dictionary else ""
	# a mod's own blade effects (exported from the .fbmod), matched by the hand they belong to
	var mod := path.get_base_dir().get_file()
	if path.get_base_dir().get_base_dir().get_file() == "Mods":
		var md := fxd.path_join("Mods").path_join(mod)
		var side := "left" if stem.contains("left") else ("right" if stem.contains("right") else "")
		var best := ""
		# a mod that recolours a base hero's blade keeps the base effect's name (Ahsoka v1: fx_lightsaber_rey_blue)
		var base_name := ""
		for row in BF2_SABER_FX:
			if stem.replace("_", "").contains(String(row[0]).replace("_", "")):
				base_name = String(row[1]).to_lower() + ".fx.json"
				break
		for f in DirAccess.get_files_at(md):
			if base_name != "" and f.to_lower() == base_name:
				return md.path_join(f)
		for f in DirAccess.get_files_at(md):
			var lf := f.to_lower()
			if not lf.ends_with(".fx.json") or not lf.contains("lightsaber") or lf.contains("frontend") or lf.contains("_mesh"):
				continue
			if side != "" and (lf.contains("left") or lf.contains("right")) and not lf.contains(side):
				continue
			if best == "" or f < best:
				best = f
		if best != "":
			return md.path_join(best)
	for row in BF2_SABER_FX:
		if stem.replace("_", "").begins_with(String(row[0]).replace("_", "")):
			var name := String(row[1])
			# Rey carries Luke's Hoth saber with her own blade effect
			if String(row[0]) == "lightsaberlukehoth" and who.begins_with("rey"):
				name = "FX_LightSaber_Rey_Blue"
			var f := fxd.path_join("Lightsabers").path_join(name + ".fx.json")
			if FileAccess.file_exists(f):
				return f
	# a mod hilt rebuilt from a base one (its mesh name tells which), e.g. Ahsoka v1's Rey sabers
	for row in BF2_SABER_FX:
		if stem.replace("_", "").contains(String(row[0]).replace("_", "")):
			var f2 := fxd.path_join("Lightsabers").path_join(String(row[1]) + ".fx.json")
			if FileAccess.file_exists(f2):
				return f2
	return ""


func _bf2_light_saber(p: Dictionary) -> void:
	var n: Node3D = p.node
	var file := _bf2_saber_fx_file(p)
	if file == "":
		_status("No blade effect found for %s (for a mod saber, run tools\\FrostyModExport\\Export Battlefront mod effects.bat)." % p.name)
		return
	var spec = JSON.parse_string(FileAccess.get_file_as_string(file))
	if not (spec is Dictionary):
		return
	# a double-bladed hilt (Maul's) gets the same blade out of each end, as the game spawns it twice
	var box := AABB()
	var have := false
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D
		if g.mesh == null:
			continue
		var lb: AABB = _rel_xform(g, n) * g.get_aabb()
		box = lb if not have else box.merge(lb)
		have = true
	var ends := [Basis.IDENTITY]
	if have and box.size.y > 0.4 and absf(box.get_center().y) < 0.05 * box.size.y:
		ends.append(Basis(Vector3.RIGHT, PI))
	for bas in ends:
		var fx := GameFx.new()
		fx.name = "SaberBlade"
		n.add_child(fx)
		fx.transform = Transform3D(bas, Vector3.ZERO)
		fx.setup(spec, _game_dir("star-wars-battlefront-ii").path_join("_effects"), cam, func(q: String) -> Node: return _gltf_scene(q))
		fx.speed = 1.0
	if not env_state.get("glow", false):
		_env_set("glow", true)


## A clip that doesn't use the second weapon parks Wep2_Root far off (and some park Wep_Root while the
## hero fights bare-handed): the weapon is put away until the bone is back in the hand.
func _bf2_weapon_vis_tick() -> void:
	for p in models:
		var at = p.get("attach")
		if not (at is Dictionary) or not String(at.get("socket", "")).to_lower() in ["wep_root", "wep2_root"]:
			continue
		var ch = at.get("to")
		if not (ch is Dictionary) or not models.has(ch):
			continue
		var skel := _main_skeleton(ch)
		if skel == null:
			continue
		var sb := skel.find_bone(String(at.socket))
		var hb := skel.find_bone("RightHand" if String(at.socket).to_lower() == "wep_root" else "LeftHand")
		if sb < 0 or hb < 0:
			continue
		var d := skel.get_bone_global_pose(sb).origin.distance_to(skel.get_bone_global_pose(hb).origin)
		var vis := d < 0.4
		if (p.node as Node3D).visible != vis:
			(p.node as Node3D).visible = vis


## A Battlefront II hero's own weapon(s) from the library: [[file, hand key], ...].
const BF2_HERO_WEAPONS := [
	["lukeskywalker-hoth", ["Lightsaberlukehoth Meshp"]], ["lukeskywalker-rotj", ["Lightsaberlukerod Meshp"]],
	["lukeskywalker", ["Lightsaberlukeskywalker Meshp"]], ["darthvader", ["Lightsaberdarthvader Meshp"]],
	["kyloren", ["Lightsaberkyloren Meshp"]], ["obi-wan", ["Lightsaberobiwan Meshp"]], ["obiwan", ["Lightsaberobiwan Meshp"]],
	["anakin", ["Lightsaberanakin Meshp"]], ["dooku", ["Lightsaberdooku Gameplay Meshp"]], ["darthmaul", ["Lightsabermaul Meshp"]],
	["yoda", ["Lightsaberyoda Meshp"]], ["generalgrievous", ["Lightsabergrievous Meshp", "Lightsabergrievous 02"]],
	["rey", ["Lightsaberlukehoth Meshp"]],
	["hansolo", ["Dl44 Mesh3P"]], ["bobafett", ["Ee3 Mesh3P"]], ["leiaorgana", ["Defenderleia Mesh3P"]],
	["chewbacca", ["Bowcaster Mesh3P"]], ["bossk", ["Relbyk23 Mesh3P"]],
]


func _bf2_equipment_for(m: Dictionary) -> Array:
	var path := String(m.get("path", ""))
	var eq := _game_dir("star-wars-battlefront-ii").path_join("Equipment")
	var out := []
	var folder := path.get_base_dir()
	if folder.get_base_dir().get_file() == "Mods":
		# a mod hero: the weapons the same mod brought along
		var md := eq.path_join("Mods").path_join(folder.get_file())
		var files := []
		for f in DirAccess.get_files_at(md):
			var lf := f.to_lower()
			if lf.get_extension() == "glb" and not lf.contains("frontend") and not lf.contains("projectile") and not lf.contains("1p") and not lf.contains("bottom"):
				files.append(f)
		var sabers := files.filter(func(f): return String(f).to_lower().contains("saber"))
		var pick: Array = sabers if not sabers.is_empty() else files.filter(func(f): return String(f).to_lower().contains("blaster") or String(f).to_lower().contains("pistol") or String(f).to_lower().contains("rifle") or String(f).to_lower().contains("mesh3p"))
		var lefts := pick.filter(func(f): return String(f).to_lower().contains("left"))
		var rights := pick.filter(func(f): return String(f).to_lower().contains("right"))
		if not lefts.is_empty() or not rights.is_empty():
			if not rights.is_empty():
				out.append([md.path_join(rights[0]), "hand_r"])
			if not lefts.is_empty():
				out.append([md.path_join(lefts[0]), "hand_l"])
		elif not pick.is_empty():
			pick.sort()
			out.append([md.path_join(pick[0]), "hand_r"])
		return out
	var key := path.get_file().get_basename().to_lower().replace(" ", "")
	for row in BF2_HERO_WEAPONS:
		if key.begins_with(String(row[0])):
			var hands := ["hand_r", "hand_l"]
			for i in (row[1] as Array).size():
				var f := eq.path_join(String(row[1][i]) + ".glb")
				if FileAccess.file_exists(f):
					out.append([f, hands[mini(i, 1)]])
			break
	return out


## Battlefront II heroes come with their weapon in hand (lightsabers lit), riding every animation.
func _bf2_auto_equip(m: Dictionary) -> void:
	if not models.has(m) or m.get("prop", false) or m.get("bf2_equipped", false):
		return
	m["bf2_equipped"] = true
	for p in models:
		if p.has("attach") and p.attach.get("to") == m:
			return   # a saved scene already brought its props
	var skel := _main_skeleton(m)
	if skel == null or skel.find_bone("Wep_Root") < 0:
		return
	var names := []
	for it in _bf2_equipment_for(m):
		var before := models.size()
		loading_parts_guard = true
		_load_model_file(String(it[0]))
		loading_parts_guard = false
		if models.size() <= before:
			continue
		var p: Dictionary = models[models.size() - 1]
		p["prop"] = true
		p["role"] = "weapon"
		if _attach_prop(p, m, String(it[1])):
			names.append(String(it[0]).get_file().get_basename())
	if not names.is_empty():
		sel_model = models.find(m)
		_rebuild_all_tabs()
		_status("%s has %s in hand, following every animation. Scene → Props → 'Let go' or delete to remove." % [m.name, ", ".join(PackedStringArray(names))])


## The game's own attachment bone for a hand ("" when the rig has none).
const SOCKET_NAMES := {
	"hand_r": ["r_propa", "wep_root", "primary_attach_r", "weapon_r", "weapon_bone_r", "wpn_r", "r_weapon", "weapon_right", "rightweapon", "prop_r", "r_prop", "hand_attachment_base_r", "weaponsocket_r", "dummy_r_hand"],
	"hand_l": ["l_propa", "wep2_root", "primary_attach_l", "weapon_l", "weapon_bone_l", "wpn_l", "l_weapon", "weapon_left", "leftweapon", "prop_l", "l_prop", "hand_attachment_base_l", "weaponsocket_l", "shield_l", "dummy_l_hand"],
}


func _game_socket(skel: Skeleton3D, key: String) -> String:
	var lows := {}
	for b in skel.get_bone_count():
		lows[skel.get_bone_name(b).to_lower()] = skel.get_bone_name(b)
	for nm in SOCKET_NAMES.get(key, []):
		if lows.has(nm):
			return lows[nm]
	return ""


## Attach to a bone keeping the item where it was modelled relative to the character's rest pose
## (same-game parts built around the same body).
func _attach_in_place(p: Dictionary, ch: Dictionary, key: String) -> bool:
	var skel := _main_skeleton(ch)
	if skel == null:
		return false
	if not ch.has("pose_map"):
		ch["pose_map"] = Poses.map_skeleton(skel)
	var mp: Dictionary = ch.pose_map
	if not mp.has(key):
		return false
	_detach_prop(p)
	var att := BoneAttachment3D.new()
	att.name = "PropMount"
	skel.add_child(att)
	att.bone_name = skel.get_bone_name(mp[key])
	var rest_world: Transform3D = skel.global_transform * skel.get_bone_global_rest(mp[key])
	var want: Transform3D = (ch.node as Node3D).global_transform
	var n: Node3D = p.node
	var psk := _main_skeleton(p) if not (p.get("skeletons", []) as Array).is_empty() else null
	if psk != null:
		# modelled in the same space as the body: line the piece's skeleton up with the body's
		want = skel.global_transform * psk.global_transform.affine_inverse() * n.global_transform
	n.get_parent().remove_child(n)
	att.add_child(n)
	n.transform = rest_world.affine_inverse() * want
	p["attach"] = {"to": ch, "key": key, "mount": att}
	_bump_live()
	return true


## BG3 heads / hair carry their own copy of the spine → neck → head chain (same rest pose as the body).
## Instead of riding rigidly on the head bone (which tears the neck open when the neck bends), the piece
## sits exactly on the body and copies the body's pose for every bone they share, so the neck seam
## deforms with the body in every animation and pose.
func _bone_sync_attach(p: Dictionary, ch: Dictionary, need_head := true) -> bool:
	var sb := _main_skeleton(ch)
	var sh := _main_skeleton(p)
	if sb == null or sh == null or sb == sh:
		return false
	var pairs := PackedInt32Array()
	var has_head := false
	for i in sh.get_bone_count():
		var nm := sh.get_bone_name(i)
		var j := sb.find_bone(nm)
		if j < 0:
			continue
		# only bones modelled in the same place (the shared chain), never a same-named bone elsewhere
		if sh.get_bone_global_rest(i).origin.distance_to(sb.get_bone_global_rest(j).origin) > 0.01:
			continue
		pairs.append(i)
		pairs.append(j)
		if nm.to_lower().begins_with("head"):
			has_head = true
	if (need_head and not has_head) or pairs.size() < 6:
		return false
	_detach_prop(p)
	var n: Node3D = p.node
	var chn: Node3D = ch.node
	# line the piece's skeleton up with the body's skeleton, then ride along with the character node
	var off := sb.global_transform * sh.global_transform.affine_inverse()
	var g := off * n.global_transform
	n.get_parent().remove_child(n)
	chn.add_child(n)
	n.global_transform = g
	# Follow the body bone by bone in skeleton space, not by copying local rotations: a piece whose
	# skeleton has (or lacks) an in-between helper bone would otherwise drift once an animation turns
	# that bone (DD2 arm pieces: the forearm came away from the elbow). Parents are set before children.
	var order := []
	for k in range(0, pairs.size(), 2):
		order.append([pairs[k], pairs[k + 1]])
	order.sort_custom(func(a, b) -> bool: return _bone_depth(sh, a[0]) < _bone_depth(sh, b[0]))
	var corr := []   # body rest -> piece rest, so bones with different axes still line up
	for e in order:
		corr.append(sb.get_bone_global_rest(e[1]).affine_inverse() * sh.get_bone_global_rest(e[0]))
	var cb := func() -> void:
		if not is_instance_valid(sh) or not is_instance_valid(sb):
			return
		for k in order.size():
			var hi: int = order[k][0]
			var bi: int = order[k][1]
			sh.set_bone_global_pose(hi, sb.get_bone_global_pose(bi) * (corr[k] as Transform3D))
	sb.skeleton_updated.connect(cb)
	cb.call()
	p["attach"] = {"to": ch, "key": "sync", "mount": null, "sync_skel": sb, "sync_cb": cb}
	_bump_live()
	return true


func _bone_depth(sk: Skeleton3D, b: int) -> int:
	var d := 0
	var p := sk.get_bone_parent(b)
	while p >= 0:
		d += 1
		p = sk.get_bone_parent(p)
	return d


func _detach_prop(p: Dictionary) -> void:
	if not p.has("attach"):
		return
	var sync_skel = p.attach.get("sync_skel")
	if sync_skel != null and is_instance_valid(sync_skel) and (sync_skel as Skeleton3D).skeleton_updated.is_connected(p.attach.sync_cb):
		(sync_skel as Skeleton3D).skeleton_updated.disconnect(p.attach.sync_cb)
	var n: Node3D = p.node
	var xf := n.global_transform
	var att: Node = p.attach.get("mount")
	n.get_parent().remove_child(n)
	world_root.add_child(n)
	n.global_transform = xf
	if is_instance_valid(att):
		att.queue_free()
	p.erase("attach")
	_bump_live()


func _detach_props_of(ch: Dictionary) -> void:
	for p in models:
		if p.has("attach") and p.attach.to == ch:
			_detach_prop(p)


## Scale a prop so its longest side is `length` metres × (character height / 1.8).
func _size_prop(p: Dictionary, length: float) -> void:
	var n: Node3D = p.node
	var bb := _model_aabb(p)
	var longest := maxf(bb.size.x, maxf(bb.size.y, bb.size.z))
	if longest < 0.0001:
		return
	var k := 1.0
	if p.has("attach"):
		k = maxf(_model_aabb(p.attach.to).size.y, 0.3) / 1.8
	n.scale *= (length * k) / longest


## Put a character on a prop (motorcycle, horse, throne…): centred on it, at seat height.
func _seat_on(ch: Dictionary, p: Dictionary, seat := 0.62) -> void:
	var bb := _model_aabb(p)
	var n: Node3D = ch.node
	n.global_rotation.y = (p.node as Node3D).global_rotation.y
	var c := bb.get_center()
	var cb := _model_aabb(ch)
	var hip := cb.size.y * 0.5
	var skel := _main_skeleton(ch)
	if skel and ch.has("pose_map") and ch.pose_map.has("hips"):
		hip = (skel.global_transform * skel.get_bone_global_pose(ch.pose_map.hips).origin).y - n.global_position.y
	n.global_position = Vector3(c.x, bb.position.y + bb.size.y * seat - hip + cb.size.y * 0.06, c.z)
	ch["lifted"] = true
	_bump_live()


func _build_props_section() -> void:
	UIKit.header(quick_box, "Props (weapons, vehicles, gear)")
	var r := UIKit.row(quick_box)
	var pick := Button.new()
	pick.text = "Add a prop…"
	pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pick.tooltip_text = "Pick a weapon, vehicle or other item from your library"
	pick.pressed.connect(func() -> void:
		prop_pick = true
		_show_model_picker(pick))
	r.add_child(pick)
	_related_props_section()
	var props := _prop_models()
	if props.is_empty():
		UIKit.note(quick_box, "Props can stand on their own (a motorcycle) or be held / worn by a character (a sword in the right hand).")
		return
	var names := []
	for i in props:
		names.append(models[i].name + ("  ✋" if models[i].has("attach") else ""))
	var cur: int = sel_model if sel_model in props else props[-1]
	UIKit.option(quick_box, "Prop", names, props.find(cur), func(k: int) -> void:
		_select_model(props[k])
		_build_quick_tab())
	var p: Dictionary = models[cur]
	var n: Node3D = p.node
	var chars := _character_models()
	if p.has("attach"):
		if String(p.attach.key) == "sync":
			UIKit.note(quick_box, "Joined to %s's neck: it bends with the body in every pose and animation." % p.attach.to.name)
		else:
			UIKit.note(quick_box, "Held by %s on the %s. It follows every pose." % [p.attach.to.name, String(p.attach.key).replace("_", " ")])
		UIKit.button(quick_box, "Let go (stand it in the scene)", func() -> void:
			_detach_prop(p)
			_build_quick_tab())
		UIKit.note(quick_box, "Adjust in the hand:")
		UIKit.slider(quick_box, "Slide ↕", -0.5, 0.5, 0.005, n.position.y, func(v: float) -> void: n.position.y = v)
		UIKit.slider(quick_box, "Slide ↔", -0.5, 0.5, 0.005, n.position.x, func(v: float) -> void: n.position.x = v)
		UIKit.slider(quick_box, "Slide ⇄", -0.5, 0.5, 0.005, n.position.z, func(v: float) -> void: n.position.z = v)
		var e := n.rotation_degrees
		UIKit.slider(quick_box, "Rotate X°", -180, 180, 1, e.x, func(v: float) -> void: n.rotation_degrees.x = v)
		UIKit.slider(quick_box, "Rotate Y°", -180, 180, 1, e.y, func(v: float) -> void: n.rotation_degrees.y = v)
		UIKit.slider(quick_box, "Rotate Z°", -180, 180, 1, e.z, func(v: float) -> void: n.rotation_degrees.z = v)
		r = UIKit.row(quick_box)
		UIKit.button(r, "Flip 180°", func() -> void: n.rotate_object_local(Vector3.UP, PI))
		UIKit.button(r, "Point up/down", func() -> void: n.rotate_object_local(Vector3.RIGHT, PI))
		UIKit.button(r, "Grip hand", func() -> void:
			var side := String(p.attach.key).substr(5)
			if String(p.attach.key).begins_with("hand_"):
				p.attach.to["hand_" + side] = "grip"
				_repose(p.attach.to))
	else:
		r = UIKit.row(quick_box)
		UIKit.button(r, "⟲ 45°", func() -> void: n.rotation_degrees.y += 45)
		UIKit.button(r, "Tilt 90°", func() -> void: _tilt_model(p, 90.0, false))
		UIKit.button(r, "Roll 90°", func() -> void: _tilt_model(p, 90.0, true))
		UIKit.button(r, "Drop to floor", func() -> void: _drop_to_floor(p))
		if not chars.is_empty():
			var cn := []
			for i in chars:
				cn.append(models[i].name)
			var mn := []
			for mt in MOUNTS:
				mn.append(mt[0])
			var who := [0]
			var where := [0]
			r = UIKit.row(quick_box)
			UIKit.option(r, "", cn, 0, func(k: int) -> void: who[0] = k)
			UIKit.option(r, "", mn, 0, func(k: int) -> void: where[0] = k)
			UIKit.button(quick_box, "Give to character", func() -> void:
				var ch: Dictionary = models[chars[who[0]]]
				if _attach_prop(p, ch, MOUNTS[where[0]][1]):
					var sz: float = 1.0 if MOUNTS[where[0]][1] != "chest" else 1.1
					var bb := _model_aabb(p)
					if maxf(bb.size.x, maxf(bb.size.y, bb.size.z)) > maxf(_model_aabb(ch).size.y, 0.3) * 1.5:
						_size_prop(p, sz)
				_build_quick_tab())
			var role := String(p.get("role", ""))
			r = UIKit.row(quick_box)
			UIKit.button(r, "Ride / sit (auto pose)" if role in ["vehicle", "mount", "seat"] else "Seat character on it", func() -> void:
				_ride(models[chars[who[0]]], p)
				_build_quick_tab())
			UIKit.button(r, "Get off", func() -> void:
				_get_off(models[chars[who[0]]], p)
				_build_quick_tab())
			UIKit.note(quick_box, "Tip: pose the rider first (Pose → Seated & riding), then seat them. Fine-tune with Raise / lower on the character.")
	UIKit.note(quick_box, "Size like:")
	var g := _grid(quick_box, 4)
	for ps in PROP_SIZES:
		UIKit.button(g, ps[0], func() -> void: _size_prop(p, ps[1]))
	_height_slider(quick_box, p, false)
	r = UIKit.row(quick_box)
	UIKit.button(r, "Duplicate", func() -> void:
		_duplicate_model(cur)
		models[-1]["prop"] = true
		_build_quick_tab())
	UIKit.button(r, "Delete prop", func() -> void:
		_detach_prop(p)
		_delete_model(models.find(p))
		_build_quick_tab())


# =========================================================================
# Poses from animations: scrub to a frame, then use it (whole body or one
# region via "Clicks set"), or save it to My poses for any character.
# =========================================================================

var my_poses: Array = []      # [[name, dict], ...]
var my_poses_loaded := false


func _load_my_poses() -> void:
	my_poses_loaded = true
	var f := FileAccess.open(_profile_path("my_poses.txt"), FileAccess.READ)
	if f:
		var v = str_to_var(f.get_as_text())
		if v is Array:
			my_poses = v


func _save_my_poses() -> void:
	var f := FileAccess.open(_profile_path("my_poses.txt"), FileAccess.WRITE)
	if f:
		f.store_string(var_to_str(my_poses))


func _pose_categories() -> Array:
	if not my_poses_loaded:
		_load_my_poses()
	var cats := PoseLibrary.categories()
	if not my_poses.is_empty():
		cats.insert(0, ["My poses", my_poses])
	return cats


func _frame_as_pose(m: Dictionary) -> Dictionary:
	var skel := _main_skeleton(m)
	if not m.has("pose_map"):
		m["pose_map"] = Poses.map_skeleton(skel)
	if not m.has("finger_map"):
		m["finger_map"] = Poses.map_fingers(skel)
	return Poses.extract(skel, m.pose_map, m.node, m.finger_map)


func _ask_name(title: String, default_text: String, cb: Callable) -> void:
	var dlg := ConfirmationDialog.new()
	dlg.title = title
	var e := LineEdit.new()
	e.text = default_text
	e.custom_minimum_size.x = 340
	e.select_all_on_focus = true
	dlg.add_child(e)
	add_child(dlg)
	var ok := func() -> void:
		if e.text.strip_edges() != "":
			cb.call(e.text.strip_edges())
		dlg.queue_free()
	dlg.confirmed.connect(ok)
	e.text_submitted.connect(func(_t: String) -> void:
		ok.call()
		dlg.hide())
	dlg.canceled.connect(func() -> void: dlg.queue_free())
	dlg.popup_centered()
	e.grab_focus()


func _is_fortnite_pose_model(m: Dictionary) -> bool:
	return m.get("game", "") == "fortnite" or _library_game_of(String(m.get("path", ""))) == "fortnite"


var fortnite_animation_files: Array = []
var fortnite_animation_dir := ""
var fortnite_animation_query := ""


func _fortnite_animation_files() -> Array:
	var game_dir := _game_dir("fortnite")
	if game_dir != fortnite_animation_dir:
		fortnite_animation_dir = game_dir
		var files := []
		for folder in ["Emotes", "Animations", "_animations"]:
			_scan_dir_into(game_dir.path_join(folder), 0, files)
		fortnite_animation_files = files.filter(func(path: String) -> bool: return path.get_extension().to_lower() in ["glb", "gltf", "fbx"])
		fortnite_animation_files.sort_custom(func(a: String, b: String) -> bool: return a.get_file().naturalnocasecmp_to(b.get_file()) < 0)
	return fortnite_animation_files


func _animation_arrows(box: Control, count: Callable, current: Callable, choose: Callable) -> void:
	var step := func(direction: int) -> void:
		var size: int = count.call()
		if size == 0:
			return
		var index: int = current.call()
		if index < 0:
			index = -1 if direction > 0 else 0
		choose.call(posmod(index + direction, size))
	var row := UIKit.row(box)
	UIKit.button(row, "◀ Prev animation", func() -> void: step.call(-1))
	UIKit.button(row, "Next animation ▶", func() -> void: step.call(1))


func _fortnite_animation_picker(box: Control, m: Dictionary) -> void:
	var files := _fortnite_animation_files()
	if files.is_empty():
		UIKit.note(box, "No Fortnite emotes or animations were found in the library.")
		return
	var search := LineEdit.new()
	search.placeholder_text = "Search emotes and animations"
	search.clear_button_enabled = true
	search.text = fortnite_animation_query
	box.add_child(search)
	var list := ItemList.new()
	list.custom_minimum_size.y = 200
	list.allow_reselect = true
	box.add_child(list)
	var message := Label.new()
	var filter := func(query: String) -> void:
		fortnite_animation_query = query
		list.clear()
		var term := query.strip_edges().to_lower()
		for path: String in files:
			var title := path.get_file().get_basename()
			if term != "" and not title.to_lower().contains(term):
				continue
			var i := list.add_item(title)
			list.set_item_metadata(i, path)
			list.set_item_tooltip(i, _rel_lib(path))
			if path == m.get("fortnite_animation_path", ""):
				list.select(i)
				list.ensure_current_is_visible()
		message.text = "No matching animations." if list.item_count == 0 else ""
		message.visible = list.item_count == 0
	var choose := func(index: int) -> void:
		var path := String(list.get_item_metadata(index))
		var clip := _load_anims_into(m, path, true)
		if clip == "":
			message.text = "This animation could not be applied to the selected rig."
			message.visible = true
			return
		m["fortnite_animation_path"] = path
		_start_pose_animation(m, clip)
		fine_open["pose_animation"] = true
		_build_pose_quick.call_deferred()
	list.item_selected.connect(choose)
	var selected := func() -> int:
		var indexes := list.get_selected_items()
		return indexes[0] if not indexes.is_empty() else -1
	_animation_arrows(box, func() -> int: return list.item_count, selected, func(i: int) -> void:
		list.select(i)
		choose.call(i))
	box.add_child(message)
	search.text_changed.connect(filter)
	search.text_submitted.connect(func(_query: String) -> void:
		if list.item_count == 1:
			choose.call(0))
	filter.call(search.text)


func _start_pose_animation(m: Dictionary, clip: String) -> void:
	var ap: AnimationPlayer = m.anim
	m.anim_name = clip
	m.anim_time = 0.0
	if ap.has_animation(clip):
		ap.get_animation(clip).loop_mode = Animation.LOOP_LINEAR if tokon_loop else Animation.LOOP_NONE
	ap.speed_scale = anim_speed
	if not ap.has_meta("post_hooked"):
		ap.set_meta("post_hooked", true)
		ap.mixer_applied.connect(_anim_post.bind(m))
	ap.play(clip)
	ap.seek(0.0, true)
	if not anim_autoplay:
		ap.pause()


## After the animation player sets the bones each frame: optional stay-in-place, and never let the
## feet sink through the floor (falls, ladders, dodges and stairs moves in DD2 drop the hips far below
## where the character stands -- they were made for slopes and ledges the studio doesn't have).
var anim_keep_grounded := true


func _anim_post(m: Dictionary) -> void:
	if not models.has(m):
		return
	var skel := _main_skeleton(m)
	if skel == null:
		return
	_anim_in_place(m, skel)
	if anim_keep_grounded:
		_anim_feet_above_floor(m, skel)


func _anim_feet_above_floor(m: Dictionary, skel: Skeleton3D) -> void:
	if not m.has("foot_bones"):
		var fb := []
		var rest_low := INF
		for b in skel.get_bone_count():
			var nm := skel.get_bone_name(b).to_lower()
			if nm.contains("foot") or nm.contains("toe") or nm.contains("ankle"):
				fb.append(b)
				rest_low = minf(rest_low, skel.get_bone_global_rest(b).origin.y)
		m["foot_bones"] = fb
		m["foot_rest_low"] = rest_low
	var fb: Array = m.foot_bones
	if fb.is_empty():
		return
	var low := INF
	for b in fb:
		low = minf(low, skel.get_bone_global_pose(b).origin.y)
	var lift: float = float(m.foot_rest_low) - low
	if lift <= 0.005:
		return
	var hb := _in_place_bone(m, skel)
	if hb < 0:
		return
	var par := skel.get_bone_parent(hb)
	var par_b := skel.get_bone_global_pose(par).basis if par >= 0 else Basis()
	skel.set_bone_pose_position(hb, skel.get_bone_pose_position(hb) + par_b.inverse() * Vector3(0, lift, 0))


func _fortnite_animation_scene(path: String) -> Node:
	if path.get_extension().to_lower() == "fbx":
		return _gltf_scene(path)
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	# Import just the rig and motion. The clip's preview character can have large textures.
	const DISCARD_MESHES_AND_MATERIALS := 32
	if doc.append_from_file(path, state, DISCARD_MESHES_AND_MATERIALS) != OK:
		return null
	return doc.generate_scene(state)


func _retarget_fortnite_track(anim: Animation, track: int, source: Transform3D, target: Transform3D) -> void:
	match anim.track_get_type(track):
		Animation.TYPE_ROTATION_3D:
			var basis := target.basis.get_rotation_quaternion() * source.basis.get_rotation_quaternion().inverse()
			for i in anim.track_get_key_count(track):
				anim.track_set_key_value(track, i, (basis * (anim.track_get_key_value(track, i) as Quaternion)).normalized())
		Animation.TYPE_POSITION_3D:
			var offset := target.origin - source.origin
			for i in anim.track_get_key_count(track):
				anim.track_set_key_value(track, i, offset + (anim.track_get_key_value(track, i) as Vector3))
		Animation.TYPE_SCALE_3D:
			var scale := source.basis.get_scale()
			if is_zero_approx(scale.x) or is_zero_approx(scale.y) or is_zero_approx(scale.z):
				return
			var ratio := target.basis.get_scale() / scale
			for i in anim.track_get_key_count(track):
				anim.track_set_key_value(track, i, ratio * (anim.track_get_key_value(track, i) as Vector3))


## Copy animations from another file onto this model's skeleton (bones matched by name).
func _load_anims_into(m: Dictionary, path: String, fortnite_clip := false) -> String:
	var skel := _main_skeleton(m)
	if skel == null:
		_status("Select a model with a skeleton to apply an animation.")
		return ""
	var src := _fortnite_animation_scene(path) if fortnite_clip else _gltf_scene(path)
	if src == null:
		_status("Couldn't read animations from " + path.get_file())
		return ""
	var source_skel := _main_skeleton({"skeletons": src.find_children("*", "Skeleton3D", true, false)}) if fortnite_clip else null
	if fortnite_clip:
		var matched := 0
		if source_skel:
			for i in source_skel.get_bone_count():
				matched += int(skel.find_bone(source_skel.get_bone_name(i)) >= 0)
		if not source_skel or matched < mini(12, mini(skel.get_bone_count(), source_skel.get_bone_count())):
			src.queue_free()
			_status("The rigs in %s and %s are incompatible." % [path.get_file(), String(m.name)])
			return ""
	var ap: AnimationPlayer = m.anim
	if ap == null:
		ap = AnimationPlayer.new()
		ap.name = "StudioAnimations"
		(m.node as Node).add_child(ap)
		m.anim = ap
	var root := ap.get_node(ap.root_node)
	var to_skel := root.get_path_to(skel)
	var lib := AnimationLibrary.new()
	var first := ""
	for sp in src.find_children("*", "AnimationPlayer", true, false):
		var sap := sp as AnimationPlayer
		var source_root := sap.get_node_or_null(sap.root_node)
		for an in sap.get_animation_list():
			var a: Animation = sap.get_animation(an).duplicate(true)
			var kept := 0
			for t in range(a.get_track_count() - 1, -1, -1):
				var track_path := a.track_get_path(t)
				var bone := track_path.get_concatenated_subnames()
				var target_bone := skel.find_bone(bone) if bone != "" else -1
				if target_bone < 0:
					a.remove_track(t)
					continue
				if fortnite_clip:
					var track_node := NodePath(String(track_path.get_concatenated_names()))
					var from_skel := source_root.get_node_or_null(track_node) as Skeleton3D if source_root else null
					var source_bone := from_skel.find_bone(bone) if from_skel else -1
					if from_skel != source_skel or source_bone < 0:
						a.remove_track(t)
						continue
					_retarget_fortnite_track(a, t, from_skel.get_bone_rest(source_bone), skel.get_bone_rest(target_bone))
				a.track_set_path(t, NodePath(str(to_skel) + ":" + bone))
				kept += 1
			if kept > 0:
				var clip := String(an).get_file().validate_node_name()
				if not lib.has_animation(clip):
					lib.add_animation(clip, a)
					if first == "":
						first = clip
	src.queue_free()
	if first == "":
		_status("No animations in %s matched this skeleton's bone names." % path.get_file())
		return ""
	var base := "Fortnite" if fortnite_clip and path.to_lower().contains("fortnite") else path.get_file().get_basename().trim_prefix("as_").validate_node_name()
	for ch in [",", "[", "]", ":", "/"]:   # not allowed in animation library names (DD2 sets have commas)
		base = base.replace(ch, "")
	var lname := base
	var one_at_a_time := fortnite_clip and base == "Fortnite"   # a Fortnite clip replaces the previous one; sets add up
	if one_at_a_time:
		var previous := String(m.get("fortnite_animation_library", ""))
		if previous != "" and ap.has_animation_library(previous):
			ap.stop()
			ap.remove_animation_library(previous)
			lname = previous
	var k := 2
	while ap.has_animation_library(lname):
		lname = base + str(k)
		k += 1
	ap.add_animation_library(lname, lib)
	if one_at_a_time:
		m["fortnite_animation_library"] = lname
		skel.reset_bone_poses()
	_status("Added %d animation(s) from %s." % [lib.get_animation_list().size(), path.get_file()])
	return lname + "/" + first


const ANIM_CATEGORY_ORDER := ["Idle", "Movement", "Attacks & abilities", "Emotes", "Hit & death", "Intro & recall", "Other"]


static func _anim_category(clip: String) -> String:
	var l := clip.to_lower()
	for w in ["death", "die", "dead", "hit", "stun", "fear", "knock", "invuln", "flinch", "react", "hurt", "cc_", "root", "mesmer", "taunted"]:
		if l.contains(w):
			return "Hit & death"
	for w in ["emote", "dance", "taunt", "laugh", "clap", "wave", "lobby", "victory", "defeat", "celebrat", "joke"]:
		if l.contains(w):
			return "Emotes"
	for w in ["intro", "recall", "spawn", "outro", "select", "summon_in"]:
		if l.contains(w):
			return "Intro & recall"
	for w in ["idle", "eyeblink", "stand", "breath"]:
		if l.contains(w):
			return "Idle"
	for w in ["run", "walk", "jump", "turn", "sprint", "move", "dash", "strafe", "land", "fall", "fly", "swim"]:
		if l.contains(w):
			return "Movement"
	for w in ["fire", "offhand", "ability", "attack", "skill", "ult", "aim", "cast", "shoot", "slash", "melee", "combo", "strike", "throw", "block", "summon", "spell"]:
		if l.contains(w):
			return "Attacks & abilities"
	return "Other"


## [full animation name, label shown, category] for every animation the model has. When a skin's
## override set has a clip of the same name as the base set, only the override is listed.
func _anim_entries(m: Dictionary) -> Array:
	var ap = m.get("anim")
	if not (ap is AnimationPlayer):
		return []
	var by_clip := {}
	var order := []
	for full in (ap as AnimationPlayer).get_animation_list():
		var lib := String(full).get_slice("/", 0) if String(full).contains("/") else ""
		var clip := String(full).get_slice("/", 1) if String(full).contains("/") else String(full)
		if clip == "_null" or clip.begins_with("vxg_"):
			continue
		var override := lib.contains("override") or lib.contains("skin")
		var key := clip
		if by_clip.has(clip):
			var prev: Array = by_clip[clip]
			if override:
				prev[0] = full   # the skin's version replaces the base one
				continue
			if prev[3] != lib:
				key = clip + " (" + lib.get_slice("_", lib.get_slice_count("_") - 1) + ")"
		var e := [full, key.replace("_", " "), _anim_category(clip), lib]
		by_clip[key] = e
		order.append(e)
	var out := []
	for e in order:
		out.append([e[0], e[1], e[2]])
	out.sort_custom(func(a: Array, b: Array) -> bool:
		var ca := ANIM_CATEGORY_ORDER.find(a[2])
		var cb := ANIM_CATEGORY_ORDER.find(b[2])
		if ca != cb:
			return ca < cb
		return String(a[1]).naturalnocasecmp_to(b[1]) < 0)
	return out


## SMITE: the sets that belong to this god model are loaded on their own (the base set, plus the
## skin's own and override sets), so the moves are just there - no set to pick.
## Marvel's Avengers (library from tools\\Avengers): the hero's own "hero viewer" set plus the standing idles
const AV_HERO_SETS := {"ironman": "heroviewergym_ironman", "captain_america": "heroviewergym_captainamerica",
	"hulk": "heroviewergym_hulk", "kamala_khan": "heroviewergym_msmarvel", "thor": "heroviewergym_thor",
	"black_widow": "heroviewergym_blackwidow", "hawkeye": "heroviewergym_hawkeye", "kate_bishop": "hc_npc_kate",
	"black_panther": "black_panther-animhosts", "winter_soldier": "winter_soldier-animhosts", "jane_foster": "jane_foster-animhosts"}


static func _av_hero_token(path: String) -> String:
	var low := path.replace("\\", "/").to_lower()
	var i := low.find("charactermesh__")
	if i < 0:
		return ""
	var rest := low.substr(i + "charactermesh__".length())
	return rest.get_slice("__", 0)


func _auto_anim_sets(m: Dictionary) -> Array:
	var sets := _anim_set_files(m)
	var av_token := _av_hero_token(String(m.get("path", "")))
	if String(m.get("path", "")).to_lower().contains("charactermesh__"):
		var pick := []
		var want: String = AV_HERO_SETS.get(av_token, "")
		for f in sets:
			var n := String(f).get_file().get_basename().to_lower()
			if (want != "" and n.contains(want)) or n == "animhost_fullbody_standing_generic_idle_01" or n == "animhost_fullbody_standing_idle_01":
				pick.append(f)
		return pick
	for f in sets:
		if String(f).get_file().begins_with("DD2 - Common moves"):
			return [f]   # Dragon's Dogma 2: the everyday set loads by itself; the rest are under "More sets"
	var model := String(m.get("path", "")).get_file().get_basename().to_lower()
	var rx := RegEx.create_from_string("skin(\\d+)")
	var vx := RegEx.create_from_string("_v(\\d+)")
	var ms := rx.search(model)
	var mv := vx.search(model)
	var base := []
	var own := []
	for f in sets:
		var n := String(f).get_file().get_basename().to_lower().trim_prefix("as_")
		if not n.begins_with("god_"):
			continue   # lobby / victory scenes, projectiles, effects: under "More animation sets"
		var fs := rx.search(n)
		if fs != null and (ms == null or fs.get_string(1) != ms.get_string(1)):
			continue
		var fv := vx.search(n)
		if fv != null and mv != null and fv.get_string(1) != mv.get_string(1) and fs == null:
			continue
		var skip := false
		for w in ["persona", "vxg", "stage", "spawn"]:
			if n.contains(w) and not model.contains(w):
				skip = true
		if model.contains("dark") and n.contains("light") and not n.contains("dark"):
			skip = true
		if model.contains("light") and n.contains("dark") and not n.contains("light"):
			skip = true
		if skip:
			continue
		if fs != null:
			own.append(f)
		else:
			base.append(f)
	return base + own


var more_sets_query := ""


## Any other animation set next to the model (_anims folder) - for games with hundreds of sets (Marvel's Avengers)
func _more_anim_sets_ui(box: Control, m: Dictionary) -> void:
	var sets := _anim_set_files(m)
	var loaded: Array = m.get("anim_sets_loaded", [])
	if sets.size() <= loaded.size():
		return
	var names := []
	var files := []
	var q := more_sets_query.to_lower()
	for f in sets:
		if loaded.has(f):
			continue
		var n := String(f).get_file().get_basename()
		if q != "" and not n.to_lower().contains(q):
			continue
		names.append(n.replace("_", " "))
		files.append(f)
	var r := UIKit.row(box)
	var find := LineEdit.new()
	find.placeholder_text = "Find a set (e.g. idle, thor, react)"
	find.text = more_sets_query
	find.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	find.text_submitted.connect(func(t: String) -> void:
		more_sets_query = t.strip_edges()
		_build_pose_quick())
	r.add_child(find)
	if names.is_empty():
		UIKit.note(box, "No other animation sets match.")
		return
	var items := ["— load another animation set (%d) —" % names.size()]
	items.append_array(names)
	UIKit.option(box, "More sets", items, 0, func(i: int) -> void:
		if i == 0:
			return
		var f: String = files[i - 1]
		var clip := _load_anims_into(m, f, true)
		if clip != "":
			loaded.append(f)
			m["anim_sets_loaded"] = loaded
			_start_pose_animation(m, clip)
		_build_pose_quick())


func _auto_load_anim_sets(m: Dictionary) -> void:
	if m.get("anim_sets_auto", false):
		return
	m["anim_sets_auto"] = true
	var loaded: Array = m.get("anim_sets_loaded", [])
	var n := 0
	for f in _auto_anim_sets(m):
		if loaded.has(f):
			continue
		if _load_anims_into(m, String(f), true) != "":
			loaded.append(f)
			n += 1
	m["anim_sets_loaded"] = loaded
	if n > 0:
		m.erase("prop_grip")   # re-read weapon grip / ponytail from the full set
		_status("%s: %d animations ready (Pose → Game animations)." % [m.name, _anim_entries(m).size()])


func _anim_section(box: Control, m: Dictionary) -> void:
	var ap: AnimationPlayer = m.anim
	var entries := _anim_entries(m)
	if entries.is_empty():
		if not _is_fortnite_pose_model(m):
			UIKit.note(box, "This model has no animations. You can load an animation file that uses the same skeleton.")
	else:
		# categories (Idle, Movement, Attacks & abilities, Emotes…), like the other games' lists
		var cats := []
		for e in entries:
			if not cats.has(e[2]):
				cats.append(e[2])
		cats.sort_custom(func(a: String, b: String) -> bool: return ANIM_CATEGORY_ORDER.find(a) < ANIM_CATEGORY_ORDER.find(b))
		var cat: String = m.get("anim_cat", "")
		if cat != "" and not cats.has(cat):
			cat = ""
		if cat == "" and m.anim_name != "":
			for e in entries:
				if e[0] == m.anim_name:
					cat = e[2]
		if cats.size() > 1:
			var cat_items := ["All (%d)" % entries.size()]
			for c in cats:
				var n := 0
				for e in entries:
					n += int(e[2] == c)
				cat_items.append("%s (%d)" % [c, n])
			UIKit.option(box, "Category", cat_items, cats.find(cat) + 1, func(i: int) -> void:
				m["anim_cat"] = "" if i == 0 else String(cats[i - 1])
				_build_pose_quick())
		var names := PackedStringArray()
		var items := ["— choose an animation —"]
		for e in entries:
			if cat == "" or e[2] == cat:
				names.append(e[0])
				var an := _anim_nick(String(e[0]))
				items.append(e[1] if an == "" else "%s  (%s)" % [an, e[1]])
		var choose := func(i: int) -> void:
			if i == 0:
				ap.stop()
				m.anim_name = ""
				_repose(m)
			else:
				_start_pose_animation(m, names[i - 1])
			_build_pose_quick()
		UIKit.option(box, "Animation", items, names.find(m.anim_name) + 1, choose)
		var gr := UIKit.row(box)
		var ipc := UIKit.check(gr, "Stay in place", anim_in_place, func(b2: bool) -> void:
			anim_in_place = b2
			if ap.current_animation != "":
				ap.seek(ap.current_animation_position, true))
		ipc.tooltip_text = "Cancel the move's travel across the stage so the character stays where you put it"
		var fg := UIKit.check(gr, "Feet above ground", anim_keep_grounded, func(b2: bool) -> void:
			anim_keep_grounded = b2
			if ap.current_animation != "":
				ap.seek(ap.current_animation_position, true))
		fg.tooltip_text = "Lift the character whenever a move would push the feet through the floor (falls, ladders, ledges)"
		if m.anim_name != "":
			var nr := UIKit.row(box)
			UIKit.button(nr, "✎ Nickname this animation", func() -> void:
				_anim_nick_dialog(String(m.anim_name)))
		if names.size() > 1:
			_animation_arrows(box, func() -> int: return names.size(),
				func() -> int: return names.find(m.anim_name), func(i: int) -> void: choose.call(i + 1))
		if m.anim_name != "" and ap.has_animation(m.anim_name):
			var length := ap.get_animation(m.anim_name).length
			var scrub := func(t: float) -> void:
				m.anim_time = clampf(t, 0.0, length)
				if ap.current_animation != m.anim_name:
					ap.play(m.anim_name)
				ap.seek(m.anim_time, true)
				ap.pause()
			var current_time := func() -> float:
				return ap.current_animation_position if ap.is_playing() else float(m.anim_time)
			var slider := UIKit.slider(box, "Time (s)", 0, length, 0.01, current_time.call(), scrub)
			var timer := Timer.new()
			timer.wait_time = 0.05
			slider.add_child(timer)
			timer.timeout.connect(func() -> void:
				if slider.is_visible_in_tree() and is_instance_valid(ap) and ap.is_playing():
					m.anim_time = ap.current_animation_position
					UIKit.set_slider(slider, m.anim_time))
			timer.start()
			var r := UIKit.row(box)
			UIKit.button(r, "◀◀", func() -> void:
				scrub.call(current_time.call() - 0.25)
				_build_pose_quick())
			UIKit.button(r, "◀ frame", func() -> void:
				scrub.call(current_time.call() - 1.0 / 30.0)
				_build_pose_quick())
			UIKit.button(r, "frame ▶", func() -> void:
				scrub.call(current_time.call() + 1.0 / 30.0)
				_build_pose_quick())
			UIKit.button(r, "▶▶", func() -> void:
				scrub.call(current_time.call() + 0.25)
				_build_pose_quick())
			r = UIKit.row(box)
			UIKit.button(r, "Play", func() -> void:
				ap.play(m.anim_name)
				ap.seek(m.anim_time, true))
			UIKit.button(r, "Pause here", func() -> void:
				m.anim_time = current_time.call()
				ap.pause()
				_build_pose_quick())
			UIKit.check(r, "Auto-play", anim_autoplay, func(b: bool) -> void: anim_autoplay = b)
			UIKit.slider(box, "Play speed", 0.05, 2.0, 0.05, anim_speed, func(v: float) -> void:
				anim_speed = v
				ap.speed_scale = v)
			UIKit.check(r, "Loop", tokon_loop, func(b: bool) -> void:
				tokon_loop = b
				if ap.has_animation(m.anim_name):
					ap.get_animation(m.anim_name).loop_mode = Animation.LOOP_LINEAR if b else Animation.LOOP_NONE
					if b and not ap.is_playing():
						ap.play(m.anim_name))
			UIKit.note(box, "The model shows the exact frame now. Use it to make it an editable pose — with 'Clicks set' on e.g. Right arm, only that arm is taken from the frame.")
			r = UIKit.row(box)
			UIKit.button(r, "Use this frame", func() -> void:
				m.anim_time = current_time.call()
				ap.pause()
				var d := _frame_as_pose(m)
				var label := "%s @ %.2fs" % [String(m.anim_name).get_file(), m.anim_time]
				ap.stop()
				m.anim_name = ""
				_apply_pose_click(m, d, label)
				_build_pose_quick())
			UIKit.button(r, "Save frame to My poses…", func() -> void:
				m.anim_time = current_time.call()
				ap.pause()
				var d := _frame_as_pose(m)
				_ask_name("Name this pose", "%s %.2fs" % [String(m.anim_name).get_file(), m.anim_time], func(nm: String) -> void:
					if not my_poses_loaded:
						_load_my_poses()
					my_poses.append([nm, d])
					_save_my_poses()
					pose_category = 0
					_status("Saved '%s' to My poses — usable on any character." % nm)
					_build_pose_quick()))
	_more_anim_sets_ui(box, m)
	var r2 := UIKit.row(box)
	UIKit.button(r2, "Load animations from file…", func() -> void:
		_open_dialog(FileDialog.FILE_MODE_OPEN_FILE, ["*.glb, *.gltf, *.fbx ; Animation files"], func(p: String) -> void:
			_load_anims_into(m, p)
			_build_pose_quick()))
	if m.get("pose_name", "") != "":
		UIKit.button(r2, "Save current pose to My poses…", func() -> void:
			var d: Dictionary = (m.get("pose_dict", {}) as Dictionary).duplicate()
			_ask_name("Name this pose", String(m.pose_name), func(nm: String) -> void:
				if not my_poses_loaded:
					_load_my_poses()
				my_poses.append([nm, d])
				_save_my_poses()
				_build_pose_quick()))


func _my_poses_manage(box: Control) -> void:
	if my_poses.is_empty():
		return
	var names := ["Remove a saved pose…"]
	for e in my_poses:
		names.append(e[0])
	UIKit.option(box, "", names, 0, func(i: int) -> void:
		if i > 0:
			var nm: String = my_poses[i - 1][0]
			my_poses.remove_at(i - 1)
			_save_my_poses()
			_status("Removed '%s' from My poses." % nm)
			_build_pose_quick())


# =========================================================================
# Folder nicknames + smarter search
# =========================================================================

func _folder_rel(meta: Dictionary) -> String:
	var parts: Array = [meta.game]
	parts.append_array(meta.path)
	return "/".join(parts)


func _folder_pseudo(meta: Dictionary) -> String:
	return library_dir.path_join("dir:" + _folder_rel(meta))


func _folder_nick(meta: Dictionary) -> String:
	return _nick(_folder_pseudo(meta))


## All folder nicknames as [[folder_rel, lowercase nickname]].
func _folder_nicks() -> Array:
	if not nick_loaded:
		_load_nicknames()
	var out := []
	for k in nicknames:
		if String(k).begins_with("dir:"):
			out.append([String(k).substr(4), String(nicknames[k]).to_lower()])
	return out


func _search_hit(f: String, label: String, rel: String, query: String, fnicks: Array) -> bool:
	var hay := label + " " + rel
	for fn in fnicks:
		if rel.begins_with(String(fn[0]) + "/"):
			hay += " " + String(fn[1])
	return _tag_search_hit(rel, hay, query)


# =========================================================================
# Tags: add your own words to models, maps and poses; search "#tag" anywhere
# (library search, model picker, pose finder). Stored in Studio Settings/tags.json.
# =========================================================================

var tags_db := {}
var tags_loaded := false
var pose_find := ""


func _tags_load() -> void:
	if tags_loaded:
		return
	tags_loaded = true
	var txt := FileAccess.get_file_as_string(_profile_path("tags.json"))
	var d = JSON.parse_string(txt) if txt != "" else null
	tags_db = d if d is Dictionary else {}


func _tags_save() -> void:
	var f := FileAccess.open(_profile_path("tags.json"), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(tags_db, "\t"))


func _tag_key(path: String) -> String:
	if path.begins_with("builtin:map:"):
		return _rel_lib(path.trim_prefix("builtin:map:"))
	return path if path.begins_with("builtin:") else _rel_lib(path)


func _tags_of(key: String) -> Array:
	_tags_load()
	return tags_db.get(key, [])


func _all_tags() -> Array:
	_tags_load()
	var seen := {}
	for k in tags_db:
		for t in tags_db[k]:
			seen[t] = int(seen.get(t, 0)) + 1
	var out := seen.keys()
	out.sort()
	return out


func _tag_add(key: String, tag: String) -> void:
	tag = tag.strip_edges().trim_prefix("#").to_lower().replace(" ", "-")
	if tag == "":
		return
	_tags_load()
	var arr: Array = tags_db.get(key, [])
	if not arr.has(tag):
		arr.append(tag)
	tags_db[key] = arr
	_tags_save()


func _tag_remove(key: String, tag: String) -> void:
	_tags_load()
	var arr: Array = tags_db.get(key, [])
	arr.erase(tag)
	if arr.is_empty():
		tags_db.erase(key)
	else:
		tags_db[key] = arr
	_tags_save()


## "#tag" words must be tags of the item; other words match the name, path or tags.
func _tag_search_hit(key: String, hay: String, query: String) -> bool:
	var tags := _tags_of(key)
	var low := (hay + " " + " ".join(tags)).to_lower()
	for w in query.split(" ", false):
		if w.begins_with("#"):
			if not tags.has(w.trim_prefix("#")):
				return false
		elif not low.contains(w):
			return false
	return true


func _tags_ui(parent: Control, key: String, title := "Tags") -> void:
	var box := VBoxContainer.new()
	parent.add_child(box)
	var redraw := func(self_ref: Callable) -> void:
		for c in box.get_children():
			c.queue_free()
		var flow := HFlowContainer.new()
		box.add_child(flow)
		var l := Label.new()
		l.text = title + ":"
		l.add_theme_font_size_override("font_size", 12)
		flow.add_child(l)
		for t in _tags_of(key):
			var b := Button.new()
			b.text = "#%s  ✕" % t
			b.tooltip_text = "Remove this tag"
			b.add_theme_font_size_override("font_size", 11)
			b.pressed.connect(func() -> void:
				_tag_remove(key, t)
				self_ref.call(self_ref))
			flow.add_child(b)
		var le := LineEdit.new()
		le.placeholder_text = "add tag + Enter"
		le.custom_minimum_size.x = 130
		le.text_submitted.connect(func(t: String) -> void:
			for part in t.split(",", false):
				_tag_add(key, part)
			self_ref.call(self_ref))
		flow.add_child(le)
	redraw.call(redraw)


## Clickable list of every tag (fills a search box).
func _tag_cloud(parent: Control, on_pick: Callable) -> void:
	var tags := _all_tags()
	if tags.is_empty():
		return
	var flow := HFlowContainer.new()
	parent.add_child(flow)
	var l := Label.new()
	l.text = "Your tags:"
	l.add_theme_font_size_override("font_size", 12)
	flow.add_child(l)
	for t in tags:
		var b := Button.new()
		b.text = "#" + String(t)
		b.flat = true
		b.add_theme_font_size_override("font_size", 11)
		b.pressed.connect(func() -> void: on_pick.call("#" + String(t)))
		flow.add_child(b)


# =========================================================================
# 3D preview in the model picker
# =========================================================================

var pv_vp: SubViewport
var pv_holder: Node3D
var pv_cam: Camera3D
var pv_rect: TextureRect
var pv_label: Label
var pv_token := 0
var pv_cache := {}     # path -> Node3D (a few recent)
var pv_order: Array = []
const PV_MAX_MB := 120.0


func _build_picker_preview(content: VBoxContainer) -> void:
	var box := VBoxContainer.new()
	content.add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	pv_label = Label.new()
	pv_label.text = "Click a model to preview it in 3D"
	pv_label.add_theme_font_size_override("font_size", 11)
	pv_label.clip_text = true
	pv_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(pv_label)
	var tog := CheckBox.new()
	tog.text = "3D preview"
	tog.button_pressed = true
	head.add_child(tog)
	pv_vp = SubViewport.new()
	pv_vp.size = Vector2i(394, 200)
	pv_vp.own_world_3d = true
	pv_vp.msaa_3d = Viewport.MSAA_2X
	pv_vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(pv_vp)
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.17, 0.18, 0.2)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.55, 0.56, 0.6)
	e.ambient_light_energy = 0.7
	var we := WorldEnvironment.new()
	we.environment = e
	pv_vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 35, 0)
	sun.light_energy = 1.2
	pv_vp.add_child(sun)
	pv_cam = Camera3D.new()
	pv_cam.fov = 35
	pv_vp.add_child(pv_cam)
	pv_holder = Node3D.new()
	pv_vp.add_child(pv_holder)
	pv_rect = TextureRect.new()
	pv_rect.texture = pv_vp.get_texture()
	pv_rect.custom_minimum_size = Vector2(394, 200)
	pv_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pv_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pv_rect.tooltip_text = "Drag to spin"
	pv_rect.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseMotion and (ev.button_mask & MOUSE_BUTTON_MASK_LEFT):
			pv_holder.rotation.y += ev.relative.x * 0.01)
	box.add_child(pv_rect)
	tog.toggled.connect(func(b: bool) -> void:
		pv_rect.visible = b
		model_picker_panel.size = Vector2(410, 560 if b else 360))
	model_picker_panel.custom_minimum_size = Vector2(410, 560)
	model_picker_panel.size = Vector2(410, 560)
	model_picker_list.item_selected.connect(func() -> void:
		var it := model_picker_list.get_selected()
		if it == null or not pv_rect.visible:
			return
		var meta = it.get_metadata(0)
		if meta is String and meta != "placeholder":
			pv_token += 1
			var tok := pv_token
			get_tree().create_timer(0.25).timeout.connect(func() -> void:
				if tok == pv_token:
					_show_preview(meta)))


func _show_preview(path: String) -> void:
	for c in pv_holder.get_children():
		pv_holder.remove_child(c)
	var node: Node3D = pv_cache.get(path)
	if node == null:
		if path.begins_with("builtin:"):
			node = Props.build_mannequin() if path == "builtin:mannequin" else Node3D.new()
		else:
			var mb := FileAccess.get_size(path) / 1048576.0 if FileAccess.file_exists(path) else 0.0
			if mb > PV_MAX_MB:
				pv_label.text = "%s — %.0f MB, too big to preview quickly" % [path.get_file(), mb]
				return
			pv_label.text = "Loading " + path.get_file() + "…"
			await get_tree().process_frame
			var sc: Node = null
			if path.get_extension().to_lower() == "obj":
				sc = ObjLoader.load_obj(path, _source_dirs())
			else:
				sc = _gltf_scene(path)
			if sc == null or not (sc is Node3D):
				pv_label.text = "Couldn't preview " + path.get_file()
				return
			node = sc
		pv_cache[path] = node
		pv_order.append(path)
		while pv_order.size() > 6:
			var old: String = pv_order.pop_front()
			var on: Node = pv_cache.get(old)
			pv_cache.erase(old)
			if is_instance_valid(on) and on.get_parent() == null:
				on.queue_free()
	pv_holder.add_child(node)
	pv_holder.rotation = Vector3(0, deg_to_rad(25), 0)
	# frame it
	var bb := AABB()
	var first := true
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		var g: MeshInstance3D = mi
		if g.mesh == null:
			continue
		var b := g.global_transform * g.get_aabb()
		bb = b if first else bb.merge(b)
		first = false
	if first:
		bb = AABB(Vector3(-0.5, 0, -0.5), Vector3.ONE)
	var c := bb.get_center()
	var r := maxf(bb.size.length() * 0.5, 0.01)
	node.position -= Vector3(c.x, c.y, c.z)
	var dist := r / sin(deg_to_rad(pv_cam.fov * 0.5)) * 0.9
	pv_cam.position = Vector3(0, r * 0.25, dist)
	pv_cam.look_at(Vector3.ZERO)
	pv_cam.near = dist * 0.01
	pv_cam.far = dist * 10.0
	var cls := _classify_asset(path)
	var mesh_count := node.find_children("*", "MeshInstance3D", true, false).size()
	var sk := node.find_children("*", "Skeleton3D", true, false).size()
	pv_label.text = "%s — %d mesh%s%s%s" % [_model_display_name(path), mesh_count, "es" if mesh_count != 1 else "",
		", rigged" if sk > 0 else "", ("  · looks like: " + String(cls.label)) if cls.role != "" else ""]


func _process_preview(dt: float) -> void:
	if pv_holder and model_picker_panel and model_picker_panel.visible and pv_rect.visible:
		pv_holder.rotation.y += dt * 0.5


# =========================================================================
# Asset ↔ character relationships: what an added item is, and where it goes.
# =========================================================================

const ASSET_ROLES := [
	# [role, label, mount key, words]
	["shield", "shield", "hand_l", ["shield", "buckler"]],
	["weapon", "weapon", "hand_r", ["sword", "blade", "axe", "mace", "hammer", "dagger", "knife", "spear", "lance", "halberd", "polearm",
		"staff", "wand", "bow", "crossbow", "gun", "pistol", "rifle", "blaster", "cannon", "launcher", "wep", "wpn", "weapon", "sickle",
		"scythe", "katana", "club", "whip", "glaive", "trident", "rapier", "saber", "sabre", "flail", "shotgun", "smg", "revolver", "arm cannon"]],
	["head", "headwear", "head", ["helmet", "helm", "hat", "hood", "crown", "mask", "circlet", "tiara", "visor", "cap"]],
	["back", "back item", "chest", ["cape", "cloak", "backpack", "quiver", "wings", "jetpack", "pack"]],
	["hip", "belt item", "hips", ["holster", "sheath", "scabbard", "pouch", "belt"]],
	["vehicle", "vehicle", "", ["bike", "motorcycle", "motorbike", "cycle", "vehicle", "car", "truck", "hoverbike", "speeder", "jeep", "tank",
		"ship", "mech", "buggy", "kart", "scooter", "glider"]],
	["mount", "mount", "", ["horse", "mount", "steed", "dragon", "wolf", "bear", "griffin", "drake", "raptor"]],
	["seat", "seat", "", ["chair", "throne", "bench", "stool", "seat", "sofa", "couch", "bed"]],
]


static func _words_of(name: String) -> Array:
	var s := ""
	var prev := ""
	for ch in name:
		if ch == ch.to_upper() and ch != ch.to_lower() and prev != "" and prev == prev.to_lower() and prev != prev.to_upper():
			s += " "
		s += ch
		prev = ch
	s = s.to_lower()
	for sep in ["_", "-", ".", "(", ")", "[", "]", "+"]:
		s = s.replace(sep, " ")
	var out := []
	for w in s.split(" ", false):
		var t := w.strip_edges()
		while t.length() > 1 and t[-1] >= "0" and t[-1] <= "9":
			t = t.substr(0, t.length() - 1)
		if t != "":
			out.append(t)
	return out


func _classify_asset(path: String) -> Dictionary:
	var words := _words_of(path.get_file().get_basename())
	var nick := _nick(path).to_lower()
	words.append_array(_words_of(nick))
	for r in ASSET_ROLES:
		for w in r[3]:
			if " " in w:
				if " ".join(words).contains(w):
					return {"role": r[0], "label": r[1], "mount": r[2]}
			elif w in words or (w.length() >= 5 and words.any(func(x) -> bool: return String(x).begins_with(w))):
				return {"role": r[0], "label": r[1], "mount": r[2]}
	return {"role": "", "label": "", "mount": ""}


## Share of a model's skin bones that exist on a character skeleton (0..1).
func _bone_match(item: Dictionary, ch: Dictionary) -> float:
	var skel := _main_skeleton(ch)
	if skel == null:
		return 0.0
	var total := 0
	var hit := 0
	for mi in (item.node as Node).find_children("*", "MeshInstance3D", true, false):
		var g: MeshInstance3D = mi
		if g.skin == null:
			continue
		var src: Skeleton3D = g.get_node_or_null(g.skeleton) as Skeleton3D
		for i in g.skin.get_bind_count():
			var bn := String(g.skin.get_bind_name(i))
			if bn == "" and src:
				var bi := g.skin.get_bind_bone(i)
				bn = src.get_bone_name(bi) if bi >= 0 and bi < src.get_bone_count() else ""
			total += 1
			if bn != "" and skel.find_bone(bn) >= 0:
				hit += 1
	return float(hit) / float(total) if total > 0 else 0.0


## Is any mesh of `item` skinned to one of `names`, and does the character's skeleton have that bone too?
func _skinned_on_bones(item: Dictionary, ch: Dictionary, names: Array) -> bool:
	var skel := _main_skeleton(ch)
	if skel == null:
		return false
	for mi in (item.node as Node).find_children("*", "MeshInstance3D", true, false):
		var g: MeshInstance3D = mi
		if g.skin == null:
			continue
		var src: Skeleton3D = g.get_node_or_null(g.skeleton) as Skeleton3D
		for i in g.skin.get_bind_count():
			var bn := String(g.skin.get_bind_name(i))
			if bn == "" and src:
				var bi := g.skin.get_bind_bone(i)
				bn = src.get_bone_name(bi) if bi >= 0 and bi < src.get_bone_count() else ""
			if bn in names and skel.find_bone(bn) >= 0:
				return true
	return false


## A piece whose own skeleton puts a shared bone somewhere else (Spider-Man heads: their root bone sits at
## the floor, the body's at the hips) would be pushed off by that difference: keep it where it was modelled.
func _bind_fix(dst: Skeleton3D, src: Skeleton3D, bn: String, bind: Transform3D, space := Transform3D.IDENTITY) -> Transform3D:
	if src == null:
		return bind
	var di := dst.find_bone(bn)
	var si := src.find_bone(bn)
	if di < 0 or si < 0:
		return bind
	var dg := dst.get_bone_global_rest(di)
	var sg := space * src.get_bone_global_rest(si)
	# same place and same bone axes: the item's own binds work as they are. Otherwise re-express them for
	# this body (mod meshes can carry the same bones with differently turned axes)
	if dg.origin.distance_to(sg.origin) < 0.05 and dg.basis.get_rotation_quaternion().angle_to(sg.basis.get_rotation_quaternion()) < 0.05:
		return bind
	return dg.affine_inverse() * sg * bind


## How an item's skeleton space sits in a character's: some files (mod meshes, other exporters) keep the
## skeleton turned (Z-up vs Y-up) with the turn on a parent node. Measured on the shared root / hip bone.
func _skel_space(dst: Skeleton3D, src: Skeleton3D) -> Transform3D:
	if src == null:
		return Transform3D.IDENTITY
	for bn in ["Root_M", "Pelvis_M", "Hips", "Root", "pelvis", "Spine1_M"]:
		var di := dst.find_bone(bn)
		var si := src.find_bone(bn)
		if di >= 0 and si >= 0:
			var c := dst.get_bone_global_rest(di) * src.get_bone_global_rest(si).affine_inverse()
			# only a real turn of the whole skeleton counts (not a slightly different body)
			if rad_to_deg(c.basis.get_rotation_quaternion().get_angle()) > 30.0 and c.origin.length() < 0.05:
				return Transform3D(c.basis.orthonormalized(), c.origin)
			return Transform3D.IDENTITY
	return Transform3D.IDENTITY


## Copy a bone (and any of its missing parents) from an item's skeleton onto a character's, so a piece
## with extra bones of its own (a head's face bones, a cape's chain) can still be worn. Returns its index.
func _graft_bone(dst: Skeleton3D, src: Skeleton3D, bn: String, depth := 0) -> int:
	var di := dst.find_bone(bn)
	if di >= 0 or src == null or bn == "" or depth > 256:
		return di
	var si := src.find_bone(bn)
	if si < 0:
		return -1
	var sp := src.get_bone_parent(si)
	var dp := _graft_bone(dst, src, src.get_bone_name(sp), depth + 1) if sp >= 0 else -1
	dst.add_bone(bn)
	var ni := dst.get_bone_count() - 1
	if dp >= 0:
		dst.set_bone_parent(ni, dp)
	# keep the bone where the item's own skeleton has it (its parents can sit differently in the two files)
	var r := src.get_bone_rest(si)
	var sg := src.get_bone_global_rest(si)
	if dp >= 0:
		r = dst.get_bone_global_rest(dp).affine_inverse() * sg
	else:
		r = sg
	dst.set_bone_rest(ni, r)
	dst.set_bone_pose_position(ni, r.origin)
	dst.set_bone_pose_rotation(ni, r.basis.get_rotation_quaternion())
	dst.set_bone_pose_scale(ni, r.basis.get_scale())
	return ni


## Wear a skinned item (armor, hair, clothes from the same game rig) on a character.
func _wear(item: Dictionary, ch: Dictionary) -> int:
	var skel := _main_skeleton(ch)
	var moved := 0
	for mi in (item.node as Node).find_children("*", "MeshInstance3D", true, false):
		var g: MeshInstance3D = mi
		if g.skin == null:
			continue
		var src: Skeleton3D = g.get_node_or_null(g.skeleton) as Skeleton3D
		var space := _skel_space(skel, src)
		var ns := Skin.new()
		for i in g.skin.get_bind_count():
			var bn := String(g.skin.get_bind_name(i))
			if bn == "" and src:
				var bi := g.skin.get_bind_bone(i)
				bn = src.get_bone_name(bi) if bi >= 0 and bi < src.get_bone_count() else ""
			if src and skel.find_bone(bn) < 0:
				_graft_bone(skel, src, bn)   # e.g. a head's face bones the body skeleton doesn't have
			ns.add_named_bind(bn, _bind_fix(skel, src, bn, g.skin.get_bind_pose(i), space))
		# keep a name that survives reloading (moved nodes can get auto names like @MeshInstance3D@123,
		# and erased bits are remembered by name)
		if not g.has_meta("orig_name"):
			var keep := String(g.name)
			if g.mesh != null and g.mesh.resource_name != "" and (keep.begins_with("@") or keep.to_lower() in ["mesh", "mesh_0", "object", "geometry"]):
				keep = g.mesh.resource_name
			g.set_meta("orig_name", keep)
		g.get_parent().remove_child(g)
		skel.add_child(g)
		g.transform = Transform3D.IDENTITY
		g.skin = ns
		g.skeleton = NodePath("..")
		g.set_meta("worn_from", item.name)
		moved += 1
	if moved > 0:
		ch["parts"] = _collect_parts(ch.node)
		ch.erase("radii")
		_repose(ch)
	return moved


func _ride_pose_for(role: String, path: String) -> String:
	var w := _words_of(path.get_file().get_basename())
	if role == "mount":
		return "Riding a mount"
	if role == "seat":
		return "Lounging on a throne" if "throne" in w else "Seated upright"
	if "sport" in w or "speeder" in w:
		return "Sport bike tuck"
	return "Riding a motorcycle"


func _ride(ch: Dictionary, p: Dictionary) -> void:
	var want := _ride_pose_for(String(p.get("role", "vehicle")), p.path)
	var rigged := not _ride_markers(p).is_empty()
	if rigged:
		ch["ride"] = {"prop": p}
	for c in PoseLibrary.categories():
		for pe in c[1]:
			if pe[0] == want:
				m_apply_pose_quiet(ch, pe[1], pe[0])
	if rigged:
		ch["lifted"] = true
		_bump_live()
		_status("%s is riding %s: seated on its seat bone, hands on its handlebars, feet on its pedals (%s). 'Get off' to free them." % [ch.name, p.name, want])
		return
	_seat_on(ch, p)
	_status("%s is riding %s (%s). Use Raise / lower to fine-tune, or 'Get off' to free them." % [ch.name, p.name, want])


## Seat / handlebar / footrest bones of a rigged vehicle or mount, in world space ({} if none).
## Matches names like seat_C0_0_jnt, handle_L0_0_jnt, pedal_R0_0_jnt (Metroid Prime 4's Vi-O-La),
## saddle, handlebar_l, footpeg_r, stirrup_l…
func _ride_markers(p: Dictionary) -> Dictionary:
	var skel := _main_skeleton(p)
	if skel == null:
		return {}
	var best := {}
	var kinds := {
		"seat": ["seat", "saddle"],
		"handle": ["handlebar", "handle", "grip"],
		"foot": ["pedal", "footpeg", "foot_peg", "peg", "footrest", "foot_rest", "stirrup"],
	}
	for b in skel.get_bone_count():
		var raw := skel.get_bone_name(b)
		var n := Poses._norm(raw)
		if n.contains("tweak") or n.contains("geo") or n.contains("arm") or n.contains("extension") or n.contains("rest_") and not n.contains("foot"):
			continue
		for k in kinds:
			var hit := false
			for w in kinds[k]:
				if n.contains(w):
					hit = true
					break
			if not hit:
				continue
			var key: String = k
			if k != "seat":
				var sd := Poses._side(n)
				if sd == "":
					break
				key = k + "_" + sd
			if not best.has(key) or raw.length() < String(best[key][1]).length():
				best[key] = [b, raw]
			break
	if not best.has("seat"):
		return {}
	# Where the parts really are: the centre of the vertices each marker bone carries (exported game
	# rigs don't always put the bone itself on its part). Cached in skeleton space per prop.
	if not p.has("ride_mk_local"):
		var bones := {}
		for k in best:
			bones[best[k][0]] = k
		var pts := _bone_vertex_points(p, skel, bones.keys())
		var local := {}
		for k in best:
			var b: int = best[k][0]
			var arr: Array = pts.get(b, [])
			if arr.size() >= 8:
				var c := Vector3.ZERO
				var ys := []
				for v in arr:
					c += v
					ys.append((v as Vector3).y)
				c /= float(arr.size())
				if k == "seat":
					ys.sort()
					c.y = float(ys[int(ys.size() * 0.85)])   # the top of the cushion, not its middle
				local[k] = c
			else:
				local[k] = skel.get_bone_global_pose(b).origin
		p["ride_mk_local"] = local
	var out := {}
	for k in p.ride_mk_local:
		out[k] = skel.global_transform * Vector3(p.ride_mk_local[k])
	return out


## Rest-pose positions (skeleton space) of the vertices mostly weighted to each of `bones`.
func _bone_vertex_points(item: Dictionary, skel: Skeleton3D, bones: Array) -> Dictionary:
	var out := {}
	for mi in (item.node as Node).find_children("*", "MeshInstance3D", true, false):
		var g: MeshInstance3D = mi
		if g.skin == null or g.mesh == null:
			continue
		var bind2bone := []
		for i in g.skin.get_bind_count():
			var bn := String(g.skin.get_bind_name(i))
			bind2bone.append(skel.find_bone(bn) if bn != "" else g.skin.get_bind_bone(i))
		for s in g.mesh.get_surface_count():
			var arr := g.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			if arr[Mesh.ARRAY_BONES] == null or arr[Mesh.ARRAY_WEIGHTS] == null or v.is_empty():
				continue
			var bo: PackedInt32Array = arr[Mesh.ARRAY_BONES]
			var we: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
			var per: int = int(bo.size() / v.size())
			for k in v.size():
				for j in per:
					if we[k * per + j] > 0.5:
						var bi: int = bo[k * per + j]
						if bi < bind2bone.size() and bones.has(bind2bone[bi]):
							if not out.has(bind2bone[bi]):
								out[bind2bone[bi]] = []
							out[bind2bone[bi]].append(v[k])
						break
	return out


## Seat a rider on a rigged vehicle: face its front, hips on the seat bone, hands on the
## handlebar bones and feet on the footrest bones (two-bone IK). Runs after every repose.
func _ride_fit(ch: Dictionary) -> void:
	var p: Dictionary = ch.ride.get("prop", {})
	if p.is_empty() or not models.has(p) or not is_instance_valid(p.node):
		ch.erase("ride")
		return
	var mk := _ride_markers(p)
	var skel := _main_skeleton(ch)
	if mk.is_empty() or skel == null or not ch.has("pose_map"):
		return
	var mp: Dictionary = ch.pose_map
	var node: Node3D = ch.node
	var seat: Vector3 = mk.seat
	# 1. upright, facing the front (seat -> between the handlebars)
	var front := Vector3.ZERO
	if mk.has("handle_l") and mk.has("handle_r"):
		front = ((mk.handle_l + mk.handle_r) * 0.5) - seat
	elif mk.has("handle_l") or mk.has("handle_r"):
		front = Vector3(mk.get("handle_l", mk.get("handle_r"))) - seat
	front.y = 0.0
	var keep_scale := node.global_basis.get_scale()
	node.global_basis = Basis.from_euler(Vector3(0.0, node.global_rotation.y, 0.0)) * Basis.from_scale(keep_scale)
	var frame := Poses.char_frame(skel, mp, node)
	var facing: Vector3 = node.global_basis * frame.z
	facing.y = 0.0
	if front.length() > 0.0001 and facing.length() > 0.0001:
		var turn := Vector2(facing.x, facing.z).angle_to(Vector2(front.x, front.z))
		node.global_basis = Basis(Vector3.UP, -turn) * node.global_basis
	# 2. hips on the seat
	var height := _rest_height(ch)
	var hips_at := func() -> Vector3:
		return skel.global_transform * skel.get_bone_global_pose(mp.hips).origin
	if mp.has("hips"):
		node.global_position += seat + Vector3.UP * height * 0.05 - hips_at.call()
	# 3. lean the whole rider forward, pivoting on the seat, until the handlebars are within
	# arm's reach (low bars, big riders). Bending the body itself that far would tear the mesh
	# at the waist; the legs are re-aimed at the footrests afterwards anyway.
	var left_w: Vector3 = (node.global_basis * frame.x).normalized()
	if mp.has("hips") and (mk.has("handle_l") or mk.has("handle_r")):
		var short := func() -> float:
			var worst := 0.0
			for sd in ["l", "r"]:
				if not (mk.has("handle_" + sd) and mp.has("upper_arm_" + sd) and mp.has("lower_arm_" + sd)):
					continue
				var end := Poses.limb_end(skel, mp, "lower_arm_" + sd, "hand_" + sd)
				if end < 0:
					continue
				var g := skel.global_transform
				var pa: Vector3 = g * skel.get_bone_global_pose(mp["upper_arm_" + sd]).origin
				var pe: Vector3 = g * skel.get_bone_global_pose(mp["lower_arm_" + sd]).origin
				var reach := pa.distance_to(pe) + pe.distance_to(g * skel.get_bone_global_pose(end).origin)
				worst = maxf(worst, pa.distance_to(Vector3(mk["handle_" + sd])) - reach * 0.95)
			return worst
		var pivot: Vector3 = hips_at.call()
		var step := deg_to_rad(3.0)
		var done := 0
		while short.call() > 0.0 and done < 25:
			var r := Basis(left_w, step)
			node.global_transform = Transform3D(r, pivot - r * pivot) * node.global_transform
			done += 1
	# 4. reach: hands to handlebars, feet to footrests
	var inv := skel.global_transform.affine_inverse()
	var fs: Basis = (skel.global_basis.inverse() * node.global_basis * frame).orthonormalized()
	var left := fs.x
	var up := fs.y
	var fwd := fs.z
	for sd in ["l", "r"]:
		var sgn := 1.0 if sd == "l" else -1.0
		if mk.has("handle_" + sd) and mp.has("upper_arm_" + sd) and mp.has("lower_arm_" + sd):
			var end := Poses.limb_end(skel, mp, "lower_arm_" + sd, "hand_" + sd)
			if end >= 0:
				Poses.two_bone_ik(skel, mp["upper_arm_" + sd], mp["lower_arm_" + sd], end, inv * Vector3(mk["handle_" + sd]),
					left * sgn * 0.7 - up * 0.5 - fwd * 0.3)
		if mk.has("foot_" + sd) and mp.has("upper_leg_" + sd) and mp.has("lower_leg_" + sd) and mp.has("foot_" + sd):
			Poses.two_bone_ik(skel, mp["upper_leg_" + sd], mp["lower_leg_" + sd], mp["foot_" + sd],
				inv * (Vector3(mk["foot_" + sd]) + Vector3.UP * height * 0.03), fwd + left * sgn * 0.35 + up * 0.2)


## Standing height of a character from its rest skeleton (pose-independent), in world units.
func _rest_height(ch: Dictionary) -> float:
	var skel := _main_skeleton(ch)
	if skel and ch.has("pose_map") and ch.pose_map.has("head"):
		# skeleton space (rest is upright there), times the world scale: independent of how
		# the character is currently turned or leaning
		var lo := INF
		for k in ["foot_l", "foot_r", "lower_leg_l", "lower_leg_r"]:
			if ch.pose_map.has(k):
				lo = minf(lo, skel.get_bone_global_rest(ch.pose_map[k]).origin.y)
		var hi: float = skel.get_bone_global_rest(ch.pose_map.head).origin.y
		var sc: float = skel.global_basis.get_scale().y
		if lo < INF and hi > lo:
			return (hi - lo) * 1.12 * sc
	return maxf(_model_aabb(ch).size.y, 0.3)


func m_apply_pose_quiet(ch: Dictionary, pose: Dictionary, pname: String) -> void:
	ch["pose_mix"] = []
	_apply_preset_pose(ch, pose, pname)


func _get_off(ch: Dictionary, p: Dictionary) -> void:
	ch.erase("ride")
	var n: Node3D = ch.node
	n.global_basis = Basis.from_euler(Vector3(0.0, n.global_rotation.y, 0.0)) * Basis.from_scale(n.global_basis.get_scale())
	var bb := _model_aabb(p)
	n.global_position = Vector3(bb.end.x + 0.4, bb.position.y, bb.get_center().z)
	_reset_pose_state(ch)
	_status(ch.name + " stepped off.")


## Called after any model is added: decide whether it's a character, something to hold/wear, or scenery.
func _auto_relate(i: int) -> void:
	if i < 0 or i >= models.size():
		return
	var item: Dictionary = models[i]
	if item.path.begins_with("builtin:"):
		return
	var cls := _classify_asset(item.path)
	item["role"] = cls.role
	var chars := []
	for k in _character_models():
		if k != i:
			chars.append(k)
	if chars.is_empty():
		return
	var ch_i: int = chars[-1]
	if sel_model in chars:
		ch_i = sel_model
	var ch: Dictionary = models[ch_i]
	# 1) skinned to the same rig → wear it
	var bm := _bone_match(item, ch)
	var same_rig := bm >= 0.95 and _library_game_of(item.path) == _library_game_of(ch.path)
	# a weapon skinned to the very same rig (Tokon / fighting-game style) sits on its weapon bone: wear it
	if bm >= 0.6 and (cls.role in ["", "head", "back", "hip"] or same_rig):
		var n := _wear(item, ch)
		if n > 0:
			var nm: String = item.name
			(item.node as Node).queue_free()
			models.remove_at(models.find(item))
			sel_model = models.find(ch)
			_rebuild_model_tabs()
			_status("%s fits %s's skeleton, so it's worn now (%d piece%s). Remove it under Scene → Pieces." % [nm, ch.name, n, "s" if n != 1 else ""])
			return
	# 1b) a skinned head of the same game whose neck / head bones are on this body (Spider-Man heads):
	#     wear it on the skeleton; its own face bones are grafted on, so it follows every pose
	var gi := _library_game_of(item.path)
	if gi != "" and gi == _library_game_of(ch.path) and (item.path as String).get_file().to_lower().contains("head") and _skinned_on_bones(item, ch, ["head", "neck", "Head", "Neck"]):
		var nh := _wear(item, ch)
		if nh > 0:
			var nmh: String = item.name
			(item.node as Node).queue_free()
			models.remove_at(models.find(item))
			sel_model = models.find(ch)
			_rebuild_model_tabs()
			_status("%s is on %s now and follows every pose (its face bones came with it). Remove it under Scene → Pieces." % [nmh, ch.name])
			return
	# 2) a head, hair, horns or headwear modelled on the same body (BG3 heads carry their own face
	#    rig, so few bones match): fix it to the head bone exactly where it was modelled
	if gi != "" and gi == _library_game_of(ch.path):
		var low := (item.path as String).get_file().to_lower()
		for w in ["_head", "_hair", "hair_", "headwear", "helmet", "beard", "horns", "_ears", "_eyes", "circlet", "crown"]:
			if low.contains(w):
				if _bone_sync_attach(item, ch) or _attach_in_place(item, ch, "head"):
					item["prop"] = true
					sel_model = models.find(ch)
					_rebuild_model_tabs()
					_status("%s is on %s's head and follows it in every pose. Scene → Props → 'Let go' to free it." % [item.name, ch.name])
					return
				break
		if low.contains("_tail") and (_bone_sync_attach(item, ch, false) or _attach_in_place(item, ch, "hips")):
			item["prop"] = true
			sel_model = models.find(ch)
			_rebuild_model_tabs()
			_status("%s is on %s's hips and follows it in every pose." % [item.name, ch.name])
			return
	if cls.role == "":
		return
	item["prop"] = true
	if cls.mount != "":
		if _attach_prop(item, ch, cls.mount):
			var bb := _model_aabb(item)
			if maxf(bb.size.x, maxf(bb.size.y, bb.size.z)) > maxf(_model_aabb(ch).size.y, 0.3) * 1.5:
				_size_prop(item, 1.0 if cls.role != "shield" else 0.8)
			if cls.mount.begins_with("hand_"):
				ch["hand_" + String(cls.mount).substr(5)] = "grip"
				_repose(ch)
			_status("Looks like a %s — %s is holding it (%s). Scene → Props → 'Let go' to stand it on its own." % [cls.label, ch.name, String(cls.mount).replace("_", " ")])
	else:
		# vehicles, mounts and seats stay free; place beside the character
		var cb := _model_aabb(ch)
		var n3: Node3D = item.node
		var ib := _model_aabb(item)
		n3.global_position += Vector3(cb.end.x + 0.3 - ib.position.x, 0, cb.get_center().z - ib.get_center().z)
		_status("Looks like a %s. It's standing free next to %s — Scene → Props → 'Ride / sit' puts them on it." % [cls.label, ch.name])
	_select_model(models.find(item))


# =========================================================================
# Model pieces: hide or delete extra items that came with a model
# =========================================================================

const EXTRA_WORDS := ["eff", "fx", "effect", "socket", "shadow", "collision", "col", "proxy", "dummy", "helper", "lod",
	"weapon", "wep", "wpn", "trail", "aura", "glow", "particle", "ppab", "bound", "box", "cage"]


func _is_extra(part: Dictionary) -> bool:
	var w := _words_of(String(part.name))
	for x in EXTRA_WORDS:
		if x in w:
			return true
	return false


func _delete_part(m: Dictionary, part: Dictionary) -> void:
	var dp: Array = m.get("deleted_parts", [])
	dp.append(String(part.path))
	m["deleted_parts"] = dp
	var pn := part.node as Node
	var grave: Dictionary = m.get("part_grave", {})
	grave[String(part.path)] = {"part": part, "parent": pn.get_parent(), "index": pn.get_index()}
	m["part_grave"] = grave
	if pn.get_parent():
		pn.get_parent().remove_child(pn)
	(m.parts as Array).erase(part)
	m.erase("radii")
	if m.get("bg3_built", false):
		_bg3_hide_covered_body(m)   # skin that was under the deleted piece shows again
	_bump_live()


## Undo / redo of deleted pieces: put back pieces deleted since `want` was taken, delete again
## pieces `want` had deleted.
func _restore_parts(m: Dictionary, want: Array) -> void:
	var cur: Array = m.get("deleted_parts", [])
	var grave: Dictionary = m.get("part_grave", {})
	for pth in cur.duplicate():
		if want.has(pth) or not grave.has(pth):
			continue
		var g: Dictionary = grave[pth]
		var part: Dictionary = g.part
		var par = g.parent
		if is_instance_valid(part.node) and par != null and is_instance_valid(par):
			(par as Node).add_child(part.node)
			if int(g.index) < (par as Node).get_child_count():
				(par as Node).move_child(part.node, int(g.index))
			(m.parts as Array).append(part)
		grave.erase(pth)
		cur.erase(pth)
	for pth in want:
		if cur.has(pth):
			continue
		for part in (m.get("parts", []) as Array).duplicate():
			if String(part.path) == String(pth):
				_delete_part(m, part)
				break
	m.erase("radii")
	if m.get("bg3_built", false):
		_bg3_hide_covered_body(m)


func _apply_deleted_parts(m: Dictionary) -> void:
	for pth in m.get("deleted_parts", []):
		var n := (m.node as Node).get_node_or_null(NodePath(pth))
		if n:
			n.queue_free()
	var keep := []
	for p in m.get("parts", []):
		if not (String(p.path) in m.get("deleted_parts", [])):
			keep.append(p)
	m["parts"] = keep


func _pieces_section(parent: Control, m: Dictionary) -> void:
	var parts: Array = m.get("parts", [])
	if parts.size() < 2:
		return
	UIKit.header(parent, "Pieces in this model (%d)" % parts.size())
	_rip_section(m)
	var pk := UIKit.button(parent, "🎯 Done picking pieces" if piece_pick else "🎯 Pick pieces in the view to hide/delete", func() -> void:
		_set_piece_pick(not piece_pick)
		_build_quick_tab())
	pk.tooltip_text = "Click on the model to select a piece (click again for the one behind). H hides it, Delete removes it."
	var extras := []
	for p in parts:
		if _is_extra(p):
			extras.append(p)
	if not extras.is_empty():
		var r := UIKit.row(parent)
		UIKit.button(r, "Hide %d extra item%s" % [extras.size(), "s" if extras.size() != 1 else ""], func() -> void:
			for p in extras:
				(p.node as Node3D).visible = false
			_build_quick_tab())
		UIKit.button(r, "Delete them", func() -> void:
			for p in extras:
				_delete_part(m, p)
			_build_quick_tab())
	var open: bool = m.get("pieces_open", parts.size() <= 12)
	var tb := UIKit.button(parent, ("▼ " if open else "▶ ") + "List every piece", func() -> void:
		m["pieces_open"] = not open
		_build_quick_tab())
	tb.alignment = HORIZONTAL_ALIGNMENT_LEFT
	if not open:
		return
	for p in parts.duplicate():
		var row := UIKit.row(parent)
		var cb := CheckBox.new()
		cb.text = String(p.name) + ("  (extra?)" if _is_extra(p) else "")
		cb.clip_text = true
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cb.button_pressed = (p.node as Node3D).visible
		cb.toggled.connect(func(b: bool) -> void: (p.node as Node3D).visible = b)
		row.add_child(cb)
		var del := Button.new()
		del.text = "🗑"
		del.tooltip_text = "Delete this piece from the scene (the file isn't changed; Ctrl+Z won't bring it back, reload the model instead)"
		del.pressed.connect(func() -> void:
			_delete_part(m, p)
			_build_quick_tab())
		row.add_child(del)


# =========================================================================
# Joint editor: direction controls for limbs, rotation controls for the rest
# =========================================================================

func _bone_role(m: Dictionary, b: int) -> String:
	var mp: Dictionary = m.get("pose_map", {})
	for k in mp:
		if int(mp[k]) == b:
			return String(k)
	return ""


func _dir_angles(d: Vector3) -> Vector2:
	# d in character frame (x = left, y = up, z = forward) → (around°, up°)
	return Vector2(rad_to_deg(atan2(d.x, d.z)), rad_to_deg(asin(clampf(d.y, -1.0, 1.0))))


func _angles_dir(a: Vector2) -> Vector3:
	var y := deg_to_rad(a.x)
	var p := deg_to_rad(a.y)
	return Vector3(sin(y) * cos(p), sin(p), cos(y) * cos(p))


func _joint_direction_ui(box: VBoxContainer, m: Dictionary, skel: Skeleton3D, b: int, role: String) -> bool:
	var mp: Dictionary = m.pose_map
	var ck := Poses.child_of(role, mp)
	if ck == "":
		return false
	var c: int = mp[ck]
	var holder: Node3D = m.node
	var rel_basis := (holder.global_transform.affine_inverse() * skel.global_transform).basis.orthonormalized()
	var fs := rel_basis.inverse() * Poses.char_frame(skel, mp, holder)
	var inv := fs.inverse()
	var cur: Vector3 = (inv * (Poses._pos(skel, c) - Poses._pos(skel, b))).normalized()
	var ang := _dir_angles(cur)
	var st := [ang.x, ang.y]
	var aim_to := func(d: Vector3) -> void:
		Poses._aim(skel, b, c, fs * d)
	UIKit.note(box, "This is a limb — point it in a direction (relative to the body):")
	UIKit.slider(box, "Point around °", -180, 180, 1, st[0], func(v: float) -> void:
		st[0] = v
		aim_to.call(_angles_dir(Vector2(st[0], st[1]))))
	UIKit.slider(box, "Point up/down °", -90, 90, 1, st[1], func(v: float) -> void:
		st[1] = v
		aim_to.call(_angles_dir(Vector2(st[0], st[1]))))
	var side := 1.0 if role.ends_with("_l") else -1.0
	var g := _grid(box, 4)
	for e in [["Forward", Vector3(0, 0, 1)], ["Up", Vector3(0, 1, 0)], ["Down", Vector3(0, -1, 0)], ["Out", Vector3(side, 0, 0)],
			["Across", Vector3(-side, 0, 0.3)], ["Back", Vector3(0, 0, -1)], ["Fwd-up", Vector3(0, 0.7, 0.7)], ["Fwd-down", Vector3(0, -0.7, 0.7)]]:
		var dv: Vector3 = (e[1] as Vector3).normalized()
		UIKit.button(g, e[0], func() -> void:
			aim_to.call(dv)
			_build_bone_editor())
	var tw := [0.0]
	UIKit.slider(box, "Twist °", -120, 120, 1, 0.0, func(v: float) -> void:
		var axis: Vector3 = Poses._pos(skel, c) - Poses._pos(skel, b)
		Poses._rotate_global(skel, b, axis, deg_to_rad(v - tw[0]))
		tw[0] = v)
	return true


func _joint_rotation_ui(box: VBoxContainer, m: Dictionary, skel: Skeleton3D, b: int, role: String) -> void:
	# rotate about the body's axes (turn / nod / tilt) — easier than raw bone axes
	var holder: Node3D = m.node
	var mp: Dictionary = m.get("pose_map", {})
	var fs := Basis()
	if not mp.is_empty():
		var rel_basis := (holder.global_transform.affine_inverse() * skel.global_transform).basis.orthonormalized()
		fs = rel_basis.inverse() * Poses.char_frame(skel, mp, holder)
	var names := ["Turn ←→", "Bend fwd/back", "Tilt side"]
	if role.begins_with("hand"):
		names = ["Wrist side-to-side", "Wrist up/down", "Wrist roll"]
	elif role.begins_with("foot"):
		names = ["Toe in/out", "Point/flex", "Roll"]
	var axes := [fs.y, fs.x, fs.z]
	var last := [0.0, 0.0, 0.0]
	UIKit.note(box, "Rotate this joint:")
	for k in 3:
		UIKit.slider(box, names[k], -120, 120, 1, 0.0, func(v: float) -> void:
			Poses._rotate_global(skel, b, axes[k], deg_to_rad(v - last[k]))
			last[k] = v)


# =========================================================================
# Lighting: artist-inspired setups (light + ambient colour + atmosphere)
# =========================================================================

## [name, spec]; spec = {lights:[[type,name,az,el,dist,color,energy,height,angle,soft]], ambient, amb_color?, env?}
func _painterly_lights() -> Array:
	var warm := Color(1.0, 0.78, 0.55)
	var sky := Color(0.5, 0.62, 0.9)
	return [
		["Golden hour: warm sun, cool shadows", {"ambient": 0.55, "amb_color": sky, "lights": [["Directional", "Sun", 55, 12, 10, Color(1.0, 0.74, 0.48), 2.2, 1.2, 0, 0.05]]}],
		["Overcast: soft, even daylight", {"ambient": 1.1, "amb_color": Color(0.78, 0.8, 0.84), "lights": [["Directional", "Sky", 20, 70, 10, Color(0.9, 0.92, 0.95), 0.5, 1.2, 0, 0.6]]}],
		["Firelight at night", {"ambient": 0.18, "amb_color": Color(0.15, 0.2, 0.4), "lights": [["Omni", "Fire", 35, -12, 1.6, Color(1.0, 0.55, 0.22), 5.0, 0.4, 0, 0.3]]}],
		["Candlelight, close", {"ambient": 0.05, "amb_color": Color(0.2, 0.15, 0.12), "lights": [["Omni", "Candle", 25, 0, 0.8, Color(1.0, 0.68, 0.36), 2.5, 1.2, 0, 0.2]]}],
		["Moonlight", {"ambient": 0.3, "amb_color": Color(0.12, 0.15, 0.28), "lights": [["Directional", "Moon", -40, 35, 10, Color(0.62, 0.72, 1.0), 0.55, 1.2, 0, 0.1]]}],
		["Backlit (contre-jour)", {"ambient": 0.65, "amb_color": Color(0.55, 0.6, 0.72), "lights": [["Directional", "Sun", 170, 18, 10, warm, 2.6, 1.2, 0, 0.05]]}],
		["Stage spotlight in the dark", {"ambient": 0.03, "amb_color": Color(0.1, 0.1, 0.12), "lights": [["Spot", "Spot", 10, 62, 3.4, Color(1.0, 0.95, 0.85), 16.0, 1.2, 18, 0.05]]}],
		["Window light, warm bounce", {"ambient": 0.25, "amb_color": Color(0.35, 0.33, 0.3), "lights": [["Spot", "Window", 90, 15, 2.6, Color(0.82, 0.88, 1.0), 9.0, 1.4, 45, 0.4],
			["Spot", "Bounce", -80, -10, 2.4, Color(1.0, 0.82, 0.62), 1.4, 1.0, 60, 0.4]]}],
		["Lamplit street at night", {"ambient": 0.22, "amb_color": Color(0.1, 0.13, 0.26), "lights": [["Spot", "Lamp", 25, 75, 3.0, Color(1.0, 0.78, 0.48), 11.0, 1.4, 38, 0.2],
			["Spot", "Shop window", -120, 8, 3.0, Color(0.55, 0.85, 0.8), 2.0, 1.2, 50, 0.4]]}],
		["Reflected light from below", {"ambient": 0.2, "lights": [["Spot", "Key", 40, 35, 3.0, Color(1.0, 0.92, 0.8), 7.0, 1.45, 40, 0.15],
			["Spot", "Ground bounce", -15, -30, 2.2, Color(1.0, 0.72, 0.45), 3.0, 1.0, 60, 0.5]]}],
		["Hazy distance (atmosphere)", {"ambient": 0.6, "amb_color": Color(0.6, 0.68, 0.82), "env": {"fog": true, "fog_density": 0.035, "fog_color": Color(0.62, 0.7, 0.84)},
			"lights": [["Directional", "Sun", 40, 30, 10, Color(1.0, 0.9, 0.75), 1.6, 1.2, 0, 0.05]]}],
		["Stormy, rim of hard light", {"ambient": 0.35, "amb_color": Color(0.3, 0.33, 0.4), "lights": [["Directional", "Break in clouds", -150, 25, 10, Color(1.0, 0.85, 0.6), 2.8, 1.2, 0, 0.02]]}],
		["Underwater / green-blue", {"ambient": 0.5, "amb_color": Color(0.1, 0.4, 0.45), "env": {"fog": true, "fog_density": 0.06, "fog_color": Color(0.1, 0.35, 0.4)},
			"lights": [["Directional", "Surface", 0, 80, 10, Color(0.55, 0.9, 0.85), 1.2, 1.2, 0, 0.3]]}],
		["Underworld halo (Acheron painting)", _acheron_light()],
		["Magic glow from the hands", {"ambient": 0.1, "amb_color": Color(0.15, 0.12, 0.25), "lights": [["Omni", "Glow", 0, 0, 0.45, Color(0.45, 0.75, 1.0), 4.0, 1.1, 0, 0.3]]}],
	] + _frazetta_lights()


## Frazetta-inspired lighting: dark warm umber grounds, one blazing warm rim or backlight,
## a cool weak fill, smoky amber atmosphere.
func _frazetta_lights() -> Array:
	return [
		["Frazetta: molten rim on umber", {"ambient": 0.2, "amb_color": Color(0.26, 0.16, 0.1),
			"env": {"fog": true, "fog_density": 0.025, "fog_color": Color(0.45, 0.24, 0.1), "saturation": 0.95, "contrast": 1.25, "show_sky": false, "bg_color": Color(0.12, 0.07, 0.04)},
			"lights": [["Directional", "Molten rim (behind, low)", 165, 18, 10, Color(1.0, 0.55, 0.2), 3.0, 1.2, 0, 0.03],
				["Spot", "Cool umber fill", -40, 10, 5.0, Color(0.42, 0.4, 0.52), 3.2, 1.2, 70, 0.5]]}],
		["Frazetta: stormy amber backlight (silhouette)", {"ambient": 0.2, "amb_color": Color(0.3, 0.2, 0.14),
			"env": {"fog": true, "fog_density": 0.035, "fog_color": Color(0.75, 0.45, 0.18), "saturation": 0.9, "contrast": 1.2, "show_sky": true,
				"bg_color": Color(0.35, 0.18, 0.08), "sky_top": Color(0.2, 0.12, 0.1), "sky_horizon": Color(1.0, 0.62, 0.25)},
			"lights": [["Directional", "Low sun through the storm", 175, 8, 10, Color(1.0, 0.62, 0.28), 3.2, 1.2, 0, 0.02],
				["Directional", "Storm-cloud bounce", -20, 40, 10, Color(0.45, 0.42, 0.5), 0.4, 1.2, 0, 0.6]]}],
		["Frazetta: firelit from below", {"ambient": 0.05, "amb_color": Color(0.12, 0.06, 0.04),
			"env": {"fog": true, "fog_density": 0.02, "fog_color": Color(0.25, 0.1, 0.05), "saturation": 1.0, "contrast": 1.3, "show_sky": false, "bg_color": Color(0.04, 0.02, 0.01)},
			"lights": [["Omni", "Fire below and in front", 15, -45, 1.2, Color(1.0, 0.45, 0.15), 6.0, 0.2, 0, 0.3],
				["Spot", "Faint rim", 160, 25, 4.0, Color(1.0, 0.7, 0.4), 3.0, 1.4, 45, 0.2]]}],
		["Frazetta: sickly sorcery green", {"ambient": 0.08, "amb_color": Color(0.1, 0.14, 0.08),
			"env": {"fog": true, "fog_density": 0.04, "fog_color": Color(0.22, 0.3, 0.12), "saturation": 0.9, "contrast": 1.2, "glow": true, "show_sky": false, "bg_color": Color(0.05, 0.07, 0.03)},
			"lights": [["Spot", "Witch-light from above", 10, 55, 4.0, Color(0.7, 1.0, 0.35), 10.0, 1.6, 45, 0.2],
				["Spot", "Blood-red rim", 170, 15, 4.0, Color(1.0, 0.3, 0.15), 4.0, 1.3, 50, 0.15]]}],
		["Frazetta: blood-red dusk", {"ambient": 0.15, "amb_color": Color(0.25, 0.1, 0.1),
			"env": {"fog": true, "fog_density": 0.03, "fog_color": Color(0.55, 0.15, 0.08), "saturation": 1.0, "contrast": 1.2, "show_sky": true,
				"bg_color": Color(0.3, 0.06, 0.04), "sky_top": Color(0.12, 0.04, 0.06), "sky_horizon": Color(0.95, 0.25, 0.1)},
			"lights": [["Directional", "Setting sun", 150, 6, 10, Color(1.0, 0.35, 0.15), 2.8, 1.2, 0, 0.03],
				["Spot", "Dusky violet fill", -30, 20, 5.0, Color(0.45, 0.35, 0.6), 1.5, 1.2, 70, 0.5]]}],
	]


func _apply_light_spec(spec: Dictionary) -> void:
	_clear_lights()
	for l in spec.lights:
		_add_light(l[0], l[1], l[2], l[3], l[4], l[5], l[6], l[7], l[8], l[9])
	env_state.ambient = spec.ambient
	env_state["amb_color_on"] = spec.has("amb_color")
	if spec.has("amb_color"):
		env_state["amb_color"] = spec.amb_color
	env_state.saturation = 1.0
	env_state.contrast = 1.0
	if not spec.has("env"):
		env_state.fog = false
	for k in spec.get("env", {}):
		env_state[k] = spec.env[k]
	sel_light = 0 if lights.size() > 0 else -1
	_apply_env()
	live_gen += 1


# =========================================================================
# Dynamic-perspective camera shots and full scene recipes
# =========================================================================

const PERSPECTIVE_SHOTS := [
	["Three-point, looking down", 30, -50, 1.5, 0.5, 20, 0],
	["Three-point, looking up", 25, 55, 1.2, 0.6, 16, 0],
	["Two-point, eye level", 45, 0, 1.4, 0.55, 28, 0],
	["One-point, head-on", 0, 0, 1.3, 0.55, 24, 0],
	["Fist toward the viewer (wide, close)", 10, 10, 0.75, 0.62, 14, 0],
	["Extreme wide (14mm)", 30, 15, 1.1, 0.55, 14, 0],
	["Tilted three-point", -25, 35, 1.0, 0.6, 18, 16],
	["Tele compression (200mm)", 15, 3, 1.0, 0.55, 200, 0],
	["Bird's-eye over the shoulder", 150, -60, 1.3, 0.6, 24, 0],
]

## [name, camera preset [name, yaw, pitch, frame, aim, focal, roll], light name, filter]
const SCENE_RECIPES := [
	["Heroic dawn", ["", 20, 25, 1.05, 0.55, 28, 0], "Golden hour: warm sun, cool shadows", "None"],
	["Villain's reveal", ["", -20, 30, 0.6, 0.72, 24, -8], "Stage spotlight in the dark", "Noir"],
	["Noir alley", ["", -30, -20, 0.8, 0.65, 35, -12], "Lamplit street at night", "Noir"],
	["Campfire story", ["", 30, 5, 0.6, 0.7, 50, 0], "Firelight at night", "None"],
	["Moonlit stalker", ["", 150, -10, 1.0, 0.6, 50, 0], "Moonlight", "Cool night"],
	["Silhouette at sunset", ["", 0, 10, 1.2, 0.5, 85, 0], "Backlit (contre-jour)", "None"],
	["Splash page power-up", ["", 15, 45, 1.1, 0.6, 16, 0], "Magic glow from the hands", "None"],
	["Value study", ["", 30, -5, 1.1, 0.55, 50, 0], "Overcast: soft, even daylight", "3 values"],
	["Souls at the Acheron", ["", 0, 4, 1.6, 0.55, 35, 0], "Underworld halo (Acheron painting)", "None"],
	["Frazetta: triumph from below", ["", 15, 30, 1.1, 0.55, 24, 0], "Frazetta: molten rim on umber", "Umber oil (Frazetta)"],
	["Frazetta: silhouette on the ridge", ["", 160, 12, 1.3, 0.5, 35, 0], "Frazetta: stormy amber backlight (silhouette)", "Umber oil (Frazetta)"],
	["Frazetta: sorcery close-up", ["", -20, 15, 0.7, 0.65, 35, -6], "Frazetta: sickly sorcery green", "Umber oil (Frazetta)"],
	["Frazetta: duel at blood-red dusk", ["", 40, 8, 1.2, 0.55, 28, 0], "Frazetta: blood-red dusk", "Umber oil (Frazetta)"],
	["Frazetta: firelit brute", ["", 10, 20, 0.8, 0.62, 28, 4], "Frazetta: firelit from below", "Umber oil (Frazetta)"],
]


# =========================================================================
# Filters: applied on screen and to captures
# =========================================================================

const FILTERS := ["None", "Black & white", "Noir", "Sepia", "High contrast", "2 values (notan)", "3 values", "5 values",
	"Squint (blur + grey)", "Cool night", "Warm golden", "Comic ink", "Faded print", "Inverted (check shapes)", "Line art", "Line art + tone", "Umber oil (Frazetta)",
	"Oil paint", "Palette knife", "Painterly (Sargent-inspired)", "Watercolor", "Dry brush", "Poster edges", "Cutout", "Halftone", "Charcoal sketch", "Pastel chalk"]
var filter_params := {"strength": 1.0, "brush": 0.45, "edges": 0.5, "vivid": 0.0, "warmth": 0.0}
var filter_idx := 0
var filter_mat: ShaderMaterial

const FILTER_SHADER := """
shader_type canvas_item;
uniform int mode = 0;
uniform float strength = 1.0;
uniform float brush = 0.45;   // brush size: 0 small .. 1 big
uniform float edges = 0.5;    // edge / detail emphasis
uniform float vivid = 0.0;    // -1 muted .. 1 vivid
uniform float warmth = 0.0;   // -1 cool .. 1 warm
float lum(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }
float rand(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(rand(i), rand(i + vec2(1.0, 0.0)), f.x), mix(rand(i + vec2(0.0, 1.0)), rand(i + vec2(1.0, 1.0)), f.x), f.y);
}
// Kuwahara: mean colour of the calmest of four quadrants -> flat painted strokes that keep edges.
vec3 kuwahara(sampler2D t, vec2 uv, vec2 px, int r) {
	vec3 m[4]; vec3 s2[4];
	for (int k = 0; k < 4; k++) { m[k] = vec3(0.0); s2[k] = vec3(0.0); }
	float n = float((r + 1) * (r + 1));
	for (int j = 0; j <= r; j++) {
		for (int i = 0; i <= r; i++) {
			vec3 a = texture(t, uv + vec2(float(-i), float(-j)) * px).rgb; m[0] += a; s2[0] += a * a;
			vec3 b = texture(t, uv + vec2(float(i), float(-j)) * px).rgb; m[1] += b; s2[1] += b * b;
			vec3 c = texture(t, uv + vec2(float(-i), float(j)) * px).rgb; m[2] += c; s2[2] += c * c;
			vec3 d = texture(t, uv + vec2(float(i), float(j)) * px).rgb; m[3] += d; s2[3] += d * d;
		}
	}
	float best = 1e9; vec3 res = vec3(0.0);
	for (int k = 0; k < 4; k++) {
		vec3 mu = m[k] / n;
		vec3 v = abs(s2[k] / n - mu * mu);
		float sv = v.r + v.g + v.b;
		if (sv < best) { best = sv; res = mu; }
	}
	return res;
}
vec2 grad(sampler2D t, vec2 uv, vec2 px) {
	float gx = lum(texture(t, uv + vec2(px.x, 0.0)).rgb) - lum(texture(t, uv - vec2(px.x, 0.0)).rgb);
	float gy = lum(texture(t, uv + vec2(0.0, px.y)).rgb) - lum(texture(t, uv - vec2(0.0, px.y)).rgb);
	return vec2(gx, gy);
}
vec3 blur(sampler2D t, vec2 uv, vec2 px) {
	vec3 s = vec3(0.0);
	for (int x = -3; x <= 3; x++) for (int y = -3; y <= 3; y++) s += texture(t, uv + vec2(float(x), float(y)) * px * 2.5).rgb;
	return s / 49.0;
}
// ---- perspective warp (applied before the filter; output pixel -> where to read the render) ----
uniform int warp_mode = 0;          // 0 off, 1 three-point, 2 four-point, 3 five-point
uniform float warp_amt = 0.0;       // -1 .. 1
uniform float warp_vcurve = 0.0;    // four-point: how much verticals bend too (top / bottom points)
uniform vec2 warp_vp = vec2(0.5, 0.5);   // vanishing point / centre, in the frame (0..1)
uniform float warp_zoom = 1.0;      // > 1 pulls in to hide the empty edges
uniform vec4 warp_frame = vec4(0.0, 0.0, 1.0, 1.0);  // the shot frame inside the texture (pos, size)
uniform float warp_aspect = 1.5;
vec2 warp_uv(vec2 uv) {
	if (warp_mode == 0 || abs(warp_amt) < 0.0001 && abs(warp_vcurve) < 0.0001) { return uv; }
	vec2 f = (uv - warp_frame.xy) / warp_frame.zw;          // 0..1 inside the shot frame
	vec2 d = (f - warp_vp) * vec2(warp_aspect, 1.0) / warp_zoom;
	vec2 s = d;
	if (warp_mode == 1) {
		// three-point: verticals lean toward a vanishing point straight above (amount > 0, worm's-eye)
		// or below (amount < 0, bird's-eye) the chosen point; horizontals stay level
		s.x = d.x * (1.0 - warp_amt * 1.6 * d.y);
	} else if (warp_mode == 2) {
		// four-point (curvilinear): horizontals bow into arcs that run to vanishing points left and right
		// of the chosen point; "vertical curve" bends the verticals toward points above and below
		s.y = d.y * (1.0 + warp_amt * 1.2 * d.x * d.x);
		s.x = d.x * (1.0 + warp_amt * 0.35 * d.x * d.x + warp_vcurve * 1.2 * d.y * d.y);
	} else {
		// five-point: fisheye - every straight line bows around the centre point
		float r2 = dot(d, d);
		s = d * (1.0 + warp_amt * 0.9 * r2 + warp_amt * warp_amt * 0.15 * r2 * r2);
	}
	vec2 fo = s / vec2(warp_aspect, 1.0) + warp_vp;
	return warp_frame.xy + fo * warp_frame.zw;
}
void fragment() {
	vec2 wu = warp_uv(UV);
	bool warp_out = wu.x < 0.0 || wu.y < 0.0 || wu.x > 1.0 || wu.y > 1.0;
	wu = clamp(wu, vec2(0.0), vec2(1.0));
	vec3 c = texture(TEXTURE, wu).rgb;
	vec3 o = c;
	float l = lum(c);
	vec2 px = TEXTURE_PIXEL_SIZE;
	if (mode == 1) { o = vec3(l); }
	else if (mode == 2) {
		float n = smoothstep(0.18, 0.62, l);
		vec2 d = wu - 0.5;
		n *= 1.0 - dot(d, d) * 1.6;
		n += (rand(wu * 917.0) - 0.5) * 0.06;
		o = vec3(n);
	}
	else if (mode == 3) { o = vec3(l * 1.07, l * 0.92, l * 0.72); }
	else if (mode == 4) { o = clamp((c - 0.5) * 1.8 + 0.5, 0.0, 1.0); }
	else if (mode == 5) { o = vec3(step(0.42, l)); }
	else if (mode == 6) { o = vec3(l < 0.3 ? 0.12 : (l < 0.6 ? 0.5 : 0.9)); }
	else if (mode == 7) { o = vec3(floor(l * 5.0) / 4.0); }
	else if (mode == 8) { o = vec3(lum(blur(TEXTURE, wu, px))); }
	else if (mode == 9) { o = vec3(l * 0.55, l * 0.7, l * 1.05) + c * 0.25; }
	else if (mode == 10) { o = c * vec3(1.12, 0.98, 0.78); }
	else if (mode == 11) {
		float gx = lum(texture(TEXTURE, wu + vec2(px.x, 0.0)).rgb) - lum(texture(TEXTURE, wu - vec2(px.x, 0.0)).rgb);
		float gy = lum(texture(TEXTURE, wu + vec2(0.0, px.y)).rgb) - lum(texture(TEXTURE, wu - vec2(0.0, px.y)).rgb);
		float edge = smoothstep(0.08, 0.2, length(vec2(gx, gy)));
		vec3 flt = floor(c * 4.0 + 0.5) / 4.0;
		o = mix(flt, vec3(0.05), edge);
	}
	else if (mode == 12) { o = mix(vec3(l), c, 0.45) * 0.85 + vec3(0.08, 0.07, 0.05); }
	else if (mode == 13) { o = 1.0 - c; }
	else if (mode == 14 || mode == 15) {
		float e = 0.0;
		for (int k = 1; k <= 2; k++) {
			vec2 q = px * float(k);
			float tl = lum(texture(TEXTURE, wu + vec2(-q.x, -q.y)).rgb), t = lum(texture(TEXTURE, wu + vec2(0.0, -q.y)).rgb), tr = lum(texture(TEXTURE, wu + vec2(q.x, -q.y)).rgb);
			float ml = lum(texture(TEXTURE, wu + vec2(-q.x, 0.0)).rgb), mr = lum(texture(TEXTURE, wu + vec2(q.x, 0.0)).rgb);
			float bl = lum(texture(TEXTURE, wu + vec2(-q.x, q.y)).rgb), b = lum(texture(TEXTURE, wu + vec2(0.0, q.y)).rgb), br = lum(texture(TEXTURE, wu + vec2(q.x, q.y)).rgb);
			float gx = -tl - 2.0 * ml - bl + tr + 2.0 * mr + br;
			float gy = -tl - 2.0 * t - tr + bl + 2.0 * b + br;
			e = max(e, length(vec2(gx, gy)) / float(k));
		}
		float ink = smoothstep(0.08, 0.3, e);
		vec3 paper = mode == 14 ? vec3(1.0) : vec3(floor(l * 3.0 + 0.5) / 3.0 * 0.35 + 0.65);
		o = mix(paper, vec3(0.06), ink);
	}
	else if (mode == 16) {   // umber oil: shadows sink into warm brown, warm lights, soft paint, vignette
		vec3 warm = c * vec3(1.15, 0.95, 0.72);
		vec3 g = mix(vec3(0.16, 0.09, 0.05), warm, smoothstep(0.02, 0.75, l));
		g = mix(g, blur(TEXTURE, wu, px * 0.6) * vec3(1.1, 0.92, 0.7), 0.25);
		vec2 dv = wu - 0.5;
		o = clamp(g * (1.0 - dot(dv, dv) * 1.1), 0.0, 1.0);
	}
	else if (mode == 17) {   // oil paint
		o = kuwahara(TEXTURE, wu, px, int(mix(2.0, 8.0, brush)));
	}
	else if (mode == 18) {   // palette knife: big flat facets smeared along the form, ridges catch light
		int r = int(mix(4.0, 10.0, brush));
		vec3 k = kuwahara(TEXTURE, wu, px * 1.5, r);
		vec2 g = grad(TEXTURE, wu, px * 3.0);
		vec2 dir = length(g) > 1e-4 ? normalize(vec2(-g.y, g.x)) : vec2(1.0, 0.0);
		vec3 sm = vec3(0.0);
		for (int i = -4; i <= 4; i++) sm += kuwahara(TEXTURE, wu + dir * px * float(i) * mix(2.0, 5.0, brush), px * 1.5, 3);
		sm /= 9.0;
		o = mix(k, sm, 0.55);
		o = floor(o * 9.0 + 0.5) / 9.0 * 0.35 + o * 0.65;
		float ridge = smoothstep(0.04, 0.16, length(g)) * edges;
		o += vec3(0.12) * ridge * (vnoise(wu / px * 0.08) > 0.5 ? 1.0 : -0.6);
	}
	else if (mode == 19) {   // painterly, Sargent-inspired: big simplified value masses, loaded broken edges, crisp dark accents
		vec2 jit = (vec2(vnoise(wu / px * 0.05), vnoise(wu / px * 0.05 + 17.0)) - 0.5) * px * mix(2.0, 9.0, brush);
		vec3 k = kuwahara(TEXTURE, wu + jit, px, int(mix(3.0, 7.0, brush)));
		float kl = lum(k);
		float massed = floor(kl * 5.0 + 0.5) / 5.0;
		vec3 shaped = k * (mix(kl, massed, 0.55) / max(kl, 0.001));
		shaped = mix(shaped * vec3(0.92, 0.95, 1.08), shaped * vec3(1.08, 1.0, 0.9), smoothstep(0.25, 0.75, kl));   // cool shadows, warm lights
		float e = length(grad(TEXTURE, wu, px * 2.0));
		float accent = smoothstep(0.12, 0.35, e) * smoothstep(0.45, 0.15, kl) * edges;
		o = mix(shaped, shaped * 0.35, accent);
		o += (vnoise(wu / px * 0.25) - 0.5) * 0.04;
	}
	else if (mode == 20) {   // watercolor
		vec3 b = blur(TEXTURE, wu, px * mix(0.4, 1.2, brush));
		vec3 k = floor(b * 6.0 + 0.5) / 6.0;
		float e = length(grad(TEXTURE, wu, px * 2.0));
		float bleed = vnoise(wu / px * 0.03);
		o = mix(vec3(1.0), k, 0.85 + bleed * 0.15);
		o *= 1.0 - smoothstep(0.05, 0.25, e) * 0.35 * edges;
		o *= 0.94 + rand(floor(wu / px / 2.0)) * 0.06;
	}
	else if (mode == 21) {   // dry brush
		vec3 k = kuwahara(TEXTURE, wu, px, int(mix(2.0, 5.0, brush)));
		float streak = vnoise(vec2(wu.x / px.x * 0.02, wu.y / px.y * 0.6));
		o = mix(k, k * (0.75 + streak * 0.5), 0.6);
	}
	else if (mode == 22) {   // poster edges
		vec3 k = floor(blur(TEXTURE, wu, px * 0.3) * 5.0 + 0.5) / 5.0;
		float e = length(grad(TEXTURE, wu, px));
		o = mix(k, vec3(0.03), smoothstep(0.06, 0.2, e) * edges);
	}
	else if (mode == 23) {   // cutout
		vec3 k = kuwahara(TEXTURE, wu, px * 1.5, int(mix(3.0, 8.0, brush)));
		o = floor(k * 4.0 + 0.5) / 4.0;
	}
	else if (mode == 24) {   // halftone
		float cell = mix(4.0, 14.0, brush);
		vec2 p = wu / px;
		vec2 cc = (floor(p / cell) + 0.5) * cell;
		float lv = lum(texture(TEXTURE, cc * px).rgb);
		float rr = (1.0 - lv) * cell * 0.7;
		o = vec3(length(p - cc) < rr ? 0.05 : 0.97);
	}
	else if (mode == 25) {   // charcoal
		float e = length(grad(TEXTURE, wu, px * 1.5));
		float grain = rand(floor(wu / px)) * 0.25 + vnoise(wu / px * 0.15) * 0.2;
		float tone = smoothstep(0.85, 0.15, l + grain * 0.3);
		float ink = max(smoothstep(0.05, 0.25, e) * edges * 1.4, tone * 0.75);
		o = mix(vec3(0.95, 0.93, 0.88), vec3(0.08), clamp(ink, 0.0, 1.0));
	}
	else if (mode == 26) {   // pastel chalk
		vec3 k = kuwahara(TEXTURE, wu, px, int(mix(2.0, 5.0, brush)));
		k = mix(k, vec3(1.0), 0.15);
		float tooth = step(0.35, vnoise(wu / px * 0.5) + vnoise(wu / px * 0.13) * 0.5);
		o = mix(vec3(0.82, 0.8, 0.76), k, 0.55 + tooth * 0.45);
	}
	if (mode > 0) {
		float ol = lum(o);
		o = mix(vec3(ol), o, 1.0 + vivid);
		o *= vec3(1.0 + warmth * 0.12, 1.0, 1.0 - warmth * 0.12);
	}
	COLOR = vec4(mix(c, clamp(o, 0.0, 1.0), strength), 1.0);
	if (warp_out) { COLOR = vec4(0.05, 0.05, 0.06, 1.0); }
}
"""


# ---- Perspective warp: bend the rendered picture into 3-, 4- or 5-point perspective ----
const WARP_MODES := ["Off", "3-point (verticals converge)", "4-point (curved horizon)", "5-point (fisheye)"]
var warp := {"mode": 0, "amt": 0.5, "vcurve": 0.0, "vx": 0.5, "vy": 0.5, "zoom": 1.0, "marker": true}


func _warp_on() -> bool:
	return int(warp.mode) > 0 and (absf(float(warp.amt)) > 0.0001 or absf(float(warp.vcurve)) > 0.0001)


func _apply_warp() -> void:
	_ensure_filter()
	filter_mat.set_shader_parameter("warp_mode", int(warp.mode))
	filter_mat.set_shader_parameter("warp_amt", float(warp.amt))
	filter_mat.set_shader_parameter("warp_vcurve", float(warp.vcurve) if int(warp.mode) == 2 else 0.0)
	filter_mat.set_shader_parameter("warp_vp", Vector2(warp.vx, warp.vy))
	filter_mat.set_shader_parameter("warp_zoom", float(warp.zoom))
	var sz := view_container.size if view_container else Vector2(1, 1)
	sz = sz.max(Vector2.ONE)
	var r := _frame_rect(sz)
	filter_mat.set_shader_parameter("warp_frame", Vector4(r.position.x / sz.x, r.position.y / sz.y, r.size.x / sz.x, r.size.y / sz.y))
	filter_mat.set_shader_parameter("warp_aspect", r.size.x / maxf(1.0, r.size.y))
	if filter_idx == 0:
		filter_mat.set_shader_parameter("mode", 0)
	view_container.material = filter_mat if filter_idx > 0 or _warp_on() else null
	if overlay:
		overlay.queue_redraw()
	_bump_live()


func _warp_ui(box: Control) -> void:
	UIKit.option(box, "Perspective", WARP_MODES, int(warp.mode), func(i: int) -> void:
		warp.mode = i
		if i == 3 and absf(float(warp.amt)) < 0.05:
			warp.amt = 0.5
		_apply_warp()
		_build_cam_quick())
	if int(warp.mode) == 0:
		UIKit.note(box, "Bends the whole picture like a drawn perspective grid. 3-point leans the verticals to a point above or below, 4-point curves the horizon toward points left and right, 5-point is a full fisheye around the centre point. Captures get it too.")
		return
	var lab := "Convergence (− looking down · + looking up)" if int(warp.mode) == 1 else ("Horizon curve" if int(warp.mode) == 2 else "Fisheye (− pinch · + bulge)")
	UIKit.slider(box, lab, -1.0, 1.0, 0.01, float(warp.amt), func(v: float) -> void:
		warp.amt = v
		_apply_warp())
	if int(warp.mode) == 2:
		UIKit.slider(box, "Vertical curve (top & bottom points)", -1.0, 1.0, 0.01, float(warp.vcurve), func(v: float) -> void:
			warp.vcurve = v
			_apply_warp())
	var vp_lab := "Vanishing point" if int(warp.mode) == 1 else ("Horizon / centre" if int(warp.mode) == 2 else "Centre point")
	UIKit.slider(box, vp_lab + " ← →", 0.0, 1.0, 0.005, float(warp.vx), func(v: float) -> void:
		warp.vx = v
		_apply_warp())
	UIKit.slider(box, vp_lab + " ↑ ↓", 0.0, 1.0, 0.005, float(warp.vy), func(v: float) -> void:
		warp.vy = v
		_apply_warp())
	UIKit.slider(box, "Zoom (hide empty edges)", 0.5, 2.0, 0.01, float(warp.zoom), func(v: float) -> void:
		warp.zoom = v
		_apply_warp())
	UIKit.check(box, "Show the vanishing points", bool(warp.marker), func(b: bool) -> void:
		warp.marker = b
		overlay.queue_redraw())
	var r := UIKit.row(box)
	UIKit.button(r, "Centre points", func() -> void:
		warp.vx = 0.5
		warp.vy = 0.5
		_apply_warp()
		_build_cam_quick())
	UIKit.button(r, "Reset", func() -> void:
		warp = {"mode": int(warp.mode), "amt": 0.5, "vcurve": 0.0, "vx": 0.5, "vy": 0.5, "zoom": 1.0, "marker": warp.marker}
		_apply_warp()
		_build_cam_quick())
	UIKit.note(box, "Tip: a wide lens (Camera → field of view) plus a little warp reads most dynamic. Hold Ctrl and drag in the view to move the point.")


## Where the warp's points sit on screen (for the overlay): [centre / main point, other points...]
func _warp_points(r: Rect2) -> Array:
	var c := r.position + Vector2(float(warp.vx), float(warp.vy)) * r.size
	var pts := [c]
	var a := float(warp.amt)
	match int(warp.mode):
		1:
			if absf(a) > 0.01:
				# verticals meet where 1 - k·dy = 0 -> dy = 1 / (1.6 a) (frame heights)
				pts.append(Vector2(c.x, c.y - r.size.y / (1.6 * a) * 0.5))
		2:
			pts.append(Vector2(r.position.x - r.size.x * 0.15, c.y))
			pts.append(Vector2(r.end.x + r.size.x * 0.15, c.y))
			if absf(float(warp.vcurve)) > 0.01:
				pts.append(Vector2(c.x, r.position.y - r.size.y * 0.15))
				pts.append(Vector2(c.x, r.end.y + r.size.y * 0.15))
		3:
			for v in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
				pts.append(c + v * r.size * 0.62)
	return pts


func _draw_warp_overlay(r: Rect2) -> void:
	if not _warp_on() or not bool(warp.marker) or capturing:
		return
	var pts := _warp_points(r)
	var col := Color(1.0, 0.55, 0.2, 0.9)
	var c: Vector2 = pts[0]
	for i in range(1, pts.size()):
		overlay.draw_line(c, pts[i], Color(col, 0.35), 1.0)
		overlay.draw_circle(pts[i], 5.0, col)
	overlay.draw_arc(c, 9.0, 0, TAU, 24, col, 2.0)
	overlay.draw_line(c - Vector2(14, 0), c + Vector2(14, 0), col, 1.5)
	overlay.draw_line(c - Vector2(0, 14), c + Vector2(0, 14), col, 1.5)
	if int(warp.mode) == 1 or int(warp.mode) == 2:
		overlay.draw_line(Vector2(r.position.x, c.y), Vector2(r.end.x, c.y), Color(col, 0.4), 1.0)


func _ensure_filter() -> void:
	if filter_mat:
		return
	var sh := Shader.new()
	sh.code = FILTER_SHADER
	filter_mat = ShaderMaterial.new()
	filter_mat.shader = sh


func _set_filter(i: int) -> void:
	_ensure_filter()
	filter_idx = clampi(i, 0, FILTERS.size() - 1)
	filter_mat.set_shader_parameter("mode", filter_idx)
	for k in filter_params:
		filter_mat.set_shader_parameter(k, filter_params[k])
	view_container.material = filter_mat if filter_idx > 0 or _warp_on() else null
	_apply_warp()
	_status("Filter: " + String(FILTERS[filter_idx]) + (" (also applied to captures)" if filter_idx > 0 else ""))


## Run a captured image through the current filter.
func _filter_image(img: Image) -> Image:
	if filter_idx == 0 and not _warp_on():
		return img
	_ensure_filter()
	# the capture is already cropped to the shot frame
	filter_mat.set_shader_parameter("warp_frame", Vector4(0, 0, 1, 1))
	filter_mat.set_shader_parameter("warp_aspect", float(img.get_width()) / maxf(1.0, float(img.get_height())))
	var vp := SubViewport.new()
	vp.size = img.get_size()
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var tr := TextureRect.new()
	tr.texture = ImageTexture.create_from_image(img)
	tr.size = Vector2(img.get_size())
	tr.material = filter_mat
	vp.add_child(tr)
	add_child(vp)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var out := vp.get_texture().get_image()
	vp.queue_free()
	_apply_warp()   # back to the live view's frame
	return out if out and not out.is_empty() else img


# =========================================================================
# DAZ Studio poses (.duf): browse your DAZ library with its own thumbnails and
# apply poses/hand poses to DAZ (Genesis) figures exported to FBX/GLB.
# =========================================================================

var daz_dir := ""
var daz_folders: Array = []     # folders containing .duf poses
var daz_folder := 0

## Genesis rotation orders (DAZ applies them in this order); default YZX.
const DAZ_ORDER := {"Shldr": "XYZ", "Forearm": "XZY", "Hand": "XYZ", "Carpal": "XYZ", "Thumb": "XYZ", "Index": "XYZ", "Mid": "XYZ",
	"Ring": "XYZ", "Pinky": "XYZ", "Collar": "XYZ"}


func _daz_scan() -> void:
	daz_folders.clear()
	if daz_dir == "" or not DirAccess.dir_exists_absolute(daz_dir):
		return
	var stack := [daz_dir]
	var seen := 0
	while not stack.is_empty() and seen < 6000:
		var d: String = stack.pop_back()
		var da := DirAccess.open(d)
		if da == null:
			continue
		var has := 0
		for f in da.get_files():
			seen += 1
			if f.to_lower().ends_with(".duf"):
				has += 1
		if has > 0 and (d.to_lower().contains("pose") or d.to_lower().contains("hand")):
			daz_folders.append(d)
		for sd in da.get_directories():
			if not sd.begins_with("."):
				stack.append(d.path_join(sd))
	daz_folders.sort()


func _daz_files(folder: String) -> Array:
	var out := []
	var da := DirAccess.open(folder)
	if da == null:
		return out
	for f in da.get_files():
		if f.to_lower().ends_with(".duf"):
			out.append(folder.path_join(f))
	out.sort()
	return out


func _daz_thumb(duf: String) -> Texture2D:
	for cand in [duf + ".png", duf.get_basename() + ".png", duf.get_basename() + ".tip.png"]:
		if FileAccess.file_exists(cand):
			var img := Image.load_from_file(cand)
			if img:
				return ImageTexture.create_from_image(img)
	return null


func _daz_read(duf: String) -> Dictionary:
	var txt := ""
	var f := FileAccess.open(duf, FileAccess.READ)
	if f == null:
		return {}
	var head := f.get_buffer(2)
	f.close()
	if head.size() == 2 and head[0] == 0x1f and head[1] == 0x8b:
		var raw := FileAccess.get_file_as_bytes(duf)
		var un := raw.decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
		txt = un.get_string_from_utf8()
	else:
		txt = FileAccess.get_file_as_string(duf)
	var d = JSON.parse_string(txt)
	return d if d is Dictionary else {}


## {bone: {"rotation": Vector3 deg, "translation": Vector3}} from a .duf pose file.
func _daz_channels(duf: String) -> Dictionary:
	var d := _daz_read(duf)
	var out := {}
	var anims: Array = d.get("scene", {}).get("animations", [])
	for a in anims:
		var url := String(a.get("url", ""))
		var keys: Array = a.get("keys", [])
		if keys.is_empty():
			continue
		var val = keys[-1][1] if (keys[-1] as Array).size() > 1 else null
		if not (val is float or val is int):
			continue
		# e.g. name://@selection/lShldrBend:?rotation/z/value
		var tail := url.get_slice("@selection", 1)
		tail = tail.trim_prefix("/").trim_prefix("#")
		var bone := tail.get_slice(":", 0)
		var chan := tail.get_slice("?", 1)
		var kind := chan.get_slice("/", 0)
		var axis := chan.get_slice("/", 1)
		if bone == "" or not (kind in ["rotation", "translation"]) or not (axis in ["x", "y", "z"]):
			continue
		if not out.has(bone):
			out[bone] = {"rotation": Vector3.ZERO, "translation": Vector3.ZERO}
		var v: Vector3 = out[bone][kind]
		v["xyz".find(axis)] = float(val)
		out[bone][kind] = v
	return out


func _daz_euler_order(bone: String) -> int:
	for k in DAZ_ORDER:
		if bone.contains(k):
			match String(DAZ_ORDER[k]):
				"XYZ": return EULER_ORDER_XYZ
				"XZY": return EULER_ORDER_XZY
	return EULER_ORDER_YZX


func _daz_apply(m: Dictionary, duf: String) -> void:
	var skel := _main_skeleton(m)
	if skel == null:
		_status("Pick a rigged character first.")
		return
	var ch := _daz_channels(duf)
	if ch.is_empty():
		_status("No pose data found in " + duf.get_file())
		return
	var hit := 0
	var fingers_only := true
	for bone in ch:
		var b := skel.find_bone(bone)
		if b < 0:
			continue
		hit += 1
		if not (bone.contains("Thumb") or bone.contains("Index") or bone.contains("Mid") or bone.contains("Ring") or bone.contains("Pinky") or bone.contains("Carpal")):
			fingers_only = false
	if hit == 0:
		_status("%s is a DAZ pose for Genesis figures, and %s doesn't use DAZ joint names. Load a DAZ figure exported from DAZ Studio (File → Export → FBX), pose it here, then 'Save current pose to My poses' to reuse it on any character." % [duf.get_file(), m.name])
		return
	if m.anim:
		(m.anim as AnimationPlayer).stop()
	if not fingers_only:
		for s in m.skeletons:
			(s as Skeleton3D).reset_bone_poses()
	for bone in ch:
		var b := skel.find_bone(bone)
		if b < 0:
			continue
		var r: Vector3 = ch[bone].rotation
		var q := Basis.from_euler(Vector3(deg_to_rad(r.x), deg_to_rad(r.y), deg_to_rad(r.z)), _daz_euler_order(bone)).get_rotation_quaternion()
		skel.set_bone_pose_rotation(b, skel.get_bone_rest(b).basis.get_rotation_quaternion() * q)
		var t: Vector3 = ch[bone].translation
		if t != Vector3.ZERO:
			skel.set_bone_pose_position(b, skel.get_bone_rest(b).origin + t * 0.01)
	m["pose_name"] = "DAZ: " + duf.get_file().get_basename()
	m["pose_dict"] = _frame_as_pose(m)
	_status("Applied %s (%d joints). It's now a normal pose: mix it, mirror it or save it to My poses." % [duf.get_file(), hit])


func _daz_section(box: Control, m: Dictionary) -> void:
	var r := UIKit.row(box)
	UIKit.button(r, "Choose DAZ library folder…" if daz_dir == "" else "Change DAZ folder…", func() -> void:
		_open_dialog(FileDialog.FILE_MODE_OPEN_DIR, [], func(p: String) -> void:
			daz_dir = p
			_daz_scan()
			_save_settings()
			_build_pose_quick()))
	if daz_dir == "":
		UIKit.note(box, "Usually Documents\\DAZ 3D\\Studio\\My Library or C:\\Users\\Public\\Documents\\My DAZ 3D Library.")
		return
	if daz_folders.is_empty():
		_daz_scan()
	if daz_folders.is_empty():
		UIKit.note(box, "No pose folders (.duf) found under " + daz_dir)
		return
	var names := []
	for f in daz_folders:
		names.append(String(f).substr(daz_dir.length()).trim_prefix("/").trim_prefix("\\"))
	daz_folder = clampi(daz_folder, 0, daz_folders.size() - 1)
	UIKit.option(box, "Folder", names, daz_folder, func(i: int) -> void:
		daz_folder = i
		_build_pose_quick())
	var g := _grid(box, 3)
	var files := _daz_files(daz_folders[daz_folder])
	for k in mini(files.size(), 90):
		var duf: String = files[k]
		var b := _tile(g, duf.get_file().get_basename(), func() -> void:
			if m != null:
				_daz_apply(m, duf)
				_build_pose_quick(), 150)
		var tex := _daz_thumb(duf)
		if tex:
			b.icon = tex
	if files.size() > 90:
		UIKit.note(box, "Showing the first 90 of %d." % files.size())
	UIKit.note(box, "DAZ poses use Genesis joint names, so they apply to DAZ figures exported from DAZ Studio. Save them to My poses to use them on any other character.")


# =========================================================================
# Game-rip cleanup: many fighting/console game rips bundle a model's
# low-detail copy (LOD) and alternate forms (e.g. a ball/vehicle form)
# with the main body. Detect those and hide them, with a one-click restore.
# =========================================================================

func _mesh_stats(m: Dictionary, part: Dictionary) -> Dictionary:
	var mi: MeshInstance3D = part.node
	var holder: Node3D = m.node
	var mesh := mi.mesh
	var verts := 0
	var sum := Vector3.ZERO
	var pts := PackedVector3Array()
	var bones := {}
	var skel: Skeleton3D = mi.get_node_or_null(mi.skeleton) as Skeleton3D if mi.skin else null
	for s in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		verts += v.size()
		pts.append_array(v)
		if mi.skin and arr[Mesh.ARRAY_BONES] != null and arr[Mesh.ARRAY_WEIGHTS] != null:
			var bi = arr[Mesh.ARRAY_BONES]
			var bw = arr[Mesh.ARRAY_WEIGHTS]
			var per: int = (bi as Array).size() / maxi(v.size(), 1) if bi is Array else (bi.size() / maxi(v.size(), 1))
			for k in range(0, bi.size(), maxi(per, 1)):
				for q in per:
					if float(bw[k + q]) > 0.01:
						var sb: int = int(bi[k + q])
						var name := ""
						if sb < mi.skin.get_bind_count():
							name = String(mi.skin.get_bind_name(sb))
							if name == "" and skel:
								var bb := mi.skin.get_bind_bone(sb)
								name = skel.get_bone_name(bb) if bb >= 0 and bb < skel.get_bone_count() else str(sb)
						bones[name] = int(bones.get(name, 0)) + 1
	if verts == 0:
		return {}
	for p in pts:
		sum += p
	var c := sum / float(verts)
	var dsum := 0.0
	for p in pts:
		dsum += p.distance_to(c)
	var r := dsum / float(verts)
	var dev := 0.0
	for p in pts:
		dev += absf(p.distance_to(c) - r)
	var sph := (dev / float(verts)) / maxf(r, 0.000001)
	var xf := holder.global_transform.affine_inverse() * mi.global_transform
	if mi.skin:
		xf = holder.global_transform.affine_inverse() * (mi.get_node(mi.skeleton) as Node3D).global_transform if mi.get_node_or_null(mi.skeleton) else xf
	var box: AABB = xf * mesh.get_aabb()
	var wp := PackedVector3Array()
	wp.resize(pts.size())
	var wsum := Vector3.ZERO
	for i in pts.size():
		wp[i] = xf * pts[i]
		wsum += wp[i]
	var wc := wsum / float(verts)
	var wr := 0.0
	for q in wp:
		wr += q.distance_to(wc)
	wr /= float(verts)
	var wdev := 0.0
	for q in wp:
		wdev += absf(q.distance_to(wc) - wr)
	return {"verts": verts, "sph": (wdev / float(verts)) / maxf(wr, 0.000001), "r": wr, "box": box, "bones": bones, "pts": wp}


func _rip_analysis(m: Dictionary) -> Dictionary:
	var parts: Array = m.get("parts", [])
	var st := {}
	for p in parts:
		var s := _mesh_stats(m, p)
		if not s.is_empty():
			st[p] = s
	# 1) alternate form: near-perfect spheres (ball forms) and pieces driven only by their bones
	var lo_y := INF
	var hi_y := -INF
	for p in st:
		lo_y = minf(lo_y, (st[p].box as AABB).position.y)
		hi_y = maxf(hi_y, (st[p].box as AABB).end.y)
	var height := maxf(hi_y - lo_y, 0.001)
	var alt := []
	var alt_bones := {}
	for p in st:
		var s: Dictionary = st[p]
		if s.sph < 0.03 and s.verts >= 60 and s.r >= height * 0.1:
			alt.append(p)
			for b in s.bones:
				alt_bones[b] = true
	if not alt.is_empty():
		var users := {}   # bone -> parts using it
		for p in st:
			for b in st[p].bones:
				if not users.has(b):
					users[b] = []
				users[b].append(p)
		for p in st:
			if p in alt:
				continue
			var bs: Dictionary = st[p].bones
			if bs.is_empty():
				continue
			var ok := true
			var touches := false
			for b in bs:
				if alt_bones.has(b):
					touches = true
					continue
				# a bone only used by parts that also touch the alternate-form bones
				for u in users[b]:
					var uses_alt := false
					for b2 in st[u].bones:
						if alt_bones.has(b2):
							uses_alt = true
					if not uses_alt:
						ok = false
			if ok and touches:
				alt.append(p)
	var lod := []   # low-detail copies: picked by hand with the piece picker (too varied to guess safely)
	return {"alt": alt, "lod": lod}


func _rip_cleanup(m: Dictionary, auto := false) -> void:
	var res := _rip_analysis(m)
	m["rip"] = res
	var n_alt: int = (res.alt as Array).size()
	var n_lod: int = (res.lod as Array).size()
	if auto and n_alt == 0:
		return
	# never let the guess hide most of the model (Kraven, Space Marine rigs: every piece looked "alternate")
	var vis_parts := 0
	for p in m.get("parts", []):
		if (p.node as Node3D).visible:
			vis_parts += 1
	if n_alt * 2 >= maxi(vis_parts, 1):
		res["alt"] = []
		m["rip"] = res
		if not auto:
			_status("%s: no clear alternate form to hide." % m.name)
		return
	for p in res.alt:
		(p.node as Node3D).visible = false
	for p in res.lod:
		(p.node as Node3D).visible = false
	if n_alt + n_lod > 0:
		m.erase("radii")
		_status("%s: hid %d piece%s of a bundled alternate form (e.g. a ball form). Scene → Pieces to swap forms or pick away other extras." %
			[m.name, n_alt, "" if n_alt == 1 else "s"])


func _rip_section(m: Dictionary) -> void:
	var res: Dictionary = m.get("rip", {})
	if res.is_empty():
		var r0 := UIKit.row(quick_box)
		UIKit.button(r0, "Find alternate forms (e.g. ball form)", func() -> void:
			_rip_cleanup(m)
			_build_quick_tab())
		return
	var alt: Array = res.alt.filter(func(p) -> bool: return is_instance_valid(p.node))
	var lod: Array = res.lod.filter(func(p) -> bool: return is_instance_valid(p.node))
	if alt.is_empty() and lod.is_empty():
		UIKit.note(quick_box, "No bundled alternate forms found.")
		return
	UIKit.note(quick_box, "Bundled alternate form: %d piece(s), hidden." % alt.size())
	var r := UIKit.row(quick_box)
	if not alt.is_empty():
		var showing_alt: bool = (alt[0].node as Node3D).visible
		UIKit.button(r, "Show main form" if showing_alt else "Show alternate form", func() -> void:
			var to_alt := not showing_alt
			for p in alt:
				(p.node as Node3D).visible = to_alt
			var alt_set := {}
			for p in alt:
				alt_set[p] = true
			for p in m.parts:
				if not alt_set.has(p) and not (p in lod):
					(p.node as Node3D).visible = not to_alt
			_build_quick_tab())
	UIKit.button(r, "Show everything", func() -> void:
		for p in m.parts:
			(p.node as Node3D).visible = true
		_build_quick_tab())
	UIKit.button(r, "Delete extras", func() -> void:
		for p in alt + lod:
			_delete_part(m, p)
		m.erase("rip")
		_build_quick_tab())



# ---- piece picker: click pieces in the view to hide/delete them ---------------

var piece_pick := false
var pick_hits: Array = []
var pick_idx := 0
var pick_pos := Vector2(-9999, -9999)
var pick_mat: StandardMaterial3D
var pick_cur: Dictionary = {}


func _pick_highlight(part: Dictionary) -> void:
	if not pick_cur.is_empty() and is_instance_valid(pick_cur.node):
		(pick_cur.node as MeshInstance3D).material_overlay = null
	pick_cur = part
	if part.is_empty():
		return
	if pick_mat == null:
		pick_mat = StandardMaterial3D.new()
		pick_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pick_mat.albedo_color = Color(1.0, 0.55, 0.1, 0.55)
		pick_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pick_mat.no_depth_test = true
	(part.node as MeshInstance3D).material_overlay = pick_mat


func _set_piece_pick(on: bool) -> void:
	piece_pick = on
	if not on:
		_pick_highlight({})
		pick_hits.clear()
	_status("Piece picker ON — click a piece of the selected model. Click again in the same spot for the piece behind it. H = hide, Delete = delete, Esc = done." if on else "Piece picker off.")


func _ray_hits_part(part: Dictionary, origin: Vector3, dir: Vector3, skel_xf: Transform3D) -> float:
	var mi: MeshInstance3D = part.node
	if not mi.is_visible_in_tree() or mi.mesh == null:
		return INF
	var xf := skel_xf if mi.skin else mi.global_transform
	var inv := xf.affine_inverse()
	var lo: Vector3 = inv * origin
	var ld: Vector3 = (inv.basis * dir).normalized()
	if mi.mesh.get_aabb().grow(0.001).intersects_ray(lo, ld) == null:
		return INF
	var best := INF
	for s in mi.mesh.get_surface_count():
		var arr := mi.mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx = arr[Mesh.ARRAY_INDEX]
		var n: int = idx.size() if idx != null else v.size()
		for t in range(0, n - 2, 3):
			var a: Vector3 = v[idx[t] if idx != null else t]
			var b: Vector3 = v[idx[t + 1] if idx != null else t + 1]
			var c: Vector3 = v[idx[t + 2] if idx != null else t + 2]
			var h = Geometry3D.ray_intersects_triangle(lo, ld, a, b, c)
			if h == null:
				h = Geometry3D.ray_intersects_triangle(lo, ld, a, c, b)
			if h != null:
				var d := lo.distance_to(h)
				if d < best:
					best = d
	return best


func _pick_piece(pos: Vector2) -> void:
	if sel_model < 0 or sel_model >= models.size():
		return
	var m: Dictionary = models[sel_model]
	if pos.distance_to(pick_pos) < 5.0 and not pick_hits.is_empty():
		pick_idx = (pick_idx + 1) % pick_hits.size()
	else:
		pick_pos = pos
		pick_idx = 0
		var origin := cam.project_ray_origin(pos)
		var dir := cam.project_ray_normal(pos)
		var skel := _main_skeleton(m)
		var skel_xf: Transform3D = skel.global_transform if skel else (m.node as Node3D).global_transform
		var found := []
		for p in m.get("parts", []):
			var d := _ray_hits_part(p, origin, dir, skel_xf)
			if d < INF:
				found.append([d, p])
		found.sort_custom(func(x, y) -> bool: return x[0] < y[0])
		pick_hits = found.map(func(e): return e[1])
	if pick_hits.is_empty():
		_pick_highlight({})
		_status("No piece there.")
		return
	var part: Dictionary = pick_hits[pick_idx]
	_pick_highlight(part)
	_status("Piece %d/%d under the cursor: %s — H hide, Delete delete, click again for the one behind, Esc done." % [pick_idx + 1, pick_hits.size(), part.name])


func _pick_act(delete: bool) -> void:
	if pick_cur.is_empty() or sel_model < 0 or sel_model >= models.size():
		return
	var m: Dictionary = models[sel_model]
	var part := pick_cur
	_pick_highlight({})
	if delete:
		_delete_part(m, part)
	else:
		(part.node as Node3D).visible = false
		if m.get("bg3_built", false):
			_bg3_hide_covered_body(m)
	pick_hits.clear()
	pick_pos = Vector2(-9999, -9999)
	_status(("Deleted " if delete else "Hid ") + String(part.name) + ". Click the next piece, or Esc when done.")
	_build_quick_tab()


# =========================================================================
# Maps & explore mode: load a level, fly around it like Forge, bookmark
# photo spots, and drop characters where you're looking.
# =========================================================================

var explore := false
var explore_walk := false
var explore_speed := 4.0
var explore_eye := 1.7
var bookmarks: Array = []    # {name, xf, fov, thumb (Texture2D), png (base64)}
var no_autoscale := false
var map_axis := 0
const MAP_AXES := ["X, Z, Y (FModel default)", "−X, Z, Y", "Y, Z, X", "−Y, Z, X"]


func _axis_basis() -> Basis:
	match map_axis:
		1: return Basis(Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0))
		2: return Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0))
		3: return Basis(Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, 1, 0))
	# columns: where UE X, Y, Z go in Godot
	return Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0))


# ---- explore camera ------------------------------------------------------------

func _set_explore(on: bool) -> void:
	if on == explore:
		return
	explore = on
	_sync_fly_button()
	var fwd := -cam.global_basis.z
	if on:
		var pos := cam.global_position
		cam.distance = 0.05
		cam.target = pos + fwd * 0.05
		cam.apply()
		if explore_walk:
			_ensure_map_collision()
		_status("Right-drag to look · WASD to move · Q/E down/up · Shift fast · Alt slow · Scroll for speed · Esc to orbit")
	else:
		var pos := cam.global_position
		cam.distance = 3.0
		cam.target = pos + fwd * 3.0
		cam.apply()
		_status("Orbit camera active.")
	_build_world_quick()


func _toggle_fly(on: bool) -> void:
	if on:
		explore_walk = false
	_set_explore(on)


func _sync_fly_button() -> void:
	if fly_button:
		fly_button.set_pressed_no_signal(explore)
		fly_button.text = "Orbit (Esc)" if explore else "Fly"


func _typing() -> bool:
	var f := get_viewport().gui_get_focus_owner()
	if f is LineEdit or f is TextEdit or f is SpinBox:
		return true
	# a dialog (nickname, rename, file picker...) is open: its text box has the keys, not the camera
	for w in get_viewport().get_embedded_subwindows():
		if (w as Window).visible:
			return true
	return not get_window().has_focus()


func _process_explore(dt: float) -> void:
	if _typing():
		return
	if not explore:
		_orbit_keys(dt)
		return
	var mv := Vector3.ZERO
	var b := cam.global_basis
	var fwd := -b.z
	var right := b.x
	if explore_walk:
		fwd = Vector3(fwd.x, 0, fwd.z).normalized()
		right = Vector3(right.x, 0, right.z).normalized()
	if Input.is_key_pressed(KEY_W): mv += fwd
	if Input.is_key_pressed(KEY_S) and not Input.is_key_pressed(KEY_CTRL): mv -= fwd
	if Input.is_key_pressed(KEY_D): mv += right
	if Input.is_key_pressed(KEY_A): mv -= right
	if not explore_walk:
		if Input.is_key_pressed(KEY_E): mv += Vector3.UP
		if Input.is_key_pressed(KEY_Q): mv -= Vector3.UP
	var am := _arrow_move()
	if explore_walk:
		am.y = 0.0
	mv += am
	var sp := explore_speed
	if Input.is_key_pressed(KEY_SHIFT): sp *= 4.0
	if Input.is_key_pressed(KEY_ALT): sp *= 0.2
	if mv != Vector3.ZERO:
		cam.target += mv.normalized() * sp * dt
	if explore_walk:
		var ground = _ground_below(cam.target + Vector3.UP * 0.5)
		if ground != null:
			cam.target.y = lerpf(cam.target.y, (ground as Vector3).y + explore_eye, minf(1.0, dt * 12.0))
	if mv != Vector3.ZERO or explore_walk:
		cam.apply()


## Arrow keys: move level with the ground in the direction the camera faces (Up/Down = forward/back,
## Left/Right = sideways), whatever the camera is looking at -- glide over a scene while looking down
## at it (Fly mode). Off while a list or text box has the keyboard.
func _arrow_move() -> Vector3:
	var fo := get_viewport().gui_get_focus_owner()
	if fo is OptionButton or fo is LineEdit or fo is TextEdit or fo is ItemList or fo is Tree or fo is SpinBox:
		return Vector3.ZERO
	var b := cam.global_basis
	var fwd := Vector3(-b.z.x, 0, -b.z.z)
	if fwd.length() < 0.01:   # looking straight down / up: use the camera's up as "forward"
		fwd = Vector3(b.y.x, 0, b.y.z)
	fwd = fwd.normalized()
	var right := Vector3(b.x.x, 0, b.x.z).normalized()
	var mv := Vector3.ZERO
	if Input.is_key_pressed(KEY_UP): mv += fwd
	if Input.is_key_pressed(KEY_DOWN): mv -= fwd
	if Input.is_key_pressed(KEY_RIGHT): mv += right
	if Input.is_key_pressed(KEY_LEFT): mv -= right
	return mv


## Arrow keys on the work camera or a shot camera: circle what the camera is aimed at, staying aimed at
## it (Left/Right around, Up/Down over the top / underneath; Ctrl+Up/Down closer / further), so you can
## move to a spot you're not looking at without losing the framing. Shift = faster, Alt = slower.
func _orbit_arrows(dt: float) -> void:
	var fo := get_viewport().gui_get_focus_owner()
	if fo is OptionButton or fo is LineEdit or fo is TextEdit or fo is ItemList or fo is Tree or fo is SpinBox:
		return
	var x := float(Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_LEFT))
	var y := float(Input.is_key_pressed(KEY_UP)) - float(Input.is_key_pressed(KEY_DOWN))
	if x == 0.0 and y == 0.0:
		return
	var rate := 0.9 * (3.0 if Input.is_key_pressed(KEY_SHIFT) else 1.0) * (0.25 if Input.is_key_pressed(KEY_ALT) else 1.0)
	if Input.is_key_pressed(KEY_CTRL):
		cam.distance = clampf(cam.distance * (1.0 - y * rate * dt), 0.05, 5000.0)
	else:
		cam.yaw += x * rate * dt
		cam.pitch = clampf(cam.pitch - y * rate * dt, -1.56, 1.56)
	cam.apply()


## WASD without switching to Fly: W / S move the view forward / back (the point it circles moves
## with it), A / D sideways, E / Q up / down. Speed follows how far out the camera is; Shift = faster,
## Alt = slower. Works on the work camera and while looking through a shot camera.
func _orbit_keys(dt: float) -> void:
	_orbit_arrows(dt)
	if Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_META):
		return
	var mv := Vector3.ZERO
	var b := cam.global_basis
	var fwd := -b.z
	var right := b.x
	if Input.is_key_pressed(KEY_W): mv += fwd
	if Input.is_key_pressed(KEY_S): mv -= fwd
	if Input.is_key_pressed(KEY_D): mv += right
	if Input.is_key_pressed(KEY_A): mv -= right
	if Input.is_key_pressed(KEY_E): mv += Vector3.UP
	if Input.is_key_pressed(KEY_Q): mv -= Vector3.UP
	if mv == Vector3.ZERO:
		return
	var sp := clampf(cam.distance, 0.3, 200.0) * 0.9
	if Input.is_key_pressed(KEY_SHIFT): sp *= 4.0
	if Input.is_key_pressed(KEY_ALT): sp *= 0.2
	cam.target += mv.normalized() * sp * dt
	cam.apply()


func _explore_look(rel: Vector2) -> void:
	var pos := cam.global_position
	cam.yaw -= rel.x * 0.004
	cam.pitch = clampf(cam.pitch + rel.y * 0.004, -1.5, 1.5)
	var b := Basis.from_euler(Vector3(cam.pitch, cam.yaw, 0.0))
	cam.target = pos - b * Vector3(0, 0, cam.distance)
	cam.apply()


# =========================================================================
# Navigation: Google-Maps-style minimap (top-down view of the storey you're on, your position
# and view cone; click to go there), a big pannable map (M), storey up/down, and
# double-click-to-glide in the 3D view.
# =========================================================================

var nav_on := true
var nav_big := false
var nav_zoom := 40.0            # metres shown top to bottom
var nav_floor := 0.0            # storey offset (m) from where you are
var nav_pan := Vector2.ZERO     # big-map pan (m), x = world X, y = world Z
var nav_panel: Panel
var nav_draw: Control
var nav_label: Label
var nav_glide := {}
var nav_drag := false
var nav_drag_moved := false
var nav_plan := {}              # floor plan being built / shown (see _nav_plan_tick)
var nav_tex: ImageTexture
var nav_solid_sig := -1
const NAV_CELLS := 140          # plan resolution along the longer side


func _nav_has_map() -> bool:
	for m in models:
		if m.get("map", false):
			return true
	return false


func _nav_build(parent: Control) -> void:
	nav_panel = Panel.new()
	nav_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	nav_panel.visible = false
	nav_panel.clip_contents = true
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.04, 0.05, 0.92)
	sb.border_color = Color(0.85, 0.7, 0.4, 0.8)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	nav_panel.add_theme_stylebox_override("panel", sb)
	parent.add_child(nav_panel)
	nav_draw = Control.new()
	nav_draw.set_anchors_preset(Control.PRESET_FULL_RECT)
	nav_draw.mouse_filter = Control.MOUSE_FILTER_STOP
	nav_draw.draw.connect(_nav_draw_map)
	nav_draw.gui_input.connect(_nav_input)
	nav_panel.add_child(nav_draw)
	var bar := HBoxContainer.new()
	bar.position = Vector2(6, 6)
	bar.add_theme_constant_override("separation", 3)
	nav_panel.add_child(bar)
	for spec in [["▲", "Show the storey above (Page Up)", func() -> void: _nav_floor_step(1)],
			["▼", "Show the storey below (Page Down)", func() -> void: _nav_floor_step(-1)],
			["◎", "Back to where I am", func() -> void:
				nav_pan = Vector2.ZERO
				nav_floor = 0.0
				_nav_refresh_label()],
			["⤢", "Big map / small map (M)", func() -> void: _nav_set_big(not nav_big)],
			["✕", "Hide the minimap (N shows it)", func() -> void: nav_on = false]]:
		var b := Button.new()
		b.text = spec[0]
		b.tooltip_text = spec[1]
		b.custom_minimum_size = Vector2(26, 24)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(spec[2])
		bar.add_child(b)
	nav_label = Label.new()
	nav_label.add_theme_font_size_override("font_size", 12)
	nav_label.add_theme_color_override("font_color", Color(0.95, 0.88, 0.7))
	nav_label.add_theme_color_override("font_outline_color", Color.BLACK)
	nav_label.add_theme_constant_override("outline_size", 4)
	nav_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nav_panel.add_child(nav_label)
	_nav_layout()


func _nav_layout() -> void:
	if nav_panel == null or nav_panel.get_parent() == null:
		return
	var host := (nav_panel.get_parent() as Control).size
	var sz := Vector2(260, 260)
	if nav_big:
		sz = Vector2(maxf(300, host.x * 0.72), maxf(300, host.y * 0.8))
	nav_panel.size = sz
	nav_panel.position = (host - sz) * 0.5 if nav_big else Vector2(host.x - sz.x - 12, host.y - sz.y - 12)
	nav_label.position = Vector2(8, sz.y - 22)
	nav_plan = {}


func _nav_set_big(b: bool) -> void:
	nav_big = b
	if not b:
		nav_pan = Vector2.ZERO
	_nav_layout()
	_nav_refresh_label()


func _nav_floor_step(dir: int) -> void:
	nav_floor += 3.0 * dir
	_nav_refresh_label()


func _nav_refresh_label() -> void:
	if nav_label and nav_panel:
		var st := "this storey" if absf(nav_floor) < 0.1 else ("%+.0f m (%s)" % [nav_floor, "above" if nav_floor > 0 else "below"])
		nav_label.text = "%s · %.0f m across · %s" % [st, nav_zoom * nav_panel.size.x / maxf(1.0, nav_panel.size.y), "drag to pan, click to go" if nav_big else "click to go"]
	nav_plan = {}


## Where "you" are: the eye in explore mode, the orbit point otherwise.
func _nav_me() -> Vector3:
	return cam.global_position if explore else cam.target


## Floor height of the storey shown (where your feet are, plus the ▲ ▼ offset).
func _nav_base() -> float:
	var b: float = (cam.global_position.y - explore_eye) if explore else (cam.target.y - 1.0)
	return b + nav_floor


func _nav_center() -> Vector2:
	var me := _nav_me()
	return Vector2(me.x + nav_pan.x, me.z + nav_pan.y)


func _nav_process(dt: float) -> void:
	if nav_panel == null:
		return
	if _light_view_active():
		nav_panel.hide()
		return
	var show := nav_on and _nav_has_map() and not capturing
	if nav_panel.visible != show:
		nav_panel.visible = show
		if show:
			_nav_layout()
			_nav_refresh_label()
	_nav_glide_tick(dt)
	if not show:
		return
	var host := (nav_panel.get_parent() as Control).size
	if nav_panel.get_meta("host", Vector2.ZERO) != host:
		nav_panel.set_meta("host", host)
		_nav_layout()
	var nmaps := 0
	for m in models:
		if m.get("map", false):
			nmaps += 1
	if nmaps != nav_solid_sig:
		nav_solid_sig = nmaps
		_status("Minimap: reading the map's floors and walls… (big maps take a moment, once per map)")
		_ensure_map_collision()
		nav_plan = {}
	# start a new plan when you've moved far, changed storey or zoom
	var c := _nav_center()
	var base := _nav_base()
	var span := Vector2(nav_zoom * nav_panel.size.x / maxf(1.0, nav_panel.size.y), nav_zoom)
	var stale := nav_plan.is_empty()
	if not stale:
		var oc: Vector2 = nav_plan.center
		stale = absf(float(nav_plan.base) - base) > 1.2 or (nav_plan.span as Vector2).distance_to(span) > 0.01 \
			or absf(c.x - oc.x) > span.x * 0.22 or absf(c.y - oc.y) > span.y * 0.22
	if stale and (nav_plan.is_empty() or int(nav_plan.row) >= int(nav_plan.h) or nav_plan.get("restart", false)):
		_nav_plan_start(c, base, span)
	elif stale:
		nav_plan["restart"] = true
	_nav_plan_tick()
	nav_draw.queue_redraw()


## The plan covers 1.5x the view so small moves don't need a new one.
func _nav_plan_start(c: Vector2, base: float, span: Vector2) -> void:
	var area := span * 1.5
	var cell := maxf(area.x, area.y) / float(NAV_CELLS)
	var w := maxi(8, int(ceil(area.x / cell)))
	var h := maxi(8, int(ceil(area.y / cell)))
	var img: Image = nav_plan.get("img") if nav_plan.has("img") and (nav_plan.img as Image).get_size() == Vector2i(w, h) else Image.create(w, h, false, Image.FORMAT_RGBA8)
	nav_plan = {"center": c, "base": base, "span": span, "cell": cell, "w": w, "h": h, "row": 0,
		"x0": c.x - w * cell * 0.5, "z0": c.y - h * cell * 0.5, "img": img, "shown": nav_plan.get("shown", {})}


## Fill the plan a few rows per frame: down rays find the floor, rays across each cell at waist
## height find walls (an architect's plan, cut at 1.2 m).
func _nav_plan_tick() -> void:
	if nav_plan.is_empty() or int(nav_plan.row) >= int(nav_plan.h):
		return
	var space := cam.get_world_3d().direct_space_state
	if space == null:
		return
	var t0 := Time.get_ticks_usec()
	var img: Image = nav_plan.img
	var cell: float = nav_plan.cell
	var base: float = nav_plan.base
	var top := base + 2.2
	var waist := base + 1.2
	var q := PhysicsRayQueryParameters3D.new()
	q.hit_back_faces = true
	var w: int = nav_plan.w
	while int(nav_plan.row) < int(nav_plan.h) and Time.get_ticks_usec() - t0 < 5000:
		var j: int = nav_plan.row
		var z: float = float(nav_plan.z0) + (j + 0.5) * cell
		for i in w:
			var x: float = float(nav_plan.x0) + (i + 0.5) * cell
			var col := Color(0, 0, 0, 0)
			q.from = Vector3(x, top, z)
			q.to = Vector3(x, base - 6.0, z)
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				var dy: float = (hit.position as Vector3).y - base
				if dy > 1.0:
					col = Color(0.55, 0.5, 0.42)        # something tall (furniture, ledge)
				elif dy < -0.6:
					var k := clampf(-dy / 6.0, 0.0, 1.0)
					col = Color(0.22, 0.24, 0.3).lerp(Color(0.1, 0.11, 0.15), k)   # lower: stairs down, pits
				else:
					var k2 := clampf((dy + 0.6) / 1.6, 0.0, 1.0)
					col = Color(0.3, 0.28, 0.25).lerp(Color(0.46, 0.43, 0.38), k2)  # this floor
			# walls: anything crossing this cell at waist height
			q.from = Vector3(x - cell * 0.5, waist, z)
			q.to = Vector3(x + cell * 0.5, waist, z)
			var wall := not space.intersect_ray(q).is_empty()
			if not wall:
				q.from = Vector3(x, waist, z - cell * 0.5)
				q.to = Vector3(x, waist, z + cell * 0.5)
				wall = not space.intersect_ray(q).is_empty()
			if wall:
				col = Color(0.96, 0.88, 0.66)
			img.set_pixel(i, j, col)
		nav_plan.row = j + 1
	if int(nav_plan.row) >= int(nav_plan.h):
		if nav_tex == null or nav_tex.get_size() != Vector2(img.get_size()):
			nav_tex = ImageTexture.create_from_image(img)
		else:
			nav_tex.update(img)
		nav_plan["shown"] = {"x0": nav_plan.x0, "z0": nav_plan.z0, "cell": cell, "w": nav_plan.w, "h": nav_plan.h}


func _nav_world_to_px(w: Vector3) -> Vector2:
	var c := _nav_center()
	var k := nav_panel.size.y / nav_zoom
	return nav_panel.size * 0.5 + Vector2(w.x - c.x, w.z - c.y) * k


func _nav_px_to_world(p: Vector2) -> Vector3:
	var c := _nav_center()
	var d := (p - nav_panel.size * 0.5) * (nav_zoom / nav_panel.size.y)
	return Vector3(c.x + d.x, _nav_base(), c.y + d.y)


func _nav_draw_map() -> void:
	var sh: Dictionary = nav_plan.get("shown", {}) if not nav_plan.is_empty() else {}
	if nav_tex and not sh.is_empty():
		var a := _nav_world_to_px(Vector3(sh.x0, 0, sh.z0))
		var b := _nav_world_to_px(Vector3(float(sh.x0) + float(sh.w) * float(sh.cell), 0, float(sh.z0) + float(sh.h) * float(sh.cell)))
		nav_draw.draw_texture_rect(nav_tex, Rect2(a, b - a), false)
	if not nav_plan.is_empty() and int(nav_plan.row) < int(nav_plan.h):
		nav_draw.draw_string(ThemeDB.fallback_font, Vector2(8, 46), "mapping… %d%%" % (100 * int(nav_plan.row) / maxi(1, int(nav_plan.h))),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.95, 0.88, 0.7, 0.8))
	var me := _nav_me()
	var p := _nav_world_to_px(Vector3(cam.global_position.x, 0, cam.global_position.z) if explore else me)
	var f := -cam.global_basis.z
	var dir := Vector2(f.x, f.z)
	if dir.length() < 0.01:
		dir = Vector2(0, -1)
	dir = dir.normalized()
	var half := deg_to_rad(cam.fov * 0.5 * float(view_vp.size.x) / maxf(1.0, float(view_vp.size.y)))
	var reach := 60.0
	nav_draw.draw_colored_polygon(PackedVector2Array([p, p + dir.rotated(-half) * reach, p + dir.rotated(half) * reach]), Color(1.0, 0.8, 0.35, 0.22))
	var side := Vector2(-dir.y, dir.x)
	nav_draw.draw_colored_polygon(PackedVector2Array([p + dir * 11, p - dir * 6 + side * 7, p - dir * 2, p - dir * 6 - side * 7]), Color(1.0, 0.45, 0.15))
	nav_draw.draw_circle(p, 3.0, Color.WHITE)
	if not explore:
		var eye := _nav_world_to_px(cam.global_position)
		nav_draw.draw_line(eye, p, Color(1, 1, 1, 0.35), 1.0)
		nav_draw.draw_circle(eye, 3.0, Color(0.6, 0.8, 1.0))
	var sz := nav_panel.size
	nav_draw.draw_string(ThemeDB.fallback_font, Vector2(sz.x - 18, 20), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.95, 0.88, 0.7))
	nav_draw.draw_line(Vector2(sz.x - 13, 24), Vector2(sz.x - 13, 36), Color(0.95, 0.88, 0.7), 2.0)


func _nav_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			nav_zoom = maxf(6.0, nav_zoom * 0.85)
			_nav_refresh_label()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			nav_zoom = minf(600.0, nav_zoom * 1.18)
			_nav_refresh_label()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				nav_drag = true
				nav_drag_moved = false
			else:
				nav_drag = false
				if not nav_drag_moved:
					_nav_go(_nav_px_to_world(mb.position))
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			nav_pan = Vector2.ZERO
	elif ev is InputEventMouseMotion and nav_drag and nav_big:
		var mm := ev as InputEventMouseMotion
		if nav_drag_moved or mm.relative.length() > 2.0:
			nav_drag_moved = true
			nav_pan -= mm.relative * (nav_zoom / nav_panel.size.y)
	nav_panel.accept_event()


## Go to a spot on the map: land on the floor there (this storey), keep looking the same way.
func _nav_go(w: Vector3) -> void:
	_ensure_map_collision()
	var top := _nav_base() + 2.2
	var hit = _physics_ray(Vector3(w.x, top, w.z), Vector3(w.x, top - 14.0, w.z))
	var floor_y: float = (hit as Vector3).y if hit != null else top - 2.2
	if hit == null:
		_status("No floor there on this storey — moved anyway; try ▲ ▼ for another storey.")
	_nav_glide_to(Vector3(w.x, floor_y, w.z))


## Double-click in the view: glide to that floor spot, or up to that wall / doorway.
func _nav_go_screen(pos: Vector2) -> void:
	_ensure_map_collision()
	var o := cam.project_ray_origin(pos)
	var d := cam.project_ray_normal(pos)
	var space := cam.get_world_3d().direct_space_state
	if space == null:
		return
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + d * 500.0))
	if hit.is_empty():
		return
	var p: Vector3 = hit.position
	var nrm: Vector3 = hit.normal
	if nrm.y < 0.6:   # a wall: stop just in front of it, on the floor below
		p -= d * 0.8
		var g = _physics_ray(p + Vector3.UP * 0.3, p + Vector3.DOWN * 12.0)
		if g != null:
			p = g
	_nav_glide_to(p)


func _nav_glide_to(floor_pt: Vector3) -> void:
	var fwd := -cam.global_basis.z
	var to: Vector3
	var dist: float = cam.distance
	if explore:
		to = floor_pt + Vector3.UP * explore_eye + fwd * cam.distance
	else:
		dist = minf(cam.distance, 4.0)
		to = floor_pt + Vector3.UP * 1.0
	nav_pan = Vector2.ZERO
	nav_glide = {"from": cam.target, "to": to, "d0": cam.distance, "d1": dist, "t": 0.0,
		"len": clampf(cam.target.distance_to(to) / 25.0, 0.25, 1.2)}


func _nav_glide_tick(dt: float) -> void:
	if nav_glide.is_empty():
		return
	nav_glide.t += dt
	var k := clampf(float(nav_glide.t) / float(nav_glide.len), 0.0, 1.0)
	var e := k * k * (3.0 - 2.0 * k)
	cam.target = (nav_glide.from as Vector3).lerp(nav_glide.to, e)
	cam.distance = lerpf(nav_glide.d0, nav_glide.d1, e)
	cam.apply()
	if k >= 1.0:
		nav_glide = {}


# ---- ground & aiming -----------------------------------------------------------

func _ensure_map_collision() -> void:
	var made := 0
	for m in models:
		if not m.get("map", false) or m.get("collision", false):
			continue
		for mi in (m.node as Node).find_children("*", "MeshInstance3D", true, false):
			var g: MeshInstance3D = mi
			if g.mesh and g.mesh.get_surface_count() > 0:
				g.create_trimesh_collision()
				made += 1
		m["collision"] = true
	if made > 0:
		_status("Walk mode: made the map solid (%d pieces)." % made)


func _physics_ray(from: Vector3, to: Vector3) -> Variant:
	var space := cam.get_world_3d().direct_space_state
	if space == null:
		return null
	var q := PhysicsRayQueryParameters3D.create(from, to)
	var hit := space.intersect_ray(q)
	return hit.get("position") if not hit.is_empty() else null


func _ground_below(p: Vector3) -> Variant:
	var hit = _physics_ray(p, p + Vector3.DOWN * 200.0)
	if hit != null:
		return hit
	if env_state.backdrop != 2 and p.y > 0.0:
		return Vector3(p.x, 0.0, p.z)
	return null


## Where the centre of the view points: map surface (if solid), else the floor plane.
func _aim_point() -> Vector3:
	var o := cam.global_position
	var d := -cam.global_basis.z
	var hit = _physics_ray(o, o + d * 500.0)
	if hit == null:
		_ensure_map_collision()
		hit = _physics_ray(o, o + d * 500.0)
	if hit != null:
		return hit
	if absf(d.y) > 0.001:
		var t := -o.y / d.y
		if t > 0.0:
			return o + d * minf(t, 200.0)
	return o + d * 4.0


func _drop_here() -> void:
	var chars := _character_models()
	var i: int = sel_model if sel_model in chars else (chars[-1] if not chars.is_empty() else -1)
	if i < 0:
		i = _add_builtin("builtin:mannequin")
	var m: Dictionary = models[i]
	var p := _aim_point()
	var n: Node3D = m.node
	var bb := _model_aabb(m)
	n.global_position += p - Vector3(bb.get_center().x, bb.position.y, bb.get_center().z)
	var to_cam := cam.global_position - p
	n.global_rotation.y = atan2(to_cam.x, to_cam.z)
	_select_model(i)
	_status("Dropped %s where you're looking. Leave explore (Esc) to orbit around them, or keep flying." % m.name)


# ---- bookmarks -----------------------------------------------------------------

func _save_spot(nm := "") -> void:
	var img := view_vp.get_texture().get_image()
	var tex: Texture2D = null
	var b64 := ""
	if img and not img.is_empty():
		var w := 200
		img.resize(w, maxi(1, int(w * float(img.get_height()) / float(img.get_width()))), Image.INTERPOLATE_BILINEAR)
		tex = ImageTexture.create_from_image(img)
		b64 = Marshalls.raw_to_base64(img.save_jpg_to_buffer(0.8))
	if nm == "":
		nm = "Spot %d" % (bookmarks.size() + 1)
	bookmarks.append({"name": nm, "xf": cam.global_transform, "fov": cam.fov, "focal": cam.focal_mm, "thumb": tex, "jpg": b64,
		"target": cam.target, "dist": cam.distance, "yaw": cam.yaw, "pitch": cam.pitch, "roll": cam.roll})
	_status("Saved camera spot '%s'." % nm)
	_build_world_quick()


func _go_spot(bm: Dictionary) -> void:
	cam.target = bm.target
	cam.distance = bm.dist
	cam.yaw = bm.yaw
	cam.pitch = bm.pitch
	cam.roll = bm.get("roll", 0.0)
	cam.set_focal(bm.get("focal", 50.0))
	cam.apply()
	explore = bm.dist < 0.1
	_sync_fly_button()
	_build_world_quick()


func _bookmarks_json() -> Array:
	var out := []
	for bm in bookmarks:
		out.append({"name": bm.name, "target": var_to_str(bm.target), "dist": bm.dist, "yaw": bm.yaw, "pitch": bm.pitch,
			"roll": bm.get("roll", 0.0), "focal": bm.get("focal", 50.0), "jpg": bm.get("jpg", "")})
	return out


func _bookmarks_from(arr: Array) -> void:
	bookmarks.clear()
	for e in arr:
		var tex: Texture2D = null
		if String(e.get("jpg", "")) != "":
			var img := Image.new()
			if img.load_jpg_from_buffer(Marshalls.base64_to_raw(e.jpg)) == OK:
				tex = ImageTexture.create_from_image(img)
		bookmarks.append({"name": e.name, "target": str_to_var(e.target), "dist": e.dist, "yaw": e.yaw, "pitch": e.pitch,
			"roll": e.get("roll", 0.0), "focal": e.get("focal", 50.0), "jpg": e.get("jpg", ""), "thumb": tex})


# ---- loading maps -------------------------------------------------------------

func _load_map(path: String, frame_map := true) -> int:
	_flush_grave_maps()
	var i := -1
	if path.get_extension().to_lower() == "json":
		var node := _assemble_ue_map(path)
		if node == null:
			return -1
		i = _add_model_node(node, "builtin:map:" + path, "Map: " + path.get_file().get_basename())
	else:
		no_autoscale = true
		var before := models.size()
		_load_model_file(path)
		no_autoscale = false
		if models.size() == before:
			return -1
		i = models.size() - 1
		var m0: Dictionary = models[i]
		m0.name = "Map: " + path.get_file().get_basename()
		m0["parts"] = []
		var bb := _model_aabb(m0)
		if bb.size.length() > 3000.0:
			(m0.node as Node3D).scale *= 0.01
			_status("This map looked like it's in centimetres, so it was scaled ×0.01. Use the map size buttons if it's wrong.")
	var m: Dictionary = models[i]
	m["map"] = true
	m["scenery"] = true
	m["map_src"] = path
	if not frame_map:
		return i
	if env_state.backdrop != 2:
		env_state.backdrop = 2
		env_state.show_sky = true
		_apply_env()
	var b := _model_aabb(m)
	cam.target = b.get_center() + Vector3.UP * minf(b.size.y * 0.25, 20.0)
	cam.distance = maxf(b.size.length() * 0.6, 3.0)
	cam.apply()
	_select_model(i)
	_bump_live()
	return i


func _ue_vec(d) -> Vector3:
	if d is Dictionary:
		return Vector3(float(d.get("X", 0)), float(d.get("Y", 0)), float(d.get("Z", 0)))
	return Vector3.ZERO


## Unreal FRotator (degrees) → quaternion, as Unreal computes it.
func _ue_rot(d) -> Quaternion:
	if not (d is Dictionary):
		return Quaternion.IDENTITY
	var h := PI / 360.0
	var sp := sin(float(d.get("Pitch", 0)) * h)
	var cp := cos(float(d.get("Pitch", 0)) * h)
	var sy := sin(float(d.get("Yaw", 0)) * h)
	var cy := cos(float(d.get("Yaw", 0)) * h)
	var sr := sin(float(d.get("Roll", 0)) * h)
	var cr := cos(float(d.get("Roll", 0)) * h)
	return Quaternion(cr * sp * sy - sr * cp * cy, -cr * sp * cy - sr * cp * sy, cr * cp * sy - sr * sp * cy, cr * cp * cy + sr * sp * sy)


func _ue_xf(loc: Vector3, q: Quaternion, scl: Vector3) -> Transform3D:
	return Transform3D(Basis(q) * Basis.from_scale(scl), loc)


## Unreal-space transform → Godot transform (axes swapped, cm → m).
func _to_godot(t: Transform3D) -> Transform3D:
	var p := _axis_basis()
	return Transform3D(p * t.basis * p.inverse(), p * t.origin * 0.01)


func _export_index(path: String) -> int:
	var s := path.get_extension()
	return int(s) if s.is_valid_int() else -1


## A level's terrain piece: <mesh root>/<level package path>/[PersistentLevel/]<actor name>.glb
## (the level JSON sits at <mesh root>/Exports/<level package path>.json).
func _find_landscape_file(json_path: String, actor: String, roots: Array) -> String:
	if actor == "":
		return ""
	var jp := json_path.replace("\\", "/")
	var at := jp.findn("/Exports/")
	if at < 0:
		return ""
	var rel := jp.substr(at + 9).get_basename()
	var bases := [jp.substr(0, at)]
	for r in roots:
		bases.append(String(r).replace("\\", "/"))
	for b in bases:
		var d := String(b).path_join(rel)
		for sub in ["PersistentLevel", ""]:
			var f := d.path_join(sub).path_join(actor + ".glb") if sub != "" else d.path_join(actor + ".glb")
			if FileAccess.file_exists(f):
				return f
	return ""


func _find_mesh_file(obj_path: String, roots: Array, index: Dictionary) -> String:
	var p := obj_path.get_basename() if obj_path.get_extension().is_valid_int() else obj_path
	p = p.trim_prefix("/")
	var cands := [p]
	if p.begins_with("Game/"):
		for r in roots:
			var proj := String(r).get_file()
			cands.append(proj + "/Content/" + p.substr(5))
	for r in roots:
		for c in cands:
			for ext in [".glb", ".gltf", ".fbx", ".obj"]:
				var f := String(r).path_join(c + ext)
				if FileAccess.file_exists(f):
					return f
	return String(index.get(p.get_file().to_lower(), ""))


func _index_meshes(root: String, out: Dictionary, depth := 0) -> void:
	if depth > 14:
		return
	var da := DirAccess.open(root)
	if da == null:
		return
	for f in da.get_files():
		var e := f.get_extension().to_lower()
		if e in ["glb", "gltf"]:
			out[f.get_basename().to_lower()] = root.path_join(f)
	for d in da.get_directories():
		_index_meshes(root.path_join(d), out, depth + 1)


## Rebuild an Unreal level from FModel's "Properties (.json)" export of a .umap,
## using the meshes exported to the same Exports folder.
## Meshes a level places that the player never sees: collision shells, far-away proxy / HLOD stand-ins,
## grey blockout pieces, and components switched off in game.
## Stand-ins are skipped unless a map has nothing else: some Dune areas (Sea of Sand) are only terrain,
## and their low-detail terrain mesh is the only shape there is to show.
var ue_allow_standins := false

func _ue_skip_mesh(object_path: String, props: Dictionary) -> bool:
	if props.get("bHiddenInGame", false) == true or props.get("bVisible", true) == false:
		return true
	var b := object_path.get_file().get_basename().to_lower()
	for w in ["collision", "blockout"]:
		if b.contains(w):
			return true
	if not ue_allow_standins:
		for w in ["sm_proxy", "_proxy", "hlod", "_simplelod"]:
			if b.contains(w):
				return true
	return false


func _assemble_ue_map(json_path: String, mesh_roots: Array = [], shared_index = null) -> Node3D:
	var data = JSON.parse_string(FileAccess.get_file_as_string(json_path))
	if data is Dictionary and data.has("levels"):
		return _assemble_ue_stage(json_path, data)
	if data is Dictionary and data.has("bg3_map"):
		return _assemble_bg3_map(json_path, data)
	if data is Dictionary and data.has("sm2_map"):
		return _assemble_instance_map(json_path, data, String(data.sm2_map))
	if not (data is Array):
		_status("That JSON isn't an Unreal level export (expected FModel's 'Properties (.json)' of a .umap).")
		return null
	var exports: Array = data
	# find the Exports root (the folder that contains the project folder)
	var roots := []
	var d := json_path.get_base_dir()
	while d.length() > 3:
		if d.get_file().to_lower() == "exports" or DirAccess.dir_exists_absolute(d.path_join("Content")):
			roots.append(d)
		d = d.get_base_dir()
	if roots.is_empty():
		roots.append(json_path.get_base_dir())
	var index: Dictionary = shared_index if shared_index is Dictionary else {}
	if not (shared_index is Dictionary):
		_index_meshes(roots[-1], index)
		for r in mesh_roots:
			_index_meshes(String(r), index)
	roots.append_array(mesh_roots)
	# component world transforms
	var by_idx := {}
	for k in exports.size():
		by_idx[k + 1] = exports[k]
	var memo := {}
	var world_of := func(self_ref: Callable, k: int, depth: int) -> Transform3D:
		if memo.has(k):
			return memo[k]
		var e: Dictionary = by_idx.get(k, {})
		var pr: Dictionary = e.get("Properties", {})
		var local := _ue_xf(_ue_vec(pr.get("RelativeLocation")), _ue_rot(pr.get("RelativeRotation")),
			_ue_vec(pr.get("RelativeScale3D")) if pr.has("RelativeScale3D") else Vector3.ONE)
		var par = pr.get("AttachParent")
		var t := local
		if par is Dictionary and depth < 32:
			var pk := _export_index(String(par.get("ObjectPath", "")))
			if pk > 0 and pk != k:
				t = self_ref.call(self_ref, pk, depth + 1) * local
		memo[k] = t
		return t
	var root := Node3D.new()
	root.name = json_path.get_file().get_basename().validate_node_name()
	var cache := {}
	var placed := 0
	var missing := {}
	var t0 := Time.get_ticks_msec()
	var _uen := json_path.get_file().get_basename()
	for k in exports.size():
		_loading("Loading %s: object %d of %d (%d meshes placed)" % [_uen, k + 1, exports.size(), placed], float(k + 1) / maxf(exports.size(), 1) * 0.9)
		var e: Dictionary = exports[k]
		var ty := String(e.get("Type", ""))
		if not ty.ends_with("StaticMeshComponent"):
			continue
		var pr: Dictionary = e.get("Properties", {})
		var sm = pr.get("StaticMesh")
		if not (sm is Dictionary):
			continue
		var op := String(sm.get("ObjectPath", ""))
		if op == "" or _ue_skip_mesh(op, pr):
			continue
		if not cache.has(op):
			var f := _find_mesh_file(op, roots, index)
			cache[op] = _gltf_scene(f) if f != "" else null
			if cache[op] == null:
				missing[op.get_file().get_basename()] = true
		var src: Node3D = cache[op]
		if src == null:
			continue
		var wt: Transform3D = world_of.call(world_of, k + 1, 0)
		var inst: Array = pr.get("PerInstanceSMData", [])
		if inst.is_empty():
			var n := src.duplicate()
			n.transform = _to_godot(wt)
			root.add_child(n)
			placed += 1
		else:
			var xfs := []
			for it in inst:
				var td: Dictionary = it.get("TransformData", it)
				var qd: Dictionary = td.get("Rotation", {})
				var q := Quaternion(float(qd.get("X", 0)), float(qd.get("Y", 0)), float(qd.get("Z", 0)), float(qd.get("W", 1)))
				var lt := _ue_xf(_ue_vec(td.get("Translation")), q.normalized(), _ue_vec(td.get("Scale3D")) if td.has("Scale3D") else Vector3.ONE)
				xfs.append(_to_godot(wt * lt))
			for mi in src.find_children("*", "MeshInstance3D", true, false):
				var g: MeshInstance3D = mi
				if g.mesh == null:
					continue
				var local := _rel_xform(g, src)
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = g.mesh
				mm.instance_count = xfs.size()
				for j in xfs.size():
					mm.set_instance_transform(j, (xfs[j] as Transform3D) * local)
				var mmi := MultiMeshInstance3D.new()
				mmi.multimesh = mm
				root.add_child(mmi)
			placed += xfs.size()
	# terrain: Landscape / LandscapeStreamingProxy actors, exported by "Export Dune landscapes.bat"
	for k in exports.size():
		var e: Dictionary = exports[k]
		var ty := String(e.get("Type", ""))
		if not (ty == "Landscape" or (ty.contains("Landscape") and ty.ends_with("Proxy"))):
			continue
		var lf := _find_landscape_file(json_path, String(e.get("Name", "")), roots)
		if lf == "":
			missing[String(e.get("Name", "")) + " (terrain)"] = true
			continue
		var land := _gltf_scene(lf)
		if land == null:
			continue
		var pr: Dictionary = e.get("Properties", {})
		var wt := Transform3D.IDENTITY
		var rc = pr.get("RootComponent")
		if rc is Dictionary:
			var ri := _export_index(String(rc.get("ObjectPath", "")))
			if ri > 0:
				wt = world_of.call(world_of, ri, 0)
		elif pr.has("RelativeLocation") or pr.has("RelativeScale3D"):
			wt = _ue_xf(_ue_vec(pr.get("RelativeLocation")), _ue_rot(pr.get("RelativeRotation")),
				_ue_vec(pr.get("RelativeScale3D")) if pr.has("RelativeScale3D") else Vector3.ONE)
		land.transform = _to_godot(wt)
		land.name = ("Terrain_" + String(e.get("Name", ""))).validate_node_name()
		land.set_meta("terrain", true)
		root.add_child(land)
		placed += 1
	for k in cache:
		if cache[k] != null:
			(cache[k] as Node).queue_free()
	_loading_done()
	var msg := "Assembled %d placed meshes in %.1fs." % [placed, (Time.get_ticks_msec() - t0) / 1000.0]
	if not missing.is_empty():
		var names: Array = missing.keys()
		msg += " %d mesh(es) not found in the Exports folder (export the map's mesh folders as Models too), e.g. %s" % [names.size(), ", ".join(names.slice(0, 4))]
	_status(msg)
	if placed == 0:
		root.queue_free()
		return null
	return root


## A Baldur's Gate 3 level built by tools/BG3 Map Builder: {"bg3_map": name, "glb_root": dir,
## "instances": [[glb path under glb_root, object name in the file or "", px,py,pz, qx,qy,qz,qw, sx,sy,sz], ...]}
## BG3 map textures ------------------------------------------------------------
## The map manifest says, per model and per part, which virtual texture ("vt": the _0/_1/_2 .dds set
## in the virtual-texture folder) or which regular .dds files ("tex", extracted to tex_root) to use.
const BG3_MAP_TEX := 512     # map textures are many; keep each small (and re-compressed) for VRAM
var bg3_map_shaders := {}
var bg3_map_tex_cache := {}

func _bg3_map_shader(cutout: bool, two_sided: bool) -> Shader:
	var key := Vector2i(int(cutout), int(two_sided))
	if not bg3_map_shaders.has(key):
		var s := Shader.new()
		s.code = """
shader_type spatial;
render_mode %s;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_albedo = false;
uniform vec4 tint : source_color = vec4(1.0);
uniform sampler2D normal_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_normal = false;
uniform bool normal_ag = false;
uniform sampler2D phys_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_phys = false;
uniform float rough = 0.8;
void fragment() {
	vec4 a = use_albedo ? texture(albedo_tex, UV) : vec4(1.0);
	ALBEDO = tint.rgb * a.rgb;
	%s
	if (use_normal) {
		vec4 n = texture(normal_tex, UV);
		NORMAL_MAP = vec3(normal_ag ? n.ag : n.rg, 0.0);
	}
	ROUGHNESS = use_phys ? clamp(texture(phys_tex, UV).g, 0.05, 1.0) : rough;
}
""" % [("cull_disabled" if cutout or two_sided else "cull_back"),
			("ALPHA = a.a; ALPHA_SCISSOR_THRESHOLD = 0.4;" if cutout else "")]
		bg3_map_shaders[key] = s
	return bg3_map_shaders[key]


## A .dds as a small, mipmapped, re-compressed texture. Processed results are cached on disk
## (user://bg3_map_tex), so a map opens much faster the second time.
func _bg3_map_texture(path: String) -> Texture2D:
	if bg3_map_tex_cache.has(path):
		return bg3_map_tex_cache[path]
	var tex: Texture2D = null
	var cdir := _profile_path("bg3_map_tex")
	if library_dir != "":
		cdir = library_dir.get_base_dir().path_join("cache/bg3_map_tex")   # beside the studio, not on C:
	var cpath := cdir.path_join(path.md5_text() + "_%d.res" % BG3_MAP_TEX)
	var img: Image = null
	if FileAccess.file_exists(cpath):
		img = ResourceLoader.load(cpath, "Image") as Image
	if img == null and FileAccess.file_exists(path):
		var b := FileAccess.get_file_as_bytes(path)
		if b.size() > 128 and b.decode_u32(12) > 0 and b.decode_u32(16) > 0:
			b.encode_u32(8, b.decode_u32(8) | 0x80000)   # LSLib leaves out the "linear size" flag
			img = Image.new()
			if img.load_dds_from_buffer(b) != OK:
				img = null
			else:
				if img.is_compressed():
					img.decompress()
				if img.has_mipmaps():
					img.clear_mipmaps()
				var big := maxi(img.get_width(), img.get_height())
				if big > BG3_MAP_TEX:
					var k := float(BG3_MAP_TEX) / float(big)
					img.resize(maxi(4, int(img.get_width() * k)), maxi(4, int(img.get_height() * k)), Image.INTERPOLATE_BILINEAR)
				img.set_meta("ag", _bg3_img_is_ag(img))
				img.generate_mipmaps()
				if img.get_width() % 4 == 0 and img.get_height() % 4 == 0:
					img.compress(Image.COMPRESS_S3TC, Image.COMPRESS_SOURCE_GENERIC)
				DirAccess.make_dir_recursive_absolute(cdir)
				ResourceSaver.save(img, cpath)
	if img != null and not img.is_empty():
		tex = ImageTexture.create_from_image(img)
		if img.has_meta("ag") and bool(img.get_meta("ag")):
			bg3_tex_ag[path] = true
	if tex != null:
		bg3_map_tex_cache[path] = tex
	return tex


func _bg3_img_is_ag(img: Image) -> bool:
	var probe := img.duplicate() as Image
	probe.resize(16, 16, Image.INTERPOLATE_NEAREST)
	var rmax := 0.0
	for py in 16:
		for px in 16:
			rmax = maxf(rmax, probe.get_pixel(px, py).r)
	return rmax < 0.04


func _bg3_map_two_sided(mesh_name: String) -> bool:
	var lower := mesh_name.to_lower()
	for piece in ["wall", "floor", "ceiling", "roof"]:
		if lower.contains(piece):
			return true
	return false


func _bg3_map_show_backfaces(node: MeshInstance3D) -> void:
	for surface in node.mesh.get_surface_count():
		var original := node.get_active_material(surface)
		if original != null and not original is BaseMaterial3D:
			continue
		var material := original as BaseMaterial3D
		if material == null:
			material = StandardMaterial3D.new()
		elif material.cull_mode != BaseMaterial3D.CULL_DISABLED:
			material = material.duplicate() as BaseMaterial3D
		else:
			continue
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		node.set_surface_override_material(surface, material)


## Paints one loaded BG3 map model from its manifest entry {mesh: {"vt", "tex", "m"}}.
func _bg3_map_paint(sc: Node, parts: Dictionary, vt_root: String, tex_root: String, model_path: String, missing_colors: Dictionary) -> int:
	var two_sided_model := _bg3_map_two_sided(model_path.get_file())
	var done := 0
	for mi in sc.find_children("*", "MeshInstance3D", true, false):
		var node := mi as MeshInstance3D
		if node.mesh == null:
			continue
		var rn := String(node.mesh.resource_name).replace("_x005F_", "_").to_lower()
		var node_name := String(node.name).replace("_x005F_", "_").to_lower()
		var two_sided := two_sided_model or _bg3_map_two_sided(rn)
		var key := ""
		for k in parts:
			var ks := String(k).to_lower()
			if rn == ks or node_name == ks:
				key = String(k)
				break
			if rn.ends_with(ks) and ks.length() > key.length():
				key = String(k)
		if key == "":
			if parts.size() == 1:
				key = String(parts.keys()[0])
			else:
				if two_sided:
					_bg3_map_show_backfaces(node)
				continue
		var e: Dictionary = parts[key]
		var mfile := String(e.get("m", "")).to_lower()
		if _bg3_map_hidden(mfile):
			node.visible = false
			continue
		var flat := Color(0, 0, 0, 0)
		if mfile.begins_with("helper_color"):
			flat = Color(0.02, 0.02, 0.02)   # black caps behind cliffs and rocks, black in the game too
		elif mfile.begins_with("fluid_water"):
			flat = Color(0.05, 0.09, 0.09)
		if flat.a > 0.0:
			var fm := StandardMaterial3D.new()
			fm.albedo_color = flat
			fm.roughness = 0.15 if mfile.begins_with("fluid") else 1.0
			if two_sided:
				fm.cull_mode = BaseMaterial3D.CULL_DISABLED
			for si in node.mesh.get_surface_count():
				node.set_surface_override_material(si, fm)
			continue
		var albedo: Texture2D = null
		var normal: Texture2D = null
		var phys: Texture2D = null
		var ag := false
		var expected_albedo := ""
		if e.has("vt") and vt_root != "":
			var stem := vt_root.path_join(String(e.vt))
			expected_albedo = stem + "_0.dds"
			albedo = _bg3_map_texture(expected_albedo)
			normal = _bg3_map_texture(stem + "_1.dds")
			ag = true
			phys = _bg3_map_texture(stem + "_2.dds")
		var tx: Dictionary = e.get("tex", {})
		if not tx.is_empty():
			var failed_lookup := {}
			var pick := func(words: Array) -> Texture2D:
				for w in words:
					for p in tx:
						if String(p).to_lower() == String(w):
							var t0 := _bg3_map_texture(tex_root.path_join(String(tx[p])))
							if t0:
								return t0
							failed_lookup["path"] = String(tx[p])
				for p in tx:
					if String(p).to_lower().contains("detail") or String(p).ends_with("_Red") or String(p).ends_with("_Green"):
						continue
					var pl := String(p).to_lower()
					for w in words:
						if pl.contains(String(w)):
							var t := _bg3_map_texture(tex_root.path_join(String(tx[p])))
							if t:
								return t
							failed_lookup["path"] = String(tx[p])
				return null
			if albedo == null:
				albedo = pick.call(["basecolor", "albedo", "diffuse", "color"])
				if failed_lookup.has("path"):
					expected_albedo = tex_root.path_join(String(failed_lookup.path))
			if normal == null:
				normal = pick.call(["normal"])
				ag = normal != null and bg3_tex_ag.has(_bg3_map_tex_key(normal))
			if phys == null:
				phys = pick.call(["physical"])
		if albedo == null and expected_albedo != "":
			missing_colors[expected_albedo] = true
		if albedo == null and normal == null:
			if two_sided:
				_bg3_map_show_backfaces(node)
			continue
		var cut := _bg3_map_cutout(mfile)
		for si in node.mesh.get_surface_count():
			var sm := ShaderMaterial.new()
			sm.shader = _bg3_map_shader(cut, two_sided)
			var base := node.get_active_material(si) as BaseMaterial3D
			var surface_albedo := albedo if albedo != null or base == null else base.albedo_texture
			sm.set_shader_parameter("use_albedo", surface_albedo != null)
			if surface_albedo:
				sm.set_shader_parameter("albedo_tex", surface_albedo)
			if albedo == null and base != null:
				sm.set_shader_parameter("tint", base.albedo_color)
			elif surface_albedo == null:
				sm.set_shader_parameter("tint", Color(0.55, 0.55, 0.55))
			sm.set_shader_parameter("use_normal", normal != null)
			if normal:
				sm.set_shader_parameter("normal_tex", normal)
			sm.set_shader_parameter("normal_ag", ag)
			sm.set_shader_parameter("use_phys", phys != null)
			if phys:
				sm.set_shader_parameter("phys_tex", phys)
			node.set_surface_override_material(si, sm)
		done += 1
	return done


func _bg3_map_tex_key(t: Texture2D) -> String:
	for k in bg3_map_tex_cache:
		if bg3_map_tex_cache[k] == t:
			return k
	return ""


## Material files that are see-through cut-outs (leaves, webs, grates, banners...).
func _bg3_map_cutout(mfile: String) -> bool:
	for w in ["alpha", "foliage", "vegetation", "grass", "cloth", "web", "masked", "cutout", "leaf", "leaves"]:
		if mfile.contains(w):
			return true
	return false


## Material files that only make sense with BG3's own renderer (fake shadows, decals, fx, water planes).
func _bg3_map_hidden(mfile: String) -> bool:
	for w in ["shadowplane", "decal", "_fx", "fx_", "invisible", "blocker", "occluder"]:
		if mfile.contains(w):
			return true
	return false


## BG3 terrain (floors, ground, cave ceilings): one mesh per terrain piece, its four main paint
## layers blended by the vertex colour (R,G,B,A = layer 1..4 weights), UV in metres.
var bg3_terrain_shader: Shader

func _bg3_map_terrains(root: Node3D, d: Dictionary, tex_root: String, missing_colors: Dictionary) -> int:
	var troot := String(d.get("terrain_root", ""))
	var n := 0
	for t in d.get("terrains", []):
		var f := troot.path_join(String(t.get("glb", "")))
		if not FileAccess.file_exists(f):
			continue
		var sc := _gltf_scene(f) as Node3D
		if sc == null:
			continue
		sc.name = String(t.get("name", "Terrain")).validate_node_name()
		for tmi in sc.find_children("*", "MeshInstance3D", true, false):
			tmi.set_meta("bg3_terrain", true)
		var p: Array = t.get("pos", [0, 0, 0])
		var q: Array = t.get("rot", [0, 0, 0, 1])
		var s := float(t.get("scale", 1.0))
		sc.transform = Transform3D(Basis(Quaternion(float(q[0]), float(q[1]), float(q[2]), float(q[3])).normalized()).scaled(Vector3.ONE * s),
			Vector3(float(p[0]), float(p[1]), float(p[2])))
		var sm := ShaderMaterial.new()
		sm.shader = _bg3_terrain_shader()
		var tiling := Vector4(0.25, 0.25, 0.25, 0.25)
		var has_a := Vector4.ZERO
		var has_n := Vector4.ZERO
		var ag := Vector4.ZERO
		var layers: Array = t.get("layers", [])
		for i in mini(layers.size(), 4):
			var e: Dictionary = layers[i]
			tiling[i] = float(e.get("tiling", 0.25))
			if e.has("albedo"):
				var ap := tex_root.path_join(String(e.albedo))
				var at := _bg3_map_texture(ap)
				if at:
					sm.set_shader_parameter("a%d" % i, at)
					has_a[i] = 1.0
				else:
					missing_colors[ap] = true
			if e.has("normal"):
				var np := tex_root.path_join(String(e.normal))
				var nt := _bg3_map_texture(np)
				if nt:
					sm.set_shader_parameter("n%d" % i, nt)
					has_n[i] = 1.0
					ag[i] = 1.0 if bg3_tex_ag.has(np) else 0.0
		sm.set_shader_parameter("tiling", tiling)
		sm.set_shader_parameter("has_a", has_a)
		sm.set_shader_parameter("has_n", has_n)
		sm.set_shader_parameter("ag", ag)
		for mi in sc.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			for si in m.mesh.get_surface_count():
				m.set_surface_override_material(si, sm)
		root.add_child(sc)
		n += 1
	return n


func _bg3_terrain_shader() -> Shader:
	if bg3_terrain_shader == null:
		bg3_terrain_shader = Shader.new()
		bg3_terrain_shader.code = """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D a0 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D a1 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D a2 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D a3 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D n0 : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D n1 : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D n2 : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D n3 : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tiling = vec4(0.25);
uniform vec4 has_a = vec4(0.0);
uniform vec4 has_n = vec4(0.0);
uniform vec4 ag = vec4(0.0);
vec3 alb(sampler2D t, float has, vec2 uv) { return has > 0.5 ? texture(t, uv).rgb : vec3(0.32, 0.3, 0.27); }
vec2 nrm(sampler2D t, float has, float is_ag, vec2 uv) {
	if (has < 0.5) { return vec2(0.5); }
	vec4 n = texture(t, uv);
	return is_ag > 0.5 ? n.ag : n.rg;
}
void fragment() {
	vec4 w = COLOR;
	w /= max(w.r + w.g + w.b + w.a, 0.0001);
	vec2 uv = UV;
	vec3 c = w.r * alb(a0, has_a.x, uv * tiling.x) + w.g * alb(a1, has_a.y, uv * tiling.y)
		+ w.b * alb(a2, has_a.z, uv * tiling.z) + w.a * alb(a3, has_a.w, uv * tiling.w);
	vec2 nn = w.r * nrm(n0, has_n.x, ag.x, uv * tiling.x) + w.g * nrm(n1, has_n.y, ag.y, uv * tiling.y)
		+ w.b * nrm(n2, has_n.z, ag.z, uv * tiling.z) + w.a * nrm(n3, has_n.w, ag.w, uv * tiling.w);
	ALBEDO = c;
	NORMAL_MAP = vec3(nn, 0.0);
	ROUGHNESS = 0.85;
}
"""
	return bg3_terrain_shader


var _lod_rx: RegEx = null
func _bg3_lod_rx() -> RegEx:
	if _lod_rx == null:
		_lod_rx = RegEx.create_from_string("_LOD[1-9]")
	return _lod_rx


func _assemble_bg3_map(path: String, d: Dictionary) -> Node3D:
	var groot := String(d.get("glb_root", ""))
	var mats: Dictionary = d.get("materials", {})
	var troot := String(d.get("tex_root", ""))
	if not bg3_map_loaded:
		_bg3_load_map()
	var vroot := String(d.get("vt_root", bg3_map.get("vt_root", "")))
	if vroot == "" and DirAccess.dir_exists_absolute("D:/baulders gate virtual textures"):
		vroot = "D:/baulders gate virtual textures"
	var painted := 0
	var root := Node3D.new()
	root.name = String(d.get("bg3_map", "BG3 map")).validate_node_name()
	var cache := {}
	var missing := {}
	var missing_colors := {}
	var placed := 0
	var t0 := Time.get_ticks_msec()
	var _bgl: Array = d.get("instances", [])
	var _bgi := 0
	for it in _bgl:
		_bgi += 1
		_loading("Loading %s: piece %d of %d" % [String(d.get("bg3_map", "map")), _bgi, _bgl.size()], float(_bgi) / maxf(_bgl.size(), 1))
		var a: Array = it
		if String(a[0]).contains("InvisibleBlocker") or String(a[0]).contains("/Engine/Assets/Scenery/Primitives/"):
			continue   # BG3's invisible walls: never drawn in the game
		var key := String(a[0]) + "|" + String(a[1])
		if not cache.has(key):
			var src: Node3D = null
			var f := groot.path_join(String(a[0]))
			if FileAccess.file_exists(f):
				var sc := _gltf_scene(f) as Node3D
				if sc != null:
					src = sc
					# BG3 models carry LOD1+ copies of every part; drawing them on top flickers.
					for mi in sc.find_children("*", "MeshInstance3D", true, false):
						var mn := String(mi.name) + " " + ((mi as MeshInstance3D).mesh.resource_name if (mi as MeshInstance3D).mesh else "")
						if _bg3_lod_rx().search(mn) != null:
							mi.get_parent().remove_child(mi)
							mi.free()
					painted += _bg3_map_paint(sc, mats.get(String(a[0]), {}), vroot, troot, String(a[0]), missing_colors)
					var obj := String(a[1])
					if obj != "":
						var hit := sc.find_child(obj, true, false) as Node3D
						if hit != null and hit != sc:
							hit.get_parent().remove_child(hit)
							hit.transform = Transform3D.IDENTITY
							src = hit
							sc.free()
			cache[key] = src
			if src == null:
				missing[String(a[0]).get_file().get_basename()] = true
		var proto: Node3D = cache[key]
		if proto == null:
			continue
		var n := proto.duplicate() as Node3D
		var q := Quaternion(float(a[5]), float(a[6]), float(a[7]), float(a[8])).normalized()
		var local_scale := Vector3(float(a[9]), float(a[10]), float(a[11]))
		n.transform = Transform3D(Basis(q).scaled_local(local_scale), Vector3(float(a[2]), float(a[3]), float(a[4])))
		root.add_child(n)
		placed += 1
	for prototype in cache.values():
		if prototype != null:
			(prototype as Node3D).free()
	var floors := _bg3_map_terrains(root, d, troot, missing_colors)
	_loading_done()
	var msg := "%s: placed %d pieces in %.1fs." % [root.name, placed, (Time.get_ticks_msec() - t0) / 1000.0]
	if floors > 0:
		msg += " %d floor / ground piece(s)." % floors
	if not d.has("terrains"):
		msg += " No floors yet: run tools\\BG3 Map Builder\\4 Refresh BG3 map textures."
	elif floors < d.terrains.size():
		msg += " %d floor / ground file(s) could not be loaded." % (d.terrains.size() - floors)
	if not mats.is_empty():
		msg += " %d parts textured." % painted
	elif placed > 0:
		msg += " No textures yet (rebuild the map with the newest '2 Build BG3 map')."
	if not missing.is_empty():
		msg += " %d model(s) missing (run '2 Build BG3 map' again), e.g. %s" % [missing.size(), ", ".join(missing.keys().slice(0, 3))]
	if not missing_colors.is_empty():
		msg += " %d color texture file(s) could not be loaded." % missing_colors.size()
	_status(msg)
	if placed == 0 and floors == 0:
		root.queue_free()
		return null
	return root


## Instance maps (Spider-Man 2): {"models": [glb paths relative to glb_root], "instances": [[model index,
## 12 floats: rows x-axis, y-axis, z-axis, translation]]}. Models used many times become MultiMeshes, so a
## city block with tens of thousands of pieces stays fast.
# ---- Loading bar: drawn straight through the renderer and forced onto the screen, so it shows progress
# even while a long load (a whole map) holds the main thread. Throttled to ~8 redraws a second.
var _lb_layer: CanvasLayer = null
var _lb_ci := RID()
var _lb_last := 0


func _loading(text: String, frac: float) -> void:
	var now := Time.get_ticks_msec()
	if _lb_layer != null and now - _lb_last < 120 and frac < 1.0:
		return
	_lb_last = now
	if _lb_layer == null:
		_lb_layer = CanvasLayer.new()
		_lb_layer.layer = 120
		add_child(_lb_layer)
		var holder := Node2D.new()
		_lb_layer.add_child(holder)
		_lb_ci = RenderingServer.canvas_item_create()
		RenderingServer.canvas_item_set_parent(_lb_ci, holder.get_canvas_item())
	_lb_layer.visible = true
	RenderingServer.canvas_item_clear(_lb_ci)
	var vs := get_viewport().get_visible_rect().size
	var w := minf(560.0, vs.x - 60.0)
	var x := (vs.x - w) * 0.5
	var y := vs.y * 0.5
	var f := clampf(frac, 0.0, 1.0)
	RenderingServer.canvas_item_add_rect(_lb_ci, Rect2(x - 18, y - 50, w + 36, 96), Color(0.07, 0.07, 0.08, 0.94))
	RenderingServer.canvas_item_add_rect(_lb_ci, Rect2(x, y + 6, w, 14), Color(0.22, 0.22, 0.25))
	RenderingServer.canvas_item_add_rect(_lb_ci, Rect2(x, y + 6, w * f, 14), Color(0.35, 0.65, 1.0))
	var font := ThemeDB.fallback_font
	font.draw_string(_lb_ci, Vector2(x, y - 18), text, HORIZONTAL_ALIGNMENT_LEFT, w, 16, Color(0.92, 0.92, 0.95))
	font.draw_string(_lb_ci, Vector2(x + w - 44, y + 40), "%d%%" % int(round(f * 100.0)), HORIZONTAL_ALIGNMENT_LEFT, 60, 14, Color(0.7, 0.7, 0.75))
	RenderingServer.force_draw(true)


func _loading_done() -> void:
	if _lb_layer != null:
		RenderingServer.canvas_item_clear(_lb_ci)
		_lb_layer.visible = false


## Whole maps reuse the same few hundred textures across thousands of pieces. While a map loads, every
## picture is decoded once, shrunk to MAP_TEX_MAX and block-compressed, and every piece shares that copy.
## Without this a map held each 4K texture again for every model that used it and ran out of memory.
const MAP_TEX_MAX := 1024


class MapTextureShare extends GLTFDocumentExtension:
	var active := false
	var cap := MAP_TEX_MAX
	var images := {}      # file key -> shrunk Image (only until the first piece using it has made its texture)
	var textures := {}    # file key -> the first ImageTexture made from it (shared by every later piece)
	var order := []       # keys of the current document's images, in file order

	func _import_preflight(_state: GLTFState, _ext: PackedStringArray) -> Error:
		order = []
		return OK

	func _parse_image_data(_state: GLTFState, data: PackedByteArray, _mime: String, ret: Image) -> Error:
		if not active:
			order.append("")
			return OK
		var n := data.size()
		var key := "%d:%d:%d" % [n, hash(data.slice(0, 8192)), hash(data.slice(maxi(0, n - 8192)))]
		order.append(key)
		if textures.has(key):
			# already on the GPU from an earlier piece: a 4x4 stand-in, swapped for the shared texture below
			ret.copy_from(Image.create_empty(4, 4, false, Image.FORMAT_RGBA8))
			return OK
		if not images.has(key):
			var img := Image.new()
			var err := img.load_png_from_buffer(data) if _mime.contains("png") or data.slice(0, 4) == PackedByteArray([0x89, 0x50, 0x4E, 0x47]) else img.load_jpg_from_buffer(data)
			if err != OK:
				err = img.load_webp_from_buffer(data)
			if err != OK or img.is_empty():
				order[order.size() - 1] = ""
				return OK
			var big := maxi(img.get_width(), img.get_height())
			if big > cap:
				var f := float(cap) / big
				img.resize(maxi(1, int(img.get_width() * f)), maxi(1, int(img.get_height() * f)), Image.INTERPOLATE_BILINEAR)
			if img.is_compressed() == false:
				img.generate_mipmaps()
				if img.get_width() % 4 == 0 and img.get_height() % 4 == 0:
					img.compress(Image.COMPRESS_S3TC, Image.COMPRESS_SOURCE_GENERIC)
			images[key] = img
		ret.copy_from(images[key])
		return OK

	func share(state: GLTFState, scene: Node) -> void:
		if not active or order.is_empty():
			return
		var imgs := state.get_images()
		var swap := {}
		for i in mini(imgs.size(), order.size()):
			var key: String = order[i]
			var t: Texture2D = imgs[i]
			if key == "" or t == null:
				continue
			if textures.has(key):
				if textures[key] != t:
					swap[t] = textures[key]
			else:
				textures[key] = t
			images.erase(key)
		if swap.is_empty():
			return
		var seen := {}
		for mi in scene.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			var mats := [m.material_override]
			if m.mesh != null:
				for si in m.mesh.get_surface_count():
					mats.append(m.mesh.surface_get_material(si))
					mats.append(m.get_surface_override_material(si))
			for mat in mats:
				if not (mat is BaseMaterial3D) or seen.has(mat):
					continue
				seen[mat] = true
				for slot in BaseMaterial3D.TEXTURE_MAX:
					var tx: Texture2D = (mat as BaseMaterial3D).get_texture(slot)
					if tx != null and swap.has(tx):
						(mat as BaseMaterial3D).set_texture(slot, swap[tx])

	func reset() -> void:
		active = false
		images = {}
		textures = {}
		order = []


var _map_tex_share: MapTextureShare = null


func _map_textures_begin(n_models: int = 0) -> void:
	if _map_tex_share == null:
		_map_tex_share = MapTextureShare.new()
		GLTFDocument.register_gltf_document_extension(_map_tex_share)
	_map_tex_share.reset()
	# big maps (Space Marine 2's Tower: ~1,900 models, ~1,700 textures) get smaller copies so they fit in memory
	_map_tex_share.cap = MAP_TEX_MAX if n_models < 400 else (512 if n_models < 1200 else 256)
	_map_tex_share.active = true


func _map_textures_end() -> void:
	if _map_tex_share != null:
		_map_tex_share.reset()


## Witcher 3 pieces the game draws with its own shaders: puddles (water), waterfalls (fx) and
## decals (hay, blood, dirt: cut-out cards). Without this they show as flat grey or square cards.
var _w3_puddle_mat: ShaderMaterial
var _w3_waterfall_mat: ShaderMaterial


func _w3_special_materials(sc: Node, rel: String) -> void:
	var kind := ""
	if rel.contains("puddle"):
		kind = "puddle"
	elif rel.contains("fx/water/waterfall"):
		kind = "waterfall"
	elif rel.contains("/decals/") or rel.contains("blood"):
		kind = "decal"
	if kind == "":
		return
	for mi in sc.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		if kind == "puddle":
			if _w3_puddle_mat == null:
				_w3_puddle_mat = ShaderMaterial.new()
				_w3_puddle_mat.shader = load("res://shaders/w3_puddle.gdshader")
			var mat := _w3_puddle_mat
			var src := m.mesh.surface_get_material(0) as BaseMaterial3D
			if src != null and src.normal_texture != null:
				mat = _w3_puddle_mat.duplicate()
				mat.set_shader_parameter("wave_normal", src.normal_texture)
				mat.set_shader_parameter("use_wave", true)
			m.material_override = mat
		elif kind == "waterfall":
			if _w3_waterfall_mat == null:
				_w3_waterfall_mat = ShaderMaterial.new()
				_w3_waterfall_mat.shader = load("res://shaders/w3_waterfall.gdshader")
			m.material_override = _w3_waterfall_mat
		else:
			for si in m.mesh.get_surface_count():
				var bm := m.mesh.surface_get_material(si) as BaseMaterial3D
				if bm == null or bm.albedo_texture == null:
					continue
				var dm := bm.duplicate() as BaseMaterial3D
				dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				dm.alpha_scissor_threshold = 0.35
				dm.cull_mode = BaseMaterial3D.CULL_DISABLED
				m.set_surface_override_material(si, dm)
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _assemble_instance_map(path: String, d: Dictionary, title: String) -> Node3D:
	var groot := path.get_base_dir().path_join(String(d.get("glb_root", ".")))
	var files: Array = d.get("models", [])
	# hide_meshes: {model index: [mesh names]} lower-detail copies to leave out (Space Marine 2 keeps every LOD)
	var hide_all: Dictionary = d.get("hide_meshes", {}) if d.get("hide_meshes") is Dictionary else {}
	# static_skins: level pieces exported with a skin but no real animation -- draw them in their rest pose
	var static_skins := bool(d.get("static_skins", false))
	var by_model := {}
	var region_boxes = null
	if map_region.has_area():
		var ov = JSON.parse_string(FileAccess.get_file_as_string(path.get_basename() + ".overview.json"))
		if ov is Dictionary and ov.get("boxes") is Array:
			region_boxes = ov.boxes
	var inst_all: Array = d.get("instances", [])
	for ii in inst_all.size():
		var a: Array = inst_all[ii]
		if a.size() < 13:
			continue
		if map_region.has_area():
			if region_boxes != null and ii < region_boxes.size():
				var bx = region_boxes[ii]
				if not (bx is Array) or not map_region.intersects(Rect2(float(bx[0]), float(bx[1]), float(bx[2]) - float(bx[0]), float(bx[3]) - float(bx[1]))):
					continue
			elif not map_region.grow(25.0).has_point(Vector2(float(a[10]), float(a[12]))):
				continue
		var xf := Transform3D(Basis(Vector3(a[1], a[2], a[3]), Vector3(a[4], a[5], a[6]), Vector3(a[7], a[8], a[9])),
			Vector3(a[10], a[11], a[12]))
		var k := int(a[0])
		if not by_model.has(k):
			by_model[k] = []
		(by_model[k] as Array).append(xf)
	var root := Node3D.new()
	root.name = title.validate_node_name()
	# level ground (Battlefront II terrain tiles under .../_terrain/) goes in its own group so it can be hidden:
	# some levels (Hoth's Echo Base) are mostly inside the mountain, under the ground
	var terrain_root := Node3D.new()
	terrain_root.name = "Terrain"
	terrain_root.set_meta("terrain", true)
	var placed := 0
	var missing := 0
	var t0 := Time.get_ticks_msec()
	var _ln := by_model.size()
	var _li := 0
	_map_textures_begin(_ln)
	# Space Marine 2 ships every level of detail. A big map (the Tower: ~1,900 different models) would not fit
	# in memory at full detail, so it shows a lower-detail copy of each piece, as the game does at a distance.
	var lod_shift := 0 if _ln < 700 else (1 if _ln < 1200 else (2 if _ln < 1500 else 3))
	# very big maps (the Tower: 1,900 models, 320,000 pieces) also leave out small clutter (bolts, cables,
	# debris under ~40 cm): an 8 GB graphics card can't hold every piece of them at once
	var n_pieces := 0
	for k0 in by_model:
		n_pieces += (by_model[k0] as Array).size()
	var min_size := 0.4 if (_ln >= 1200 or n_pieces >= 150000) else 0.0
	var skipped_small := 0
	if lod_shift > 0:
		_status("%s is a very big map: using lower-detail copies of its pieces so it fits in memory." % title)
	print("[map] %s: %d models, %d pieces, lod_shift %d, min_size %.2f, texture cap %d" % [title, _ln, n_pieces, lod_shift, min_size, _map_tex_share.cap])
	for k in by_model:
		_li += 1
		_loading("Loading %s: model %d of %d (%d pieces placed)" % [title, _li, _ln, placed], float(_li) / maxf(_ln, 1))
		if _li % 100 == 0:
			# breadcrumbs in the log (logs\godot.log next to the app): how far a crash got and how full memory was
			print("[map] %s: model %d/%d, %d placed, RAM %d MB, video memory %d MB, nodes %d" % [title, _li, _ln, placed,
				OS.get_static_memory_usage() / 1048576, int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)) / 1048576,
				int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))])
		if int(k) >= files.size():
			continue
		var f := groot.path_join(String(files[int(k)])).simplify_path()
		var sc: Node3D = _gltf_scene(f) as Node3D if FileAccess.file_exists(f) else null
		if sc == null:
			missing += 1
			continue
		if f.to_lower().contains("witcher"):
			_w3_special_materials(sc, String(files[int(k)]).to_lower())
		var xfs: Array = by_model[k]
		var dest: Node3D = terrain_root if String(files[int(k)]).contains("/_terrain/") else root
		var hide: Array = hide_all.get(str(k), [])
		if lod_shift > 0 and not hide.is_empty():
			hide = _lower_lod_hide(sc, hide, lod_shift)
		var parts := []
		var drop := []
		var whole := AABB()
		var first := true
		for mi in sc.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			if m.mesh == null:
				continue
			if not hide.is_empty() and _hidden_part(String(m.name), hide):
				drop.append(m)      # other detail levels: freed, so they don't take graphics memory
				continue
			var bx: AABB = _rel_xform(m, sc) * m.get_aabb()
			whole = bx if first else whole.merge(bx)
			first = false
			if m.skin == null or static_skins:
				parts.append([m, _rel_xform(m, sc)])
		for m in drop:
			m.get_parent().remove_child(m)
			m.free()
		if min_size > 0.0 and not first and whole.get_longest_axis_size() < min_size:
			skipped_small += xfs.size()
			sc.free()
			continue
		if (xfs.size() >= 4 or static_skins) and not parts.is_empty():
			for pr in parts:
				var m: MeshInstance3D = pr[0]
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = m.mesh
				mm.instance_count = xfs.size()
				for i in xfs.size():
					mm.set_instance_transform(i, (xfs[i] as Transform3D) * (pr[1] as Transform3D))
				var mmi := MultiMeshInstance3D.new()
				mmi.name = String(files[int(k)]).get_file().get_basename().validate_node_name()
				mmi.multimesh = mm
				if m.material_override != null:
					mmi.material_override = m.material_override
				else:
					for si in m.mesh.get_surface_count():
						var sm := m.get_surface_override_material(si)
						if sm != null:
							mm.mesh = mm.mesh.duplicate()
							mm.mesh.surface_set_material(si, sm)
				dest.add_child(mmi)
			sc.free()
		else:
			for i in xfs.size():
				var n := sc.duplicate() as Node3D if i < xfs.size() - 1 else sc
				n.transform = xfs[i]
				dest.add_child(n)
		placed += xfs.size()
	if terrain_root.get_child_count() > 0:
		root.add_child(terrain_root)
	else:
		terrain_root.free()
	_map_textures_end()
	_loading_done()
	_status("%s: placed %d pieces (%d different models) in %.1fs.%s%s" % [title, placed, by_model.size(),
		(Time.get_ticks_msec() - t0) / 1000.0, (" %d model file(s) missing." % missing) if missing > 0 else "",
		(" Left out %d small pieces to fit in graphics memory." % skipped_small) if skipped_small > 0 else ""])
	if placed == 0:
		root.queue_free()
		return null
	return root


## The hide list for showing `shift` levels lower detail: each shown mesh group and its lower-detail copies
## (hidden groups with the same bounds and fewer vertices) form a chain; the chosen copy shows, the rest hide.
func _lower_lod_hide(sc: Node3D, hide: Array, shift: int) -> Array:
	var groups := {}
	for mi in sc.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var nm := String(m.name)
		var i := nm.find("_node")
		var g := nm.left(i) if i > 0 else nm
		var box: AABB = _rel_xform(m, sc) * m.get_aabb()
		var verts := 0
		for si in m.mesh.get_surface_count():
			verts += m.mesh.surface_get_array_len(si)
		if not groups.has(g):
			groups[g] = {"box": box, "verts": 0}
		groups[g].box = (groups[g].box as AABB).merge(box)
		groups[g].verts = int(groups[g].verts) + verts
	var hidden := {}
	for h in hide:
		hidden[String(h)] = true
	var out := hide.duplicate()
	var names := groups.keys()
	names.sort()
	for g in names:
		if hidden.has(g):
			continue
		var gb: AABB = groups[g].box
		var tol := 0.08 * maxf(gb.get_longest_axis_size(), 0.001)
		var chain := [g]
		for h in names:
			if not hidden.has(h):
				continue
			var hb: AABB = groups[h].box
			if hb.position.distance_to(gb.position) <= tol * 1.8 and hb.end.distance_to(gb.end) <= tol * 1.8 and int(groups[h].verts) < int(groups[g].verts):
				chain.append(h)
		if chain.size() < 2:
			continue
		chain.sort_custom(func(a, b): return int(groups[a].verts) > int(groups[b].verts))
		var pick: String = chain[mini(shift, chain.size() - 1)]
		for c in chain:
			if c == pick:
				out.erase(c)
			elif not out.has(c):
				out.append(c)
	return out


## glTF mesh groups are imported as nodes "<group>", "<group>_node", "<group>_node_0", ...
func _hidden_part(node_name: String, hide: Array) -> bool:
	for h in hide:
		var g := String(h)
		if node_name == g or node_name.begins_with(g + "_node"):
			return true
	return false


## A whole game stage = several level files (persistent level + art sub-levels) assembled together.
## Stage file: {"stage": "Asgard", "levels": [json paths], "mesh_roots": [folders holding the .glb meshes]}
func _assemble_ue_stage(stage_path: String, st: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = String(st.get("stage", stage_path.get_file().get_basename())).validate_node_name()
	var index := {}
	for r in st.get("mesh_roots", []):
		_index_meshes(String(r), index)
	var total := 0
	var t0 := Time.get_ticks_msec()
	for lv in st.get("levels", []):
		var lp := String(lv)
		if lp.is_relative_path():
			lp = stage_path.get_base_dir().path_join(lp)
		if not FileAccess.file_exists(lp):
			continue
		var part := _assemble_ue_map(lp, st.get("mesh_roots", []), index)
		if part != null:
			total += part.get_child_count()
			root.add_child(part)
	if total == 0 and not ue_allow_standins:
		root.queue_free()
		ue_allow_standins = true
		var again := _assemble_ue_stage(stage_path, st)
		ue_allow_standins = false
		if again != null:
			_status("%s: this area is mostly open desert, so it shows the game's low-detail terrain shape." % again.name)
		return again
	if root.get_child_count() == 0:
		root.queue_free()
		_status("%s has no buildings or rocks to show: it's open desert, and the desert ground itself (terrain) can't be loaded yet." % String(st.get("stage", stage_path.get_file().get_basename())))
		return null
	_status("%s: assembled %d pieces from %d level files in %.1fs." % [root.name, total, st.get("levels", []).size(), (Time.get_ticks_msec() - t0) / 1000.0])
	return root


# ---- Game maps browser: search + collapsible game > type > environment tree ---------------

var map_search := ""
var map_tree_open := {}          # group key -> true when the user expanded it
# Map overview (tools\map_overview.py writes <map>.overview.png/.json): pick an area on the picture, load only it
var map_region := Rect2()        # world X/Z area to load; empty = whole map
var map_ov_center := Vector2.ZERO
var map_ov_drag_from := Vector2(-1, -1)
var map_ov_size := 200.0         # metres across when you just click
var map_ov_custom := Rect2()     # dragged box (world), overrides the click size
var map_env_cache := {}          # map path -> [modified time, type, environment]
var map_env_cache_loaded := false
const MAP_ENV_CACHE := "map_environments.json"

## [environment, words in the map's name]. First match wins, so specific places come first.
const MAP_ENV_WORDS := [
	["Underdark", ["underdark", "myconid", "grymforge", "sussur", "arcane tower", "und_"]],
	["Hell & Avernus", ["avernus", "hell", "infernal", "nine hells"]],
	["Astral & dream", ["astral", "mindarena", "mind arena", "dream", "netherbrain", "morphic"]],
	["Nautiloid & boats", ["nautiloid", "ship", "boat", "raft", "submersible"]],
	["Crypt & tomb", ["crypt", "tomb", "mausoleum", "graveyard", "cemetery", "catacomb", "sarcophag", "ossuary"]],
	["Sewer", ["sewer", "undercity", "cistern"]],
	["Dungeon & prison", ["dungeon", "prison", "jail", "cell", "basement", "cellar", "vault", "oubliette"]],
	["Temple & shrine", ["temple", "shrine", "chapel", "church", "abbey", "monastery", "cathedral", "sanctum", "sanctuary", "altar", "tabernacle"]],
	["Castle & fortress", ["castle", "fortress", "fort", "keep", "citadel", "tower", "moonrise", "wyrmrock", "wyrm rock", "barracks", "rampart", "bastion", "palace", "throne"]],
	["Tavern & inn", ["tavern", "inn", "elfsong", "brewery", "pub"]],
	["Library & archive", ["library", "archive", "study", "museum", "observatory", "lab", "laboratory"]],
	["House & interior", ["house", "home", "manor", "mansion", "estate", "room", "shop", "store", "office", "bank", "bathhouse", "theatre", "theater", "orphanage", "foundry", "workshop", "bedroom", "hall", "apothecary", "gazette", "sundries"]],
	["Forest", ["forest", "woods", "grove", "druid", "owlbear", "glade", "blighted", "jungle"]],
	["Swamp", ["swamp", "bog", "marsh", "hag", "riverside teahouse"]],
	["Cave", ["cave", "cavern", "grotto", "hollow", "mine", "lair", "den"]],
	["Mountain & cliffs", ["mountain", "cliff", "peak", "chasm", "canyon", "creche", "crèche", "rosymorn", "ridge"]],
	["Coast & water", ["beach", "coast", "harbor", "harbour", "dock", "river", "lake", "shore", "waterfall", "bridge"]],
	["Ruins", ["ruin", "crashsite", "crash site", "rubble", "collapsed"]],
	["Camp & village", ["camp", "village", "hamlet", "farm", "outpost", "tent"]],
	["City streets", ["city", "street", "district", "square", "market", "rivington", "crossing", "wyrmsway", "lower", "upper", "baldur", "plaza", "arena", "capital", "new york", "slums", "vista"]],
]

## [environment, asset-path words] for maps whose name says nothing: what the map is built from.
const MAP_ENV_CONTENT := [
	["Underdark", ["underdark", "mushroom", "myconid"]],
	["Crypt & tomb", ["crypt", "tomb", "sarcophag", "coffin"]],
	["Dungeon & prison", ["/dungeon", "dungeon_", "prison"]],
	["Cave", ["/cave", "cave_", "stalag"]],
	["Castle & fortress", ["castle", "castlewall"]],
	["Forest", ["/trees", "tree_", "vegetation", "/plants"]],
	["Mountain & cliffs", ["/cliffs", "cliff_"]],
	["City streets", ["tilesets/city", "buildings/city"]],
	["House & interior", ["/furniture", "fur_"]],
]

## BG3 level name prefix -> part of the game (shown after the map's name).
const BG3_REGIONS := {"WLD": "Act 1", "SCL": "Act 2", "BGO": "Rivington & Wyrm's Rock", "CTY": "Lower City",
	"BGH": "Baldur's Gate", "CRE": "Rosymorn", "IRN": "Iron Throne", "END": "Finale", "EPI": "Epilogue",
	"CMP": "Camp", "INT": "Interlude", "TUT": "Nautiloid", "GLO": "Global", "PLT": "Set piece", "BGC": "Baldur's Gate"}


## The list of game maps is kept in map_index.json so opening the World tab doesn't walk every game's _maps folder
## (slow on a USB drive, and BG3 alone has thousands). "Rescan" rebuilds it; nothing is loaded until you pick a map.
const MAP_INDEX := "map_index.json"


func _map_index_load() -> Array:
	var f := FileAccess.open(_profile_path(MAP_INDEX), FileAccess.READ)
	if f == null:
		return []
	var v = JSON.parse_string(f.get_as_text())
	if v is Dictionary and v.get("games", []) == library_games and v.get("entries") is Array:
		return v.entries
	return []


func _map_index_save(entries: Array) -> void:
	var f := FileAccess.open(_profile_path(MAP_INDEX), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"games": library_games, "entries": entries}))


## Games that have a _maps folder (only a folder check per game - fast).
func _map_games() -> Array:
	var out := []
	for g in library_games:
		if DirAccess.dir_exists_absolute(_game_dir(String(g)).path_join("_maps")):
			out.append(String(g))
	return out


var map_idx_mem := {}        # game -> its map entries
var map_browser_game := ""


func _map_index_file(g: String) -> String:
	return _profile_path("map_index_%s.json" % g.validate_filename())


## One game's map list if it has been indexed before ([] = not yet). Never walks the folder.
func _map_index_cached(g: String) -> Array:
	if map_idx_mem.has(g):
		return map_idx_mem[g]
	var fp := _map_index_file(g)
	if FileAccess.file_exists(fp):
		var v = JSON.parse_string(FileAccess.get_file_as_string(fp))
		if v is Dictionary and v.get("dir", "") == _game_dir(g) and v.get("entries") is Array:
			map_idx_mem[g] = v.entries
			return v.entries
	# the older all-games index still holds this game's maps: reuse them
	var f := FileAccess.open(_profile_path(MAP_INDEX), FileAccess.READ)
	if f:
		var v2 = JSON.parse_string(f.get_as_text())
		if v2 is Dictionary and v2.get("entries") is Array:
			var mine := (v2.entries as Array).filter(func(e) -> bool: return String(e.get("game", "")) == g)
			if not mine.is_empty():
				map_idx_mem[g] = mine
				_map_index_game_save(g, mine)
				return mine
	return []


func _map_index_game_save(g: String, entries: Array) -> void:
	var f := FileAccess.open(_map_index_file(g), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"dir": _game_dir(g), "entries": entries}))


## Index one game's maps (only that game's _maps folder), a few at a time so the app stays responsive.
func _map_index_game(g: String, rescan := false) -> Array:
	if not rescan:
		var c := _map_index_cached(g)
		if not c.is_empty():
			return c
	var entries := []
	var changed := false
	var deadline := Time.get_ticks_msec() + 10
	var bg3 := _bg3_game()
	var md := _game_dir(g).path_join("_maps")
	if DirAccess.dir_exists_absolute(md):
		for f in DirAccess.get_files_at(md):
			if f.get_extension().to_lower() != "json" or f.ends_with(".overview.json"):
				continue
			var fp := md.path_join(f)
			var fa := FileAccess.open(fp, FileAccess.READ) if g == bg3 else null
			# Tiny BG3 files are trigger- or item-only levels.
			if fa == null or fa.get_length() >= 2500:
				var e := _map_entry(fp)
				changed = changed or bool(e.get("new", false))
				e.erase("new")
				entries.append(e)
			if Time.get_ticks_msec() >= deadline:
				await get_tree().process_frame
				deadline = Time.get_ticks_msec() + 10
	if changed:
		_save_map_env_cache()
	map_idx_mem[g] = entries
	_map_index_game_save(g, entries)
	return entries


## Every already-indexed map (no indexing).
func _map_index_load_known() -> Array:
	var out := []
	for g in _map_games():
		out.append_array(_map_index_cached(g))
	return out


func _game_maps_browser(parent: Control, _rescan := false) -> void:
	var browser := _sub_box(parent)
	var games := _map_games()
	if games.is_empty():
		UIKit.note(browser, "No game maps yet.")
		return
	var labels := ["Pick a game…"]
	for g in games:
		labels.append("%s%s" % [_game_label(g), "" if _map_index_cached(g).is_empty() else "  (%d)" % _map_index_cached(g).size()])
	if not games.has(map_browser_game):
		map_browser_game = ""
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIKit.option(browser, "Game", labels, games.find(map_browser_game) + 1, func(i: int) -> void:
		map_browser_game = games[i - 1] if i > 0 else ""
		_game_maps_fill(parent, body, map_browser_game, false))
	browser.add_child(body)
	UIKit.note(browser, "Only the game you pick is listed; a map's pieces load when you place it.")
	if map_browser_game != "":
		_game_maps_fill(parent, body, map_browser_game, false)


func _game_maps_fill(parent: Control, body: Control, g: String, rescan: bool) -> void:
	UIKit.clear(body)
	if g == "":
		return
	if rescan or _map_index_cached(g).is_empty():
		UIKit.note(body, "Indexing %s maps…" % _game_label(g))
	var entries: Array = await _map_index_game(g, rescan)
	if not is_instance_valid(body) or not body.is_inside_tree() or map_browser_game != g:
		return
	if entries.is_empty():
		UIKit.clear(body)
		UIKit.note(body, "%s has no maps." % _game_label(g))
		return
	_game_maps_browser_ui(parent, body, entries)


func _game_maps_browser_ui(parent: Control, browser: Control, entries: Array) -> void:
	UIKit.clear(browser)
	var hr := UIKit.row(browser)
	UIKit.header(hr, "%s maps (%d)" % [_game_label(String(entries[0].get("game", ""))), entries.size()])
	var eg := String(entries[0].get("game", ""))
	UIKit.button(hr, "Rescan", func() -> void:
		_game_maps_fill(parent, browser, eg, true))
	var sr := UIKit.row(browser)
	var le := LineEdit.new()
	le.placeholder_text = "Search maps: name, place, environment or #tag (e.g. crypt, Act 2, tavern)"
	le.text = map_search
	le.clear_button_enabled = true
	le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sr.add_child(le)
	var tree := Tree.new()
	tree.hide_root = true
	tree.custom_minimum_size = Vector2(0, 340)
	tree.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tree.select_mode = Tree.SELECT_SINGLE
	browser.add_child(tree)
	var br := UIKit.row(browser)
	var load_b := UIKit.button(br, "Load selected map", func() -> void: pass)
	UIKit.button(br, "Expand all", func() -> void:
		_map_tree_set_all(tree, false))
	UIKit.button(br, "Collapse all", func() -> void:
		_map_tree_set_all(tree, true))
	var fill := func() -> void:
		_fill_map_tree(tree, entries, map_search)
	fill.call()
	le.text_changed.connect(func(t: String) -> void:
		map_search = t
		fill.call())
	tree.item_collapsed.connect(func(it: TreeItem) -> void:
		var k = it.get_metadata(0)
		if k is String and String(k).begins_with("grp:") and map_search.strip_edges() == "":
			map_tree_open[k] = not it.collapsed)
	tree.item_selected.connect(func() -> void:
		var it := tree.get_selected()
		if it == null:
			return
		var k = it.get_metadata(0)
		if k is String and String(k).begins_with("grp:"):
			it.collapsed = not it.collapsed   # click a group to open / close it
			it.deselect(0))
	# the overview (pick an area) sits right under the list, above the buttons, so it's seen
	var ov_box := VBoxContainer.new()
	ov_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	browser.add_child(ov_box)
	browser.move_child(ov_box, tree.get_index() + 1)
	var go := func() -> void:
		var it := tree.get_selected()
		if it == null:
			return
		var k = it.get_metadata(0)
		if k is String and String(k).begins_with("map:"):
			var mp := String(k).substr(4)
			if FileAccess.file_exists(mp.get_basename() + ".overview.png"):
				_map_overview_show(ov_box, mp)   # pick an area first; "Load whole map" is in there
			else:
				_open_game_map(mp)
	tree.item_activated.connect(go)   # double-click or Enter
	load_b.pressed.connect(go)
	load_b.text = "Open selected map"
	UIKit.note(browser, "Click a group to open it. Click a map to see its overview picture, then click or drag on it to pick an area and press Load this area.")
	tree.item_selected.connect(func() -> void:
		var it := tree.get_selected()
		if it == null:
			return
		var k = it.get_metadata(0)
		if k is String and String(k).begins_with("map:"):
			_map_overview_show(ov_box, String(k).substr(4)))
	if map_pending_overview != "":
		var mp := map_pending_overview
		map_pending_overview = ""
		_map_overview_show(ov_box, mp)


## The picture of a map from above, with the area you picked. Click = an area of the chosen size around that spot,
## drag = your own box. Loading then builds only the pieces inside it, so a city or open world stays light.
func _map_overview_show(box: VBoxContainer, path: String) -> void:
	UIKit.clear(box)
	var ovj := path.get_basename() + ".overview.json"
	var ovp := path.get_basename() + ".overview.png"
	var ov = JSON.parse_string(FileAccess.get_file_as_string(ovj)) if FileAccess.file_exists(ovj) else null
	UIKit.header(box, path.get_file().get_basename())
	if not (ov is Dictionary) or not FileAccess.file_exists(ovp):
		UIKit.note(box, "No overview picture for this map yet (tools\\map_overview.py makes them). You can still load the whole map.")
		var r0 := UIKit.row(box)
		UIKit.button(r0, "Load whole map", func() -> void:
			map_region = Rect2()
			_open_game_map(path))
		return
	var b: Array = ov.bounds
	var wb := Rect2(float(b[0]), float(b[1]), float(b[2]) - float(b[0]), float(b[3]) - float(b[1]))
	var img := Image.load_from_file(ovp)
	var tr := TextureRect.new()
	tr.texture = ImageTexture.create_from_image(img)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(0, 320)
	tr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tr.mouse_filter = Control.MOUSE_FILTER_STOP
	box.add_child(tr)
	var sel := ReferenceRect.new()
	sel.editor_only = false
	sel.border_color = Color(1.0, 0.85, 0.2)
	sel.border_width = 2.0
	sel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.add_child(sel)
	var info := UIKit.note(box, "")
	if map_ov_center == Vector2.ZERO or not wb.has_point(map_ov_center):
		map_ov_center = wb.get_center()
	map_ov_custom = Rect2()
	# picture rect inside the TextureRect (keep-aspect, centred) <-> world X/Z
	var pic := func() -> Rect2:
		var ts := tr.size
		var s := minf(ts.x / wb.size.x, ts.y / wb.size.y)
		var ps := wb.size * s
		return Rect2((ts - ps) * 0.5, ps)
	var to_world := func(lp: Vector2) -> Vector2:
		var pr: Rect2 = pic.call()
		return wb.position + (lp - pr.position) / pr.size * wb.size
	var to_local := func(wp: Vector2) -> Vector2:
		var pr: Rect2 = pic.call()
		return pr.position + (wp - wb.position) / wb.size * pr.size
	var region := func() -> Rect2:
		if map_ov_custom.has_area():
			return map_ov_custom
		return Rect2(map_ov_center - Vector2.ONE * map_ov_size * 0.5, Vector2.ONE * map_ov_size)
	var boxes: Array = ov.get("boxes", [])
	var refresh := func() -> void:
		var r: Rect2 = region.call()
		var a: Vector2 = to_local.call(r.position)
		var c: Vector2 = to_local.call(r.end)
		sel.position = a
		sel.size = c - a
		var n := 0
		for bx in boxes:
			if bx is Array and r.intersects(Rect2(float(bx[0]), float(bx[1]), float(bx[2]) - float(bx[0]), float(bx[3]) - float(bx[1]))):
				n += 1
		info.text = "Map %.0f × %.0f m · area %.0f × %.0f m · %d of %d pieces" % [wb.size.x, wb.size.y, r.size.x, r.size.y, n, boxes.size()]
	tr.resized.connect(refresh)
	tr.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				map_ov_drag_from = ev.position
			else:
				var p0: Vector2 = to_world.call(map_ov_drag_from)
				var p1: Vector2 = to_world.call(ev.position)
				if map_ov_drag_from.distance_to(ev.position) > 6.0:
					map_ov_custom = Rect2(Vector2(minf(p0.x, p1.x), minf(p0.y, p1.y)), (p1 - p0).abs())
					map_ov_center = map_ov_custom.get_center()
				else:
					map_ov_custom = Rect2()
					map_ov_center = p1
				map_ov_drag_from = Vector2(-1, -1)
				refresh.call()
		elif ev is InputEventMouseMotion and map_ov_drag_from.x >= 0.0:
			var p0: Vector2 = to_world.call(map_ov_drag_from)
			var p1: Vector2 = to_world.call(ev.position)
			map_ov_custom = Rect2(Vector2(minf(p0.x, p1.x), minf(p0.y, p1.y)), (p1 - p0).abs())
			refresh.call())
	UIKit.slider(box, "Area size (m) when clicking", 25.0, 2000.0, 25.0, map_ov_size, func(v: float) -> void:
		map_ov_size = v
		map_ov_custom = Rect2()
		refresh.call())
	var r1 := UIKit.row(box)
	UIKit.button(r1, "Load this area", func() -> void:
		map_region = region.call()
		await _open_game_map(path)
		map_region = Rect2())
	UIKit.button(r1, "Load area & walk in (on top)", func() -> void:
		map_region = region.call()
		var c: Vector2 = map_ov_center
		await _open_game_map(path)
		map_region = Rect2()
		_walk_in_at(c, false))
	UIKit.button(r1, "…walk in (inside)", func() -> void:
		map_region = region.call()
		var c: Vector2 = map_ov_center
		await _open_game_map(path)
		map_region = Rect2()
		_walk_in_at(c, true))
	var r2 := UIKit.row(box)
	UIKit.button(r2, "Load whole map", func() -> void:
		map_region = Rect2()
		_open_game_map(path))
	UIKit.note(box, "Click the picture to pick a spot (yellow box), or drag to draw your own area. Walk in puts you at person height (1.7 m eyes, walking pace) where you clicked: on top = highest surface there, inside = the first floor with a roof over it.")
	await get_tree().process_frame
	refresh.call()


## Stand at map point (world X/Z) at person height and switch to walking. inside = first floor with at least 2 m
## of headroom under something (a room), else the top surface.
func _walk_in_at(xz: Vector2, inside: bool) -> void:
	_ensure_map_collision()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var hits := []
	var y := 3000.0
	for _k in 24:
		var h = _physics_ray(Vector3(xz.x, y, xz.y), Vector3(xz.x, -3000.0, xz.y))
		if h == null:
			break
		hits.append(h)
		y = (h as Vector3).y - 0.05
	if hits.is_empty():
		_status("Nothing to stand on there: pick a spot over the map's pieces.")
		return
	var floor_pt: Vector3 = hits[0]
	if inside:
		for i in range(1, hits.size()):
			if (hits[i - 1] as Vector3).y - (hits[i] as Vector3).y >= 2.0:
				floor_pt = hits[i]
				break
	explore_walk = true
	explore_speed = 1.5
	_set_explore(true)
	var fwd := -cam.global_basis.z
	fwd = Vector3(fwd.x, 0, fwd.z).normalized() if Vector2(fwd.x, fwd.z).length() > 0.01 else Vector3.FORWARD
	var eye := floor_pt + Vector3.UP * explore_eye
	cam.distance = 0.05
	cam.target = eye + fwd * 0.05
	cam.apply()
	_status("Walking (1.5 m/s, Shift to run). %s. Esc to leave." % ("Inside: first floor with a roof" if inside else "On the top surface"))


func _open_game_map(path: String) -> void:
	_status("Building " + path.get_file().get_basename() + "… (big maps take a while)")
	await get_tree().process_frame
	await get_tree().process_frame
	var mi := _load_map(path)
	if mi >= 0:
		_bring_characters_here()
	_build_quick_tab()


## After a map loads, the characters you already made stand in the middle of the view on the map's
## ground (they'd otherwise stay at the old stage spot, often far off the map or under its terrain).
func _bring_characters_here() -> void:
	var chars := _character_models()
	if chars.is_empty():
		return
	await get_tree().process_frame
	var p := _aim_point()
	var right := cam.global_basis.x
	right = Vector3(right.x, 0, right.z).normalized()
	var k := 0
	for i in chars:
		var m: Dictionary = models[i]
		var n: Node3D = m.node
		var bb := _model_aabb(m)
		var spot := p + right * (1.2 * ceilf(float(k) / 2.0) * (1.0 if k % 2 == 1 else -1.0))   # 0, +1.2, -1.2, +2.4 m…
		var g = _ground_below(spot + Vector3.UP * 3.0)
		if g != null:
			spot.y = (g as Vector3).y
		n.global_position += spot - Vector3(bb.get_center().x, bb.position.y, bb.get_center().z)
		var to_cam := cam.global_position - spot
		n.global_rotation.y = atan2(to_cam.x, to_cam.z)
		k += 1
	_status("Your character%s now on the map where you're looking. Press T (or Place here) to move the selected one somewhere else." % ("s are" if chars.size() > 1 else " is"))


func _map_tree_set_all(tree: Tree, collapse: bool) -> void:
	var stack := [tree.get_root()]
	while not stack.is_empty():
		var it: TreeItem = stack.pop_back()
		if it == null:
			continue
		var k = it.get_metadata(0)
		if k is String and String(k).begins_with("grp:"):
			it.collapsed = collapse
			map_tree_open[k] = not collapse
		for c in it.get_children():
			stack.append(c)


func _fill_map_tree(tree: Tree, entries: Array, query: String) -> void:
	tree.clear()
	var root := tree.create_item()
	var q := query.strip_edges().to_lower()
	var words := q.split(" ", false)
	var shown := []
	for e in entries:
		if _tag_search_hit(_rel_lib(String(e.get("path", ""))), String(e.hay), q):
			shown.append(e)
	shown.sort_custom(func(a, b) -> bool:
		if a.game != b.game:
			return String(a.game) < String(b.game)
		if a.type != b.type:
			return int(a.type_order) < int(b.type_order)
		if a.env != b.env:
			return String(a.env) < String(b.env)
		return String(a.pretty).naturalnocasecmp_to(String(b.pretty)) < 0)
	var groups := {}
	var counts := {}
	for e in shown:
		var keys := ["grp:" + String(e.game), "grp:%s/%s" % [e.game, e.type], "grp:%s/%s/%s" % [e.game, e.type, e.env]]
		for k in keys:
			counts[k] = int(counts.get(k, 0)) + 1
	for e in shown:
		var labels := [String(e.game_label), String(e.type), String(e.env)]
		var keys := ["grp:" + String(e.game), "grp:%s/%s" % [e.game, e.type], "grp:%s/%s/%s" % [e.game, e.type, e.env]]
		var parent := root
		for lv in 3:
			var k: String = keys[lv]
			if not groups.has(k):
				var g := parent.create_child()
				g.set_text(0, "%s  (%d)" % [labels[lv], counts[k]])
				g.set_metadata(0, k)
				g.set_custom_color(0, [Color(0.95, 0.85, 0.6), Color(0.75, 0.85, 1.0), Color(0.8, 0.95, 0.8)][lv])
				# top level open by default; while searching everything with a hit is open
				g.collapsed = false if q != "" else not bool(map_tree_open.get(k, lv == 0))
				groups[k] = g
			parent = groups[k]
		var it := parent.create_child()
		it.set_text(0, String(e.pretty))
		it.set_tooltip_text(0, "%s\n%s" % [e.name, e.path])
		it.set_metadata(0, "map:" + String(e.path))
	if shown.is_empty():
		var none := root.create_child()
		none.set_text(0, "No maps match \"%s\"" % query)
		none.set_selectable(0, false)


## One map's place in the tree: {path, name, pretty, game, game_label, type, type_order, env, hay}.
func _map_entry(path: String) -> Dictionary:
	if not map_env_cache_loaded:
		map_env_cache_loaded = true
		var f := FileAccess.open(_profile_path(MAP_ENV_CACHE), FileAccess.READ)
		if f:
			var v = JSON.parse_string(f.get_as_text())
			if v is Dictionary:
				map_env_cache = v
	var name := path.get_file().get_basename()
	var game := _library_game_of(path)
	var e := {"path": path, "name": name, "game": game, "game_label": _game_label(game)}
	var t := _map_type(game, name)
	e["type"] = t[1]
	e["type_order"] = t[0]
	if int(t[0]) == 0 and String(t[1]).begins_with("Whole"):
		map_env_cache[path] = [FileAccess.get_modified_time(path), String(BG3_REGIONS.get(name.get_slice("_", 0).to_upper(), "Other"))]
	var mt := FileAccess.get_modified_time(path)
	var c = map_env_cache.get(path)
	if c is Array and c.size() >= 2 and int(c[0]) == mt:
		e["env"] = String(c[1])
	else:
		e["env"] = _map_environment(path, name)
		if e.env == "Other" and String(t[1]) == "Camps":
			e["env"] = "Camp & village"
		map_env_cache[path] = [mt, e.env]
		e["new"] = true
	e["pretty"] = _map_pretty(game, name)
	e["hay"] = ("%s %s %s %s %s" % [name, e.pretty, e.env, e.type, e.game_label]).to_lower()
	return e


func _save_map_env_cache() -> void:
	var f := FileAccess.open(_profile_path(MAP_ENV_CACHE), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(map_env_cache))


## [sort order, type label]
func _map_type(game: String, name: String) -> Array:
	if name.begins_with("Space Marine 2 - "):
		var rest := name.trim_prefix("Space Marine 2 - ")
		if rest.begins_with("Story"):
			return [0, "Campaign"]
		if rest.begins_with("Pve") or rest.begins_with("Hm"):
			return [1, "Operations & horde"]
		if rest.begins_with("Pvp"):
			return [2, "Multiplayer (PvP)"]
		return [3, "Hubs"]
	if name.begins_with("Chaotic - "):
		return [1, "Training & side areas"] if name.contains("_TC") else [0, "Main levels"]
	if name.begins_with("Spider-Man 2 - "):
		if name.contains(" - New York block "):
			return [0, "New York (blocks of 3 x 3 tiles)"]
		if name.contains(" - New York tile "):
			return [2, "New York (single tiles)"]
		return [1, "Interiors & missions"]
	if not game.contains("bg3") and not game.contains("baldur"):
		return [0, "Stages"]
	var pre := name.get_slice("_", 0).to_upper()
	if pre == "CMP" or pre == "CAMP":
		return [3, "Camps"]
	if pre == "PLT":
		return [5, "Set pieces"]
	if pre in ["EPI", "CIN"] or name.to_upper().contains("_CIN_") or (pre == "END" and not name.contains("_Main")):
		return [4, "Story & finale"]
	if name.contains("_Main_") or name.ends_with("_Main"):
		return [0, "Whole regions (huge)"]
	if pre == "BGH" or name.to_lower().contains("house") or name.to_lower().contains("interior"):
		return [2, "Interiors"]
	return [1, "Locations"]


func _map_environment(path: String, name: String) -> String:
	# split CamelCase so "WyrmRockDungeon" also matches "wyrm rock"
	var n := name.replace("_", " ")
	var spaced := ""
	for i in n.length():
		var ch := n[i]
		if i > 0 and ch == ch.to_upper() and ch != ch.to_lower() and n[i - 1] == n[i - 1].to_lower() and n[i - 1] != " ":
			spaced += " "
		spaced += ch
	var low := (name + " " + spaced).to_lower()
	for pair in MAP_ENV_WORDS:
		for w in pair[1]:
			if low.contains(String(w)):
				return String(pair[0])
	# nothing in the name: look at what the map is built from (model paths near the top of the file)
	var f := FileAccess.open(path, FileAccess.READ)
	if f:
		var head := f.get_buffer(mini(f.get_length(), 3000000)).get_string_from_utf8().to_lower()
		var best := ""
		var best_n := 4
		for pair in MAP_ENV_CONTENT:
			var cnt := 0
			for w in pair[1]:
				cnt += head.count(String(w))
			if cnt > best_n:
				best_n = cnt
				best = String(pair[0])
		if best != "":
			return best
	return "Other"


## "BGO_WyrmRockDungeon_D_Art" -> "Wyrm Rock Dungeon D · Art  — Rivington & Wyrm's Rock"
func _map_pretty(game: String, name: String) -> String:
	var parts := name.split("_", false)
	var region := ""
	if (game.contains("bg3") or game.contains("baldur")) and parts.size() > 1 and BG3_REGIONS.has(String(parts[0]).to_upper()):
		region = BG3_REGIONS[String(parts[0]).to_upper()]
		parts.remove_at(0)
	var words := []
	for p in parts:
		var spaced := ""
		for i in p.length():
			var ch := p[i]
			if i > 0 and ch == ch.to_upper() and ch != ch.to_lower() and p[i - 1] == p[i - 1].to_lower():
				spaced += " "
			spaced += ch
		words.append(spaced)
	var out := " ".join(words)
	return out + ("  — " + region if region != "" else "")


# ---- Environment tab: explore & maps section -------------------------------------

func _explore_section(box: Control) -> void:
	var r := UIKit.row(box)
	UIKit.button(r, "Load a map / level…", func() -> void:
		_open_dialog(FileDialog.FILE_MODE_OPEN_FILE, ["*.glb, *.gltf, *.fbx, *.obj ; Level models", "*.json ; Unreal level (FModel Properties .json)"], func(p: String) -> void:
			_status("Loading map " + p.get_file() + "… (big maps take a while)")
			await get_tree().process_frame
			await get_tree().process_frame
			_load_map(p)
			_build_quick_tab()))
	var eb := UIKit.button(r, "✈ Leave explore (Esc)" if explore else "✈ Explore (fly)", func() -> void: _set_explore(not explore))
	eb.tooltip_text = "Fly through the scene like Forge: right-drag look, WASD move, Q/E down/up"
	if explore:
		UIKit.note(box, "Right-drag look · WASD move · Q/E down/up · Shift fast · Alt slow · scroll = speed · B save spot · Esc leave")
	r = UIKit.row(box)
	var wk := CheckBox.new()
	wk.text = "Walk (stay on the ground)"
	wk.button_pressed = explore_walk
	wk.toggled.connect(func(b: bool) -> void:
		explore_walk = b
		if b:
			_ensure_map_collision())
	r.add_child(wk)
	UIKit.slider(box, "Fly speed m/s", 0.5, 60, 0.5, explore_speed, func(v: float) -> void: explore_speed = v)
	var nr := UIKit.row(box)
	UIKit.check(nr, "Minimap (N)", nav_on, func(b: bool) -> void: nav_on = b)
	UIKit.button(nr, "Big map (M)", func() -> void:
		nav_on = true
		_nav_set_big(not nav_big))
	UIKit.note(box, "Getting around a map: double-click a floor or doorway in the view to glide there. On the minimap click to go, scroll to zoom; in the big map drag to pan. ▲ ▼ (Page Up / Down) change which storey the map shows.")
	r = UIKit.row(box)
	UIKit.button(r, "Drop character where I'm looking", _drop_here)
	UIKit.button(r, "📌 Save this spot", func() -> void: _save_spot())
	var maps := []
	for i in models.size():
		if models[i].get("map", false):
			maps.append(i)
	if not maps.is_empty():
		var mm: Dictionary = models[maps[-1]]
		var mn: Node3D = mm.node
		var tn := mn.find_child("Terrain", true, false) as Node3D if is_instance_valid(mn) else null
		if tn != null and tn.has_meta("terrain"):
			var tr := UIKit.row(box)
			UIKit.check(tr, "Show ground (terrain)", tn.visible, func(b: bool) -> void: tn.visible = b)
			UIKit.note(box, "Hide the ground to see pieces built inside or under it (Hoth's Echo Base is inside the mountain).")
		UIKit.note(box, "%s — wrong size? Map size:" % mm.name)
		var g := _grid(box, 5)
		for f in [0.01, 0.1, 0.5, 2.0, 10.0]:
			UIKit.button(g, "×%s" % String.num(f), func() -> void:
				mn.scale *= f
				_bump_live())
		if String(mm.get("map_src", "")).get_extension().to_lower() == "json":
			UIKit.option(box, "Axis order", MAP_AXES, map_axis, func(i: int) -> void:
				map_axis = i
				var idx := models.find(mm)
				_delete_model(idx)
				_load_map(mm.map_src)
				_build_quick_tab())
			UIKit.note(box, "If pieces of the level point the wrong way or sit mirrored, try another axis order.")
	if not bookmarks.is_empty():
		UIKit.header(box, "Saved spots (%d)" % bookmarks.size())
		var g2 := _grid(box, 3)
		for bm in bookmarks.duplicate():
			var b := _tile(g2, bm.name, func() -> void: _go_spot(bm), 120)
			if bm.get("thumb"):
				b.icon = bm.thumb
		r = UIKit.row(box)
		var names := ["Remove a spot…"]
		for bm in bookmarks:
			names.append(bm.name)
		UIKit.option(r, "", names, 0, func(i: int) -> void:
			if i > 0:
				bookmarks.remove_at(i - 1)
				_build_world_quick())
		UIKit.note(box, "[ and ] step through saved spots.")


# =========================================================================
# Composition templates: stand-in figures, set, light and camera blocked out
# from a reference painting. Swap each stand-in for your own model.
# =========================================================================

var swap_target: Dictionary = {}


## Replace a stand-in with a real model: same spot, facing, height and pose.
func _swap_model(old: Dictionary, path: String) -> void:
	var on: Node3D = old.node
	var old_bb := _model_aabb(old)
	var xf := on.global_transform
	var keep := {}
	for k in ["pose_dict", "pose_name", "pose_mix", "hand_l", "hand_r", "hand_amt", "look_cam", "head_add", "expr", "expr_amt", "fit"]:
		if old.has(k):
			keep[k] = old[k]
	var before := models.size()
	if path.begins_with("builtin:"):
		_add_builtin(path)
	else:
		_load_model_file(path)
	if models.size() == before:
		return
	var m: Dictionary = models[-1]
	var n: Node3D = m.node
	n.global_rotation = Vector3(0, xf.basis.get_euler().y, 0)
	for k in keep:
		m[k] = keep[k]
	if not (m.skeletons as Array).is_empty() and keep.has("pose_dict"):
		_repose(m)
	var bb := _model_aabb(m)
	if bb.size.y > 0.001 and old_bb.size.y > 0.001:
		n.scale *= old_bb.size.y / bb.size.y
		bb = _model_aabb(m)
	n.global_position += Vector3(old_bb.get_center().x - bb.get_center().x, old_bb.position.y - bb.position.y, old_bb.get_center().z - bb.get_center().z)
	var nm: String = old.name
	_delete_model(models.find(old))
	_select_model(models.find(m))
	_status("Swapped %s for %s, keeping its place, height and pose." % [nm, m.name])


func _acheron_light() -> Dictionary:
	# Colours sampled from the painting: highlights ≈ #B5BECB (cool silver-blue), halo ≈ #8A9BAD,
	# shadows ≈ #1A1A1D (near-black, faint blue), mist ≈ #6B6E7E (grey-violet); overall very desaturated.
	return {"ambient": 0.05, "amb_color": Color(0.10, 0.11, 0.15),
		"env": {"fog": true, "fog_density": 0.02, "fog_color": Color(0.30, 0.31, 0.36), "saturation": 0.68, "contrast": 1.15,
			"show_sky": false, "bg_color": Color(0.035, 0.037, 0.045)},
		"lights": [
			["Spot", "Underworld glow (key, upper right behind)", 135, 45, 5.0, Color(0.80, 0.86, 0.96), 10.0, 1.0, 62, 0.45],
			["Omni", "Halo behind the guide's head", 119, 38, 2.6, Color(0.74, 0.82, 1.0), 2.2, 1.2, 0, 0.3],
			["Spot", "Faint front fill (violet)", -40, 12, 4.5, Color(0.45, 0.45, 0.62), 1.1, 1.0, 70, 0.6],
			["Spot", "Warm bounce off the guide's skin", 100, 55, 3.0, Color(0.95, 0.85, 0.76), 1.2, 2.2, 25, 0.3],
		]}


func _template_acheron() -> void:
	_status("Building the Acheron composition…")
	var cat: Array = []
	for c in PoseLibrary.categories():
		if c[0] == "Scene: Souls at the Acheron":
			cat = c[1]
	var pose_of := func(nm: String) -> Dictionary:
		for pe in cat:
			if String(pe[0]).begins_with(nm):
				return pe[1]
		return {}
	var add_fig := func(label: String, pose_name: String, pos: Vector3, yaw: float, scl := 1.0) -> Dictionary:
		var i := _add_builtin("builtin:mannequin")
		var m: Dictionary = models[i]
		m.name = "Stand-in: " + label
		var n: Node3D = m.node
		n.scale *= scl
		n.position = pos
		n.rotation_degrees.y = yaw
		_apply_preset_pose(m, pose_of.call(pose_name), pose_name)
		return m
	var add_set := func(path: String, pos: Vector3, scl: Vector3, yaw := 0.0) -> Dictionary:
		var i := _add_scenery(path)
		var m: Dictionary = models[i]
		var n: Node3D = m.node
		n.scale = scl
		n.position = pos
		n.rotation_degrees.y = yaw
		return m
	# --- the set: rock outcrop for the guide, cliff wall, black water at left, dead branches in front
	var rock := add_set.call("builtin:block:Platform", Vector3(1.7, 0, -0.7), Vector3(0.45, 0.3, 0.4)) as Dictionary
	add_set.call("builtin:block:Boulder", Vector3(2.6, 0, -1.6), Vector3(1.6, 1.8, 1.4), 20.0)
	add_set.call("builtin:nature:Cliff face", Vector3(0.2, 0, -3.6), Vector3(1.8, 1.4, 1.2))
	add_set.call("builtin:nature:Puddle", Vector3(-3.2, 0, -1.4), Vector3(2.6, 1, 2.2))
	add_set.call("builtin:nature:Rock pile", Vector3(-2.4, 0, 0.9), Vector3(0.8, 0.8, 0.8))
	add_set.call("builtin:nature:Dead tree", Vector3(-1.7, 0, 1.6), Vector3(0.6, 0.45, 0.6), 70.0)
	var top := _model_aabb(rock).end.y
	# --- figures (positions in metres; camera looks from the front, +Z)
	add_fig.call("Guide (Hermes)", "Psychopomp", Vector3(1.7, top, -0.7), -125.0)
	add_fig.call("Anguished man", "Head thrown back", Vector3(-1.0, 0, -0.3), 60.0)
	add_fig.call("Cloaked woman clinging", "Clinging embrace", Vector3(-0.8, 0, 0.15), -156.0)
	add_fig.call("Woman in cyan, reaching up", "Seated, reaching up", Vector3(0.55, 0, 0.5), 138.0)
	add_fig.call("Crouched, face hidden", "Crouched, face in the hands", Vector3(0.05, 0, 0.75), -100.0)
	add_fig.call("Laurel-crowned man pleading", "Pleading", Vector3(0.25, 0, -0.55), 90.0)
	add_fig.call("Soul reaching with both hands", "Kneeling, both hands", Vector3(-0.25, 0, -0.95), 80.0)
	add_fig.call("Swooning woman", "Swooning back", Vector3(-1.9, 0, 0.1), 70.0)
	add_fig.call("Grasping at the cloak", "Grasping at the cloak", Vector3(1.0, 0, -0.2), 75.0)
	add_fig.call("Veiled bride", "Veiled, head bowed", Vector3(2.35, 0, 0.6), -60.0)
	add_fig.call("Sleeping child", "Slumped asleep", Vector3(1.45, 0, 0.95), 10.0, 0.5)
	add_fig.call("Sleeping child 2", "Slumped asleep", Vector3(1.75, 0, 1.1), -15.0, 0.45)
	add_fig.call("Ghost in the mist", "Ghost reaching", Vector3(2.6, 0.5, -1.4), -45.0)
	add_fig.call("Ghost in the mist 2", "Ghost reaching", Vector3(3.0, 0.7, -1.0), -60.0)
	# --- ground, light, camera, framing
	env_state.backdrop = 1
	env_state.backdrop_color = Color(0.09, 0.09, 0.085)
	env_state.backdrop_rough = 0.95
	_apply_light_spec(_acheron_light())
	view_state.aspect = ASPECTS.size() - 1
	_apply_cam_framing({"target": Vector3(0.4, 1.25, 0.0), "yaw": 0.0, "pitch": deg_to_rad(3.0), "dist": 5.4, "roll": 0.0, "focal": 35.0, "fov": 0.0})
	_set_filter(0)
	_rebuild_all_tabs()
	_status("Acheron composition built: 14 posed stand-ins, the set, the underworld light and a 5:3 frame. Select a stand-in → Scene → 'Swap for my model…' to replace it.")


# ---- generic one-click templates --------------------------------------------------

const Templates := preload("res://scripts/templates.gd")
var tmpl_clear := true
var tmpl_group := 0


func _find_pose(name: String) -> Array:
	var low := name.to_lower()
	for c in PoseLibrary.categories():
		for pe in c[1]:
			if String(pe[0]).to_lower() == low:
				return pe
	for c in PoseLibrary.categories():
		for pe in c[1]:
			if String(pe[0]).to_lower().begins_with(low):
				return pe
	return []


func _clear_scene_models() -> void:
	var idx := range(models.size())
	idx.reverse()
	for i in idx:
		_delete_model(i)


func _build_template(t: Dictionary) -> void:
	if tmpl_clear:
		_clear_scene_models()
	for s in t.get("set", []):
		var i := _add_scenery(s[0])
		if i < 0:
			continue
		var n: Node3D = models[i].node
		n.scale = s[2]
		n.position = s[1]
		n.rotation_degrees.y = s[3]
	var placed := 0
	for f in t.get("figures", []):
		var i := _add_builtin("builtin:mannequin")
		var m: Dictionary = models[i]
		m.name = "Stand-in: " + String(f[0])
		var n: Node3D = m.node
		var scl: float = f[4] if f.size() > 4 else 1.0
		var tilt: Vector3 = f[5] if f.size() > 5 else Vector3.ZERO
		var extra: Dictionary = f[6] if f.size() > 6 else {}
		n.scale *= scl
		for k in extra:
			m[k] = extra[k]
		var pe := _find_pose(f[1])
		if not pe.is_empty():
			_apply_preset_pose(m, pe[1], pe[0])
		n.rotation_degrees = Vector3(tilt.x, f[3], tilt.z)
		n.position = f[2]
		if tilt != Vector3.ZERO:
			# a figure laid down: rest its lowest point on the surface height given
			var bb := _model_aabb(m)
			n.position.y += (f[2] as Vector3).y - bb.position.y
		placed += 1
	env_state.backdrop = 1
	env_state.backdrop_color = t.get("ground", Color(0.3, 0.3, 0.3))
	env_state.backdrop_rough = 0.95
	_apply_light_spec(t.light)
	for k in range(ASPECTS.size()):
		if ASPECTS[k][0] == t.get("aspect", ""):
			view_state.aspect = k
	var c: Dictionary = t.camera
	var f := {"target": c.target, "yaw": deg_to_rad(c.yaw), "pitch": deg_to_rad(c.pitch), "dist": c.dist,
		"roll": deg_to_rad(c.get("roll", 0.0)), "focal": c.focal, "fov": 0.0}
	# low angles: keep the camera just above the ground
	var b := Basis.from_euler(Vector3(f.pitch, f.yaw, 0.0))
	var pos: Vector3 = f.target + b * Vector3(0, 0, f.dist)
	if pos.y < 0.12:
		pos.y = 0.12
		var d: Vector3 = pos - f.target
		f.dist = d.length()
		f.pitch = asin(clampf(-d.y / f.dist, -1.0, 1.0))
	_apply_cam_framing(f)
	_set_filter(FILTERS.find(t.get("filter", "None")))
	_set_clay(t.get("clay", false))
	_rebuild_all_tabs()
	_status("%s (%s): %d posed stand-ins, set, light and %s frame. Select a stand-in → Scene → '⇄ Swap for my model…'." %
		[t.name, t.credit, placed, t.get("aspect", "")])


func _templates_section(parent: VBoxContainer) -> void:
	UIKit.note(parent, "Builds posed stand-ins, the set, lighting, camera and frame. Swap stand-ins for your own models afterwards.")
	var groups := ["Fine art", "Statues", "Pre-Raphaelite & narrative", "Fantasy & D&D", "Story beats & battles", "Comics & manga"]
	var r := UIKit.row(parent)
	UIKit.option(r, "", groups, tmpl_group, func(i: int) -> void:
		tmpl_group = i
		_build_quick_tab())
	var cb := CheckBox.new()
	cb.text = "Clear the scene first"
	cb.button_pressed = tmpl_clear
	cb.toggled.connect(func(b: bool) -> void: tmpl_clear = b)
	r.add_child(cb)
	var g := _grid(parent, 2)
	if tmpl_group == 0:
		var ab := UIKit.button(g, "Souls on the Banks of the Acheron", func() -> void:
			if tmpl_clear:
				_clear_scene_models()
			_template_acheron())
		ab.tooltip_text = "Adolf Hirémy-Hirschl, 1898 — a diagonal of souls reaching toward their guide; cool silver underworld light."
		ab.clip_text = true
	for t in Templates.all():
		if t.group != groups[tmpl_group]:
			continue
		var b := UIKit.button(g, t.name, func() -> void: _build_template(t))
		b.tooltip_text = "%s — %s" % [t.credit, t.note]
		b.clip_text = true


# =========================================================================
# Light colour tools: hex entry, eyedropper (from reference images or the
# view), two-colour gradients and light shapes (gobos).
# =========================================================================

const LIGHT_SHAPES := ["None (plain)", "Soft circle", "Hard circle", "Square", "X cross", "Plus", "Ring", "Star", "Window panes", "Blinds", "Dappled leaves", "Slit"]
const GRAD_MODES := ["No gradient", "Left → right", "Top → bottom", "Centre → edge"]
var eyedrop_cb: Callable = Callable()


func _start_eyedrop(cb: Callable) -> void:
	eyedrop_cb = cb
	_status("Eyedropper: click a colour in a reference image, the background, or anywhere in the view. Esc cancels.")


func _eyedrop_done(c: Color) -> void:
	var cb := eyedrop_cb
	eyedrop_cb = Callable()
	if cb.is_valid():
		cb.call(c)
	_status("Picked #" + c.to_html(false).to_upper())


func _eyedrop_view(pos: Vector2) -> void:
	var img := view_vp.get_texture().get_image()
	if img == null or img.is_empty():
		return
	var p := Vector2i(clampi(int(pos.x), 0, img.get_width() - 1), clampi(int(pos.y), 0, img.get_height() - 1))
	_eyedrop_done(img.get_pixelv(p))


func _eyedrop_ref(r: Dictionary, local: Vector2) -> void:
	var tr: TextureRect = r.rect
	var img: Image = r.get("img")
	if img == null:
		return
	# keep-aspect-centred mapping from the rect to the image
	var rs := tr.size
	var iw := float(img.get_width())
	var ih := float(img.get_height())
	var k := minf(rs.x / iw, rs.y / ih)
	var off := (rs - Vector2(iw, ih) * k) * 0.5
	var lp := local - tr.position - off
	var px := Vector2i(int(lp.x / k), int(lp.y / k))
	if px.x < 0 or px.y < 0 or px.x >= img.get_width() or px.y >= img.get_height():
		return
	_eyedrop_done(img.get_pixelv(px))


func _shape_mask(shape: int, x: float, y: float, rng_v: float) -> float:
	# x, y in -1..1
	var r := sqrt(x * x + y * y)
	match shape:
		1: return clampf(1.0 - smoothstep(0.35, 1.0, r), 0.0, 1.0)
		2: return 1.0 if r < 0.8 else 0.0
		3: return 1.0 if absf(x) < 0.75 and absf(y) < 0.75 else 0.0
		4: return 1.0 if (absf(x - y) < 0.22 or absf(x + y) < 0.22) and r < 0.95 else 0.0
		5: return 1.0 if (absf(x) < 0.16 or absf(y) < 0.16) and absf(x) < 0.9 and absf(y) < 0.9 else 0.0
		6: return 1.0 if r > 0.55 and r < 0.8 else 0.0
		7:
			var a := atan2(y, x)
			var spikes := 0.45 + 0.35 * absf(cos(a * 2.5))
			return 1.0 if r < spikes else 0.0
		8:
			var inside := absf(x) < 0.85 and absf(y) < 0.85
			var bars := absf(x) < 0.06 or absf(y) < 0.06
			return 1.0 if inside and not bars else 0.0
		9: return 1.0 if fmod(y + 2.0, 0.25) < 0.15 and absf(x) < 0.9 and absf(y) < 0.9 else 0.0
		10: return clampf(rng_v, 0.0, 1.0)
		11: return 1.0 if absf(x) < 0.12 and absf(y) < 0.9 else 0.0
	return 1.0


func _light_texture(d: Dictionary) -> ImageTexture:
	var shape: int = d.get("shape", 0)
	var grad: int = d.get("grad", 0)
	if shape == 0 and grad == 0:
		return null
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	var ca: Color = d.get("grad_a", Color.WHITE)
	var cb: Color = d.get("grad_b", Color(0.3, 0.4, 1.0))
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 0.05
	for j in n:
		for i in n:
			var x := (float(i) / float(n - 1)) * 2.0 - 1.0
			var y := (float(j) / float(n - 1)) * 2.0 - 1.0
			var leaf := smoothstep(0.05, 0.25, noise.get_noise_2d(i, j)) * clampf(1.2 - sqrt(x * x + y * y), 0.0, 1.0)
			var m := _shape_mask(shape, x, y, leaf) if shape > 0 else 1.0
			var t := 0.0
			match grad:
				1: t = (x + 1.0) * 0.5
				2: t = (y + 1.0) * 0.5
				3: t = clampf(sqrt(x * x + y * y), 0.0, 1.0)
			var col: Color = ca.lerp(cb, t) if grad > 0 else Color.WHITE
			img.set_pixel(i, j, col * m)
	return ImageTexture.create_from_image(img)


func _update_light_look(d: Dictionary) -> void:
	var l: Light3D = d.node
	if l is DirectionalLight3D:
		return
	var tex := _light_texture(d)
	if l is SpotLight3D:
		(l as SpotLight3D).light_projector = tex
	elif l is OmniLight3D:
		(l as OmniLight3D).light_projector = tex
	if int(d.get("grad", 0)) > 0:
		_set_light_color(d, Color.WHITE)
	else:
		_bump_live()


func _hex_row(parent: Control, label: String, get_c: Callable, set_c: Callable) -> void:
	var r := UIKit.row(parent)
	var l := Label.new()
	l.text = label
	r.add_child(l)
	var e := LineEdit.new()
	e.text = "#" + (get_c.call() as Color).to_html(false).to_upper()
	e.custom_minimum_size.x = 92
	e.tooltip_text = "Type a hex colour like #8A9BAD and press Enter"
	e.text_submitted.connect(func(t: String) -> void:
		var tt := t.strip_edges().trim_prefix("#")
		if Color.html_is_valid(tt):
			set_c.call(Color.html(tt))
			_build_lights_tab()
		else:
			_status("Not a valid hex colour: " + t))
	r.add_child(e)
	var sw := ColorRect.new()
	sw.color = get_c.call()
	sw.custom_minimum_size = Vector2(26, 22)
	r.add_child(sw)
	UIKit.button(r, "💧 Pick", func() -> void:
		_start_eyedrop(func(c: Color) -> void:
			set_c.call(c)
			_build_lights_tab()))


func _light_color_tools(d: Dictionary) -> void:
	var l: Light3D = d.node
	_hex_row(lights_box, "Hex", func() -> Color: return l.light_color, func(c: Color) -> void: _set_light_color(d, c))
	if l is DirectionalLight3D:
		UIKit.note(lights_box, "Shapes and gradients work on spot and omni lights (a sun lights everything evenly).")
		return
	UIKit.option(lights_box, "Light shape", LIGHT_SHAPES, d.get("shape", 0), func(i: int) -> void:
		d["shape"] = i
		_update_light_look(d))
	UIKit.option(lights_box, "Colour gradient", GRAD_MODES, d.get("grad", 0), func(i: int) -> void:
		d["grad"] = i
		_update_light_look(d)
		_build_lights_tab())
	if int(d.get("grad", 0)) > 0:
		_hex_row(lights_box, "From", func() -> Color: return d.get("grad_a", Color.WHITE), func(c: Color) -> void:
			d["grad_a"] = c
			_update_light_look(d))
		_hex_row(lights_box, "To", func() -> Color: return d.get("grad_b", Color(0.3, 0.4, 1.0)), func(c: Color) -> void:
			d["grad_b"] = c
			_update_light_look(d))
		UIKit.note(lights_box, "Tip: 💧 Pick grabs colours straight from your reference images (Backdrop tab) so the light matches them.")


# =========================================================================
# Live previews: small renders of the real scene (your model, your lights)
# for lighting, camera, environment, hand and face options.
# The main view is frozen for the moment it takes, so nothing flickers.
# =========================================================================

const LIVE_SIZE := Vector2i(120, 150)
var live_gen := 0
var live_vp: SubViewport
var live_cam: Camera3D
var live_tex := {}
var live_tex_gen := -1
var live_wait := {}
var live_queue: Array = []
var live_busy := false
var live_on := true


func _bump_live() -> void:
	if not live_busy:
		live_gen += 1


func _model_sig(m: Dictionary) -> String:
	return "%d|%s|%s|%s|%s|%s|%s" % [m.node.get_instance_id(), m.get("pose_name", ""), pose_mirror, m.get("fit", true),
		m.get("head_add", Vector3.ZERO), m.get("look_cam", false), m.get("hand_amt", 1.0)]


func _live_key(section: String, item: String, extra := "") -> String:
	var ms := "none"
	if sel_model >= 0 and sel_model < models.size():
		ms = _model_sig(models[sel_model]) if extra == "" else str(models[sel_model].node.get_instance_id()) + extra
	return "%s|%s|%d|%s" % [section, item, live_gen, ms]


## A preview tile: icon on top, label underneath.
func _tile(parent: Control, text: String, cb: Callable, h := 172) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(124, h)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.text = text
	b.tooltip_text = text
	b.clip_text = true
	b.add_theme_font_size_override("font_size", 11)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _request_live(b: Button, key: String, tab: int, job: Dictionary) -> void:
	if live_tex_gen != live_gen:
		live_tex.clear()
		live_tex_gen = live_gen
	if live_tex.has(key):
		b.icon = live_tex[key]
		return
	if not live_on or tabs == null or _active_quick_view() != tab:
		return
	if not live_wait.has(key):
		live_wait[key] = []
		live_queue.append([key, job])
	live_wait[key].append(b)
	if not live_busy:
		_pump_live.call_deferred()


func _ensure_live_vp() -> void:
	if live_vp:
		return
	live_vp = SubViewport.new()
	live_vp.size = LIVE_SIZE
	live_vp.msaa_3d = Viewport.MSAA_4X
	live_vp.positional_shadow_atlas_size = 2048
	live_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	live_cam = Camera3D.new()
	live_cam.near = 0.02
	live_cam.far = 2000.0
	live_cam.attributes = cam_attr
	live_cam.cull_mask = live_cam.cull_mask & ~GIZMO_LAYER
	live_vp.add_child(live_cam)
	add_child(live_vp)


func _pump_live() -> void:
	if live_busy or live_queue.is_empty():
		return
	live_busy = true
	_ensure_live_vp()
	view_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	capturing = true
	if sel_ring: sel_ring.visible = false
	focus_marker.visible = false
	live_cam.current = true
	live_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	while not live_queue.is_empty():
		var item: Array = live_queue.pop_front()
		var key: String = item[0]
		var job: Dictionary = item[1]
		var alive := false
		for b in live_wait.get(key, []):
			if is_instance_valid(b):
				alive = true
		if not alive:
			live_wait.erase(key)
			continue
		if job.has("setup"):
			(job.setup as Callable).call()
		var v: Array = (job.view as Callable).call()
		live_cam.global_transform = v[0]
		live_cam.fov = v[1]
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img := live_vp.get_texture().get_image()
		if job.has("restore"):
			(job.restore as Callable).call()
		if img == null or img.is_empty():
			live_wait.erase(key)
			continue
		var tex := ImageTexture.create_from_image(img)
		live_tex[key] = tex
		for b in live_wait.get(key, []):
			if is_instance_valid(b):
				(b as Button).icon = tex
		live_wait.erase(key)
	live_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	view_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	capturing = false
	live_busy = false


func _live_refresh_row(parent: Control) -> void:
	var r := UIKit.row(parent)
	var cb := CheckBox.new()
	cb.text = "Previews"
	cb.tooltip_text = "Show small renders of your scene on these buttons"
	cb.button_pressed = live_on
	cb.toggled.connect(func(b: bool) -> void:
		live_on = b
		_build_quick_tab())
	r.add_child(cb)
	UIKit.button(r, "↻ Refresh previews", func() -> void:
		live_gen += 1
		_build_quick_tab())


# ---- framing helpers --------------------------------------------------------

func _scene_bounds() -> AABB:
	if sel_model >= 0 and sel_model < models.size():
		var b := _model_aabb(models[sel_model])
		if b.size.y > 0.05:
			return b
	return AABB(Vector3(-0.3, 0, -0.2), Vector3(0.6, 1.8, 0.4))


func _model_yaw() -> float:
	if sel_model >= 0 and sel_model < models.size():
		return (models[sel_model].node as Node3D).global_rotation.y
	return 0.0


## Camera rig values for a framing: yaw offset (deg, 0 = in front of the model), pitch (deg, + = camera
## below looking up), frame = fraction of the body height that fills the frame, aim = 0 feet .. 1 top of head.
func _framing(yaw_off: float, pitch: float, frame: float, aim: float, focal: float, roll := 0.0) -> Dictionary:
	var bb := _scene_bounds()
	var h := maxf(bb.size.y, 0.1)
	var c := bb.get_center()
	var fov := rad_to_deg(2.0 * atan(12.0 / maxf(focal, 1.0)))
	var dist := (h * frame * 0.5) / tan(deg_to_rad(fov) * 0.5) * 1.08
	var f := {"target": Vector3(c.x, bb.position.y + h * aim, c.z), "yaw": _model_yaw() + deg_to_rad(yaw_off),
		"pitch": deg_to_rad(pitch), "dist": dist, "roll": deg_to_rad(roll), "focal": focal, "fov": fov}
	# Low angles: keep the camera just above the floor instead of under it.
	var b := Basis.from_euler(Vector3(f.pitch, f.yaw, 0.0))
	var pos: Vector3 = f.target + b * Vector3(0, 0, dist)
	var min_y := bb.position.y + maxf(h * 0.04, 0.05)
	if pos.y < min_y:
		pos.y = min_y
		var d: Vector3 = pos - f.target
		f.dist = d.length()
		f.pitch = asin(clampf(-d.y / f.dist, -1.0, 1.0))
	return f


func _framing_xform(f: Dictionary) -> Array:
	var b := Basis.from_euler(Vector3(f.pitch, f.yaw, 0.0))
	return [Transform3D(b * Basis(Vector3(0, 0, 1), f.roll), f.target + b * Vector3(0, 0, f.dist)), f.fov]


func _view_from(cam_pos: Vector3, look: Vector3, fov: float) -> Array:
	var t := Transform3D(Basis(), cam_pos)
	var up := Vector3.UP if absf((look - cam_pos).normalized().y) < 0.98 else Vector3.FORWARD
	t = t.looking_at(look, up)
	return [t, fov]


# ---- camera presets -----------------------------------------------------------

## [name, yaw_off, pitch, frame, aim, focal, roll]
const CAMERA_PRESETS := [
	["Classic", [
		["Front, full body", 0, 0, 1.12, 0.5, 50, 0],
		["Three-quarter", 35, -5, 1.12, 0.5, 50, 0],
		["Profile", 90, 0, 1.12, 0.5, 50, 0],
		["Back three-quarter", 145, -5, 1.12, 0.5, 50, 0],
		["Medium (waist up)", 20, -3, 0.52, 0.76, 50, 0],
		["Close-up", 15, -3, 0.32, 0.86, 85, 0],
		["Extreme close-up", 5, 0, 0.14, 0.91, 135, 0],
		["Portrait 85mm", 22, -4, 0.42, 0.8, 85, 0],
	]],
	["Comics", [
		["Heroic low angle", 20, 25, 1.08, 0.55, 35, 0],
		["Villainous (low, tilted)", -25, 28, 0.78, 0.68, 28, 14],
		["Menacing close-up", -10, 18, 0.3, 0.86, 85, -6],
		["Vulnerable (high angle)", 25, -40, 1.2, 0.5, 50, 0],
		["Bird's eye", 0, -80, 1.45, 0.5, 35, 0],
		["Worm's eye", 15, 60, 1.15, 0.6, 20, 0],
		["Splash page (wide, low)", 30, 20, 1.45, 0.5, 18, 0],
		["Dutch angle", 25, 0, 0.88, 0.62, 35, 18],
		["Looming over viewer", 0, 40, 0.9, 0.7, 24, 0],
	]],
	["Cinema", [
		["Cowboy shot (mid-thigh)", 15, 0, 0.64, 0.72, 50, 0],
		["Hero walk-up (low, tele)", 10, 8, 0.95, 0.52, 135, 0],
		["Power reveal (ground level)", 20, 40, 1.0, 0.6, 18, 0],
		["Over the shoulder (from behind)", 160, -5, 0.48, 0.82, 50, 0],
		["Silhouette profile", 90, 5, 1.12, 0.5, 85, 0],
		["Standoff (wide)", 40, 0, 1.7, 0.5, 35, 0],
		["Noir (high, tilted)", -30, -25, 0.7, 0.7, 35, -10],
		["Intimate close (tele)", 30, 0, 0.3, 0.86, 135, 0],
	]],
	["Dynamic perspective", PERSPECTIVE_SHOTS],
	["Video games", [
		["Third-person shooter", 200, -8, 0.72, 0.75, 35, 0],
		["Fighting game (side)", 70, 2, 1.35, 0.5, 35, 0],
		["Character select", 15, 6, 1.08, 0.5, 50, 0],
		["Isometric RPG", 45, -35, 1.9, 0.5, 85, 0],
		["Top-down action RPG", 30, -60, 2.1, 0.5, 35, 0],
		["Boss intro (low, close)", -20, 30, 0.58, 0.72, 24, -8],
		["Action cam (low, behind)", 190, 12, 0.95, 0.55, 24, 0],
		["Victory screen", -20, 12, 0.9, 0.6, 35, 0],
	]],
]
var cam_preset_cat := 0


func _apply_cam_framing(f: Dictionary) -> void:
	if cam_mode == "work":
		_set_cam_mode("shot")   # angle presets frame the shot
	explore = false
	_sync_fly_button()
	cam.target = f.target
	cam.yaw = f.yaw
	cam.pitch = f.pitch
	cam.distance = f.dist
	cam.roll = f.roll
	cam.set_focal(f.focal)
	cam.apply()
	_build_cam_tab()


func _cam_preset_grid(parent: Control) -> void:
	var names := []
	for c in CAMERA_PRESETS:
		names.append(c[0])
	cam_preset_cat = clampi(cam_preset_cat, 0, CAMERA_PRESETS.size() - 1)
	UIKit.option(parent, "Style", names, cam_preset_cat, func(i: int) -> void:
		cam_preset_cat = i
		_build_cam_quick())
	var g := _grid(parent, 3)
	for p in CAMERA_PRESETS[cam_preset_cat][1]:
		var f := func() -> Dictionary: return _framing(p[1], p[2], p[3], p[4], p[5], p[6])
		var b := _tile(g, p[0], func() -> void:
			_apply_cam_framing(f.call())
			_status("Camera: " + String(p[0])))
		_request_live(b, _live_key("cam", p[0]) + str(lights.size()), TAB_CAMERA,
			{"view": func() -> Array: return _framing_xform(f.call())})


# ---- light previews ---------------------------------------------------------

func _light_preview_job(spec: Dictionary) -> Dictionary:
	var temp := []
	var visibility := {}
	return {
		"setup": func() -> void:
			for d in lights:
				var l: Light3D = d.node
				visibility[l] = l.visible
				l.hide()
			for l in spec.lights:
				var d: Dictionary = _add_light(l[0], l[1], l[2], l[3], l[4], l[5], l[6], l[7], l[8], l[9])
				lights.erase(d)
				temp.append(d.node)
			env.ambient_light_energy = spec.ambient
			if spec.has("amb_color"):
				env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
				env.ambient_light_color = spec.amb_color
			if spec.has("env"):
				env.fog_enabled = spec.env.get("fog", false)
				env.fog_density = spec.env.get("fog_density", 0.02)
				env.fog_light_color = spec.env.get("fog_color", Color.WHITE),
		"restore": func() -> void:
			for n in temp:
				if is_instance_valid(n):
					(n as Node).free()
			temp.clear()
			for l in visibility:
				if is_instance_valid(l):
					l.visible = visibility[l]
			visibility.clear()
			_apply_env(),
		"view": func() -> Array: return _framing_xform(_framing(28, -4, 0.7, 0.68, 50)),
	}


# ---- environment previews ---------------------------------------------------

func _env_preview_job(changes: Dictionary) -> Dictionary:
	var saved := {}
	return {
		"setup": func() -> void:
			for k in changes:
				saved[k] = env_state[k]
				env_state[k] = changes[k]
			_apply_env(),
		"restore": func() -> void:
			for k in saved:
				env_state[k] = saved[k]
			_apply_env(),
		"view": func() -> Array: return _framing_xform(_framing(28, 4, 1.5, 0.5, 35)),
	}


# ---- hand & face previews ---------------------------------------------------

func _bone_world(m: Dictionary, b: int) -> Vector3:
	var skel := _main_skeleton(m)
	return skel.global_transform * skel.get_bone_global_pose(b).origin


func _body_forward(m: Dictionary) -> Vector3:
	var skel := _main_skeleton(m)
	var holder: Node3D = m.node
	if skel and m.has("pose_map"):
		var f: Basis = holder.global_basis * Poses.char_frame(skel, m.pose_map, holder)
		var z := f.z
		z.y = 0
		if z.length() > 0.01:
			return z.normalized()
	return holder.global_basis.z.normalized()


func _hand_view(m: Dictionary, side: String) -> Array:
	var mp: Dictionary = m.get("pose_map", {})
	var fm: Dictionary = m.get("finger_map", {})
	var h := _scene_bounds().size.y
	if not mp.has("hand_" + side):
		return _framing_xform(_framing(20, 0, 0.3, 0.5, 50))
	var hp := _bone_world(m, mp["hand_" + side])
	var tip := hp
	var mid: Array = (fm.get(side, {}) as Dictionary).get("middle", [])
	if not mid.is_empty():
		tip = _bone_world(m, mid[-1])
	var c := (hp + tip) * 0.5
	var size := maxf(hp.distance_to(tip) * 2.6, h * 0.09)
	var fwd := _body_forward(m)
	var side_dir := fwd.cross(Vector3.UP) * (1.0 if side == "r" else -1.0)   # toward that hand's side
	var dir := (fwd * 0.8 - side_dir * 0.35 + Vector3.UP * 0.25).normalized()
	var fov := 30.0
	var dist := (size * 0.5) / tan(deg_to_rad(fov) * 0.5)
	return _view_from(c + dir * dist, c, fov)


func _face_view(m: Dictionary) -> Array:
	var mp: Dictionary = m.get("pose_map", {})
	var h := _scene_bounds().size.y
	if not mp.has("head"):
		return _framing_xform(_framing(10, 0, 0.18, 0.92, 85))
	var c := _bone_world(m, mp["head"]) + Vector3.UP * h * 0.035
	var fwd := _body_forward(m)
	var ha: Vector3 = m.get("head_add", Vector3.ZERO)
	fwd = fwd.rotated(Vector3.UP, deg_to_rad(ha.x))
	var fov := 24.0
	var dist := (h * 0.16 * 0.5) / tan(deg_to_rad(fov) * 0.5)
	return _view_from(c + (fwd + Vector3.UP * 0.05).normalized() * dist, c, fov)


func _hand_preview_job(m: Dictionary, shape: String, side: String) -> Dictionary:
	var saved := []
	return {
		"setup": func() -> void:
			saved.clear()
			saved.append(m.get("hand_l", ""))
			saved.append(m.get("hand_r", ""))
			m["hand_l"] = shape
			m["hand_r"] = shape
			_repose(m),
		"restore": func() -> void:
			m["hand_l"] = saved[0]
			m["hand_r"] = saved[1]
			_repose(m),
		"view": func() -> Array: return _hand_view(m, side),
	}


func _face_preview_job(m: Dictionary, expr: String) -> Dictionary:
	var saved := [""]
	return {
		"setup": func() -> void:
			saved[0] = m.get("expr", "Neutral")
			m["expr"] = expr
			_apply_face(m),
		"restore": func() -> void:
			m["expr"] = saved[0]
			_apply_face(m),
		"view": func() -> Array: return _face_view(m),
	}


# ---- Environment tab (quick part) -----------------------------------------

const SKY_PRESETS := [
	["Studio grey", Color(0.11, 0.11, 0.12), Color(0.32, 0.36, 0.42), Color(0.62, 0.62, 0.64), Color(0.18, 0.17, 0.16), false],
	["Overcast", Color(0.55, 0.57, 0.6), Color(0.62, 0.65, 0.7), Color(0.78, 0.79, 0.8), Color(0.3, 0.3, 0.3), true],
	["Clear day", Color(0.45, 0.6, 0.85), Color(0.25, 0.45, 0.85), Color(0.75, 0.82, 0.9), Color(0.3, 0.28, 0.24), true],
	["Golden hour", Color(0.85, 0.6, 0.4), Color(0.35, 0.4, 0.6), Color(1.0, 0.7, 0.45), Color(0.25, 0.18, 0.14), true],
	["Sunset", Color(0.6, 0.3, 0.3), Color(0.2, 0.15, 0.35), Color(1.0, 0.45, 0.3), Color(0.15, 0.1, 0.1), true],
	["Blue hour", Color(0.12, 0.16, 0.3), Color(0.05, 0.08, 0.22), Color(0.3, 0.38, 0.6), Color(0.06, 0.06, 0.1), true],
	["Night", Color(0.02, 0.025, 0.05), Color(0.01, 0.015, 0.04), Color(0.06, 0.08, 0.14), Color(0.02, 0.02, 0.03), true],
	["Black void", Color(0, 0, 0), Color(0.02, 0.02, 0.02), Color(0.04, 0.04, 0.04), Color(0, 0, 0), false],
	["Frazetta amber storm", Color(0.35, 0.18, 0.08), Color(0.2, 0.12, 0.1), Color(1.0, 0.62, 0.25), Color(0.12, 0.07, 0.04), true],
	["Frazetta blood dusk", Color(0.3, 0.06, 0.04), Color(0.12, 0.04, 0.06), Color(0.95, 0.25, 0.1), Color(0.08, 0.03, 0.02), true],
	["Frazetta sorcery green", Color(0.05, 0.07, 0.03), Color(0.06, 0.09, 0.04), Color(0.35, 0.45, 0.15), Color(0.04, 0.05, 0.02), true],
	["Frazetta umber void", Color(0.1, 0.06, 0.035), Color(0.12, 0.07, 0.04), Color(0.25, 0.14, 0.07), Color(0.06, 0.035, 0.02), false],
	# Weather presets derived from Cyberpunk 2077 weather states (24h_weather_*.envparam: sun color, fog albedo, cloud coverage at noon)
	["Cyberpunk: Sunny", Color(0.59, 0.61, 0.64), Color(0.32, 0.45, 0.72), Color(0.74, 0.77, 0.80), Color(0.30, 0.28, 0.24), true],
	["Cyberpunk: Light clouds", Color(0.60, 0.60, 0.60), Color(0.39, 0.47, 0.65), Color(0.75, 0.75, 0.76), Color(0.30, 0.28, 0.24), true],
	["Cyberpunk: Cloudy", Color(0.57, 0.62, 0.70), Color(0.31, 0.46, 0.75), Color(0.71, 0.78, 0.87), Color(0.29, 0.28, 0.26), true],
	["Cyberpunk: Heavy clouds", Color(0.58, 0.60, 0.64), Color(0.45, 0.52, 0.64), Color(0.72, 0.75, 0.80), Color(0.28, 0.29, 0.29), true],
	["Cyberpunk: Fog", Color(0.53, 0.55, 0.56), Color(0.44, 0.48, 0.56), Color(0.67, 0.68, 0.71), Color(0.26, 0.26, 0.26), true],
	["Cyberpunk: Rain", Color(0.52, 0.44, 0.43), Color(0.39, 0.43, 0.53), Color(0.65, 0.56, 0.54), Color(0.30, 0.30, 0.29), true],
	["Cyberpunk: Toxic rain", Color(0.47, 0.48, 0.33), Color(0.33, 0.43, 0.42), Color(0.59, 0.60, 0.41), Color(0.30, 0.30, 0.29), true],
	["Cyberpunk: Smog", Color(0.56, 0.61, 0.66), Color(0.30, 0.44, 0.73), Color(0.70, 0.76, 0.82), Color(0.29, 0.27, 0.25), true],
	["Cyberpunk: Sandstorm", Color(0.59, 0.40, 0.33), Color(0.48, 0.39, 0.41), Color(0.74, 0.50, 0.42), Color(0.29, 0.21, 0.18), true],
	# Weather presets derived from GTA V timecycles (w_*.xml at 13:00: zenith/azimuth/cloud/fog colours, cloud density, sky HDR, sun strength)
	["GTA V: Extra sunny", Color(0.46, 0.54, 0.69), Color(0.08, 0.38, 0.71), Color(0.54, 0.63, 0.81), Color(0.37, 0.32, 0.23), true],
	["GTA V: Clear", Color(0.46, 0.47, 0.45), Color(0.27, 0.42, 0.60), Color(0.54, 0.55, 0.52), Color(0.36, 0.31, 0.18), true],
	["GTA V: Clouds", Color(0.59, 0.57, 0.49), Color(0.26, 0.31, 0.48), Color(0.69, 0.67, 0.57), Color(0.34, 0.28, 0.15), true],
	["GTA V: Clearing", Color(0.76, 0.73, 0.55), Color(0.34, 0.47, 0.66), Color(0.90, 0.86, 0.65), Color(0.35, 0.31, 0.22), true],
	["GTA V: Overcast", Color(0.50, 0.51, 0.52), Color(0.53, 0.61, 0.66), Color(0.59, 0.60, 0.61), Color(0.36, 0.33, 0.28), true],
	["GTA V: Smog", Color(0.57, 0.60, 0.55), Color(0.29, 0.41, 0.49), Color(0.67, 0.70, 0.64), Color(0.34, 0.29, 0.17), true],
	["GTA V: Foggy", Color(0.72, 0.71, 0.60), Color(0.32, 0.56, 0.74), Color(0.85, 0.83, 0.70), Color(0.34, 0.33, 0.29), true],
	["GTA V: Rain", Color(0.24, 0.24, 0.21), Color(0.24, 0.26, 0.29), Color(0.28, 0.28, 0.25), Color(0.16, 0.19, 0.22), true],
	["GTA V: Thunderstorm", Color(0.17, 0.18, 0.18), Color(0.11, 0.15, 0.21), Color(0.20, 0.21, 0.22), Color(0.11, 0.14, 0.16), true],
	["GTA V: Light snow", Color(0.46, 0.47, 0.48), Color(0.48, 0.56, 0.60), Color(0.54, 0.55, 0.56), Color(0.32, 0.30, 0.25), true],
	["GTA V: Blizzard", Color(0.44, 0.44, 0.44), Color(0.40, 0.47, 0.50), Color(0.51, 0.52, 0.52), Color(0.19, 0.21, 0.24), true],
	["GTA V: Christmas snow", Color(0.49, 0.50, 0.51), Color(0.48, 0.56, 0.60), Color(0.58, 0.59, 0.60), Color(0.22, 0.25, 0.31), true],
	# Weather/mood presets from Ryse: Son of Rome level TimeOfDay.xml (fog top/bottom, sun and sky colours at each level's set time)
	["Ryse: Dover beach storm", Color(0.29, 0.37, 0.43), Color(0.56, 0.63, 0.71), Color(0.34, 0.44, 0.51), Color(0.36, 0.37, 0.38), true],
	["Ryse: York rain", Color(0.50, 0.53, 0.53), Color(0.58, 0.62, 0.61), Color(0.59, 0.62, 0.62), Color(0.43, 0.44, 0.43), true],
	["Ryse: Caledonia mist", Color(0.43, 0.51, 0.56), Color(0.51, 0.59, 0.67), Color(0.51, 0.60, 0.66), Color(0.30, 0.36, 0.42), true],
	["Ryse: Caledonia night storm", Color(0.24, 0.34, 0.36), Color(0.25, 0.41, 0.51), Color(0.28, 0.40, 0.43), Color(0.24, 0.33, 0.39), true],
	["Ryse: Britannia morning", Color(0.52, 0.61, 0.73), Color(0.55, 0.71, 0.92), Color(0.61, 0.72, 0.86), Color(0.46, 0.48, 0.52), true],
	["Ryse: Burning palace", Color(0.25, 0.25, 0.25), Color(0.22, 0.22, 0.22), Color(0.30, 0.30, 0.30), Color(0.29, 0.20, 0.17), true],
	["Ryse: Rome sunset", Color(0.39, 0.28, 0.21), Color(0.23, 0.25, 0.24), Color(0.45, 0.33, 0.25), Color(0.36, 0.25, 0.18), true],
	["Ryse: Colosseum afternoon", Color(0.44, 0.44, 0.42), Color(0.35, 0.31, 0.27), Color(0.52, 0.52, 0.49), Color(0.43, 0.42, 0.40), true],
	["Ryse: Forum haze", Color(0.41, 0.53, 0.65), Color(0.36, 0.43, 0.47), Color(0.49, 0.62, 0.76), Color(0.41, 0.42, 0.45), true],
	["Ryse: Open fields", Color(0.63, 0.72, 0.83), Color(0.74, 0.81, 0.84), Color(0.74, 0.85, 0.97), Color(0.50, 0.53, 0.57), true],
]
const BACKDROP_COLORS := [["Mid grey", Color(0.55, 0.55, 0.56)], ["Light", Color(0.85, 0.85, 0.84)], ["Charcoal", Color(0.12, 0.12, 0.13)],
	["Warm", Color(0.62, 0.5, 0.4)], ["Cool", Color(0.42, 0.5, 0.6)], ["Green screen", Color(0.2, 0.6, 0.25)]]


func _build_env_quick() -> void:
	if env_quick == null:
		return
	UIKit.clear(env_quick)
	var es := env_state
	var box: Control = env_quick
	box = _fine_section(env_quick, "e_backdrop", "Backdrop & ground")
	UIKit.option(box, "Type", ["Studio cyc (curved wall)", "Floor only", "None"], es.backdrop, func(i: int) -> void: _env_set("backdrop", i))
	UIKit.slider(box, "Ground height (m)", -20.0, 20.0, 0.01, float(es.get("ground_y", 0.0)), func(v: float) -> void: _env_set("ground_y", v))
	_live_refresh_row(box)
	var g := _grid(box, 3)
	for bc in BACKDROP_COLORS:
		var bb := _tile(g, bc[0], func() -> void:
			_env_set("backdrop_color", bc[1])
			_build_env_tab()
			_build_env_quick(), 150)
		_request_live(bb, _live_key("bd", bc[0]) + str(es.backdrop), WORLD_VIEW, _env_preview_job({"backdrop_color": bc[1]}))
	box = _fine_section(env_quick, "e_sky", "Sky & mood")
	g = _grid(box, 3)
	for sp in SKY_PRESETS:
		var ch := {"sky_source": 0, "bg_color": sp[1], "sky_top": sp[2], "sky_horizon": sp[3], "sky_ground": sp[4], "show_sky": sp[5]}
		var b := _tile(g, sp[0], func() -> void:
			for k in ch:
				es[k] = ch[k]
			_apply_env()
			_build_env_tab()
			_build_env_quick(), 150)
		_request_live(b, _live_key("sky", sp[0]), WORLD_VIEW, _env_preview_job(ch))
	UIKit.header(box, "Space")
	var sg := _grid(box, 2)
	for si in SPACE_PRESETS.size():
		var idx: int = si
		var sb := Button.new()
		sb.text = String(SPACE_PRESETS[si].name)
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sb.toggle_mode = true
		sb.button_pressed = es.sky_source == 2 and int(es.get("space", 0)) == si
		sb.pressed.connect(func() -> void:
			es["space"] = idx
			es["sky_source"] = 2
			es["show_sky"] = true
			if es.backdrop == 0:
				es["backdrop"] = 2   # the studio wall would hide space
			_apply_env()
			_build_env_tab()
			_build_env_quick())
		sg.add_child(sb)
	if es.sky_source == 2:
		UIKit.slider(box, "Turn the sky °", -180, 180, 1, es.sky_rotation, func(v: float) -> void: _env_set("sky_rotation", v))
	var r := UIKit.row(box)
	UIKit.button(r, "Load HDRI…", func() -> void:
		_open_dialog(FileDialog.FILE_MODE_OPEN_FILE, ["*.hdr, *.exr, *.png, *.jpg, *.jpeg, *.webp ; Panorama"], func(p: String) -> void:
			if _load_hdri(p):
				_build_env_quick()
				_build_env_tab()))
	UIKit.check(r, "Show sky", es.show_sky, func(b: bool) -> void: _env_set("show_sky", b))
	if es.hdri_path != "":
		UIKit.option(box, "Sky source", ["Gradient", "HDRI: " + str(es.hdri_path).get_file()], es.sky_source, func(i: int) -> void: _env_set("sky_source", i))
		UIKit.slider(box, "Sky rotation °", -180, 180, 1, es.sky_rotation, func(v: float) -> void: _env_set("sky_rotation", v))
	box = _fine_section(env_quick, "e_atmos", "Atmosphere (fog, glow, dust, smoke, rain, light shafts)")
	r = UIKit.row(box)
	UIKit.check(r, "Fog / haze", es.fog, func(b: bool) -> void: _env_set("fog", b))
	UIKit.check(r, "Glow", es.glow, func(b: bool) -> void: _env_set("glow", b))
	UIKit.slider(box, "Fog density", 0, 0.3, 0.001, es.fog_density, func(v: float) -> void: _env_set("fog_density", v))
	UIKit.color(box, "Fog color", es.fog_color, func(c: Color) -> void: _env_set("fog_color", c))
	_fine_section(box, "world_fx", "Atmosphere effects (dust, smoke, rain, light shafts…)", _fx_ui)
	_bg_ref_section(_fine_section(env_quick, "e_bg", "Background image"))


func _source_dirs() -> Array:
	var dirs := []
	for d in [_studio_data_dir().path_join("source files"), library_dir]:
		if d != "" and DirAccess.dir_exists_absolute(d):
			dirs.append(d)
	return dirs


func _load_obj_file(path: String) -> void:
	var node := ObjLoader.load_obj(path, _source_dirs())
	if node == null or node.get_child_count() == 0:
		_status("Couldn't read %s" % path.get_file())
		return
	var n := _add_model_node(node, path, path.get_file().get_basename())
	var m: Dictionary = models[n]
	m["texture_path"] = node.get_meta("texture_path", "")
	var b := _model_aabb(m)
	var note := ""
	if b.size.y > 25.0 or (b.size.y < 0.05 and b.size.y > 0.00001):
		var f := 1.9 / b.size.y
		m.node.scale *= f
		note = " (auto-scaled ×%s)" % String.num(f, 3)
	_place_new(m)
	if m.texture_path != "":
		note += " — texture: " + (m.texture_path as String).get_file()
	else:
		note += " — no matching texture found (Quick → Color → Choose texture…)"
	_rebuild_model_tabs()
	_status("Loaded %s%s" % [path.get_file(), note])


## Put one image on every surface of a model (for static models whose texture wasn't matched).
func _set_model_texture(m: Dictionary, img_path: String) -> bool:
	var img := Image.load_from_file(img_path)
	if img == null or img.is_empty():
		_status("Couldn't read image " + img_path.get_file())
		return false
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	var applied := false
	for mi in (m.node as Node).find_children("*", "MeshInstance3D", true, false):
		var node := mi as MeshInstance3D
		if node.mesh == null or node.material_override != null:
			continue
		for si in node.mesh.get_surface_count():
			var sm := node.get_surface_override_material(si)
			if sm is ShaderMaterial and sm.has_meta("bg3"):
				var copy := sm.duplicate() as ShaderMaterial
				copy.set_shader_parameter("albedo_tex", tex)
				copy.set_meta("bg3_has_albedo", true)
				node.set_surface_override_material(si, copy)
				applied = true
				continue
			var mat := _surface_mat(node, si, true)
			if mat == null:
				continue
			mat.set_meta("base_tex", tex)
			mat.albedo_texture = tex
			applied = true
	if not applied:
		_status("No compatible surfaces for " + img_path.get_file())
		return false
	m["texture_path"] = img_path
	m["solid"] = false
	_repaint(m)
	_status("Texture set: " + img_path.get_file())
	return true


# =========================================================================
# Character builder (games that assemble characters from pieces)
# =========================================================================

var kits_cache := {}
var kits_dirty := true
var builder_kit := ""
var builder_preset := ""


func _kits(game := "") -> Dictionary:
	return _game_kits_for(game if game != "" else builder_game)


static func _is_lod_name(n: String) -> bool:
	var l := n.to_lower()
	for i in range(1, 6):
		if l.ends_with("lod%d" % i) or l.contains("_lod%d_" % i) or l.contains("lod%d_" % i):
			return true
	return false


## Remove extra level-of-detail copies (…_LOD1, …_LOD2) that would otherwise overlap the real mesh.
func _strip_lods(root: Node) -> void:
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var nm := String(mi.get_meta("orig_name", mi.name))
		if _is_lod_name(nm) or (mi.mesh and _is_lod_name(String(mi.mesh.resource_name))):
			mi.get_parent().remove_child(mi)
			mi.queue_free()


## Load a glTF/FBX file into a scene (not added to the world).
func _gltf_scene(path: String) -> Node:
	var ext := path.get_extension().to_lower()
	var doc: GLTFDocument
	var state: GLTFState
	if ext == "fbx":
		if not ClassDB.class_exists("FBXDocument"):
			return null
		doc = ClassDB.instantiate("FBXDocument")
		state = ClassDB.instantiate("FBXState")
	else:
		doc = GLTFDocument.new()
		state = GLTFState.new()
	if doc.append_from_file(path, state) != OK:
		return null
	var scene := doc.generate_scene(state)
	if scene == null:
		return null
	if _map_tex_share != null and _map_tex_share.active:
		_map_tex_share.share(state, scene)
	_normalize_imported_mesh_nodes(scene)
	_bake_skeleton_offsets(scene)
	_strip_lods(scene)
	_hide_flagged_parts(scene, state)
	return scene


## Parts a game keeps switched off until a move needs them (Smash: Samus's morph ball, spare hands
## and faces) are flagged {"smash_hidden": true} in the .glb; they start hidden.
func _hide_flagged_parts(scene: Node, state = null) -> void:
	# the importer doesn't always carry node extras over as metadata, so read them from the file too
	var flagged := {}
	if state is GLTFState and (state as GLTFState).json is Dictionary:
		for nd in (state as GLTFState).json.get("nodes", []):
			if nd is Dictionary and nd.get("extras", {}) is Dictionary and nd.get("extras", {}).get("smash_hidden", false):
				flagged[String(nd.get("name", ""))] = true
	for n in scene.find_children("*", "Node3D", true, false):
		if not flagged.is_empty() and flagged.has(String(n.name)):
			(n as Node3D).visible = false
			continue
		if n.has_meta("extras"):
			var ex = n.get_meta("extras")
			if ex is Dictionary and ex.get("smash_hidden", false):
				(n as Node3D).visible = false


func _rel_xform(node: Node3D, root: Node) -> Transform3D:
	var xf := node.transform
	var p := node.get_parent()
	while p != null and p != root:
		if p is Node3D:
			xf = (p as Node3D).transform * xf
		p = p.get_parent()
	return xf


## Bind every mesh of a piece onto the character's skeleton (matched by bone name).
func _attach_piece(m: Dictionary, path: String) -> Array:
	var scene := _gltf_scene(path)
	if scene == null:
		_status("Couldn't load piece " + path.get_file())
		return []
	var base: Skeleton3D = m.base_skel
	var holder: Node3D = m.node
	var nodes := []
	var missing := 0
	for mi in scene.find_children("*", "MeshInstance3D", true, false):
		var node := mi as MeshInstance3D
		if node.mesh == null:
			continue
		var src_skel: Skeleton3D = null
		if node.skin and not node.skeleton.is_empty():
			src_skel = node.get_node_or_null(node.skeleton) as Skeleton3D
		var xf := _rel_xform(node, scene)
		node.get_parent().remove_child(node)
		node.owner = null
		if node.skin and src_skel:
			var ns := Skin.new()
			var space := _skel_space(base, src_skel)
			for i in node.skin.get_bind_count():
				var bname := String(node.skin.get_bind_name(i))
				if bname == "":
					var bi := node.skin.get_bind_bone(i)
					bname = src_skel.get_bone_name(bi) if bi >= 0 and bi < src_skel.get_bone_count() else ""
				if base.find_bone(bname) < 0 and _graft_bone(base, src_skel, bname) < 0:
					missing += 1
				ns.add_named_bind(bname, _bind_fix(base, src_skel, bname, node.skin.get_bind_pose(i), space))
			base.add_child(node)
			node.transform = Transform3D.IDENTITY
			node.skin = ns
			node.skeleton = NodePath("..")
		else:
			holder.add_child(node)
			node.transform = xf
		nodes.append(node)
	scene.queue_free()
	if missing > 0:
		_status("%s: %d bones didn't match this body (it may not fit)." % [path.get_file(), missing])
	return nodes


func _default_build(kit: String, game: String) -> Dictionary:
	var kits := _kits(game)
	var build := {}
	for slot in Builder.slot_names():
		if Builder.default_for(slot) == "first":
			var ps := Builder.pieces_for(kits, kit, slot)
			if ps.size() > 0:
				build[slot] = ps[0].path
	if _is_dune_game(game):
		# Dune's creator starts from the bare body: body, head, hands and a hairstyle
		for slot in build.keys():
			if not (slot in ["Body", "Head", "Hands"]):
				build.erase(slot)
		var hs := Builder.pieces_for(kits, kit, "Hair")
		if not hs.is_empty():
			build["Hair"] = hs[0].path
		return build
	if _is_hl_game(game):
		# Hogwarts Legacy: arms (the body pieces), face, hair and a first set of clothes
		for slot in build.keys():
			if not (slot in ["Body", "Head"]):
				build.erase(slot)
		for row in [["Hair", ""], ["Outfit", "!CMB"], ["Pants", ""], ["Footwear", ""]]:
			var ps := Builder.filter_cat(Builder.pieces_for(kits, kit, row[0]), row[1])
			if ps.size() > 0:
				build[row[0]] = ps[0].path
		return build
	if _is_cd_game(game):
		# Crimson Desert: the player body type's base body, first face, hair and brows, and a plain outfit
		var cb := {}
		for slot in ["Body", "Head", "Hair", "Eyebrows", "Outfit", "Pants", "Footwear", "Gloves"]:
			var ps := Builder.pieces_for(kits, kit, slot)
			var pick := ""
			for p in ps:
				if not String(p.label).begins_with("NPC") and (slot != "Body" or String(p.path).get_file().contains("_00_0001")):
					pick = p.path
					break
			if pick == "" and ps.size() > 0 and slot != "Body":
				pick = ps[0].path
			if pick == "" and slot == "Body" and ps.size() > 0:
				pick = ps[0].path
			if pick != "":
				cb[slot] = pick
		return cb
	if _is_dw_game(game):
		# The Blood of Dawnwalker: start from a game character (Coen for men), else bare skin + a head
		var chars := Builder.dw_characters(kits, kit)
		for want in ["Coen", "Anca", "Lunka", "Alin"]:
			if chars.has(want):
				return (chars[want] as Dictionary).duplicate()
		if not chars.is_empty():
			var names := chars.keys()
			names.sort()
			return (chars[names[0]] as Dictionary).duplicate()
		var bb := {}
		for slot in ["Body", "Head", "Hair"]:
			var ps := Builder.pieces_for(kits, kit, slot)
			if ps.size() > 0:
				bb[slot] = ps[0].path
		if not bb.has("Body"):
			for slot in Builder.DW_SKIN:
				var ps := Builder.pieces_for(kits, kit, slot)
				if ps.size() > 0:
					bb[slot] = ps[0].path
		return bb
	if _is_dd2_game(game):
		# Dragon's Dogma 2's creator: body, face, hair, eyebrows and underwear
		for slot in build.keys():
			if not (slot in ["Body", "Head"]):
				build.erase(slot)
		for slot in ["Hair", "Eyebrows", "Underwear"]:
			var ps := Builder.pieces_for(kits, kit, slot)
			if ps.size() > 0:
				build[slot] = ps[0].path
		return build
	if _is_bg3_game(game):
		# like the game's creator: body, head, hair (and horns / tail for races that have them) - no clothes
		for slot in build.keys():
			if not (slot in ["Body", "Head", "Horns", "Tail"]):
				build.erase(slot)
		for slot in ["Hair"]:
			var ps := Builder.pieces_for(kits, kit, slot)
			if ps.size() > 0:
				build[slot] = ps[0].path
	return build


## Create a character from a kit (race + body type) and a build {slot: path}.
func _new_character(kit: String, build: Dictionary = {}, char_name := "", game := "") -> int:
	if game == "":
		game = _game_of(build.values()[0]) if not build.is_empty() else builder_game
	if _is_cc_game(game):
		return _bg3_new_character(kit, game, build, char_name)
	var kits := _kits(game)
	if not kits.has(kit):
		_status("No pieces found for " + kit)
		return -1
	if build.is_empty():
		build = _default_build(kit, game)
	# Skeleton donor: the body if there is one, otherwise any piece of the kit.
	var donor: String = build.get("Body", "")
	if donor == "":
		# a piece that carries the whole body's skeleton (legs / outfit / bare skin) before small ones
		for slot in ["Pants", "Waist", "Outfit", "Arms", "Head"]:
			if String(build.get(slot, "")) != "":
				donor = build[slot]
				break
	if donor == "":
		for slot in kits[kit].slots:
			donor = kits[kit].slots[slot][0].path
			break
	var scene := _gltf_scene(donor)
	if scene == null:
		_status("Couldn't load " + donor.get_file())
		return -1
	var skel: Skeleton3D = null
	for s in scene.find_children("*", "Skeleton3D", true, false):
		if skel == null or (s as Skeleton3D).get_bone_count() > skel.get_bone_count():
			skel = s
	if skel == null:
		_status(donor.get_file() + " has no skeleton, so it can't be used as a body.")
		scene.queue_free()
		return -1
	var body_nodes := []
	for mi in scene.find_children("*", "MeshInstance3D", true, false):
		if build.get("Body", "") == donor:
			body_nodes.append(mi)
		else:
			mi.get_parent().remove_child(mi)
			mi.queue_free()
	var nm: String = char_name if char_name != "" else String(kits[kit].name).split(" — ")[0]
	var i := _add_model_node(scene, "build:" + kit, nm)
	var m: Dictionary = models[i]
	m["kit"] = kit
	m["game"] = game
	m["build"] = {}
	m["piece_nodes"] = {}
	m["base_skel"] = skel
	m["parts"] = []
	m["skeletons"] = [skel]
	if build.get("Body", "") == donor:
		m.build["Body"] = donor
		m.piece_nodes["Body"] = body_nodes
	for slot in build:
		if slot == "Body" and m.build.has("Body"):
			continue
		_set_piece(m, slot, build[slot], false)
	var b := _model_aabb(m)
	if b.size.y > 3.5 or (b.size.y < 0.4 and b.size.y > 0.0001):
		m.node.scale *= 1.8 / b.size.y
	_place_new(m)
	_rebuild_model_tabs()
	_status("Built %s (%d pieces)" % [nm, m.build.size()])
	return i


## Baldur's Gate 3 characters are built the same way as the textured starter: the body is loaded with
## BG3's materials (so skin / hair / eye swatches work), and every slot's piece is put on it with the
## same "wear it" logic as dropping a piece on a character (heads and hair join the neck).
func _bg3_new_character(kit: String, game: String, build: Dictionary = {}, char_name := "") -> int:
	var kits := _kits(game)
	if not kits.has(kit):
		_status("No pieces found for " + kit)
		return -1
	var body: String = build.get("Body", "")
	if body == "":
		var bodies := Builder.pieces_for(kits, kit, "Body")
		if bodies.is_empty():
			_status("%s has no body in your library yet." % Builder.kit_name(kit))
			return -1
		body = bodies[0].path
	var before := models.size()
	_load_model_file(body)
	if models.size() == before:
		return -1
	var ch: Dictionary = models[-1]
	# BG3 rigs face -Z; every other character in the studio faces +Z (the camera). Turn the model
	# inside its holder so poses, retargeted animations from other games and "Facing" all agree.
	var bskel := _main_skeleton(ch)
	var hn: Node3D = ch.node
	if bskel and hn.get_child_count() > 0 and hn.get_child(0) is Node3D:
		var bmap := Poses.map_skeleton(bskel)
		if Poses.faces_back(bskel, bmap, hn):
			var sroot := hn.get_child(0) as Node3D
			sroot.transform = Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO) * sroot.transform
			ch["bg3_turned"] = true
		ch.erase("pose_map")
	ch["kit"] = kit
	ch["game"] = game
	ch["build"] = {"Body": body}
	ch["piece_nodes"] = {}
	ch["bg3_built"] = true
	ch.name = char_name if char_name != "" else Builder.kit_name(kit).replace(" — ", " ")
	var want := build.duplicate()
	if want.is_empty():
		want = _default_build(kit, game)
	want.erase("Body")
	for slot in want:
		_bg3_slot_set(ch, slot, want[slot], false)
	sel_model = models.find(ch)
	_rebuild_model_tabs()
	_build_quick_tab()
	_status("Added %s. Dress them under Build a character (Equipment, Camp clothes…)." % ch.name)
	return sel_model


var bg3_weapons_cache := []


## BG3 weapons (models\bg3\Weapons\<group>\WPN_….glb) as builder options for the hand slots.
## BG3 holds weapons on Dummy_R_Hand / Dummy_L_Hand (children of the wrists). The body files don't
## carry them, so they're added with their offsets from the game's own animations: a BG3 weapon then
## sits in the hand exactly as in the game.
const BG3_HAND_DUMMIES := {
	"Dummy_R_Hand": ["Wrist_R", Quaternion(-0.02929, -0.6836, 0.72734, 0.05298), Vector3(0.09776, -0.0007, 0.02993)],
	"Dummy_L_Hand": ["Wrist_L", Quaternion(-0.72729, 0.05298, -0.0293, 0.68365), Vector3(-0.09776, 0.0007, -0.02993)],
}


func _bg3_hand_dummies(skel: Skeleton3D) -> void:
	for dn in BG3_HAND_DUMMIES:
		var e: Array = BG3_HAND_DUMMIES[dn]
		var wb := skel.find_bone(String(e[0]))
		if wb < 0 or skel.find_bone(String(dn)) >= 0:
			continue
		skel.add_bone(String(dn))
		var b := skel.get_bone_count() - 1
		skel.set_bone_parent(b, wb)
		var rest := Transform3D(Basis((e[1] as Quaternion).normalized()), e[2])
		skel.set_bone_rest(b, rest)
		skel.set_bone_pose_position(b, rest.origin)
		skel.set_bone_pose_rotation(b, rest.basis.get_rotation_quaternion())


## Held weapons at the size picked in the builder (scaled about the grip).
func _bg3_apply_wep_scale(m: Dictionary) -> void:
	var sc := float(m.get("wep_scale", 1.0))
	for other in models:
		if other.get("bg3_slot_of") == m and String(other.get("bg3_slot", "")) in ["Weapon", "Off hand"]:
			(other.node as Node3D).scale = Vector3.ONE * sc
	_bump_live()


func _bg3_weapon_opts(game: String) -> Array:
	if not bg3_weapons_cache.is_empty():
		return bg3_weapons_cache
	var root := _game_dir(game).path_join("Weapons")
	if not DirAccess.dir_exists_absolute(root):
		return []
	var groups := {"HUM": "", "DROW": "Drow ", "DUE": "Duergar ", "GTY": "Githyanki ", "GOB": "Goblin ", "DWR": "Dwarf ",
		"ELF": "Elf ", "TIF": "Tiefling ", "UND": "Undead ", "GEN": "", "ARR": "Arrow ", "DGB": "Dragonborn "}
	var out := []
	for grp in DirAccess.get_directories_at(root):
		for f in DirAccess.get_files_at(root.path_join(grp)):
			if not f.to_lower().ends_with(".glb"):
				continue
			var parts := f.get_basename().split("_")
			var start := 1
			var pre := ""
			if parts.size() > 2 and groups.has(parts[1].to_upper()):
				pre = groups[parts[1].to_upper()]
				start = 2
			var nm := pre + " ".join(parts.slice(start))
			out.append({"path": root.path_join(grp).path_join(f), "label": nm.strip_edges(), "cat": ""})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a.label).naturalnocasecmp_to(b.label) < 0)
	bg3_weapons_cache = out
	return out


## Items from imported BG3 mods (_bg3_mod_items.json) for one slot of a body type, as builder options.
## Their path is "mod://<mod>/<item>"; the item's meshes for the body are loaded together.
func _bg3_mod_opts(m: Dictionary, slot: String) -> Array:
	if not bg3_map_loaded:
		_bg3_load_map()
	var out := []
	for mod in bg3_mod_items:
		for it in bg3_mod_items[mod]:
			if String(it.get("slot", "")) != slot:
				continue
			if _bg3_mod_parts(m, it).is_empty():
				continue
			var nm := String(it.name).trim_prefix("CL_").replace("PalArmor_", "Paladin armour ").replace("Pal_", "Paladin ").replace("_", " ")
			out.append({"path": "mod://%s/%s" % [mod, it.name], "label": "★ %s  (%s)" % [nm, mod], "cat": ""})
	return out


func _bg3_mod_item(path: String) -> Dictionary:
	var rest := path.trim_prefix("mod://")
	var mod := rest.get_slice("/", 0)
	var nm := rest.substr(mod.length() + 1)
	for it in bg3_mod_items.get(mod, []):
		if String(it.name) == nm:
			return it
	return {}


## The files of a mod item for this character's body type (or a body type that shares its skeleton).
func _bg3_mod_parts(m: Dictionary, it: Dictionary) -> Array:
	var bodies: Dictionary = it.get("bodies", {})
	var kit := String(m.get("kit", ""))
	var keys := [kit]
	keys.append_array(Builder.SHARES.get(kit, []))
	var g := String(m.get("game", ""))
	if bg3_lib_by_name.is_empty():
		for f in _game_file_list(g):
			bg3_lib_by_name[String(f).get_file().get_basename()] = f
	for k in keys:
		if not bodies.has(k):
			continue
		var out := []
		for p in bodies[k]:
			var rel := String(p.get("rel", ""))
			var f := _game_dir(g).path_join(rel) if rel != "" else String(bg3_lib_by_name.get(String(p.name), ""))
			if f != "" and not out.has(f) and FileAccess.file_exists(f):
				out.append(f)
		if not out.is_empty():
			return out
	return []


## Dragon's Dogma 2 armour in the BG3 builder: which DD2 slots each BG3 slot offers.
const BG3_FROM_DD2 := {"Headwear": ["Headwear"], "Cape": ["Cape"], "Outfit": ["Outfit"], "Pants": ["Pants"],
	"Gloves": ["Arms"], "Belt": ["Belt"], "Skirt": ["Skirt", "Waist"], "Underwear": ["Underwear"], "Accessories": ["Facewear", "Back"]}


func _bg3_dd2_opts(m: Dictionary, slot: String) -> Array:
	var out := []
	if not BG3_FROM_DD2.has(slot):
		return out
	var dk := _game_kits_for(DD2_GAME)
	if dk.is_empty():
		return out
	var sx := "F" if Builder.sex_of(String(m.get("kit", ""))).begins_with("F") else "M"
	var seen := {}
	for ds in BG3_FROM_DD2[slot]:
		for p in Builder.pieces_for(dk, "DD2_" + sx, ds):
			var f := String(p.path)
			if seen.has(f) or f.get_file().get_basename().to_lower().ends_with("_beast"):
				continue
			seen[f] = true
			out.append({"path": "dd2://" + f, "label": "DD2 · " + String(p.label), "cat": ""})
	return out


## Wear a Dragon's Dogma 2 piece on a BG3 character: refitted to the BG3 body and skeleton
## (CrossFit), kept per body type so flipping back to it is instant.
var crossfit_cache := {}


func _dd2_cross_wear(m: Dictionary, file: String) -> int:
	var dst := _main_skeleton(m)
	if dst == null:
		return -1
	var key := file + "|" + String(m.get("kit", ""))
	var res: Array = crossfit_cache.get(key, [])
	if res.is_empty():
		var ref := _dd2_ref_skeleton("f" if file.get_file().get_basename().to_lower().contains("_f") else "m")
		if not (m.get("crossfit_body", {}) as Dictionary).get("_kit", "") == String(m.get("kit", "")):
			var body := []
			for mi in (m.node as Node).find_children("*", "MeshInstance3D", true, false):
				if String(mi.get_meta("bg3_slot", "")) in ["", "Body", "Head", "Hands"] and not mi.has_meta("worn_from") and (mi as MeshInstance3D).skin != null:
					body.append(mi)
			for other in models:   # the BG3 head rides on its own skeleton
				if other.get("bg3_slot_of") == m and String(other.get("bg3_slot", "")) == "Head":
					body.append_array((other.node as Node).find_children("*", "MeshInstance3D", true, false))
			var bd := CrossFit.body_points(dst, body)
			bd["_kit"] = String(m.get("kit", ""))
			m["crossfit_body"] = bd
		var before := models.size()
		_load_model_file(file)
		if models.size() == before:
			return -1
		var item: Dictionary = models[-1]
		var src := _main_skeleton(item)
		if src != null and ref != null:
			res = CrossFit.fit(item.node, src, ref, dst, m.crossfit_body)
		models.erase(item)
		(item.node as Node).queue_free()
		if res.is_empty():
			_status("Couldn't fit that Dragon's Dogma 2 piece to this body (its skeleton wasn't recognised).")
			sel_model = models.find(m)
			return -1
		crossfit_cache[key] = res
	for r in res:
		var g := MeshInstance3D.new()
		g.name = "DD2_" + String(r.name)
		g.set_meta("orig_name", "DD2_" + String(r.name))
		g.mesh = r.mesh
		dst.add_child(g)
		g.skin = r.skin
		g.skeleton = NodePath("..")
		g.set_meta("worn_from", "DD2 " + file.get_file().get_basename())
	m["parts"] = _collect_parts(m.node)
	m.erase("radii")
	sel_model = models.find(m)
	_repose(m)
	return -1


## The full Dragon's Dogma 2 body skeleton (armour files only carry the bones they use).
var dd2_ref := {}


func _dd2_ref_skeleton(sex: String) -> Skeleton3D:
	if dd2_ref.has(sex):
		return dd2_ref[sex]
	var sk: Skeleton3D = null
	var f := _game_dir(DD2_GAME).path_join("character/_kit/body/body_000_%s/body_000_%s.glb" % [sex, sex])
	if FileAccess.file_exists(f):
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		if doc.append_from_file(f, st) == OK:
			var sc := doc.generate_scene(st)
			if sc:
				var all := sc.find_children("*", "Skeleton3D", true, false)
				for s in all:
					if sk == null or (s as Skeleton3D).get_bone_count() > sk.get_bone_count():
						sk = s
	dd2_ref[sex] = sk
	return sk


## BG3 body armour comes as a set: …_Body plus matching …_Pants / _Skirt / _Shoulders / _Bracers / _Belt
## files beside it. Wearing the body puts on the rest (only into empty slots); changing it takes off
## the pieces it put on.
const BG3_SET_PARTS := {"Pants": "Pants", "Skirt": "Skirt", "Shoulders": "Shoulders", "Bracers": "Bracers", "Belt": "Belt"}


func _bg3_outfit_set(m: Dictionary, path: String) -> void:
	var auto: Dictionary = m.get("bg3_auto", {})
	for sl in auto.keys():
		if String(m.build.get(sl, "")) == String(auto[sl]):
			_bg3_slot_set(m, sl, "", false)
	auto = {}
	var stem := path.get_file().get_basename()
	if path != "" and stem.ends_with("_Body") and stem.contains("_ARM_"):
		var dir := path.get_base_dir()
		var pre := stem.substr(0, stem.length() - 4)
		for suf in BG3_SET_PARTS:
			var sl: String = BG3_SET_PARTS[suf]
			if m.build.has(sl):
				continue
			for ext in [".glb", ".gltf"]:
				var p := dir.path_join(pre + suf + ext)
				if FileAccess.file_exists(p):
					_bg3_slot_set(m, sl, p, false)
					auto[sl] = p
					break
	m["bg3_auto"] = auto


func _bg3_slot_set(m: Dictionary, slot: String, path: String, rebuild := true) -> void:
	if slot == "Outfit" and _is_bg3_game(String(m.get("game", ""))) and not bg3_auto_busy:
		bg3_auto_busy = true
		_bg3_slot_set(m, slot, path, false)
		_bg3_outfit_set(m, path)
		bg3_auto_busy = false
		if rebuild:
			_rebuild_model_tabs()
			_build_quick_tab()
		return
	if bg3_auto_busy == false and (m.get("bg3_auto", {}) as Dictionary).has(slot):
		(m.bg3_auto as Dictionary).erase(slot)   # picked by hand now: no longer the armour's own piece
	# take off what's in the slot now
	(m.get("mod_dyes", {}) as Dictionary).erase(slot)
	for mi in (m.node as Node).find_children("*", "MeshInstance3D", true, false):
		if String(mi.get_meta("bg3_slot", "")) == slot:
			mi.get_parent().remove_child(mi)
			mi.queue_free()
	for other in models.duplicate():
		if other.get("bg3_slot_of") == m and String(other.get("bg3_slot", "")) == slot:
			_delete_model(models.find(other))
	m.build.erase(slot)
	if (m.get("erased", {}) as Dictionary).has(slot) and String((m.erased as Dictionary).get(slot + "@", "")) != path:
		(m.erased as Dictionary).erase(slot)
	if path != "":
		var had := {}
		for mi in (m.node as Node).find_children("*", "MeshInstance3D", true, false):
			had[mi.get_instance_id()] = true
		sel_model = models.find(m)
		var own_skel := _is_dune_game(String(m.get("game", ""))) or _is_dd2_game(String(m.get("game", ""))) or _is_hl_game(String(m.get("game", "")))
		var idx := -1
		if slot == "BeastHead":
			idx = _bg3_beast_head(m, path)
		elif slot in ["Weapon", "Off hand"]:
			# held items: into the hand (the game's own grip bone when the rig has one)
			idx = _add_prop(path, m)
			if idx >= 0 and idx < models.size() and models[idx] != m:
				_attach_prop(models[idx], m, "hand_r" if slot == "Weapon" else "hand_l")
				# close the hand around it, at the size picked for weapons
				m["hand_r" if slot == "Weapon" else "hand_l"] = "grip"
				(models[idx].node as Node3D).scale = Vector3.ONE * float(m.get("wep_scale", 1.0))
				_repose(m)
		elif path.begins_with("mod://"):
			var it := _bg3_mod_item(path)
			for f in _bg3_mod_parts(m, it):
				var j := _add_prop(f, m)
				if j >= 0 and j < models.size() and models[j] != m:
					models[j]["bg3_slot_of"] = m
					models[j]["bg3_slot"] = slot
			var dix := int(it.get("dye", -1))
			var sets: Array = bg3_dyes.get("sets", [])
			if dix >= 0 and dix < sets.size():
				var dyes := PackedVector3Array()
				for i in 12:
					dyes.append(Vector3(float(sets[dix][i * 3]), float(sets[dix][i * 3 + 1]), float(sets[dix][i * 3 + 2])))
				var md: Dictionary = m.get("mod_dyes", {})
				md[slot] = dyes
				m["mod_dyes"] = md
				var nodes := (m.node as Node).find_children("*", "MeshInstance3D", true, false)
				for other in models:
					if other.get("bg3_slot_of") == m and String(other.get("bg3_slot", "")) == slot:
						nodes.append_array((other.node as Node).find_children("*", "MeshInstance3D", true, false))
				for mi in nodes:
					if had.has(mi.get_instance_id()) or (mi as MeshInstance3D).mesh == null:
						continue
					for si in (mi as MeshInstance3D).mesh.get_surface_count():
						var sm := (mi as MeshInstance3D).get_surface_override_material(si)
						if sm is ShaderMaterial and sm.has_meta("bg3_dye_def"):
							sm.set_meta("bg3_dye_def", dyes)
							sm.set_shader_parameter("dye", dyes)
		elif path.begins_with("dd2://"):
			idx = _dd2_cross_wear(m, path.trim_prefix("dd2://"))
		else:
			idx = _dune_add_piece(path, m) if own_skel else _add_prop(path, m)
		for mi in (m.node as Node).find_children("*", "MeshInstance3D", true, false):
			if not had.has(mi.get_instance_id()):
				mi.set_meta("bg3_slot", slot)
		if idx >= 0 and idx < models.size() and models[idx] != m:
			models[idx]["bg3_slot_of"] = m
			models[idx]["bg3_slot"] = slot
		m.build[slot] = path
		_replay_erases(m, slot)
	m["parts"] = _collect_parts(m.node)
	m.erase("radii")
	sel_model = models.find(m)
	_apply_shape(m)
	_fit_underwear(m)
	_bg3_hide_covered_body(m)
	_bg3_tuck_hair(m)
	_bg3_apply_cloth_tints(m)
	if m.get("bg3_built", false) and _is_bg3_game(String(m.get("game", ""))):
		_bg3_beast_refresh(m)
	if _is_dune_game(String(m.get("game", ""))) or _is_dd2_game(String(m.get("game", ""))):
		_dune_apply_look(m)
	# new pieces (beards, head wraps with face shape keys) join the face: expressions move them too
	m.erase("face_info")
	_apply_face(m)
	if m.get("solid", false) or not (m.get("tints", {}) as Dictionary).is_empty():
		_repaint(m)
	_bump_live()
	if rebuild:
		_rebuild_model_tabs()
		_build_quick_tab()


# ---- Beastren in the BG3 builder ------------------------------------------------------------------
# The Dragon's Dogma 2 lion head (with its mane fur) is pinned to the BG3 head bone, the BG3 head,
# hair, beard and eyebrows are hidden, and the BG3 body and hands get shell fur. Everything else is
# the BG3 builder as usual, so all BG3 clothes and armour fit. Stored as the "BeastHead" slot.
const DD2_GAME := "dragons-dogma-2"


func _dd2_beast_heads() -> Array:
	return _dd2_kit_files("head", "head_8")


## Every Beastren head option: the DD2 lion heads, then the Assassin's Creed Origins lion heads.
func _beast_heads() -> Array:
	return _dd2_beast_heads() + _aco_beast_heads()


const ACO_GAME := "assassins-creed-origins"


func _aco_beast_heads() -> Array:
	var out := []
	var root := _game_dir(ACO_GAME)
	if root == "":
		return out
	var hd := root.path_join("Heads")
	if not DirAccess.dir_exists_absolute(hd):
		return out
	for f in DirAccess.get_files_at(hd):
		if f.get_extension().to_lower() == "glb" and f.to_lower().contains("lion head"):
			out.append(hd.path_join(f))
	out.sort()
	return out


func _is_aco_head(path: String) -> bool:
	return path.get_file().to_lower().begins_with("ac origins lion head")


## Beastren pieces in the DD2 kit: heads head_8xx, manes hair_8xx, beards beard_8xx.
func _dd2_kit_files(sub: String, prefix: String) -> Array:
	var out := []
	var root := _game_dir(DD2_GAME)
	if root == "":
		return out
	var hd := root.path_join("character/_kit").path_join(sub)
	if not DirAccess.dir_exists_absolute(hd):
		return out
	for d in DirAccess.get_directories_at(hd):
		if d.begins_with(prefix):
			var f := hd.path_join(d).path_join(d + ".glb")
			if FileAccess.file_exists(f):
				out.append(f)
	out.sort()
	return out


## The mane / beard to put on the lion head: the saved choice, else the first Beastren one ("" = none).
func _beast_piece(m: Dictionary, key: String) -> String:
	var beast: Dictionary = m.get("beast", {})
	if beast.has(key):
		return String(beast[key])
	var lst := _dd2_kit_files("hair" if key == "hair" else "beard", "hair_" if key == "hair" else "beard_")
	var want := "hair_063" if key == "hair" else "beard_843"   # the user's pick for the Beastren look
	for f in lst:
		if String(f).get_file().get_basename() == want:
			return String(f)
	for f in lst:
		if String(f).get_file().get_basename().begins_with("hair_8" if key == "hair" else "beard_8"):
			return String(f)
	return String(lst[0]) if not lst.is_empty() else ""


func _bg3_beast_head(m: Dictionary, path: String) -> int:
	var before := models.size()
	_load_model_file(path)
	if models.size() == before:
		return -1
	var item: Dictionary = models[-1]
	item["prop"] = true
	var aco := _is_aco_head(path)
	var bsk := _main_skeleton(m)
	var hsk := _main_skeleton(item)
	if bsk == null or hsk == null:
		_status("Couldn't line the lion head up: no skeleton.")
		return models.find(item)
	var bh: int = Poses.map_skeleton(bsk).get("head", -1)
	var hh: int = Poses.map_skeleton(hsk).get("head", -1)
	if aco:
		hh = hsk.find_bone("Head")   # the AC lion has Forehead / HeadTop bones too
	if bh < 0 or hh < 0:
		_status("Couldn't find the head bones to line the lion head up.")
		return models.find(item)
	# line up in the rest pose, then ride on the BG3 head bone
	var saved := []
	for b in bsk.get_bone_count():
		saved.append([bsk.get_bone_pose_position(b), bsk.get_bone_pose_rotation(b), bsk.get_bone_pose_scale(b)])
	bsk.reset_bone_poses()
	bsk.force_update_all_bone_transforms()
	hsk.reset_bone_poses()
	hsk.force_update_all_bone_transforms()
	var chn: Node3D = m.node
	var n: Node3D = item.node
	n.global_transform = chn.global_transform
	var up := chn.global_basis.y.normalized()
	var pb := bsk.global_transform * bsk.get_bone_global_pose(bh).origin
	var ph := hsk.global_transform * hsk.get_bone_global_pose(hh).origin
	var k := clampf((pb - chn.global_position).dot(up) / maxf((ph - chn.global_position).dot(up), 0.1), 0.8, 1.25)
	if aco:
		k = 0.7   # a real lion's head, brought down to a humanoid's size
	k *= float((m.get("beast", {}) as Dictionary).get("head_scale", 1.0))
	var lh := n.global_transform.affine_inverse() * ph
	var basis := chn.global_basis.orthonormalized().scaled(chn.global_basis.get_scale() * k)
	n.global_transform = Transform3D(basis, pb - basis * lh)
	if aco:   # a lion's head hangs far below its skull bone: lift it until the chin is at the BG3 chin
		var cb := hsk.find_bone("Chin_M")
		if cb >= 0:
			var chin := hsk.global_transform * hsk.get_bone_global_rest(cb).origin
			var lift := (pb - chin).dot(up) - 0.04 * k
			if lift > 0.0:
				n.global_position += up * lift
	# the user's own nudge: forward / up / sideways (cm) and a nod (degrees), in the character's frame
	var bo: Dictionary = m.get("beast", {})
	var cf := chn.global_basis.orthonormalized() * Poses.char_frame(bsk, Poses.map_skeleton(bsk), chn)
	var pitch := deg_to_rad(float(bo.get("head_pitch", 0.0)))
	if absf(pitch) > 0.0001:
		var xf := n.global_transform
		xf.origin -= pb
		xf = Transform3D(Basis(cf.x.normalized(), pitch), Vector3.ZERO) * xf
		xf.origin += pb
		n.global_transform = xf
	n.global_position += (cf.z.normalized() * float(bo.get("head_fwd", 0.0)) + cf.y.normalized() * float(bo.get("head_up", 0.0)) + cf.x.normalized() * float(bo.get("head_side", 0.0))) * 0.01
	# ride on the BG3 neck; the lion's head (and jaw) bones are then turned to follow the BG3 head
	# (and jaw), so the neck bends instead of the head coming apart from it
	var bmap := Poses.map_skeleton(bsk)
	var hmap := Poses.map_skeleton(hsk)
	var mount: int = bmap.get("neck", bh)
	var ba := BoneAttachment3D.new()
	ba.name = "BeastHeadMount"
	bsk.add_child(ba)
	ba.bone_name = bsk.get_bone_name(mount)
	var bone_g := bsk.global_transform * bsk.get_bone_global_pose(mount)
	var rel := bone_g.affine_inverse() * n.global_transform
	n.get_parent().remove_child(n)
	ba.add_child(n)
	n.transform = rel
	# how the lion skeleton's space sits in the BG3 skeleton's, measured in the rest pose
	var rest_mrot := (bsk.global_basis.orthonormalized().inverse() * (bone_g.basis.orthonormalized() * rel.basis.orthonormalized() * _rel_to(hsk, n).basis.orthonormalized()))
	for b in bsk.get_bone_count():
		bsk.set_bone_pose_position(b, saved[b][0])
		bsk.set_bone_pose_rotation(b, saved[b][1])
		bsk.set_bone_pose_scale(b, saved[b][2])
	# the mane (DD2 "hair") and beard are modelled in the same space as the head: they ride inside it
	for key in ([] if aco else ["hair", "beard"]):
		var pf := _beast_piece(m, key)
		if pf == "":
			continue
		var b4 := models.size()
		_load_model_file(pf)
		if models.size() == b4:
			continue
		var extra: Dictionary = models[-1]
		var en: Node3D = extra.node
		models.erase(extra)
		en.get_parent().remove_child(en)
		n.add_child(en)
		en.transform = Transform3D.IDENTITY
		en.set_meta("beast_part", key)
	if aco:   # the AC mane is part of the head file: let the mane colour / length controls find it
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			if String(mi.name).to_lower().contains("mane"):
				mi.set_meta("beast_part", "hair")
	item["attach"] = {"to": m, "key": "beast_head", "mount": ba}
	var pairs := [[bh, hh]]
	var bj := _find_bone_containing(bsk, "jaw")
	var hj := _find_bone_containing(hsk, "jaw")
	if bj >= 0 and hj >= 0:
		pairs.append([bj, hj])
	item["beast_drive"] = {"bsk": bsk, "hsk": hsk, "mount": mount, "pairs": pairs, "mrot": rest_mrot}
	if aco:
		item.beast_drive["neck_chain"] = [[hsk.find_bone("Neck"), 0.3], [hsk.find_bone("Neck2"), 0.65]]
		var up_b := (bsk.global_basis.orthonormalized().inverse() * chn.global_basis.y).normalized()
		item["beast_face"] = _beast_face_setup(item, hsk, (rest_mrot.inverse() * up_b).normalized())
	sel_model = models.find(m)
	return models.find(item)


## A node's transform relative to an ancestor.
func _rel_to(node: Node3D, ancestor: Node) -> Transform3D:
	var xf := node.transform
	var p := node.get_parent()
	while p != null and p != ancestor:
		if p is Node3D:
			xf = (p as Node3D).transform * xf
		p = p.get_parent()
	return xf


func _find_bone_containing(sk: Skeleton3D, word: String) -> int:
	for b in sk.get_bone_count():
		var nm := sk.get_bone_name(b).to_lower()
		if nm.contains(word) and not nm.contains("end") and not nm.contains("twist"):
			return b
	return -1


## Every frame: turn each Beastren lion head's head / jaw bones the way the BG3 head / jaw bones are
## turned relative to the neck (so the lion head follows the animation, including the mouth).
func _beast_drive_all() -> void:
	for it in models:
		var d = it.get("beast_drive")
		if not (d is Dictionary):
			continue
		var bsk = d.bsk
		var hsk = d.hsk
		if not is_instance_valid(bsk) or not is_instance_valid(hsk):
			it.erase("beast_drive")
			continue
		var face = it.get("beast_face")
		var fjaw := -1
		var fown = (it.get("attach", {}) as Dictionary).get("to")
		if face is Dictionary and fown is Dictionary:
			_beast_face_frame(face, fown)
			fjaw = int(face.get("jaw", -1))
		var mb: int = d.mount
		var gm_rest: Basis = (bsk as Skeleton3D).get_bone_global_rest(mb).basis.orthonormalized()
		var gm_pose: Basis = (bsk as Skeleton3D).get_bone_global_pose(mb).basis.orthonormalized()
		var dm := gm_pose * gm_rest.inverse()
		var mrot: Basis = d.mrot
		for pr in d.pairs:
			var b: int = pr[0]
			var h: int = pr[1]
			var gb_rest: Basis = (bsk as Skeleton3D).get_bone_global_rest(b).basis.orthonormalized()
			var gb_pose: Basis = (bsk as Skeleton3D).get_bone_global_pose(b).basis.orthonormalized()
			var rel := dm.inverse() * (gb_pose * gb_rest.inverse())     # turn relative to the neck, BG3 space
			var rel_h := mrot.inverse() * rel * mrot                     # the same turn in the lion's space
			if pr == d.pairs[0] and d.has("neck_chain"):
				# the lion's own neck takes part of the turn, so the mane under the jaw bends with the head
				var rq := rel_h.get_rotation_quaternion()
				for nc in d.neck_chain:
					var nb: int = nc[0]
					if nb < 0:
						continue
					var nwant := Basis(Quaternion.IDENTITY.slerp(rq, float(nc[1]))) * (hsk as Skeleton3D).get_bone_global_rest(nb).basis.orthonormalized()
					var npar := (hsk as Skeleton3D).get_bone_parent(nb)
					var npg: Basis = (hsk as Skeleton3D).get_bone_global_pose(npar).basis.orthonormalized() if npar >= 0 else Basis()
					(hsk as Skeleton3D).set_bone_pose_rotation(nb, (npg.inverse() * nwant).get_rotation_quaternion())
			var gh_rest: Basis = (hsk as Skeleton3D).get_bone_global_rest(h).basis.orthonormalized()
			var want := rel_h * gh_rest
			var par := (hsk as Skeleton3D).get_bone_parent(h)
			var pg: Basis = (hsk as Skeleton3D).get_bone_global_pose(par).basis.orthonormalized() if par >= 0 else Basis()
			var q := (pg.inverse() * want).get_rotation_quaternion()
			if h == fjaw:   # keep the expression's jaw on top of the BG3 jaw motion
				var rq := (hsk as Skeleton3D).get_bone_rest(h).basis.get_rotation_quaternion()
				q = q * (rq.inverse() * (hsk as Skeleton3D).get_bone_pose_rotation(h))
			(hsk as Skeleton3D).set_bone_pose_rotation(h, q)
			# the mane and beard have their own copy of the lion rig: turn the same bones there too
			var hn := (hsk as Skeleton3D).get_bone_name(h)
			for psk in (it.node as Node).find_children("*", "Skeleton3D", true, false):
				if psk == hsk:
					continue
				var pb := (psk as Skeleton3D).find_bone(hn)
				if pb >= 0:
					(psk as Skeleton3D).set_bone_pose_rotation(pb, q)


## The AC Origins lion head's face rig: brows, upper lids, lip corners, upper / lower lips, cheeks and
## jaw go through the usual Face expressions; ears, nose and jowls get lion extras (snarl, ears back).
func _beast_face_setup(item: Dictionary, hsk: Skeleton3D, up: Vector3) -> Dictionary:
	var info := Face.scan(item.node, hsk)
	info["eyes"] = [-1, -1]   # no eyeball bones (UnderEye_* only sounds like one)
	var el := hsk.find_bone("Ear_L")
	var er := hsk.find_bone("Ear_R")
	var left := Vector3.RIGHT
	if el >= 0 and er >= 0:
		left = hsk.get_bone_global_rest(el).origin - hsk.get_bone_global_rest(er).origin
		info["unit"] = maxf(left.length() * 0.45, 0.005)
	left = (left - up * left.dot(up)).normalized()
	info["frame"] = Basis(left, up, left.cross(up).normalized())
	var extra := {}
	for nm in ["Ear_L", "Ear_R", "Nose_L", "Nose_R", "Jowl_L", "Jowl_R", "UpperLip_L", "UpperLip_R", "Forehead_M", "UnderEye_L", "UnderEye_R"]:
		var b := hsk.find_bone(nm)
		if b >= 0:
			extra[nm] = b
	info["extra"] = extra
	info["seed"] = randf() * 10.0
	# the lion's own expressions and face animations, taken from the game's arena lion clips
	var gf := String(item.get("path", "")).get_base_dir().path_join("AC Origins Lion Face (game).json")
	var gd = JSON.parse_string(FileAccess.get_file_as_string(gf)) if FileAccess.file_exists(gf) else null
	if gd is Dictionary:
		var used := {}
		var conv := func(pd: Dictionary) -> Array:
			var arr := []
			for bn in pd:
				var b := hsk.find_bone(String(bn))
				if b < 0:
					continue
				var v: Array = pd[bn]
				arr.append([b, Quaternion(float(v[0]), float(v[1]), float(v[2]), float(v[3])).normalized(), Vector3(float(v[4]), float(v[5]), float(v[6]))])
				used[b] = true
			return arr
		var poses := {}
		for k in (gd.get("poses", {}) as Dictionary):
			poses[k] = conv.call(gd.poses[k])
		var clips := {}
		for k in (gd.get("clips", {}) as Dictionary):
			var frs := []
			for f in gd.clips[k].frames:
				frs.append(conv.call(f))
			clips[k] = {"fps": float(gd.clips[k].get("fps", 15)), "frames": frs}
		info["game"] = {"poses": poses, "clips": clips, "bones": used.keys()}
	return info


## Every frame: the owner's expression / jaw on the lion face, plus blinks and ear flicks.
func _beast_face_frame(face: Dictionary, m: Dictionary) -> void:
	var skel = face.get("skel")
	if skel == null or not is_instance_valid(skel):
		return
	var sk := skel as Skeleton3D
	var ex: Dictionary = face.extra
	for nm in ex:
		var b: int = ex[nm]
		if not nm.begins_with("UpperLip"):   # those are reset by Face.apply
			sk.set_bone_pose_rotation(b, sk.get_bone_rest(b).basis.get_rotation_quaternion())
			sk.set_bone_pose_position(b, sk.get_bone_rest(b).origin)
	var expr := String(m.get("expr", "Neutral"))
	var amt := float(m.get("expr_amt", 1.0))
	Face.custom_spec = m.get("expr_custom", {})
	var fr: Basis = face.frame
	var game: Dictionary = face.get("game", {})
	for b in game.get("bones", []):
		sk.set_bone_pose_rotation(int(b), sk.get_bone_rest(int(b)).basis.get_rotation_quaternion())
		sk.set_bone_pose_position(int(b), sk.get_bone_rest(int(b)).origin)
	var gname := String(m.get("lion_game_expr", ""))
	if gname != "" and not game.is_empty():
		# an expression / face animation from the game itself
		Face.apply(face, "Neutral", 0.0, float(m.get("jaw", 0.0)), 0.0, 0.0, fr)
		var tnow := Time.get_ticks_msec() / 1000.0
		var a_pose: Array = []
		var b_pose: Array = []
		var mix := 0.0
		if (game.poses as Dictionary).has(gname):
			a_pose = game.poses[gname]
		elif (game.clips as Dictionary).has(gname):
			var cl: Dictionary = game.clips[gname]
			var frs: Array = cl.frames
			var fpos := fmod(tnow * float(cl.fps), float(frs.size()))
			a_pose = frs[int(fpos)]
			b_pose = frs[(int(fpos) + 1) % frs.size()]
			mix = fpos - floorf(fpos)
		var amt_g := clampf(amt, 0.0, 1.5)
		var tgt := {}
		for e in a_pose:
			tgt[e[0]] = [e[1], e[2]]
		for e in b_pose:
			if tgt.has(e[0]):
				tgt[e[0]] = [(tgt[e[0]][0] as Quaternion).slerp(e[1], mix), (tgt[e[0]][1] as Vector3).lerp(e[2], mix)]
		for b in tgt:
			var rq := sk.get_bone_rest(int(b)).basis.get_rotation_quaternion()
			var rp := sk.get_bone_rest(int(b)).origin
			sk.set_bone_pose_rotation(int(b), rq.slerp(tgt[b][0], amt_g))
			sk.set_bone_pose_position(int(b), rp.lerp(tgt[b][1], amt_g))
		return
	Face.apply(face, expr, amt, float(m.get("jaw", 0.0)), 0.0, 0.0, fr)
	var spec: Dictionary = Face.custom_spec if expr == "From photo" else Face.EXPRESSIONS.get(expr, {})
	var w := func(ch: String) -> float: return clampf(float(spec.get(ch, 0.0)) * amt, 0.0, 1.5)
	var left := fr.x
	var up := fr.y
	var fwd := fr.z
	var u: float = face.unit
	# a roar / snarl: an open, angry mouth wrinkles the muzzle and bares the teeth too
	var jaw_w: float = clampf(w.call("jaw_open") + float(m.get("jaw", 0.0)), 0.0, 1.5)
	var anger: float = (w.call("brow_down_l") + w.call("brow_down_r")) * 0.5
	var snarl_t := clampf((w.call("sneer_l") + w.call("sneer_r")) * 0.5 + w.call("upper_up") + anger * 0.4 + jaw_w * (0.35 + 0.6 * anger), 0.0, 1.5)
	# ease toward the target so expressions don't snap
	var snarl := lerpf(float(face.get("snarl_now", 0.0)), snarl_t, 0.25)
	face["snarl_now"] = snarl
	var alert := clampf(w.call("brow_inner_up") * 0.5 + (w.call("eye_wide_l") + w.call("eye_wide_r")) * 0.5, 0.0, 1.0)
	var ears_back := clampf((w.call("brow_down_l") + w.call("brow_down_r")) * 0.5 + snarl * 0.4 + (w.call("frown_l") + w.call("frown_r")) * 0.25, 0.0, 1.0)
	# idle life: a blink every few seconds, an ear flick now and then
	var t := Time.get_ticks_msec() / 1000.0 + float(face.seed)
	var blink := 0.0
	var ph := fmod(t, 4.3)
	if ph < 0.16:
		blink = sin(ph / 0.16 * PI)
	var flick := 0.0
	var ph2 := fmod(t * 0.7, 7.9)
	if ph2 < 0.35:
		flick = sin(ph2 / 0.35 * PI)
	for nm in ["Ear_L", "Ear_R"]:
		if ex.has(nm):
			Face._rot(sk, ex[nm], left, deg_to_rad(12.0 * alert - 45.0 * ears_back))
	if ex.has("Ear_R") and flick > 0.0:
		Face._rot(sk, ex["Ear_R"], up, deg_to_rad(-18.0 * flick))
	# breathing: the nostrils and muzzle move a little all the time
	var breath := sin(t * 1.6) * 0.5 + 0.5
	for nm in ["Nose_L", "Nose_R"]:
		if ex.has(nm):
			var side := left * (1.0 if nm.ends_with("L") else -1.0)
			Face._move(sk, ex[nm], (up * 0.26 - fwd * 0.07) * u * snarl + side * u * (0.012 * breath + 0.03 * snarl))
	for nm in ["UpperLip_L", "UpperLip_R"]:
		if ex.has(nm):
			var side2 := left * (1.0 if nm.ends_with("L") else -1.0)
			Face._move(sk, ex[nm], (up * 0.32 + side2 * 0.05) * u * snarl)   # bares the fangs
	var bcx: Dictionary = face.get("bone_ch", {})
	for k in ["corner_l", "corner_r"]:
		for b in bcx.get(k, []):
			Face._move(sk, b, (-fwd * 0.14 + up * 0.04) * u * snarl)   # mouth corners pulled back
	for k in ["cheek_l", "cheek_r"]:
		for b in bcx.get(k, []):
			Face._move(sk, b, up * u * 0.1 * snarl)
	for k in ["brow_l", "brow_r"]:
		for b in bcx.get(k, []):
			Face._move(sk, b, (-up * 0.1 + fwd * 0.03) * u * snarl)   # heavy, lowered brows
	for nm in ["Jowl_L", "Jowl_R"]:
		if ex.has(nm):
			Face._move(sk, ex[nm], up * u * 0.14 * snarl + fwd * u * 0.01 * breath)
	for nm in ["UnderEye_L", "UnderEye_R"]:
		if ex.has(nm):
			Face._move(sk, ex[nm], up * u * 0.07 * snarl)   # squint
	if ex.has("Forehead_M"):
		Face._move(sk, ex["Forehead_M"], up * u * 0.06 * alert - (up * 0.08 - fwd * 0.03) * u * snarl)
	if blink > 0.0 and not expr.to_lower().contains("eyes closed"):
		var bc: Dictionary = face.get("bone_ch", {})
		for k in ["lid_l", "lid_r"]:
			for b in bc.get(k, []):
				Face._move(sk, b, -up * u * 0.22 * blink)


## Hide the BG3 head / hair / beard / brows under the lion head, and (re)apply the fur.
func _bg3_beast_refresh(m: Dictionary) -> void:
	var on := String((m.get("build", {}) as Dictionary).get("BeastHead", "")) != ""
	for mi in (m.node as Node).find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D
		if String(g.get_meta("bg3_slot", "")) in ["Head", "Hair", "Beard", "Eyebrows", "Horns"]:
			if on:
				if not g.has_meta("beast_hidden"):
					g.set_meta("beast_hidden", g.visible)
				g.visible = false
			elif g.has_meta("beast_hidden"):
				g.visible = bool(g.get_meta("beast_hidden"))
				g.remove_meta("beast_hidden")
	_bg3_beast_fur(m)
	_beast_part_lengths(m)


## After loading a saved character: apply its head size and fur settings.
func _bg3_beast_reload(m: Dictionary) -> void:
	var cur := String((m.get("build", {}) as Dictionary).get("BeastHead", ""))
	if cur == "":
		return
	var bb: Dictionary = m.beast
	var moved := absf(float(bb.get("head_scale", 1.0)) - 1.0) > 0.001
	for k in ["head_fwd", "head_up", "head_side", "head_pitch"]:
		if absf(float(bb.get(k, 0.0))) > 0.001:
			moved = true
	if moved:   # the head is placed when it's put on: put it on again with the saved size / position
		_set_piece(m, "BeastHead", cur, false)
	else:
		_bg3_beast_fur(m)
		_beast_part_lengths(m)


func _beast_head_item(m: Dictionary) -> Dictionary:
	for other in models:
		if other.get("bg3_slot_of") == m and String(other.get("bg3_slot", "")) == "BeastHead":
			return other
	return {}


func _fur_chain(tint: Color, albedo: Texture2D, flen: float, mane: float, length_tex: Texture2D, vmask := false, gravity := 0.8, mane_col := Color(0, 0, 0, 0), pattern := 0.0, mane_extra := 0.0) -> ShaderMaterial:
	var first: ShaderMaterial = null
	var prev: ShaderMaterial = null
	# long fur gets more shells (no visible layering) and gathers into wavy locks
	var longness := clampf((flen + mane * 0.6 + mane_extra * 0.5 - 0.012) / 0.04, 0.0, 1.0)
	var layers := FUR_LAYERS + int(round(longness * 16.0))
	for i in layers:
		var fm := ShaderMaterial.new()
		fm.shader = FUR_SHADER
		fm.set_shader_parameter("layer", float(i + 1) / float(layers))
		fm.set_shader_parameter("clump", 0.85 * longness)
		fm.set_shader_parameter("curl", 0.6 * longness)
		fm.set_shader_parameter("pattern", pattern)
		fm.set_shader_parameter("mane_extra", mane_extra)
		if mane_col.a > 0.0:
			fm.set_shader_parameter("use_mane_tint", true)
			fm.set_shader_parameter("mane_tint", mane_col)
		fm.set_shader_parameter("fur_len", flen)
		fm.set_shader_parameter("mane_len", mane)
		fm.set_shader_parameter("tint", tint)
		if albedo:
			fm.set_shader_parameter("albedo_tex", albedo)
		fm.set_shader_parameter("use_length_tex", length_tex != null)
		fm.set_shader_parameter("use_vmask", vmask)
		fm.set_shader_parameter("gravity", gravity)
		if length_tex:
			fm.set_shader_parameter("length_tex", length_tex)
		if prev:
			prev.next_pass = fm
		else:
			first = fm
		prev = fm
	return first


## Longer hair / beard: stretch each strand piece downward below a line (the hairline for the mane, the
## top of the beard for the beard); what's above the line stays put so the face isn't covered.
func _beast_part_lengths(m: Dictionary) -> void:
	var beast: Dictionary = m.get("beast", {})
	var item := _beast_head_item(m)
	if item.is_empty():
		return
	for mi in (item.node as Node).find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D
		var kind := ""
		var p: Node = g
		while p != null and p != item.node:
			if p.has_meta("beast_part"):
				kind = String(p.get_meta("beast_part"))
				break
			p = p.get_parent()
		if kind == "" or g.mesh == null:
			continue
		var k := float(beast.get("beard_len" if kind.contains("beard") else "hair_len", 1.0))
		if not g.has_meta("len_orig"):
			if absf(k - 1.0) < 0.001:
				continue
			g.set_meta("len_orig", g.mesh)
		var src: ArrayMesh = g.get_meta("len_orig")
		if absf(k - 1.0) < 0.001:
			g.mesh = src
			continue
		var ab := src.get_aabb()
		var top := ab.end.y
		var pivot := top if kind.contains("beard") else top - 0.4 * ab.size.y
		# the AC lion mane grows out from the skin it sits on (roots stay put, tips go further out and
		# droop), so a longer mane stays joined to the face instead of sliding down off it
		var anchors := PackedVector3Array()
		if _is_aco_head(String(item.get("path", ""))) and not kind.contains("beard"):
			anchors = _aco_mane_anchors(item, g, src)
		var out := ArrayMesh.new()
		for bi in src.get_blend_shape_count():
			out.add_blend_shape(src.get_blend_shape_name(bi))
		out.blend_shape_mode = src.blend_shape_mode
		for si in src.get_surface_count():
			var a := src.surface_get_arrays(si)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			if si == 0 and anchors.size() == v.size():
				for vi in v.size():
					var off := v[vi] - anchors[vi]
					v[vi] = anchors[vi] + off * k + Vector3.DOWN * off.length() * (k - 1.0) * 0.6
			else:
				for vi in v.size():
					if v[vi].y < pivot:
						v[vi].y = pivot - (pivot - v[vi].y) * k
			a[Mesh.ARRAY_VERTEX] = v
			out.add_surface_from_arrays(src.surface_get_primitive_type(si), a, src.surface_get_blend_shape_arrays(si), {},
				src.surface_get_format(si) & ~Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
			out.surface_set_material(si, src.surface_get_material(si))
			out.surface_set_name(si, src.surface_get_name(si))
		g.mesh = out
	_bump_live()


## For each AC mane vertex: the root of its hair-lock card. Cards are the connected pieces of the mesh;
## the root is where the game's vertex colour says the strands start (most opaque end). Kept once.
func _aco_mane_anchors(item: Dictionary, g: MeshInstance3D, src: ArrayMesh) -> PackedVector3Array:
	if g.has_meta("aco_anchors"):
		return g.get_meta("aco_anchors")
	var a := src.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var cols = a[Mesh.ARRAY_COLOR]
	var idx = a[Mesh.ARRAY_INDEX]
	var out := PackedVector3Array()
	out.resize(v.size())
	if cols == null or idx == null:
		return out
	# connected pieces (union-find over the triangles)
	var par := PackedInt32Array()
	par.resize(v.size())
	for i in v.size():
		par[i] = i
	var find := func(x: int) -> int:
		while par[x] != x:
			par[x] = par[par[x]]
			x = par[x]
		return x
	for t in range(0, (idx as PackedInt32Array).size(), 3):
		var r0: int = find.call(idx[t])
		for k in [1, 2]:
			var rk: int = find.call(idx[t + k])
			if rk != r0:
				par[rk] = r0
	var groups := {}
	for i in v.size():
		var r: int = find.call(i)
		if not groups.has(r):
			groups[r] = []
		groups[r].append(i)
	for r in groups:
		var ids: Array = groups[r]
		var amax := 0.0
		for i in ids:
			amax = maxf(amax, (cols as PackedColorArray)[i].a)
		var root := Vector3.ZERO
		var n := 0
		for i in ids:
			if (cols as PackedColorArray)[i].a >= amax - 0.05:
				root += v[i]
				n += 1
		root /= maxf(n, 1)
		for i in ids:
			out[i] = root
	g.set_meta("aco_anchors", out)
	return out


## Where body hair naturally grows thicker, as vertex colour blue (kept beside red = where fur grows):
## chest, the line down the belly, groin, forearms, shins and thighs; little on the back, sides and
## upper arms. Worked out from the bones, so it fits any body. Done once per mesh.
func _fur_body_regions(g: MeshInstance3D) -> void:
	if g.get_meta("fur_regions", 0) is int and int(g.get_meta("fur_regions", 0)) >= 2 or not (g.mesh is ArrayMesh) or g.skin == null:
		return
	var sk := g.get_node_or_null(g.skeleton) as Skeleton3D
	if sk == null:
		return
	var mp := Poses.map_skeleton(sk)
	for k in ["hips", "chest", "neck", "upper_arm_l", "upper_arm_r"]:
		if not mp.has(k):
			g.set_meta("fur_regions", 2)
			return
	var P := func(k: String) -> Vector3: return sk.get_bone_global_rest(mp[k]).origin
	var hips: Vector3 = P.call("hips")
	var up: Vector3 = (P.call("neck") - hips).normalized()
	var left: Vector3 = P.call("upper_arm_l") - P.call("upper_arm_r")
	var width := left.length()
	left = (left - up * left.dot(up)).normalized()
	var fwd := left.cross(up).normalized()
	var torso: float = (P.call("neck") - hips).dot(up)
	var zc: float = (P.call("chest") - hips).dot(fwd)
	var s := torso / 0.55
	var keys := []
	for k in Poses.PARTS:
		if mp.has(k):
			keys.append(k)
	var bkeys := CrossFit._bone_keys(sk, mp, keys)
	var limb := {"lower_arm_l": 0.75, "lower_arm_r": 0.75, "lower_leg_l": 0.7, "lower_leg_r": 0.7, "upper_leg_l": 0.5, "upper_leg_r": 0.5,
		"upper_arm_l": 0.25, "upper_arm_r": 0.25, "hand_l": 0.3, "hand_r": 0.3, "foot_l": 0.2, "foot_r": 0.2, "head": 0.0, "neck": 0.15}
	var src := g.mesh as ArrayMesh
	var out := ArrayMesh.new()
	for bi in src.get_blend_shape_count():
		out.add_blend_shape(src.get_blend_shape_name(bi))
	out.blend_shape_mode = src.blend_shape_mode
	for si in src.get_surface_count():
		var r := CrossFit.rest_surface(g, sk, si)
		var a: Array = r.arrays
		var pv: PackedVector3Array = r.p
		var per: int = r.per
		var old = a[Mesh.ARRAY_COLOR]
		var cols := PackedColorArray()
		cols.resize(pv.size())
		for k in pv.size():
			var d: Vector3 = pv[k] - hips
			var t := d.dot(up) / torso
			var x := absf(d.dot(left))
			var front := smoothstep(zc + 0.02 * s, zc + 0.08 * s, d.dot(fwd))
			# torso: chest, the belly line and the groin
			var chest := front * smoothstep(0.5, 0.65, t) * (1.0 - smoothstep(0.9, 1.0, t)) * (1.0 - smoothstep(0.3 * width, 0.42 * width, x))
			var trail := front * smoothstep(0.05, 0.2, t) * (1.0 - smoothstep(0.55, 0.7, t)) * (1.0 - smoothstep(0.03 * s, 0.07 * s, x))
			var groin := front * (1.0 - smoothstep(0.0, 0.12, absf(t))) * (1.0 - smoothstep(0.06 * s, 0.12 * s, x))
			var torso_w := maxf(chest, maxf(trail, groin))
			# limbs by the bone they ride on
			var lw := 0.0
			var ws := 0.0
			var torso_share := 0.0
			for j in per:
				var w: float = r.w[k * per + j]
				var b: int = r.b[k * per + j]
				if w <= 0.0 or b < 0:
					continue
				var key: String = bkeys[b]
				ws += w
				if limb.has(key):
					lw += w * float(limb[key])
				else:
					torso_share += w
			if ws > 0.0:
				lw /= ws
				torso_share /= ws
			var v := clampf(lw + torso_share * torso_w, 0.0, 1.0)
			# where a lion's mane carries on from the head: the neck, the top of the shoulders, the
			# upper chest and the upper back (fading out downward and toward the arms)
			var neck_share := 0.0
			for j in per:
				var w2: float = r.w[k * per + j]
				var b2: int = r.b[k * per + j]
				if w2 > 0.0 and b2 >= 0 and String(bkeys[b2]) in ["neck", "head"]:
					neck_share += w2
			if ws > 0.0:
				neck_share /= ws
			var collar := smoothstep(0.6, 0.85, t) * (1.0 - smoothstep(0.4 * width, 0.62 * width, x)) * torso_share
			var mane_z := clampf(maxf(neck_share, collar), 0.0, 1.0)
			var c := Color(1, 1, 1, 1)
			if old != null and k < (old as PackedColorArray).size():
				c = (old as PackedColorArray)[k]
			cols[k] = Color(c.r, mane_z, v, 1.0)
		a[Mesh.ARRAY_COLOR] = cols
		out.add_surface_from_arrays(src.surface_get_primitive_type(si), a, src.surface_get_blend_shape_arrays(si), {},
			(src.surface_get_format(si) | Mesh.ARRAY_FORMAT_COLOR) & ~Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		out.surface_set_material(si, src.surface_get_material(si))
		out.surface_set_name(si, src.surface_get_name(si))
	out.resource_name = src.resource_name
	g.mesh = out
	g.set_meta("fur_regions", 2)


## Give a body mesh a vertex colour saying where fur grows: none on the hands and fingers (bones named
## hand / wrist / finger / thumb), fading in up the forearm. Done once per mesh.
func _fur_mask_hands(g: MeshInstance3D) -> void:
	if g.has_meta("fur_vmask") or g.skin == null or not (g.mesh is ArrayMesh):
		return
	var sk := g.get_node_or_null(g.skeleton) as Skeleton3D
	if sk == null:
		return
	var handish := {}
	for i in g.skin.get_bind_count():
		var nm := String(g.skin.get_bind_name(i))
		if nm == "":
			var b := g.skin.get_bind_bone(i)
			nm = sk.get_bone_name(b) if b >= 0 and b < sk.get_bone_count() else ""
		var l := nm.to_lower()
		if l.contains("finger") or l.contains("thumb") or l.contains("wrist") or l.contains("hand") or l.contains("palm"):
			handish[i] = true
	if handish.is_empty():
		g.set_meta("fur_vmask", true)
		return
	var src := g.mesh as ArrayMesh
	var out := ArrayMesh.new()
	for bi in src.get_blend_shape_count():
		out.add_blend_shape(src.get_blend_shape_name(bi))
	out.blend_shape_mode = src.blend_shape_mode
	for si in src.get_surface_count():
		var a := src.surface_get_arrays(si)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var bones = a[Mesh.ARRAY_BONES]
		var wts = a[Mesh.ARRAY_WEIGHTS]
		var cols := PackedColorArray()
		cols.resize(v.size())
		var per := 0 if bones == null else (bones as Array).size() / maxi(v.size(), 1)
		for k in v.size():
			var hw := 0.0
			for j in per:
				if handish.has(int(bones[k * per + j])):
					hw += float(wts[k * per + j])
			var f := 1.0 - clampf(hw * 1.6, 0.0, 1.0)
			cols[k] = Color(f, f, f, 1.0)
		a[Mesh.ARRAY_COLOR] = cols
		out.add_surface_from_arrays(src.surface_get_primitive_type(si), a, src.surface_get_blend_shape_arrays(si), {},
			(src.surface_get_format(si) | Mesh.ARRAY_FORMAT_COLOR) & ~Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		out.surface_set_material(si, src.surface_get_material(si))
		out.surface_set_name(si, src.surface_get_name(si))
	out.resource_name = src.resource_name
	g.mesh = out
	g.set_meta("fur_vmask", true)


func _bg3_beast_fur(m: Dictionary) -> void:
	var beast: Dictionary = m.get("beast", {})
	var on_head := String((m.get("build", {}) as Dictionary).get("BeastHead", "")) != ""
	var on := on_head and bool(beast.get("fur", true))
	var flen := 0.003 + 0.06 * pow(float(beast.get("len", 0.5)), 2.0)   # 0.5 = 1.8 cm, 1.0 = 6.3 cm
	var mane := 0.12 * float(beast.get("mane", 0.5))
	var groom := int(beast.get("groom", 0))
	var item := _beast_head_item(m)
	var aco_on := not item.is_empty() and _is_aco_head(String(item.get("path", ""))) and not bool(beast.get("aco_cards", true))
	var mane_x := 0.06 * float(beast.get("hair_len", 1.0)) if aco_on else 0.0   # AC fur mane: 6 cm, up to 15 cm
	# colours: the fur colour defaults to the lion head's own skin colour, so head and body match
	var head_avg := Color(0.6, 0.45, 0.3)
	if not item.is_empty():
		head_avg = _beast_head_avg(item)
	var col: Color = Color.html(String(beast["col"])) if beast.has("col") else head_avg
	var mane_col: Color = Color.html(String(beast["mane_col"])) if beast.has("mane_col") else col.darkened(0.25)
	var head_k := Color(clampf(col.r / maxf(head_avg.r, 0.02), 0.0, 3.0), clampf(col.g / maxf(head_avg.g, 0.02), 0.0, 3.0),
		clampf(col.b / maxf(head_avg.b, 0.02), 0.0, 3.0))
	# BG3 body and hands: skin tinted to the fur colour, with even fur on top (their UVs don't match the
	# DD2 groom maps)
	for mi in (m.node as Node).find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D
		if g.mesh == null or g.is_queued_for_deletion():
			continue
		var slot := String(g.get_meta("bg3_slot", ""))
		if not ((slot == "" or slot == "Hands") and not g.has_meta("worn_from")):
			continue
		for si in g.mesh.get_surface_count():
			var sm := g.get_surface_override_material(si)
			if sm == null:
				var base := g.mesh.surface_get_material(si)
				if base == null:
					continue
				sm = base.duplicate()
				g.set_surface_override_material(si, sm)
			if sm is ShaderMaterial and sm.has_meta("bg3") and not bool(sm.get_meta("bg3_skin", true)):
				continue   # eyes, teeth and the like
			if on_head and sm is ShaderMaterial and sm.has_meta("bg3"):
				sm.set_meta("bg3_tint", col)
				(sm as ShaderMaterial).set_shader_parameter("tint", col)
			if on:
				_fur_mask_hands(g)
				_fur_body_regions(g)
			sm.next_pass = _fur_chain(col, null, flen, 0.0, null, true, float(beast.get("gravity", 0.8)), mane_col if aco_on else Color(0, 0, 0, 0), float(beast.get("pattern", 0.0)), mane_x * 0.8) if on else null
	if item.is_empty():
		_bump_live()
		return
	# the lion head (skin texture shifted to the fur colour, long mane fur from the game's groom map),
	# its mane and beard (strand cut-outs: take the mane colour)
	var sex := "f" if String(item.get("path", "")).get_file().contains("_f") else "m"
	var aco_head := _is_aco_head(String(item.get("path", "")))
	for mi in (item.node as Node).find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D
		if g.mesh == null and not g.has_meta("cards_mesh"):
			continue
		var is_mane := false
		var p: Node = g
		while p != null and p != item.node:
			if p.has_meta("beast_part"):
				is_mane = true
				break
			p = p.get_parent()
		if aco_head and is_mane:
			# the game's flat mane cards look blocky here: taken off (not just hidden, so nothing can
			# show them again) unless asked for; the fur mane grows from the head instead
			if bool(beast.get("aco_cards", true)):
				if g.mesh == null:
					g.mesh = g.get_meta("cards_mesh", null)
			elif g.mesh != null:
				g.set_meta("cards_mesh", g.mesh)
				g.mesh = null
			if g.mesh == null:
				continue
		if g.mesh == null:
			continue
		if aco_head and not is_mane and not g.has_meta("fur_vmask"):
			_aco_mane_mask(item, g)
		for si in g.mesh.get_surface_count():
			var base := g.mesh.surface_get_material(si)
			if not (base is BaseMaterial3D):
				continue
			var kind := _dd2_mat_kind(String(base.resource_name))
			if aco_head and is_mane:
				# the game's mane: lock cards from the lion texture, cut by the mane opacity map (2nd UV)
				var bm := base as BaseMaterial3D
				var mm := g.get_surface_override_material(si) as ShaderMaterial
				if mm == null:
					mm = ShaderMaterial.new()
					mm.shader = ACO_MANE_SHADER
					mm.set_shader_parameter("albedo_tex", bm.albedo_texture)
					mm.set_shader_parameter("opacity_tex", bm.ao_texture)
					g.set_surface_override_material(si, mm)
				mm.set_shader_parameter("tint", Color.WHITE if not beast.has("mane_col") else Color(clampf(mane_col.r / maxf(head_avg.r, 0.02), 0.0, 3.0),
					clampf(mane_col.g / maxf(head_avg.g, 0.02), 0.0, 3.0), clampf(mane_col.b / maxf(head_avg.b, 0.02), 0.0, 3.0)))
				continue
			var sm := g.get_surface_override_material(si) as BaseMaterial3D
			if sm == null:
				sm = (base as BaseMaterial3D).duplicate()
				sm.resource_name = base.resource_name
				g.set_surface_override_material(si, sm)
			if is_mane or kind == "hair":
				sm.albedo_color = mane_col
				continue
			if kind == "eye":
				continue
			sm.albedo_color = head_k if sm.albedo_texture else col
			if not String(base.resource_name).to_lower().begins_with("head"):
				continue
			if aco_head:   # the lion's own fur mane (vertex colours: where it grows / where it's mane)
				sm.next_pass = _fur_chain(head_k, sm.albedo_texture, flen, mane * 0.3, null, true, float(beast.get("gravity", 0.8)), mane_col, 0.0, mane_x) if on else null
				continue
			var lt := _dd2_fur_tex(DD2_GAME, groom, "head", sex)
			sm.next_pass = _fur_chain(head_k, sm.albedo_texture, flen, mane, lt, false, float(beast.get("gravity", 0.8))) if on else null
	_bump_live()


## AC lion head: vertex colours for the shell fur. Red = how long the fur grows (short on the face,
## full behind the brows and around the jaw), green = mane (takes the mane colour). Done once.
func _aco_mane_mask(item: Dictionary, g: MeshInstance3D) -> void:
	if g.has_meta("fur_vmask") or not (g.mesh is ArrayMesh) or not item.has("beast_face"):
		return
	var face: Dictionary = item.beast_face
	var hsk := face.skel as Skeleton3D
	var fr: Basis = face.frame
	var up := fr.y
	var fwd := fr.z
	var at := func(nm: String) -> Vector3:
		var b := hsk.find_bone(nm)
		return hsk.get_bone_global_rest(b).origin if b >= 0 else Vector3.ZERO
	var h0: Vector3 = at.call("Head")
	var ear: float = (at.call("Ear_L") as Vector3).distance_to(at.call("Ear_R"))
	var fb: float = ((at.call("Brow_L") + at.call("Brow_R")) * 0.5 - h0).dot(fwd)
	var fc: float = ((at.call("Lip_Corner_L") + at.call("Lip_Corner_R")) * 0.5 - h0).dot(fwd)
	var ears := [at.call("Ear_L"), at.call("Ear_R")]
	var src := g.mesh as ArrayMesh
	var out := ArrayMesh.new()
	for si in src.get_surface_count():
		var r := CrossFit.rest_surface(g, hsk, si)
		var a: Array = r.arrays
		var pv: PackedVector3Array = r.p
		var cols := PackedColorArray()
		cols.resize(pv.size())
		for k in pv.size():
			var d: Vector3 = pv[k] - h0
			var f := d.dot(fwd)
			var crown := smoothstep(fb + 0.02 * ear, fb - 0.15 * ear, f)     # behind the brows
			var ruff := smoothstep(fc + 0.05 * ear, fc - 0.25 * ear, f) * smoothstep(0.0, -0.2 * ear, d.dot(up) - ((at.call("Lip_Corner_L") as Vector3) - h0).dot(up))
			var mane := maxf(crown, ruff)
			for e in ears:
				mane *= lerpf(0.35, 1.0, smoothstep(0.08 * ear, 0.2 * ear, pv[k].distance_to(e)))
			cols[k] = Color(maxf(0.3, mane), mane, 0.0, 1.0)
		a[Mesh.ARRAY_COLOR] = cols
		out.add_surface_from_arrays(src.surface_get_primitive_type(si), a, [], {},
			(src.surface_get_format(si) | Mesh.ARRAY_FORMAT_COLOR) & ~Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		out.surface_set_material(si, src.surface_get_material(si))
		out.surface_set_name(si, src.surface_get_name(si))
	out.resource_name = src.resource_name
	g.mesh = out
	g.set_meta("fur_vmask", true)


## Average colour of the lion head's skin texture (measured once, small copy), to colour the body to match.
func _beast_head_avg(item: Dictionary) -> Color:
	if item.has("head_avg"):
		return item.head_avg
	var avg := Color(0.6, 0.45, 0.3)
	for mi in (item.node as Node).find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D
		if g.mesh == null:
			continue
		for si in g.mesh.get_surface_count():
			var base := g.mesh.surface_get_material(si) as BaseMaterial3D
			if base == null or base.albedo_texture == null or not String(base.resource_name).to_lower().begins_with("head"):
				continue
			var img := base.albedo_texture.get_image()
			if img == null:
				continue
			img = img.duplicate()
			if img.is_compressed():
				img.decompress()
			img.resize(16, 16, Image.INTERPOLATE_BILINEAR)
			var acc := Vector3.ZERO
			var n := 0
			for y in 16:
				for x in 16:
					var c := img.get_pixel(x, y)
					if c.a > 0.5 and c.get_luminance() > 0.04:
						acc += Vector3(c.r, c.g, c.b)
						n += 1
			if n > 0:
				acc /= float(n)
				avg = Color(acc.x, acc.y, acc.z)
				item["head_avg"] = avg
				return avg
	item["head_avg"] = avg
	return avg


var builder_beast := false


func _new_beastren(kit: String, game: String) -> void:
	var heads := _beast_heads()
	if heads.is_empty():
		_status("No Beastren lion heads in your library (Dragon's Dogma 2 or Assassin's Creed Origins).")
		return
	var sx := "_f" if Builder.sex_of(kit).begins_with("F") else "_m"
	var pick := ""
	for h in heads:   # head 820 is the classic lion; otherwise any head of the body's sex
		if String(h).get_file().contains("820" + sx):
			pick = String(h)
	if pick == "":
		for h in heads:
			if String(h).get_file().contains(sx):
				pick = String(h)
				break
	if pick == "":
		pick = String(heads[0])
	var build := _default_build(kit, game)
	build["BeastHead"] = pick
	for slot in ["Hair", "Beard", "Eyebrows"]:
		build.erase(slot)   # hidden under the lion head anyway: skip loading them
	var i := _new_character(kit, build, "Beastren", game)
	if i >= 0:
		models[i]["beast"] = {}
		_bg3_beast_fur(models[i])
		fine_open["cc_Beastren"] = true
		_build_quick_tab()


func _bg3_beast_ui(box: Control, m: Dictionary) -> void:
	if not m.has("beast"):
		m["beast"] = {}
	var beast: Dictionary = m.beast
	var heads := _beast_heads()
	var cur := String((m.build as Dictionary).get("BeastHead", ""))
	var items := ["Off (BG3 head)"]
	for h in heads:
		if _is_aco_head(String(h)):
			items.append(String(h).get_file().get_basename().replace("AC Origins Lion Head", "AC Origins lion head"))
		else:
			items.append("Lion head " + String(h).get_file().get_basename().replace("head_", "").replace("_m", " (male)").replace("_f", " (female)"))
	UIKit.option(box, "Head", items, heads.find(cur) + 1, func(i: int) -> void:
		_set_piece(m, "BeastHead", "" if i == 0 else String(heads[i - 1])))
	if cur == "":
		UIKit.note(box, "Swaps the BG3 head for a Dragon's Dogma 2 Beastren lion head with mane and beard (or a real lion head from Assassin's Creed Origins), and puts fur on the body. All BG3 clothes and armour still fit. Male (strong) or Female (strong) bodies suit it best.")
		return
	var aco := _is_aco_head(cur)
	if aco:
		UIKit.note(box, "Assassin's Creed Origins lion: the mane is part of the head (pick the full, short or no-mane head). Its face follows the Expression and Jaw settings (snarls wrinkle the nose and lay the ears back), and it blinks and flicks its ears on its own.")
	for spec in ([] if aco else [["hair", "Hair / mane", "hair", "hair_"], ["beard", "Beard", "beard", "beard_"]]):
		var files := _dd2_kit_files(spec[2], spec[3])
		if files.is_empty():
			continue
		var now := _beast_piece(m, spec[0])
		var labels := ["None"]
		for f in files:
			labels.append("%s %s" % [String(spec[1]).get_slice(" ", 0), String(f).get_file().get_basename().get_slice("_", 1)])
		UIKit.option(box, spec[1], labels, files.find(now) + 1, func(i: int) -> void:
			beast[spec[0]] = "" if i == 0 else String(files[i - 1])
			_set_piece(m, "BeastHead", cur))
	if aco:
		UIKit.check(box, "Game mane (off = a grown fur mane instead)", bool(beast.get("aco_cards", true)), func(v: bool) -> void:
			beast["aco_cards"] = v
			_bg3_beast_refresh(m))
	for hs in [["head_fwd", "Head forward / back (cm)", -8.0, 8.0], ["head_up", "Head up / down (cm)", -8.0, 8.0], ["head_side", "Head sideways (cm)", -4.0, 4.0], ["head_pitch", "Head nod (degrees)", -25.0, 25.0]]:
		UIKit.slider(box, hs[1], hs[2], hs[3], 0.5, float(beast.get(hs[0], 0.0)), func(v: float) -> void:
			beast[hs[0]] = v
			_set_piece(m, "BeastHead", cur))
	UIKit.slider(box, "Head size", 0.8, 1.25, 0.01, float(beast.get("head_scale", 1.0)), func(v: float) -> void:
		beast["head_scale"] = v
		_set_piece(m, "BeastHead", cur))
	UIKit.check(box, "Fur on", bool(beast.get("fur", true)), func(v: bool) -> void:
		beast["fur"] = v
		_bg3_beast_fur(m))
	if not aco:
		UIKit.option(box, "Fur pattern", ["Groom 1", "Groom 2", "Groom 3"], int(beast.get("groom", 0)), func(i: int) -> void:
			beast["groom"] = i
			_bg3_beast_fur(m))
	UIKit.slider(box, "Fur length", 0.0, 1.0, 0.05, float(beast.get("len", 0.5)), func(v: float) -> void:
		beast["len"] = v
		_bg3_beast_fur(m))
	UIKit.slider(box, "Face fur length", 0.0, 1.0, 0.05, float(beast.get("mane", 0.5)), func(v: float) -> void:
		beast["mane"] = v
		_bg3_beast_fur(m))
	UIKit.slider(box, "Natural hair pattern (thicker on chest, belly, forearms, legs)", 0.0, 1.0, 0.05, float(beast.get("pattern", 0.0)), func(v: float) -> void:
		beast["pattern"] = v
		_bg3_beast_fur(m))
	UIKit.slider(box, "Fur lies down (gravity)", 0.0, 1.0, 0.05, float(beast.get("gravity", 0.8)), func(v: float) -> void:
		beast["gravity"] = v
		_bg3_beast_fur(m))
	UIKit.slider(box, "Hair / mane length", 1.0, 2.5, 0.05, float(beast.get("hair_len", 1.0)), func(v: float) -> void:
		beast["hair_len"] = v
		_beast_part_lengths(m)
		if aco:
			_bg3_beast_fur(m))
	if not aco:
		UIKit.slider(box, "Beard length", 1.0, 3.0, 0.05, float(beast.get("beard_len", 1.0)), func(v: float) -> void:
			beast["beard_len"] = v
			_beast_part_lengths(m))
	var swatches := [["Tawny", Color(0.78, 0.6, 0.4)], ["Golden", Color(0.85, 0.66, 0.35)], ["Russet", Color(0.6, 0.36, 0.2)],
		["Brown", Color(0.42, 0.29, 0.18)], ["Dark", Color(0.2, 0.15, 0.11)], ["Grey", Color(0.55, 0.53, 0.5)], ["White", Color(0.9, 0.88, 0.84)]]
	for spec in [["col", "Fur colour (head & body)", "Match the head"], ["mane_col", "Mane & beard colour", "Fur, darker"]]:
		UIKit.note(box, spec[1])
		var r := UIKit.row(box)
		UIKit.button(r, spec[2], func() -> void:
			beast.erase(spec[0])
			_bg3_beast_fur(m))
		var r2 := UIKit.row(box)
		for c in swatches:
			var b := UIKit.button(r2, c[0], func() -> void:
				beast[spec[0]] = (c[1] as Color).to_html()
				_bg3_beast_fur(m))
			b.tooltip_text = spec[1]
		var cur_col = beast.get(spec[0])
		_swatch_picker(r2, String(spec[1]) + ": pick any colour", Color.html(String(cur_col)) if cur_col is String and Color.html_is_valid(String(cur_col)) else Color(0.6, 0.45, 0.3), func(c: Color) -> void:
			beast[spec[0]] = c.to_html()
			_bg3_beast_fur(m))


## Dune: load one piece ("<file>" or "<file>::<slot>" for one part of an outfit file), keep only
## that part's surfaces, and have it follow the body bone for bone. Outfit pieces carry extra cloth
## bones the body doesn't have, so they keep their own skeleton (synced on the shared bones) instead
## of being re-skinned onto the body. Returns the piece's model index (or -1 when it was merged).
func _dune_add_piece(path: String, m: Dictionary) -> int:
	var file := path
	var part := ""
	if path.contains("::"):
		file = path.get_slice("::", 0)
		part = path.get_slice("::", 1)
	var before := models.size()
	_load_model_file(file)
	if models.size() == before:
		return -1
	var item: Dictionary = models[-1]
	item["prop"] = true
	_dune_keep_part(item, part)
	if _bone_sync_attach(item, m, false):
		sel_model = models.find(m)
		return models.find(item)
	if _wear(item, m) > 0:
		(item.node as Node).queue_free()
		models.remove_at(models.find(item))
		sel_model = models.find(m)
		return -1
	return models.find(item)


## Keep only the surfaces of an outfit part (part = "" keeps every real part); drops the cloth-sim
## proxies and the copy of the body some outfits carry.
var _inv_mat: StandardMaterial3D


func _invisible_mat() -> StandardMaterial3D:
	if _inv_mat == null:
		_inv_mat = StandardMaterial3D.new()
		_inv_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		_inv_mat.albedo_color = Color(1, 1, 1, 0)
		_inv_mat.resource_name = "studio_hidden"
	return _inv_mat


func _dune_keep_part(item: Dictionary, part: String) -> void:
	for mi in (item.node as Node).find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D
		var src := g.mesh as ArrayMesh
		if src == null:
			continue
		var keep := []
		for si in src.get_surface_count():
			var mat := src.surface_get_material(si)
			var mn := String(mat.resource_name) if mat else ""
			if mn == "":
				mn = src.surface_get_name(si)
			var sl := Builder.dune_part_slot(mn) if (part != "" or mn.begins_with("ML_") or mn.contains("Clothing")) else ("" if (mn.contains("SimProxy") or mn.contains("Invisible")) else "keep")
			if (part == "" and sl != "") or (part != "" and sl == part):
				keep.append(si)
		if keep.size() == src.get_surface_count():
			continue
		if keep.is_empty():
			g.get_parent().remove_child(g)
			g.queue_free()
			continue
		if src.get_blend_shape_count() > 0:
			# a mesh with face shape keys (head wraps that follow the mouth) can't be rebuilt without
			# losing them: hide the other parts' surfaces instead
			var hid := []
			for si in src.get_surface_count():
				if not keep.has(si):
					g.set_surface_override_material(si, _invisible_mat())
					hid.append(si)
			g.set_meta("hidden_surfaces", hid)
			continue
		var out := ArrayMesh.new()
		for bi in src.get_blend_shape_count():
			out.add_blend_shape(src.get_blend_shape_name(bi))
		out.blend_shape_mode = src.blend_shape_mode
		for si in keep:
			var n := out.get_surface_count()
			out.add_surface_from_arrays(src.surface_get_primitive_type(si), src.surface_get_arrays(si), src.surface_get_blend_shape_arrays(si), {}, src.surface_get_format(si))
			out.surface_set_material(n, src.surface_get_material(si))
			out.surface_set_name(n, src.surface_get_name(si))
		out.resource_name = src.resource_name
		g.mesh = out


const DUNE_EYE_COLOURS := [["Brown", Color(0.36, 0.22, 0.12)], ["Hazel", Color(0.5, 0.38, 0.18)], ["Green", Color(0.3, 0.5, 0.25)],
	["Grey", Color(0.55, 0.58, 0.62)], ["Blue", Color(0.25, 0.45, 0.8)], ["Ice blue", Color(0.55, 0.75, 0.95)]]
const DUNE_SPICE_IRIS := Color(0.12, 0.35, 1.0)
const DUNE_SPICE_SCLERA := Color(0.42, 0.58, 1.0)
var _dune_eye_shader: Shader


## Eye colour: the iris (and for the spice "blue within blue", the whites too) recoloured from the eye's
## own texture, keeping the pupil, iris detail and limbus ring.
func _dune_eye(g: MeshInstance3D, si: int, base_mat: Material, look: Dictionary) -> void:
	var want_iris = look.get("eye")
	var spice := bool(look.get("spice", false))
	if not (want_iris is Color) and not spice:
		if g.get_surface_override_material(si) is ShaderMaterial:
			g.set_surface_override_material(si, null)
		return
	if _dune_eye_shader == null:
		_dune_eye_shader = Shader.new()
		_dune_eye_shader.code = """shader_type spatial;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 iris : source_color = vec4(1.0);
uniform float use_iris = 0.0;
uniform vec4 sclera : source_color = vec4(1.0);
uniform float glow = 0.0;
uniform float iris_r = 0.13;
void fragment() {
	vec2 uv = vec2(fract(UV.x), UV.y);
	vec4 c = texture(tex, UV);
	float r = length(uv - vec2(0.5));
	float m = 1.0 - smoothstep(iris_r - 0.012, iris_r + 0.004, r);
	float lum = dot(c.rgb, vec3(0.3, 0.59, 0.11));
	vec3 ir = mix(c.rgb, iris.rgb * clamp(lum * 2.4, 0.0, 1.6), use_iris);
	vec3 col = mix(c.rgb * sclera.rgb, ir, m);
	ALBEDO = col;
	ROUGHNESS = 0.12;
	SPECULAR = 0.6;
	EMISSION = iris.rgb * glow * m * clamp(lum * 3.0, 0.0, 1.0);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = _dune_eye_shader
	sm.set_meta("dune_eye_of", base_mat.resource_name)
	if base_mat is BaseMaterial3D:
		sm.set_shader_parameter("tex", (base_mat as BaseMaterial3D).albedo_texture)
	var ic: Color = DUNE_SPICE_IRIS if spice else (want_iris as Color)
	sm.set_shader_parameter("iris", ic)
	sm.set_shader_parameter("use_iris", 1.0)
	sm.set_shader_parameter("sclera", DUNE_SPICE_SCLERA if spice else Color(1, 1, 1))
	sm.set_shader_parameter("glow", 0.35 if spice else 0.0)
	g.set_surface_override_material(si, sm)


const DUNE_SKIN_TONES := [["Pale", Color(1.0, 0.86, 0.8)], ["Fair", Color(0.97, 0.78, 0.68)], ["Light", Color(0.9, 0.7, 0.58)],
	["Olive", Color(0.8, 0.66, 0.5)], ["Tan", Color(0.74, 0.55, 0.42)], ["Bronze", Color(0.6, 0.42, 0.3)],
	["Brown", Color(0.46, 0.32, 0.23)], ["Deep", Color(0.33, 0.22, 0.16)], ["Ebony", Color(0.24, 0.16, 0.12)]]


static func _dune_mat_kind(mn: String) -> String:
	var l := mn.to_lower()
	if (l.contains("eye_cc") or l.contains("eyerefractive") or l.ends_with("_eye")) and not l.contains("occlusion") and not l.contains("lash"):
		return "eye"
	if l.contains("eye") or l.contains("teeth") or l.contains("tongue") or l.contains("clothing"):
		return ""
	if l.contains("hair") or l.contains("beard") or l.contains("eyelash") or l.contains("brow") or l.contains("facialhair"):
		return "hair"
	if l.contains("_skin") or l.contains("head_cc") or l.contains("body_cc") or l.contains("char_body") or l.contains("char_head") or l.contains("head_neut"):
		return "skin"
	return ""


## Skin tone / hair colour: set on the skin and hair materials (their textures hold the detail, the
## material colour the tone - see dune_layers.py), remembering the game's own colour for "Original".
func _dune_apply_look(m: Dictionary) -> void:
	if _is_dd2_game(String(m.get("game", ""))):
		_dd2_apply_look(m)
		return
	var look: Dictionary = m.get("dune_look", {})
	for mi in (m.node as Node).find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D
		if g.mesh == null or g.is_queued_for_deletion():
			continue
		for si in g.mesh.get_surface_count():
			var base_mat := g.mesh.surface_get_material(si)
			var sm := g.get_surface_override_material(si)
			var mat := sm if sm != null else base_mat
			if not (mat is BaseMaterial3D) and not (mat is ShaderMaterial and mat.has_meta("dune_eye_of")):
				continue
			var kind := _dune_mat_kind(String(mat.resource_name if not mat.has_meta("dune_eye_of") else mat.get_meta("dune_eye_of")))
			if kind == "":
				continue
			if kind == "eye":
				_dune_eye(g, si, base_mat, look)
				continue
			if sm == null:
				sm = (base_mat as BaseMaterial3D).duplicate()
				sm.resource_name = base_mat.resource_name
				sm.set_meta("dune_orig", (base_mat as BaseMaterial3D).albedo_color)
				g.set_surface_override_material(si, sm)
			if not sm.has_meta("dune_orig"):
				sm.set_meta("dune_orig", (sm as BaseMaterial3D).albedo_color)
			var orig: Color = sm.get_meta("dune_orig")
			var c = look.get(kind)
			(sm as BaseMaterial3D).albedo_color = (c as Color) if c is Color else orig
	_bump_live()


## A "pick any colour" button for the end of a row of colour swatches (updates live while dragging).
func _swatch_picker(grid: Control, tip: String, start: Color, cb: Callable) -> void:
	var cp := ColorPickerButton.new()
	cp.custom_minimum_size = Vector2(26, 24)
	cp.text = "+"
	cp.tooltip_text = tip
	cp.edit_alpha = false
	cp.color = start
	cp.color_changed.connect(func(c: Color) -> void: cb.call(c))
	grid.add_child(cp)


func _dune_look_section(box: Control, m: Dictionary) -> void:
	for row in [["Skin", "skin", DUNE_SKIN_TONES], ["Hair", "hair", BG3_HAIR_COLOURS], ["Eyes", "eye", DUNE_EYE_COLOURS]]:
		UIKit.note(box, String(row[0]))
		var g := _grid(box, 10)
		var kind: String = row[1]
		var swatches: Array = [["Original", Color(1, 1, 1)]]
		swatches.append_array(row[2])
		for st in swatches:
			var b := Button.new()
			b.custom_minimum_size = Vector2(26, 22)
			b.tooltip_text = String(st[0])
			var sb := StyleBoxFlat.new()
			sb.bg_color = st[1]
			sb.set_corner_radius_all(4)
			if st[0] == "Original":
				sb.border_color = Color(0.5, 0.5, 0.5)
				sb.set_border_width_all(2)
			b.add_theme_stylebox_override("normal", sb)
			var col: Color = st[1]
			var orig := String(st[0]) == "Original"
			b.pressed.connect(func() -> void:
				var look: Dictionary = m.get("dune_look", {})
				if orig:
					look.erase(kind)
				else:
					look[kind] = col
				if kind == "eye":
					look.erase("spice")
				m["dune_look"] = look
				_dune_apply_look(m))
			g.add_child(b)
		var cur_look = (m.get("dune_look", {}) as Dictionary).get(kind)
		_swatch_picker(g, String(row[0]) + ": pick any colour", cur_look if cur_look is Color else Color(0.5, 0.5, 0.5), func(c: Color) -> void:
			var look: Dictionary = m.get("dune_look", {})
			look[kind] = c
			if kind == "eye":
				look.erase("spice")
			m["dune_look"] = look
			_dune_apply_look(m))
		if kind == "eye" and _is_dune_game(String(m.get("game", ""))):
			var spb := Button.new()
			spb.text = "Spice blue"
			spb.tooltip_text = "Eyes of Ibad: blue within blue, from a lifetime of spice"
			spb.pressed.connect(func() -> void:
				var look: Dictionary = m.get("dune_look", {})
				look["spice"] = true
				look.erase("eye")
				m["dune_look"] = look
				_dune_apply_look(m))
			g.add_child(spb)
		var cp := ColorPickerButton.new()
		cp.text = "Custom %s…" % String(row[0]).to_lower()
		cp.edit_alpha = false
		cp.color = (m.get("dune_look", {}) as Dictionary).get(kind, Color(1, 1, 1))
		cp.color_changed.connect(func(c: Color) -> void:
			var look: Dictionary = m.get("dune_look", {})
			look[kind] = c
			m["dune_look"] = look
			_dune_apply_look(m))
		box.add_child(cp)


const BG3_CLOTH_COLOURS := [
	["Original", Color(1, 1, 1)], ["Black", Color(0.16, 0.16, 0.17)], ["Charcoal", Color(0.33, 0.33, 0.35)],
	["Ivory", Color(1.0, 0.96, 0.86)], ["Sand", Color(0.86, 0.75, 0.56)], ["Brown", Color(0.55, 0.38, 0.24)],
	["Leather", Color(0.66, 0.45, 0.28)], ["Crimson", Color(0.7, 0.13, 0.14)], ["Wine", Color(0.45, 0.1, 0.18)],
	["Orange", Color(0.88, 0.48, 0.17)], ["Gold", Color(0.93, 0.75, 0.33)], ["Olive", Color(0.5, 0.53, 0.27)],
	["Forest", Color(0.2, 0.42, 0.25)], ["Teal", Color(0.17, 0.5, 0.52)], ["Sky", Color(0.47, 0.67, 0.88)],
	["Royal blue", Color(0.2, 0.3, 0.7)], ["Navy", Color(0.14, 0.18, 0.36)], ["Purple", Color(0.45, 0.27, 0.62)],
	["Plum", Color(0.42, 0.2, 0.36)], ["Pink", Color(0.9, 0.55, 0.65)], ["Steel", Color(0.65, 0.7, 0.76)],
]
var bg3_auto_busy := false
const BG3_TINT_SLOTS := ["Outfit", "Outfit2", "Outfit3", "Pants", "Skirt", "Footwear", "Gloves", "Bracers", "Shoulders", "Belt", "Underwear", "Neck", "Cape", "Headwear", "Accessories",
	"Arms", "Waist", "Facewear", "Back"]
var bg3_cloth_target := 0


## Colour the worn pieces like a dye: dyeable pieces recolour their cloth and leather through the
## dye mask (metal and trim stay); others are multiplied by the colour. "Original" = the game's colours.
func _bg3_cloth_colour_ui(box: Control, m: Dictionary, layout: Array = Builder.BG3_LAYOUT) -> void:
	var worn := []
	var labels := ["All equipment"]
	for section in layout:
		for row in section[1]:
			if String(row[1]) in BG3_TINT_SLOTS and m.build.has(row[1]) and not worn.has(row[1]):
				var cats := String(row[2])
				var piece := String(m.build[row[1]]).get_file().to_upper()
				var is_clt := piece.contains("_CLT_")
				if (cats == "CLT" and not is_clt) or (cats == "!CLT" and is_clt):
					continue
				worn.append(row[1])
				labels.append(row[0])
	if worn.is_empty():
		UIKit.note(box, "Put some armour or clothes on first.")
		return
	bg3_cloth_target = clampi(bg3_cloth_target, 0, labels.size() - 1)
	UIKit.option(box, "Colour", labels, bg3_cloth_target, func(i: int) -> void: bg3_cloth_target = i)
	var g := _grid(box, 7)
	for st in BG3_CLOTH_COLOURS:
		var b := Button.new()
		b.custom_minimum_size = Vector2(30, 24)
		b.tooltip_text = String(st[0])
		var sb := StyleBoxFlat.new()
		sb.bg_color = st[1]
		sb.set_corner_radius_all(4)
		if st[0] == "Original":
			sb.border_color = Color(0.5, 0.5, 0.5)
			sb.set_border_width_all(2)
		b.add_theme_stylebox_override("normal", sb)
		var col: Color = st[1]
		b.pressed.connect(func() -> void:
			var slots: Array = worn if bg3_cloth_target == 0 else [worn[bg3_cloth_target - 1]]
			var tints: Dictionary = m.get("cloth_tints", {})
			for sl in slots:
				if col == Color(1, 1, 1):
					tints.erase(sl)
				else:
					tints[sl] = col
			m["cloth_tints"] = tints
			_bg3_apply_cloth_tints(m))
		g.add_child(b)
	var cp := ColorPickerButton.new()
	cp.text = "Custom…"
	cp.edit_alpha = false
	cp.color_changed.connect(func(c: Color) -> void:
		var slots: Array = worn if bg3_cloth_target == 0 else [worn[bg3_cloth_target - 1]]
		var tints: Dictionary = m.get("cloth_tints", {})
		for sl in slots:
			tints[sl] = c
		m["cloth_tints"] = tints
		_bg3_apply_cloth_tints(m))
	box.add_child(cp)


func _bg3_apply_cloth_tints(m: Dictionary) -> void:
	var tints: Dictionary = m.get("cloth_tints", {})
	for mi in (m.node as Node).find_children("*", "MeshInstance3D", true, false):
		var node := mi as MeshInstance3D
		var slot := String(node.get_meta("bg3_slot", ""))
		if slot == "" or not (slot in BG3_TINT_SLOTS) or node.mesh == null:
			continue
		var c: Color = tints.get(slot, Color(1, 1, 1))
		for si in node.mesh.get_surface_count():
			var sm := node.get_surface_override_material(si)
			if sm == null:
				# a piece without BG3 materials (plain glTF material): colour a private copy of it
				var base_mat := node.mesh.surface_get_material(si)
				if base_mat is BaseMaterial3D:
					sm = (base_mat as BaseMaterial3D).duplicate()
					sm.set_meta("bg3_orig_albedo", (base_mat as BaseMaterial3D).albedo_color)
					node.set_surface_override_material(si, sm)
			if sm is BaseMaterial3D and sm.has_meta("bg3_orig_albedo"):
				(sm as BaseMaterial3D).albedo_color = (sm.get_meta("bg3_orig_albedo") as Color) * c
				continue
			if sm is ShaderMaterial and sm.has_meta("bg3_dye_def"):
				# dyeable piece: the colour goes through its dye mask, "Original" = the game's colours
				# (or the imported mod's own colours for a mod item)
				if (m.get("mod_dyes", {}) as Dictionary).has(slot):
					sm.set_meta("bg3_dye_def", m.mod_dyes[slot])
				var def: PackedVector3Array = sm.get_meta("bg3_dye_def")
				sm.set_shader_parameter("dye", def if c == Color(1, 1, 1) else _bg3_dye_with(def, c))
				continue
			if sm is ShaderMaterial and sm.has_meta("bg3") and not bool(sm.get_meta("bg3_skin", false)):
				if not sm.has_meta("bg3_orig_tint"):
					sm.set_meta("bg3_orig_tint", sm.get_shader_parameter("tint"))
				var o = sm.get_meta("bg3_orig_tint")
				var base: Color = o if o is Color else Color(1, 1, 1)
				sm.set_shader_parameter("tint", base * c)
	_apply_mesh_paint(m)
	_bump_live()


## Hair inside a hat: hide the hair that sits within the headwear's bounds (BG3 swaps in a tucked
## hairstyle or hides it; this keeps whatever hangs below the brim).
func _bg3_tuck_hair(m: Dictionary) -> void:
	var hats := []
	var hairs := []
	for mi in (m.node as Node).find_children("*", "MeshInstance3D", true, false):
		var node := mi as MeshInstance3D
		if node.mesh == null or node.is_queued_for_deletion():
			continue
		var slot := String(node.get_meta("bg3_slot", ""))
		if slot == "Headwear":
			hats.append(node)
		elif slot in ["Hair", "Beard"]:
			hairs.append(node)
	var box := AABB()
	var have := false
	for h in hats:
		var bb: AABB = (h as MeshInstance3D).mesh.get_aabb()
		box = bb if not have else box.merge(bb)
		have = true
	# Dune hides the hair under a hood / wrap / helmet that covers the top of the head
	var dune := _is_dune_game(String(m.get("game", "")))
	for hn in hairs:
		var node := hn as MeshInstance3D
		if dune and String(node.get_meta("bg3_slot", "")) == "Hair":
			var hb: AABB = node.mesh.get_aabb()
			node.visible = not (have and box.end.y >= hb.end.y - 0.03 and box.position.y <= hb.end.y - 0.05)
			continue
		var orig: Mesh = node.get_meta("bg3_full_mesh") if node.has_meta("bg3_full_mesh") else node.mesh
		if not have:
			if node.has_meta("bg3_full_mesh"):
				node.mesh = orig
			continue
		if not (orig is ArrayMesh):
			continue
		if orig.get_blend_shape_count() > 0:
			continue   # beards etc. with face shape keys: rebuilding would drop them
		# a little inside the hat's shell, and only down to its lowest edge
		var inner := box.grow(-0.006)
		var out := ArrayMesh.new()
		for bi in orig.get_blend_shape_count():
			out.add_blend_shape(orig.get_blend_shape_name(bi))
		out.blend_shape_mode = orig.blend_shape_mode
		var hidden := 0
		for si in orig.get_surface_count():
			var arr: Array = orig.surface_get_arrays(si)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			if idx.is_empty():
				out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, orig.surface_get_blend_shape_arrays(si), {}, orig.surface_get_format(si))
				out.surface_set_material(si, orig.surface_get_material(si))
				continue
			var keep := PackedInt32Array()
			for t in range(0, idx.size() - 2, 3):
				if inner.has_point(verts[idx[t]]) and inner.has_point(verts[idx[t + 1]]) and inner.has_point(verts[idx[t + 2]]):
					hidden += 1
					continue
				keep.append(idx[t])
				keep.append(idx[t + 1])
				keep.append(idx[t + 2])
			if keep.is_empty():
				keep = PackedInt32Array([0, 0, 0])
			arr[Mesh.ARRAY_INDEX] = keep
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, orig.surface_get_blend_shape_arrays(si), {}, orig.surface_get_format(si))
			out.surface_set_material(si, orig.surface_get_material(si))
			out.surface_set_name(si, orig.surface_get_name(si))
		if hidden == 0:
			node.mesh = orig
			continue
		if not node.has_meta("bg3_full_mesh"):
			node.set_meta("bg3_full_mesh", orig)
		out.resource_name = orig.resource_name
		node.mesh = out


## BG3 hides the naked body under clothes; without that, skin pokes through loose or tight clothing.
## Hide every body triangle whose corners all sit right under (or just above) a worn piece.
const BG3_COVER_SLOTS := ["Outfit", "Outfit2", "Outfit3", "Pants", "Skirt", "Footwear", "Gloves", "Bracers", "Shoulders", "Belt", "Underwear", "Neck", "Arms", "Waist"]
var bg3_hide_body_under_clothes := true


func _bg3_hide_covered_body(m: Dictionary) -> void:
	var bodies := []
	var cloth := []
	for mi in (m.node as Node).find_children("*", "MeshInstance3D", true, false):
		var node := mi as MeshInstance3D
		if node.mesh == null or _being_removed(node, m.node):
			continue   # a piece just taken off (its holder is queued for deletion) covers nothing
		if not node.is_inside_tree() or not node.is_visible_in_tree():
			continue   # deleted (kept for undo) or hidden pieces cover nothing
		var slot := String(node.get_meta("bg3_slot", ""))
		if (slot == "" or slot == "Hands") and not node.has_meta("worn_from"):
			bodies.append(node)
		elif slot in BG3_COVER_SLOTS:
			cloth.append(node)
	# cloth triangles in a coarse grid (cell = 3 cm); arrays are references, so appending in place is fine
	const CELL := 0.03
	var grid := {}
	var tri_pts := PackedVector3Array()
	if bg3_hide_body_under_clothes:
		for c in cloth:
			var cm: Mesh = c.mesh
			var hid: Array = (c as Node).get_meta("hidden_surfaces", [])
			for si in cm.get_surface_count():
				if hid.has(si):
					continue
				var ca: Array = cm.surface_get_arrays(si)
				var v: PackedVector3Array = ca[Mesh.ARRAY_VERTEX]
				var ci: PackedInt32Array = ca[Mesh.ARRAY_INDEX] if ca[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
				if ci.is_empty():
					continue
				for t in range(0, ci.size() - 2, 3):
					var a := v[ci[t]]
					var b2 := v[ci[t + 1]]
					var c2 := v[ci[t + 2]]
					var ti := tri_pts.size() / 3
					# kept in centimetres: Godot's segment/triangle test uses a fixed epsilon that
					# misses the millimetre-sized triangles of dense game meshes in metres
					tri_pts.append(a * 100.0)
					tri_pts.append(b2 * 100.0)
					tri_pts.append(c2 * 100.0)
					var lo := a.min(b2).min(c2)
					var hi := a.max(b2).max(c2)
					for x in range(floori(lo.x / CELL), floori(hi.x / CELL) + 1):
						for y in range(floori(lo.y / CELL), floori(hi.y / CELL) + 1):
							for z in range(floori(lo.z / CELL), floori(hi.z / CELL) + 1):
								var kk := Vector3i(x, y, z)
								var lst = grid.get(kk)
								if lst == null:
									lst = []
									grid[kk] = lst
								(lst as Array).append(ti)
	for b in bodies:
		var node := b as MeshInstance3D
		var orig: Mesh = node.get_meta("bg3_full_mesh") if node.has_meta("bg3_full_mesh") else node.mesh
		if grid.is_empty():
			if node.has_meta("bg3_full_mesh"):
				node.mesh = orig
			continue
		if not (orig is ArrayMesh) or orig.get_blend_shape_count() > 0:
			continue
		var out := ArrayMesh.new()
		for bi in orig.get_blend_shape_count():
			out.add_blend_shape(orig.get_blend_shape_name(bi))
		out.blend_shape_mode = orig.blend_shape_mode
		var hidden := 0
		for si in orig.get_surface_count():
			var arr: Array = orig.surface_get_arrays(si)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
			var covered := PackedByteArray()
			covered.resize(verts.size())
			for vi in verts.size():
				var p := verts[vi]
				var n := norms[vi] if vi < norms.size() else Vector3.ZERO
				if n.length_squared() < 0.5:
					covered[vi] = 0
					continue
				# covered = a worn surface crosses the skin's normal line, from 4 cm inside the skin
				# (armour that the body pokes through, e.g. at the chest) to 3 cm outside it.
				# Gaps between straps let the line through, so skin there stays.
				var s0 := p - n * 0.04
				var s1 := p + n * 0.03
				var lo := s0.min(s1)
				var hi := s0.max(s1)
				var hit := false
				var seen := {}
				for x in range(floori(lo.x / CELL), floori(hi.x / CELL) + 1):
					for y in range(floori(lo.y / CELL), floori(hi.y / CELL) + 1):
						for z in range(floori(lo.z / CELL), floori(hi.z / CELL) + 1):
							var lst = grid.get(Vector3i(x, y, z))
							if lst == null:
								continue
							for ti in (lst as Array):
								if seen.has(ti):
									continue
								seen[ti] = true
								var o: int = ti * 3
								if Geometry3D.segment_intersects_triangle(s0 * 100.0, s1 * 100.0, tri_pts[o], tri_pts[o + 1], tri_pts[o + 2]) != null:
									hit = true
									break
							if hit:
								break
						if hit:
							break
					if hit:
						break
				covered[vi] = 1 if hit else 0
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			if idx.is_empty():
				out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, orig.surface_get_format(si))
				continue
			var keep := PackedInt32Array()
			for t in range(0, idx.size() - 2, 3):
				if covered[idx[t]] == 1 and covered[idx[t + 1]] == 1 and covered[idx[t + 2]] == 1:
					hidden += 1
					continue
				keep.append(idx[t])
				keep.append(idx[t + 1])
				keep.append(idx[t + 2])
			if keep.is_empty():
				keep = PackedInt32Array([0, 0, 0])   # a surface needs at least one (degenerate) triangle
			arr[Mesh.ARRAY_INDEX] = keep
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, orig.surface_get_blend_shape_arrays(si), {}, orig.surface_get_format(si))
			out.surface_set_material(si, orig.surface_get_material(si))
			out.surface_set_name(si, orig.surface_get_name(si))
		if hidden == 0:
			node.mesh = orig
			continue
		if not node.has_meta("bg3_full_mesh"):
			node.set_meta("bg3_full_mesh", orig)
		out.resource_name = orig.resource_name
		node.mesh = out


func _set_piece(m: Dictionary, slot: String, path: String, rebuild := true) -> void:
	if m.get("bg3_built", false):
		_bg3_slot_set(m, slot, path, rebuild)
		return
	for n in m.piece_nodes.get(slot, []):
		if is_instance_valid(n):
			(n as Node).get_parent().remove_child(n)
			(n as Node).queue_free()
	m.piece_nodes.erase(slot)
	m.build.erase(slot)
	m.erase("radii")
	m.erase("face_info")
	_bump_live()
	if path != "":
		var nodes := _attach_piece(m, path)
		if not nodes.is_empty():
			m.piece_nodes[slot] = nodes
			m.build[slot] = path
			if view_state.clay:
				_set_clay_for(m, true)
	if m.get("solid", false) or not (m.get("tints", {}) as Dictionary).is_empty():
		_repaint(m)
	if rebuild:
		_build_quick_tab()


func _random_outfit(m: Dictionary) -> void:
	var sets := Builder.outfit_sets(_kits(m.game), m.kit)
	if sets.is_empty():
		return
	var names := sets.keys()
	_apply_outfit(m, sets[names[randi() % names.size()]])


func _apply_outfit(m: Dictionary, outfit: Dictionary) -> void:
	for slot in Builder.slot_names():
		if slot in ["Body", "Head", "Hands", "Hair", "Beard", "Horns", "Tail", "Genitals", "Piercings"]:
			continue
		_set_piece(m, slot, outfit.get(slot, ""), false)
	_build_quick_tab()


func _strip_outfit(m: Dictionary) -> void:
	for slot in m.build.keys():
		if not (slot in ["Body", "Head", "Hands", "Hair", "Beard", "Horns", "Tail"]):
			_set_piece(m, slot, "", false)
	_build_quick_tab()


# ---- saved characters ---------------------------------------------------

func _presets_dir() -> String:
	return _studio_data_dir().path_join("presets")


func _rel_lib(path: String) -> String:
	var lib := library_dir.replace("\\", "/").rstrip("/") + "/"
	var p := path.replace("\\", "/")
	if p.begins_with(lib):
		return p.substr(lib.length())
	for g in linked_games:   # a game kept on another drive (models/_linked_games.json)
		var root := String(linked_games[g]).replace("\\", "/").rstrip("/") + "/"
		if p.begins_with(root):
			return String(g) + "/" + p.substr(root.length())
	return p


func _abs_lib(rel: String) -> String:
	var first := rel.get_slice("/", 0)
	if rel.contains("/") and linked_games.has(first):
		return String(linked_games[first]).path_join(rel.substr(first.length() + 1))
	if rel.is_absolute_path():
		return rel
	return library_dir.path_join(rel)


func _list_presets() -> Array:
	var out := []
	var d := DirAccess.open(_presets_dir())
	if d == null:
		return out
	for f in d.get_files():
		if f.get_extension().to_lower() == "json":
			out.append(f.get_basename())
	out.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
	return out


func _save_preset(m: Dictionary, pname: String) -> void:
	pname = pname.strip_edges().validate_filename()
	if pname == "":
		_status("Type a name for the character first.")
		return
	DirAccess.make_dir_recursive_absolute(_presets_dir())
	var build := {}
	for slot in m.build:
		build[slot] = _rel_lib(m.build[slot])
	var data := {"kit": m.kit, "game": m.game, "name": pname, "build": build, "tints": _tints_json(m), "solid": m.get("solid", false),
		"shape": m.get("shape", {}), "fur": m.get("fur", {}), "muscle": m.get("muscle", {}), "beast": m.get("beast", {}),
		"erased": m.get("erased", {}), "mesh_paint": m.get("mesh_paint", {}), "wep_scale": m.get("wep_scale", 1.0),
		"deleted_parts": m.get("deleted_parts", []), "hidden_parts": _hidden_parts(m)}
	for key in ["cloth_tints", "dune_look"]:
		var src: Dictionary = m.get(key, {})
		if not src.is_empty():
			var enc := {}
			for k in src:
				enc[k] = _enc(src[k])
			data[key] = enc
	var f := FileAccess.open(_presets_dir().path_join(pname + ".json"), FileAccess.WRITE)
	if f == null:
		_status("Couldn't save the character.")
		return
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	m.name = pname
	_status("Saved character '%s' (presets folder)" % pname)
	_rebuild_model_tabs()


func _load_preset(pname: String) -> int:
	var txt := FileAccess.get_file_as_string(_presets_dir().path_join(pname + ".json"))
	var d = JSON.parse_string(txt)
	if not (d is Dictionary) or not d.has("kit"):
		_status("Couldn't read character " + pname)
		return -1
	var build := {}
	var missing := 0
	for slot in d.get("build", {}):
		var p := _abs_lib(d.build[slot])
		if FileAccess.file_exists(p) or p.begins_with("mod://"):
			build[slot] = p
		else:
			missing += 1
	var i := _new_character(d.kit, build, d.get("name", pname), d.get("game", ""))
	if i >= 0:
		var m: Dictionary = models[i]
		if d.get("erased") is Dictionary:
			m["erased"] = (d.erased as Dictionary).duplicate(true)
		if d.get("mesh_paint") is Dictionary:
			m["mesh_paint"] = (d.mesh_paint as Dictionary).duplicate(true)
		if d.has("wep_scale"):
			m["wep_scale"] = float(d.wep_scale)
			_bg3_apply_wep_scale(m)
			_bg3_apply_cloth_tints(m)
		# pieces deleted / hidden with the piece picker
		if d.get("deleted_parts") is Array and not (d.deleted_parts as Array).is_empty():
			m["deleted_parts"] = (d.deleted_parts as Array).duplicate()
			_apply_deleted_parts(m)
			if m.get("bg3_built", false):
				_bg3_hide_covered_body(m)
		if d.get("hidden_parts") is Array and not (d.hidden_parts as Array).is_empty():
			for p in m.get("parts", []):
				if (d.hidden_parts as Array).has(p.path):
					(p.node as Node3D).visible = false
			for sl in m.build:
				_replay_erases(m, String(sl))
			_bg3_hide_covered_body(m)
		m["solid"] = d.get("solid", false)
		var tints: Dictionary = d.get("tints", {})
		m["tints"] = {}
		for t in tints:
			m.tints[t] = _dec(tints[t])
		for key in ["cloth_tints", "dune_look"]:
			if d.has(key) and d[key] is Dictionary:
				var dec := {}
				for k in d[key]:
					dec[k] = _dec(d[key][k])
				m[key] = dec
		if m.get("bg3_built", false):
			_bg3_apply_cloth_tints(m)
		if _is_dune_game(String(m.get("game", ""))) or _is_dd2_game(String(m.get("game", ""))):
			_dune_apply_look(m)
		if d.get("muscle") is Dictionary:
			m["muscle"] = (d.muscle as Dictionary).duplicate()
		if d.get("fur") is Dictionary:
			m["fur"] = (d.fur as Dictionary).duplicate()
		if d.get("beast") is Dictionary:
			m["beast"] = (d.beast as Dictionary).duplicate()
			_bg3_beast_reload(m)
		if _is_dd2_game(String(m.get("game", ""))):
			_dd2_apply_look(m)
		if d.get("shape") is Dictionary:
			m["shape"] = (d.shape as Dictionary).duplicate()
			_apply_shape(m)
		_repaint(m)
		if missing > 0:
			_status("Loaded %s, but %d piece files are missing." % [pname, missing])
	return i


## Games the character builder can use: built from BG3-style pieces (HUM_F_…_Body, HAIR_…).
## Decided from what's already known (opened kits, the builder cache, the library file list),
## so nothing is rescanned just to fill the menu.
var builder_ok := {}

func _builder_games() -> Array:
	var out := []
	for g in library_games:
		if _game_uses_builder(String(g)):
			out.append(g)
	return out


func _game_uses_builder(g: String) -> bool:
	if builder_ok.has(g):
		return builder_ok[g]
	if _is_dune_game(g) or _is_dd2_game(g) or _is_hl_game(g) or _is_dw_game(g) or _is_cd_game(g):
		builder_ok[g] = true
		return true
	var ok := false
	if game_kits.has(g):
		ok = not Builder.buildable(game_kits[g]).is_empty()
	else:
		var rx := RegEx.create_from_string("^(hum|elf|hel|drw|tif|dgb|dwr|gty|gno|hfl|hrc|gob|chd|hair)_(m|f|ms|fs|chd|hum)?_?")
		var names := []
		var cached = library_cache.get("games", {}).get(g, null)
		if cached is Array:
			names = cached
		var hits := 0
		var n := 0
		for rel in names:
			n += 1
			if rx.search(String(rel).get_file().to_lower()) != null:
				hits += 1
				if hits >= 20:
					break
			if n > 20000:
				break
		if hits >= 20:
			ok = true
		elif not (cached is Array):
			var low := (g + " " + _game_label(g)).to_lower()
			ok = low.contains("bg3") or low.contains("baldur") or low.contains("divinity")
	builder_ok[g] = ok
	return ok


# ---- Quick tab UI --------------------------------------------------------

func _quick_builder_start(parent: Control) -> void:
	var presets := _list_presets()
	if library_games.is_empty() and presets.is_empty():
		UIKit.note(parent, "Choose a model library to build a character from parts.")
		return
	var r := UIKit.row(parent)
	var go := OptionButton.new()
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	go.fit_to_longest_item = false
	go.add_item("Pick a game…")
	var bgames := _builder_games()
	if not bgames.has(builder_game):
		builder_game = ""
	var gsel := 0
	for i in bgames.size():
		go.add_item(_game_label(bgames[i]))
		if bgames[i] == builder_game:
			gsel = i + 1
	go.select(gsel)
	go.item_selected.connect(func(i: int) -> void:
		builder_game = bgames[i - 1] if i > 0 else ""
		builder_kit = ""
		_save_settings()
		if builder_game != "":
			_kits(builder_game)
		_build_quick_tab.call_deferred())
	r.add_child(go)
	if bgames.is_empty():
		go.disabled = true
		go.tooltip_text = "None of your games are built from swappable pieces (BG3-style body / head / hair / outfit files)."
	# Only read a game's pieces once it has been chosen in this session (or opened before).
	if builder_game != "" and library_games.has(builder_game):
		if true:   # read the game's pieces right away (cached after the first time)
			var kits := _kits(builder_game)
			var keys := Builder.buildable(kits)
			if keys.is_empty():
				UIKit.note(parent, "%s has no character pieces the builder recognises — add its models from 'Add a model…' instead." % _game_label(builder_game))
			else:
				if builder_kit == "" or not keys.has(builder_kit):
					builder_kit = keys[0]
				# Race, then body type (gender / build) - like the game's character creator
				var races := Builder.races(kits, keys).duplicate()
				# Beastren (BG3 only): a BG3 human body with Dragon's Dogma 2's lion head and fur
				var human_race := ""
				for rr in races:
					if String(rr[1]) == "Human":
						human_race = String(rr[0])
				var beast_ok := _is_bg3_game(builder_game) and human_race != "" and not _beast_heads().is_empty()
				if beast_ok:
					races.append(["BEASTREN", "Beastren (Dragon's Dogma 2 head)"])
				else:
					builder_beast = false
				var cur_race := "BEASTREN" if builder_beast else Builder.race_of(builder_kit)
				var race_labels := []
				var race_sel := 0
				for ri in races.size():
					race_labels.append(races[ri][1])
					if races[ri][0] == cur_race:
						race_sel = ri
				UIKit.option(parent, "Race", race_labels, race_sel, func(i: int) -> void:
					var want: String = races[i][0]
					builder_beast = want == "BEASTREN"
					if builder_beast:
						want = human_race
					var keep_sex := Builder.sex_of(builder_kit)
					var pick := ""
					for k in keys:
						if Builder.race_of(k) == want and (pick == "" or Builder.sex_of(k) == keep_sex):
							pick = k
					builder_kit = pick
					_build_quick_tab.call_deferred())
				if builder_beast:
					cur_race = human_race
				var sex_keys := []
				var sex_labels := []
				for k in keys:
					if Builder.race_of(k) == cur_race:
						sex_keys.append(k)
						sex_labels.append(String(Builder.SEXES.get(Builder.sex_of(k), Builder.sex_of(k))) + ("" if kits[k].slots.has("Body") else "  (no body)"))
				UIKit.option(parent, "Body type", sex_labels, maxi(sex_keys.find(builder_kit), 0), func(i: int) -> void:
					builder_kit = sex_keys[i])
				var r1 := UIKit.row(parent)
				UIKit.button(r1, "Add character", func() -> void:
					if builder_beast:
						_new_beastren(builder_kit, builder_game)
					else:
						_new_character(builder_kit, {}, "", builder_game))
				if _is_dw_game(builder_game):
					# the game's own characters, put together whole (head, hair, body and outfit)
					var chars := _dw_characters(builder_game, builder_kit)
					if not chars.is_empty():
						var cn := chars.keys()
						cn.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
						var labels := ["Add a game character… (%d)" % cn.size()]
						for c in cn:
							labels.append(c)
						var co := OptionButton.new()
						co.size_flags_horizontal = Control.SIZE_EXPAND_FILL
						co.fit_to_longest_item = false
						for l in labels:
							co.add_item(l)
						co.item_selected.connect(func(i: int) -> void:
							if i > 0:
								_new_character(builder_kit, (chars[cn[i - 1]] as Dictionary).duplicate(), String(cn[i - 1]), builder_game))
						var r3 := UIKit.row(parent)
						r3.add_child(co)
				if builder_beast:
					UIKit.note(parent, "A BG3 human body with the Dragon's Dogma 2 lion head, mane and fur. Every BG3 outfit fits. Strong body types suit it best; fur, mane and head size are under Beastren once it's added.")
	if not presets.is_empty():
		var r2 := UIKit.row(parent)
		var po := OptionButton.new()
		po.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		po.fit_to_longest_item = false
		var psel := maxi(0, presets.find(builder_preset))
		for p in presets:
			po.add_item(p)
		po.select(psel)
		builder_preset = presets[psel]
		po.item_selected.connect(func(i: int) -> void: builder_preset = presets[i])
		r2.add_child(po)
		UIKit.button(r2, "Load saved character", func() -> void: _load_preset(builder_preset))


func _quick_builder_edit(parent: Control, m: Dictionary) -> void:
	var kits := _kits(m.game)
	var kit: String = m.kit
	_shape_ui(parent, m)
	UIKit.header(parent, "Outfit & look")
	var sets := Builder.outfit_sets(kits, kit)
	var r := UIKit.row(parent)
	if not sets.is_empty():
		var names := sets.keys()
		names.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
		var so := OptionButton.new()
		so.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		so.fit_to_longest_item = false
		so.add_item("Wear an outfit set… (%d)" % names.size())
		for n in names:
			so.add_item("%s  (%d pieces)" % [n, (sets[n] as Dictionary).size()])
		so.item_selected.connect(func(i: int) -> void:
			if i > 0:
				_apply_outfit(m, sets[names[i - 1]]))
		r.add_child(so)
	r = UIKit.row(parent)
	UIKit.button(r, "Random outfit", func() -> void: _random_outfit(m))
	UIKit.button(r, "Remove outfit", func() -> void: _strip_outfit(m))
	var layout: Array = Builder.BG3_LAYOUT if _is_bg3_game(String(m.game)) else (Builder.DUNE_LAYOUT if _is_dune_game(String(m.game)) else (Builder.DD2_LAYOUT if _is_dd2_game(String(m.game)) else (Builder.HL_LAYOUT if _is_hl_game(String(m.game)) else (Builder.DW_LAYOUT if _is_dw_game(String(m.game)) else (Builder.CD_LAYOUT if _is_cd_game(String(m.game)) else Builder.generic_layout())))))
	var dune := _is_dune_game(String(m.game))
	UIKit.note(parent, "Click a slot's list, then ← / → to flip through its items and Tab / Shift+Tab to move between slots.")
	var bg3 := _is_bg3_game(String(m.game))
	if bg3:
		if not fine_open.has("cc_Colours"):
			fine_open["cc_Colours"] = true
		var cb := _fine_section(parent, "cc_Colours", "Skin, hair & eyes")
		_bg3_starters_section(cb, String(m.game), true)
		if m.get("bg3_built", false) and not _beast_heads().is_empty():
			_bg3_beast_ui(_fine_section(parent, "cc_Beastren", "Beastren (lion head & fur from Dragon's Dogma 2)"), m)
	elif dune or _is_dd2_game(String(m.game)):
		if not fine_open.has("cc_Colours"):
			fine_open["cc_Colours"] = true
		var cb := _fine_section(parent, "cc_Colours", "Skin, hair & eyes")
		_dune_look_section(cb, m)
		if _is_dd2_game(String(m.game)):
			if not fine_open.has("cc_Muscle"):
				fine_open["cc_Muscle"] = true
			_dd2_muscle_ui(_fine_section(parent, "cc_Muscle", "Muscles & skin"), m)
		if String(m.get("kit", "")).begins_with("DD2B"):
			if not fine_open.has("cc_Fur"):
				fine_open["cc_Fur"] = true
			_dd2_fur_ui(_fine_section(parent, "cc_Fur", "Fur & mane"), m)
	for section in layout:
		var key := "cc_" + String(section[0])
		if not fine_open.has(key) and String(section[0]) in ["Appearance", "Equipment"]:
			fine_open[key] = true
		var sec_box: VBoxContainer = null
		for row in section[1]:
			var label: String = row[0]
			var slot: String = row[1]
			if slot == "Body" and m.get("bg3_built", false):
				continue   # the body is the character itself: pick the race / body type and Add instead
			if slot in ["Head", "Hair", "Beard", "Eyebrows"] and String((m.get("build", {}) as Dictionary).get("BeastHead", "")) != "":
				continue   # a Beastren: head, mane and beard are chosen in the Beastren section
			# "Outfit2" / "Outfit3": extra armour layers worn over the first (same choices as Armour)
			var src_slot := "Outfit" if slot in ["Outfit2", "Outfit3"] else slot
			var opts := Builder.filter_cat(Builder.pieces_for(kits, kit, src_slot), row[2])
			if bg3 and slot in ["Weapon", "Off hand"]:
				opts = _bg3_weapon_opts(String(m.game))
			if bg3 and m.get("bg3_built", false) and String(row[2]) != "CLT":
				opts = opts + _bg3_mod_opts(m, src_slot) + _bg3_dd2_opts(m, src_slot)
			if opts.is_empty():
				continue
			if sec_box == null:
				sec_box = _fine_section(parent, key, String(section[0]))
			_builder_slot_row(sec_box, m, label, slot, opts)
		if bg3 and String(section[0]) == "Weapons" and sec_box != null:
			UIKit.slider(sec_box, "Weapon size", 0.5, 3.0, 0.05, float(m.get("wep_scale", 1.0)), func(v: float) -> void:
				m["wep_scale"] = v
				_bg3_apply_wep_scale(m))
		if (bg3 or dune or _is_dd2_game(String(m.game)) or _is_hl_game(String(m.game))) and String(section[0]) == "Equipment":
			if not fine_open.has("cc_ClothColours"):
				fine_open["cc_ClothColours"] = true
			var ccb := _fine_section(parent, "cc_ClothColours", "Armour & clothing colours")
			_bg3_cloth_colour_ui(ccb, m, layout)
			_erase_ui(parent, m)
	if not (bg3 or dune or _is_dd2_game(String(m.game)) or _is_hl_game(String(m.game))):
		_erase_ui(parent, m)
	r = UIKit.row(parent)
	var ne := LineEdit.new()
	ne.placeholder_text = "Character name…"
	ne.text = m.name if m.name != kits[kit].name.split(" — ")[0] else ""
	ne.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(ne)
	UIKit.button(r, "Save character", func() -> void: _save_preset(m, ne.text))
	if not (kits[kit].slots as Dictionary).has("Head"):
		UIKit.note(parent, "No heads were found for this body type — they're in game archives that haven't been extracted yet.")


var builder_focus_slot := ""   # slot row whose list had keyboard focus (kept across rebuilds)


## One equipment row: label, ◀, the slot's items, ▶. With the list focused, ←/→ step through the items.
func _builder_slot_row(parent: Control, m: Dictionary, label: String, slot: String, opts: Array) -> void:
	var cur: String = m.build.get(slot, "")
	var pos := 0
	for k in opts.size():
		if opts[k].path == cur:
			pos = k + 1
	var step := func(d: int) -> void:
		builder_focus_slot = label
		var np := posmod(pos + d, opts.size() + 1)
		_set_piece(m, slot, opts[np - 1].path if np > 0 else "")
	var gr := UIKit.row(parent)
	var gl := Label.new()
	gl.text = label
	gl.custom_minimum_size.x = 96
	gl.tooltip_text = "%s (%d items)" % [label, opts.size()]
	gr.add_child(gl)
	var prev := Button.new()
	prev.text = "◀"
	prev.focus_mode = Control.FOCUS_NONE
	prev.tooltip_text = "Previous " + label.to_lower()
	prev.pressed.connect(func() -> void: step.call(-1))
	gr.add_child(prev)
	var ob := OptionButton.new()
	ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ob.clip_text = true
	ob.fit_to_longest_item = false
	ob.focus_mode = Control.FOCUS_ALL
	ob.add_item("— none —  (%d)" % opts.size())
	for p in opts:
		ob.add_item(p.label)
	ob.select(pos)
	ob.tooltip_text = "%s: %s\n← / → flip through, Tab next slot" % [label, opts[pos - 1].label if pos > 0 else "none"]
	ob.item_selected.connect(func(i: int) -> void:
		builder_focus_slot = label
		_set_piece(m, slot, opts[i - 1].path if i > 0 else ""))
	ob.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventKey and ev.pressed:
			var kc: int = (ev as InputEventKey).keycode
			if kc == KEY_RIGHT:
				ob.accept_event()
				step.call(1)
			elif kc == KEY_LEFT:
				ob.accept_event()
				step.call(-1))
	ob.focus_entered.connect(func() -> void: builder_focus_slot = label)
	gr.add_child(ob)
	var nxt := Button.new()
	nxt.text = "▶"
	nxt.focus_mode = Control.FOCUS_NONE
	nxt.tooltip_text = "Next " + label.to_lower()
	nxt.pressed.connect(func() -> void: step.call(1))
	gr.add_child(nxt)
	if m.get("bg3_built", false) and pos > 0 and slot in BG3_TINT_SLOTS:
		var cpb := ColorPickerButton.new()
		cpb.custom_minimum_size = Vector2(28, 0)
		cpb.edit_alpha = false
		cpb.focus_mode = Control.FOCUS_NONE
		cpb.color = (m.get("cloth_tints", {}) as Dictionary).get(slot, Color(1, 1, 1))
		cpb.tooltip_text = "Colour of the %s (white = original)" % label.to_lower()
		cpb.color_changed.connect(func(c: Color) -> void:
			var tints: Dictionary = m.get("cloth_tints", {})
			if c.is_equal_approx(Color(1, 1, 1)):
				tints.erase(slot)
			else:
				tints[slot] = c
			m["cloth_tints"] = tints
			_bg3_apply_cloth_tints(m))
		gr.add_child(cpb)
	if builder_focus_slot == label:
		ob.grab_focus.call_deferred()


# =========================================================================
# Quick tab
# =========================================================================

func _grid(parent: Control, cols: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = cols
	g.add_theme_constant_override("h_separation", 4)
	g.add_theme_constant_override("v_separation", 4)
	parent.add_child(g)
	return g


func _ensure_model_picker() -> void:
	if model_picker_panel != null:
		return
	model_picker_panel = PanelContainer.new()
	model_picker_panel.name = "ModelSearchPicker"
	model_picker_panel.visible = false
	model_picker_panel.z_index = 100
	model_picker_panel.custom_minimum_size = Vector2(410, 360)
	model_picker_panel.size = Vector2(410, 360)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.13, 0.14, 0.16, 1.0)
	bg.border_color = Color(0.35, 0.37, 0.42)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(6)
	bg.set_content_margin_all(8)
	bg.shadow_size = 8
	bg.shadow_color = Color(0, 0, 0, 0.5)
	model_picker_panel.add_theme_stylebox_override("panel", bg)
	ui_layer.add_child(model_picker_panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 6)
	model_picker_panel.add_child(content)
	var title_row := HBoxContainer.new()
	content.add_child(title_row)
	var title := Label.new()
	title.text = "Add a model"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(title)
	model_picker_title = title
	var close := Button.new()
	close.text = "×"
	close.pressed.connect(_dismiss_model_picker)
	title_row.add_child(close)
	model_picker_search = LineEdit.new()
	model_picker_search.placeholder_text = "Search models… (name or #tag)"
	model_picker_search.clear_button_enabled = true
	content.add_child(model_picker_search)
	var cat_bar := TabBar.new()
	cat_bar.clip_tabs = false
	for c in PICK_CATS:
		cat_bar.add_tab(c)
	cat_bar.current_tab = maxi(0, PICK_CATS.find(picker_cat))
	var cat_scroll := ScrollContainer.new()
	cat_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cat_scroll.custom_minimum_size.y = 34
	cat_scroll.add_child(cat_bar)
	content.add_child(cat_scroll)
	cat_bar.tab_changed.connect(func(i: int) -> void:
		picker_cat = PICK_CATS[i]
		_fill_model_tree(model_picker_list, model_picker_search.text))
	model_picker_list = Tree.new()
	model_picker_list.hide_root = true
	model_picker_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	model_picker_list.custom_minimum_size.y = 280
	content.add_child(model_picker_list)
	var refresh := Button.new()
	refresh.text = "↻ Refresh list"
	refresh.tooltip_text = "Rescan the model folders (after exporting new models)"
	refresh.pressed.connect(func() -> void:
		_dismiss_model_picker()
		_refresh_library())
	title_row.add_child(refresh)
	_wire_model_tree(model_picker_list, model_picker_search, func(p: String) -> void: _choose_model_picker_item(p))
	var nick_btn := Button.new()
	nick_btn.text = "✎ Nickname selected"
	nick_btn.tooltip_text = "Give the selected file a nickname (shown in brackets, searchable). The file isn't renamed."
	nick_btn.pressed.connect(func() -> void:
		var it := model_picker_list.get_selected()
		if it and it.get_metadata(0) is String and not String(it.get_metadata(0)).begins_with("builtin:") and it.get_metadata(0) != "placeholder":
			var p: String = it.get_metadata(0)
			_nick_dialog(p, func() -> void: it.set_text(0, _model_display_name(p)))
		elif it and it.get_metadata(0) is Dictionary and (it.get_metadata(0) as Dictionary).has("path") and not (it.get_metadata(0).path as Array).is_empty():
			var meta: Dictionary = it.get_metadata(0)
			_nick_dialog(_folder_pseudo(meta), func() -> void: _refresh_model_picker())
		else:
			_status("Select a model or folder in the list first."))
	nick_btn.text = "✎ Nickname selected (file or folder)"
	content.add_child(nick_btn)
	var mv := OptionButton.new()
	mv.add_item("Move selected model to tab…")
	for c in PICK_CATS:
		if c != "All" and c != "Maps":
			mv.add_item(c)
	mv.item_selected.connect(func(i: int) -> void:
		var c := mv.get_item_text(i)
		mv.select(0)
		if i == 0:
			return
		var it := model_picker_list.get_selected()
		if it == null or not (it.get_metadata(0) is String) or String(it.get_metadata(0)).begins_with("builtin:") or it.get_metadata(0) == "placeholder" or String(it.get_metadata(0)).begins_with("mapov:"):
			_status("Select a model in the list first.")
			return
		_cat_load_overrides()
		cat_overrides[String(it.get_metadata(0))] = c
		var f := FileAccess.open(_profile_path("asset_categories_user.json"), FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(cat_overrides))
		game_cats.clear()
		cat_trees.clear()
		_status("Moved to %s." % c)
		_fill_model_tree(model_picker_list, model_picker_search.text))
	content.add_child(mv)
	_build_picker_preview(content)


func _model_folder_label(folder: String) -> String:
	match folder.to_lower():
		"bg3", "baldur's gate 3":
			return "Baldur's Gate 3"
		"mtg-arena", "mtg arena":
			return "MTG Arena"
		"star-wars-battlefront-ii":
			return "Star Wars Battlefront II"
		"spider-man-2":
			return "Spider-Man 2"
		"spider-man-remastered":
			return "Spider-Man Remastered"
		"manastrike", "mana-strike", "mana strike":
			return "ManaStrike"
		_:
			return folder.replace("_", " ").replace("-", " ").capitalize()


func _model_tree_parent(tree: Tree, groups: Dictionary, source: String, rel: String, query: String) -> TreeItem:
	var parent: TreeItem = groups[source]
	var parts := rel.split("/", false)
	var key := source
	for i in range(1, parts.size() - 1):
		var folder: String = parts[i]
		key += "/" + folder
		if not groups.has(key):
			var branch := tree.create_item(parent)
			branch.set_text(0, _model_folder_label(folder))
			branch.collapsed = query == ""
			groups[key] = branch
		parent = groups[key]
	return parent


func _refresh_model_picker() -> void:
	if model_picker_list != null:
		_fill_model_tree(model_picker_list, model_picker_search.text)


func _choose_model_picker_item(path: String) -> void:
	model_picker_panel.visible = false
	if path.begins_with("bg3preset:"):
		_load_bg3_preset(path.substr(10))
		return
	if path.begins_with("mapov:"):
		map_pending_overview = path.substr(6)
		scene_tabs.current_tab = SCENE_WORLD
		tabs.current_tab = TAB_SCENE
		fine_open["w_games"] = true
		_build_world_quick()
		return
	if not swap_target.is_empty():
		var st := swap_target
		swap_target = {}
		if st in models:
			_swap_model(st, path)
			_build_quick_tab()
			return
	if prop_pick:
		prop_pick = false
		var pi := _add_prop(path)
		if pi >= 0:
			_select_model(pi)
		_build_quick_tab()
		return
	if scenery_pick:
		scenery_pick = false
		var si := _add_scenery(path)
		if si >= 0:
			_select_model(si)
		_build_quick_tab()
		return
	if path.begins_with("builtin:"):
		_add_builtin(path)
	else:
		_load_and_relate(path)
	_build_quick_tab()


func _load_and_relate(path: String) -> void:
	var before := models.size()
	_load_model_file(path)
	if models.size() > before:
		var mm: Dictionary = models[-1]
		if not (mm.skeletons as Array).is_empty() and (mm.parts as Array).size() >= 4:
			_rip_cleanup(mm, true)
		_auto_relate(models.size() - 1)


func _dismiss_model_picker() -> void:
	if model_picker_panel != null:
		model_picker_panel.hide()
	scenery_pick = false
	prop_pick = false
	swap_target = {}


func _show_model_picker(button: Control) -> void:
	_ensure_model_picker()
	if model_picker_panel.visible:
		_dismiss_model_picker()
		return
	# say what picking will do, so a leftover mode can't surprise anyone
	if not swap_target.is_empty():
		model_picker_title.text = "Replace %s with…" % _scene_name(models.find(swap_target))
	elif prop_pick:
		model_picker_title.text = "Add a prop"
	elif scenery_pick:
		model_picker_title.text = "Add scenery"
	else:
		model_picker_title.text = "Add a new model to the scene"
	var popup_size := Vector2(410, 560 if (pv_rect and pv_rect.visible) else 360)
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	var px := clampf(button.global_position.x, 0.0, maxf(0.0, viewport_size.x - popup_size.x))
	var py := button.global_position.y + button.size.y
	if py + popup_size.y > viewport_size.y:
		py = maxf(0.0, button.global_position.y - popup_size.y)
	model_picker_panel.position = Vector2(px, py)
	model_picker_panel.size = popup_size
	model_picker_panel.visible = true
	_refresh_model_picker()
	model_picker_search.grab_focus()


func _active_quick_view() -> int:
	if tabs.current_tab == TAB_SCENE and scene_tabs.current_tab == SCENE_WORLD:
		return WORLD_VIEW
	return tabs.current_tab


func _show_scene_character() -> void:
	scene_tabs.current_tab = SCENE_CHARACTER
	tabs.current_tab = TAB_SCENE


## Refresh the visible panel. Other panels are refreshed on entry.
func _build_quick_tab() -> void:
	if quick_box == null:
		return
	_build_quick_for(_active_quick_view())


func _build_quick_for(i: int) -> void:
	match i:
		TAB_SCENE:
			_build_scene_quick()
		TAB_POSE:
			_build_pose_quick()
		TAB_PROPS:
			_build_props_quick()
		TAB_LIGHT:
			_build_light_quick()
		TAB_CAMERA:
			_build_cam_quick()
		WORLD_VIEW:
			_build_world_quick()
			_build_env_quick()


func _build_props_quick() -> void:
	if props_quick == null:
		return
	UIKit.clear(props_quick)
	var keep := quick_box
	quick_box = props_quick
	_build_props_section()
	quick_box = keep


func _build_scene_quick() -> void:
	UIKit.clear(quick_box)
	UIKit.clear(scene_model_options)
	UIKit.clear(scene_color)
	UIKit.clear(scene_builder)
	_ensure_model_picker()
	var has_model := sel_model >= 0 and sel_model < models.size()
	var model_id: int = models[sel_model].node.get_instance_id() if has_model else 0
	if model_id != adjusted_model_id:
		adjusted_model_id = model_id
		for key in ["adjustment", "models", "parts", "color"]:
			fine_open[key] = false
			(fine_boxes[key][2] as Callable).call()
	scene_adjustment.visible = has_model

	var comp_open: bool = view_state.get("comp_open", false)
	var ch_btn := Button.new()
	ch_btn.flat = true
	ch_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	ch_btn.text = ("▾ " if comp_open else "▸ ") + "One-click compositions"
	ch_btn.pressed.connect(func() -> void:
		view_state["comp_open"] = not comp_open
		_build_scene_quick())
	quick_box.add_child(ch_btn)
	if comp_open:
		_templates_section(quick_box)

	if has_model:
		_companions_section(quick_box, models[sel_model])
	UIKit.header(quick_box, "Add to scene")
	var r := UIKit.row(quick_box)
	var lib_pick := Button.new()
	lib_pick.text = "Add a model…"
	lib_pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lib_pick.pressed.connect(func() -> void:
		scenery_pick = false
		prop_pick = false
		swap_target = {}
		_show_model_picker(lib_pick))
	r.add_child(lib_pick)
	var block_pick := OptionButton.new()
	block_pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	block_pick.add_item("Add a block…")
	var kinds := Props.BLOCKS.keys()
	for k in kinds:
		block_pick.add_item(k)
	block_pick.item_selected.connect(func(i: int) -> void:
		if i > 0:
			_add_builtin("builtin:block:" + kinds[i - 1])
			_build_quick_tab())
	r.add_child(block_pick)
	r = UIKit.row(quick_box)
	UIKit.button(r, "Load model from file…", func() -> void:
		_open_dialog(FileDialog.FILE_MODE_OPEN_FILE, ["*.glb, *.gltf, *.fbx, *.obj ; 3D models", "*.glb, *.gltf ; glTF", "*.fbx ; FBX", "*.obj ; OBJ"], _load_model_file))
	UIKit.button(r, "Add mannequin", func() -> void: _add_builtin("builtin:mannequin"))
	if library_games.is_empty():
		UIKit.note(quick_box, "Tip: put .glb models in the 'models' folder next to the app (or pick a folder in the Library tab) and they'll be listed here.")
	UIKit.note(quick_box, "Weapons, vehicles and gear are in the 3 Props tab.")

	UIKit.header(quick_box, "In your scene")
	var names := []
	if models.is_empty():
		UIKit.note(quick_box, "Add a model to get started.")
	else:
		for k in models.size():
			names.append(_scene_name(k))
		var sel := UIKit.option(quick_box, "", ["Select a model…"] + names, sel_model + 1 if has_model else 0,
			func(i: int) -> void: _select_model(i - 1))
		sel.fit_to_longest_item = false
		sel.tooltip_text = "You can also click a model in the view to select it."

	UIKit.header(scene_builder, "Build a character")
	_quick_builder_start(scene_builder)
	fine_open.erase("bg3_starter")
	fine_boxes.erase("bg3_starter")
	if has_model:
		_build_model_adjustment(models[sel_model], names[sel_model])


func _build_model_adjustment(m: Dictionary, display_name: String) -> void:
	var n: Node3D = m.node
	var card := PanelContainer.new()
	var cs := StyleBoxFlat.new()
	cs.bg_color = Color(1, 0.85, 0.25, 0.07)
	cs.border_color = Color(1, 0.85, 0.25, 0.5)
	cs.set_border_width_all(1)
	cs.set_corner_radius_all(6)
	cs.content_margin_left = 8
	cs.content_margin_right = 8
	cs.content_margin_top = 6
	cs.content_margin_bottom = 6
	card.add_theme_stylebox_override("panel", cs)
	scene_model_options.add_child(card)
	var cb := VBoxContainer.new()
	card.add_child(cb)
	var title := Label.new()
	title.text = "Selected: " + display_name
	title.add_theme_font_size_override("font_size", 14)
	cb.add_child(title)
	if not (m.path as String).begins_with("builtin:") and not (m.path as String).begins_with("build:"):
		var nr := UIKit.row(cb)
		var nl := Label.new()
		nl.text = m.path.get_file()
		nl.clip_text = true
		nl.add_theme_font_size_override("font_size", 11)
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nr.add_child(nl)
		UIKit.button(nr, "✎ Nickname", func() -> void: _nick_dialog(m.path))
	# turn
	UIKit.note(cb, "Turn")
	var r := UIKit.row(cb)
	UIKit.button(r, "⟲ 45°", func() -> void: n.rotation_degrees.y += 45)
	UIKit.button(r, "⟳ 45°", func() -> void: n.rotation_degrees.y -= 45)
	UIKit.button(r, "Face camera", func() -> void:
		var to_cam := cam.global_position - n.global_position
		n.rotation.y = atan2(to_cam.x, to_cam.z))
	UIKit.slider(cb, "Facing °", -180, 180, 1, wrapf(n.rotation_degrees.y, -180, 180), func(v: float) -> void: n.rotation_degrees.y = v)
	r = UIKit.row(cb)
	UIKit.button(r, "Tilt up 90°", func() -> void: _tilt_model(m, -90.0, false))
	UIKit.button(r, "Tilt down 90°", func() -> void: _tilt_model(m, 90.0, false))
	UIKit.button(r, "Roll 90°", func() -> void: _tilt_model(m, 90.0, true))
	UIKit.button(r, "Upright", func() -> void:
		n.rotation = Vector3(0, n.rotation.y, 0)
		_drop_to_floor(m))
	# move (relative to the camera, so "left" is left on screen)
	UIKit.note(cb, "Move  (or drag it in the view with the Move tool, key 2)")
	var step := maxf(_model_aabb(m).size.y, 0.5) * 0.15
	var nudge := func(dx: float, dz: float) -> void:
		var right := cam.global_basis.x.slide(Vector3.UP).normalized()
		var away := -cam.global_basis.z.slide(Vector3.UP).normalized()
		n.global_position += (right * dx + away * dz) * step
	var g := _grid(cb, 4)
	UIKit.button(g, "← Left", func() -> void: nudge.call(-1.0, 0.0))
	UIKit.button(g, "Right →", func() -> void: nudge.call(1.0, 0.0))
	UIKit.button(g, "↑ Back", func() -> void: nudge.call(0.0, 1.0))
	UIKit.button(g, "↓ Front", func() -> void: nudge.call(0.0, -1.0))
	UIKit.slider(cb, "Raise / lower", -2.0, 4.0, 0.01, n.position.y, func(v: float) -> void: n.position.y = v)
	_height_slider(cb, m, true)
	r = UIKit.row(cb)
	UIKit.button(r, "Drop to floor", func() -> void: _drop_to_floor(m))
	UIKit.button(r, "Frame it", func() -> void: _focus_on_model(m))
	# replace / copy / remove
	r = UIKit.row(cb)
	var swb := Button.new()
	swb.text = "⇄ Replace with my model…"
	swb.tooltip_text = "Replace THIS model (%s) with another, keeping its spot, facing, height and pose" % display_name
	swb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	swb.pressed.connect(func() -> void:
		prop_pick = false
		scenery_pick = false
		swap_target = m
		_show_model_picker(swb))
	r.add_child(swb)
	r = UIKit.row(cb)
	UIKit.button(r, "Duplicate", func() -> void:
		_duplicate_model(sel_model)
		_build_quick_tab())
	UIKit.button(r, "Delete", func() -> void:
		_delete_model(sel_model)
		_build_quick_tab())
	if not m.skeletons.is_empty():
		UIKit.button(r, "Pose it →", func() -> void: tabs.current_tab = TAB_POSE)
	_pieces_section(scene_model_options, m)
	if String(m.get("path", "")) != "":
		_tags_ui(scene_model_options, _tag_key(String(m.path)), "Tags (search #tag in Library and Add a model)")
	if m.has("kit"):
		_quick_builder_edit(scene_builder, m)
	# ---- Armor pieces
	var parts: Array = m.get("parts", [])
	if parts.size() >= 2:
		UIKit.header(scene_model_options, "Armor pieces")
		r = UIKit.row(scene_model_options)
		UIKit.button(r, "Clean default", func() -> void:
			_clean_loadout(m)
			_build_quick_tab())
		UIKit.button(r, "Shuffle", func() -> void:
			_shuffle_main(m)
			_build_quick_tab())
		UIKit.button(r, "Shuffle + add-ons", func() -> void:
			_shuffle_parts(m)
			_build_quick_tab())
		var shown_addon_header := false
		for gg in _part_groups(m):
			var gname: String = gg[0]
			var idxs: Array = gg[1]
			var is_addon: bool = m.parts[idxs[0]].get("addon", false)
			if is_addon and not shown_addon_header:
				shown_addon_header = true
				var open: bool = m.part_open.get("__addons", false)
				var tb := Button.new()
				tb.flat = true
				tb.alignment = HORIZONTAL_ALIGNMENT_LEFT
				tb.text = ("▼ " if open else "▶ ") + "Add-ons (attachments, pouches, gear…)"
				tb.pressed.connect(func() -> void:
					m.part_open["__addons"] = not open
					_build_quick_tab())
				scene_model_options.add_child(tb)
			if is_addon and not m.part_open.get("__addons", false):
				continue
			_slot_row(scene_model_options, m, gname, idxs)

	_fine_section(scene_color, "retexture", "Materials: metal, chrome, glass, ice, stone…", _retexture_ui.bind(m))
	UIKit.option(scene_color, "Surface", ["Original textures", "Solid paint (keeps detail)"], 1 if m.get("solid", false) else 0, func(i: int) -> void:
		_set_solid(m, i == 1)
		_build_quick_tab())
	if (m.path as String).get_extension().to_lower() == "obj":
		var tr := UIKit.row(scene_color)
		var tl := Label.new()
		tl.text = "Texture: " + ((m.get("texture_path", "") as String).get_file() if m.get("texture_path", "") != "" else "none")
		tl.clip_text = true
		tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tr.add_child(tl)
		UIKit.button(tr, "Choose texture…", func() -> void:
			_open_dialog(FileDialog.FILE_MODE_OPEN_FILE, ["*.png, *.jpg, *.jpeg, *.tga, *.webp ; Images"], func(p: String) -> void:
				_set_model_texture(m, p)
				_build_quick_tab()))
	var targets := ["Whole model"]
	if parts.size() >= 2:
		for gg in _part_groups(m):
			targets.append(gg[0])
	tint_target = clampi(tint_target, 0, targets.size() - 1)
	UIKit.option(scene_color, "Apply to", targets, tint_target, func(i: int) -> void: tint_target = i)
	var tg := func() -> String: return "" if tint_target == 0 else String(targets[tint_target])
	var sg := _grid(scene_color, 8)
	for sw in SWATCHES:
		var b := Button.new()
		b.custom_minimum_size = Vector2(44, 28)
		b.tooltip_text = sw[0]
		var sb := StyleBoxFlat.new()
		sb.bg_color = sw[1]
		sb.set_corner_radius_all(4)
		var sbh := sb.duplicate()
		sbh.border_color = Color.WHITE
		sbh.set_border_width_all(2)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", sbh)
		b.add_theme_stylebox_override("pressed", sbh)
		b.pressed.connect(func() -> void: _tint(m, tg.call(), sw[1]))
		sg.add_child(b)
	r = UIKit.row(scene_color)
	var cl := Label.new()
	cl.text = "Custom:"
	r.add_child(cl)
	var cp := ColorPickerButton.new()
	cp.custom_minimum_size = Vector2(60, 28)
	cp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cp.color = Color(0.8, 0.8, 0.8)
	cp.color_changed.connect(func(c: Color) -> void: _tint(m, tg.call(), c))
	r.add_child(cp)
	UIKit.button(r, "Original colors", func() -> void: _clear_tint(m))


func _build_light_quick() -> void:
	if light_quick == null:
		return
	UIKit.clear(light_quick)
	UIKit.header(light_quick, "Light view")
	var view_row := UIKit.row(light_quick)
	light_quick_picker = OptionButton.new()
	light_quick_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	light_quick_picker.fit_to_longest_item = false
	light_quick_picker.item_selected.connect(_select_light_for_view)
	view_row.add_child(light_quick_picker)
	light_quick_view_btn = UIKit.button(view_row, "Look through light", _toggle_light_view)
	_sync_light_view_controls()
	_light_packages_ui(light_quick)
	_light_mix_ui(light_quick)
	UIKit.header(light_quick, "Lighting presets")
	_live_refresh_row(light_quick)
	var g := _grid(light_quick, 3)
	for i in PRESETS.size() - 1:
		var b := _tile(g, PRESETS[i], func() -> void:
			_apply_light_preset(i)
			_build_lights_tab()
			_build_env_tab()
			_build_light_quick()
			_status("Lighting: " + String(PRESETS[i])))
		_request_live(b, _live_key("light", PRESETS[i]), TAB_LIGHT, _light_preview_job(_light_preset_specs(i)))
	UIKit.header(light_quick, "Natural & painterly light (Gurney-inspired)")
	UIKit.note(light_quick, "Warm/cool light-and-shadow setups after the kind of observed lighting James Gurney paints and teaches.")
	var pg := _grid(light_quick, 3)
	for pl in _painterly_lights():
		var spec: Dictionary = pl[1]
		var pb := _tile(pg, pl[0], func() -> void:
			_apply_light_spec(spec)
			_build_lights_tab()
			_build_env_tab()
			_build_light_quick()
			_status("Lighting: " + String(pl[0])))
		_request_live(pb, _live_key("plight", pl[0]), TAB_LIGHT, _light_preview_job(spec))
	var r := UIKit.row(light_quick)
	UIKit.button(r, "Brighter", func() -> void: _env_set("exposure", env_state.exposure * 1.2))
	UIKit.button(r, "Darker", func() -> void: _env_set("exposure", env_state.exposure / 1.2))
	UIKit.button(r, "Spin lights", func() -> void:
		for d in lights:
			d.az = wrapf(d.az + 30.0, -180.0, 180.0)
			_place_light(d))
	r = UIKit.row(light_quick)
	UIKit.button(r, "Warm", func() -> void: _tint_lights(Color(1.0, 0.85, 0.68)))
	UIKit.button(r, "Neutral", func() -> void: _tint_lights(Color(1, 0.97, 0.94)))
	UIKit.button(r, "Cool", func() -> void: _tint_lights(Color(0.75, 0.85, 1.0)))
	UIKit.slider(light_quick, "Ambient fill", 0, 3, 0.01, env_state.ambient, func(v: float) -> void: _env_set("ambient", v))
	UIKit.slider(light_quick, "Exposure", 0.1, 4, 0.01, env_state.exposure, func(v: float) -> void: _env_set("exposure", v))
	UIKit.note(light_quick, "%d light(s) in the scene. Open the fine-tune section to move, recolor or add lights." % lights.size())


func _build_cam_quick() -> void:
	if cam_quick == null:
		return
	UIKit.clear(cam_quick)
	_build_shots_ui(cam_quick)
	UIKit.header(cam_quick, "Camera angles")
	_live_refresh_row(cam_quick)
	_cam_preset_grid(cam_quick)
	UIKit.header(cam_quick, "Scene recipes (camera + light + filter)")
	var rg := _grid(cam_quick, 2)
	for rc in SCENE_RECIPES:
		UIKit.button(rg, rc[0], func() -> void:
			var cp: Array = rc[1]
			_apply_cam_framing(_framing(cp[1], cp[2], cp[3], cp[4], cp[5], cp[6]))
			for pl in _painterly_lights():
				if pl[0] == rc[2]:
					_apply_light_spec(pl[1])
			_set_filter(FILTERS.find(rc[3]))
			_build_lights_tab()
			_build_quick_tab())
	_fine_section(cam_quick, "cam_warp", "Perspective warp (3 / 4 / 5-point)", _warp_ui)
	UIKit.header(cam_quick, "Filters")
	var fg := _grid(cam_quick, 3)
	for fi in FILTERS.size():
		var fb := Button.new()
		fb.text = FILTERS[fi]
		fb.clip_text = true
		fb.toggle_mode = true
		fb.button_pressed = fi == filter_idx
		fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fb.add_theme_font_size_override("font_size", 12)
		fb.pressed.connect(func() -> void:
			_set_filter(fi)
			_build_cam_quick())
		fg.add_child(fb)
	if filter_idx > 0:
		for fp in [["strength", "Filter strength", 0.0, 1.0], ["brush", "Brush size", 0.0, 1.0], ["edges", "Edges & accents", 0.0, 1.0],
				["vivid", "Saturation", -1.0, 1.0], ["warmth", "Warmth (cool ↔ warm)", -1.0, 1.0]]:
			UIKit.slider(cam_quick, fp[1], fp[2], fp[3], 0.01, filter_params[fp[0]], func(v: float) -> void:
				filter_params[fp[0]] = v
				_ensure_filter()
				filter_mat.set_shader_parameter(fp[0], v))
	var r := UIKit.row(cam_quick)
	UIKit.button(r, "Frame selected", func() -> void:
		if sel_model >= 0 and sel_model < models.size():
			_focus_on_model(models[sel_model]))
	UIKit.button(r, "Level horizon", func() -> void:
		cam.roll = 0.0
		cam.apply())
	UIKit.slider(cam_quick, "Dutch tilt °", -30, 30, 1, rad_to_deg(cam.roll), func(v: float) -> void:
		cam.roll = deg_to_rad(v)
		cam.apply())
	UIKit.header(cam_quick, "Lens & framing")
	r = UIKit.row(cam_quick)
	var lens := ["Wide 24mm", "Normal 50mm", "Portrait 85mm", "Tele 135mm"]
	var mms := [24, 50, 85, 135]
	var li := maxi(0, mms.find(int(round(cam.focal_mm))))
	UIKit.option(r, "", lens, li, func(i: int) -> void:
		cam.set_focal(mms[i])
		_build_cam_tab())
	_build_canvas_controls(cam_quick)
	UIKit.option(cam_quick, "Guide", GUIDES, view_state.guide, func(i: int) -> void: view_state.guide = i)
	UIKit.header(cam_quick, "Values & capture")
	r = UIKit.row(cam_quick)
	UIKit.check(r, "Grayscale [G]", env_state.grayscale, func(b: bool) -> void: _env_set("grayscale", b))
	UIKit.check(r, "Clay [C]", view_state.clay, func(b: bool) -> void: _set_clay(b))
	var cb := UIKit.button(cam_quick, "Capture reference image  [F12]", _capture)
	cb.custom_minimum_size.y = 36


func _slot_row(parent: Control, m: Dictionary, gname: String, idxs: Array) -> void:
	var cur := -1
	var on := 0
	for k in idxs.size():
		if (m.parts[idxs[k]].node as Node3D).visible:
			on += 1
			cur = k
	var gr := UIKit.row(parent)
	var gl := Label.new()
	gl.text = gname
	gl.custom_minimum_size.x = 112
	gl.clip_text = true
	gl.tooltip_text = "%s (%d options)" % [gname, idxs.size()]
	gr.add_child(gl)
	var set_piece := func(pos: int) -> void:
		# pos 0 = none, 1..n = piece
		for k in idxs.size():
			(m.parts[idxs[k]].node as Node3D).visible = (k == pos - 1)
		_build_quick_tab()
	var pos := (cur + 1) if on == 1 else 0
	var prev := Button.new()
	prev.text = "◀"
	prev.pressed.connect(func() -> void: set_piece.call(posmod(pos - 1, idxs.size() + 1)))
	gr.add_child(prev)
	var ob := OptionButton.new()
	ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ob.clip_text = true
	ob.fit_to_longest_item = false
	ob.add_item("— none —")
	for k in idxs.size():
		ob.add_item(_part_label(m, idxs[k], gname))
	if on > 1:
		ob.add_item("(%d pieces)" % on)
		ob.select(ob.item_count - 1)
	else:
		ob.select(pos)
	ob.item_selected.connect(func(i: int) -> void:
		if i <= idxs.size():
			set_piece.call(i))
	gr.add_child(ob)
	var nxt := Button.new()
	nxt.text = "▶"
	nxt.pressed.connect(func() -> void: set_piece.call(posmod(pos + 1, idxs.size() + 1)))
	gr.add_child(nxt)


## Random piece in every main slot; add-ons hidden.
func _shuffle_main(m: Dictionary) -> void:
	for g in _part_groups(m):
		var idxs: Array = g[1]
		var addon: bool = m.parts[idxs[0]].get("addon", false)
		var pick: int = -1 if addon else idxs[randi() % idxs.size()]
		for i in idxs:
			(m.parts[i].node as Node3D).visible = i == pick


## Rotate a model about its own centre, around a world axis.
func _tilt_about_center(n: Node3D, axis: Vector3, angle: float) -> void:
	if axis.length() < 0.001:
		return
	var m := {}
	for mm in models:
		if mm.node == n:
			m = mm
	var c := _model_aabb(m).get_center() if not m.is_empty() else n.global_position
	var xf := n.global_transform
	xf.origin -= c
	xf = Transform3D(Basis(axis, angle), Vector3.ZERO) * xf
	xf.origin += c
	n.global_transform = xf


## Tilt toward/away from the camera (or roll sideways), then put it back on the floor.
func _tilt_model(m: Dictionary, degrees: float, roll: bool) -> void:
	var right := cam.global_basis.x.slide(Vector3.UP).normalized()
	var fwd := right.cross(Vector3.UP).normalized()
	_tilt_about_center(m.node, fwd if roll else right, deg_to_rad(degrees))
	_drop_to_floor(m)
	_build_models_tab()


func _tint_lights(c: Color) -> void:
	for d in lights:
		_set_light_color(d, c)
	_build_lights_tab()


# =========================================================================
# View tools (orbit / move / turn)
# =========================================================================

func _build_view_toolbar(holder: Control) -> void:
	var bar := HBoxContainer.new()
	bar.position = Vector2(10, 10)
	bar.add_theme_constant_override("separation", 4)
	holder.add_child(bar)
	var group := ButtonGroup.new()
	var names := ["1  Camera", "2  Move", "3  Turn"]
	var tips := ["Drag to orbit the camera", "Drag a model across the floor", "Drag left/right to turn a model, up/down to tilt it"]
	for i in 3:
		var b := Button.new()
		b.text = names[i]
		b.tooltip_text = tips[i]
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = i == tool_mode
		b.focus_mode = Control.FOCUS_NONE
		b.toggled.connect(func(on: bool) -> void:
			if on:
				tool_mode = i)
		bar.add_child(b)
		tool_buttons.append(b)
	bar.add_child(VSeparator.new())
	cam_mode_btn = Button.new()
	cam_mode_btn.toggle_mode = true
	cam_mode_btn.focus_mode = Control.FOCUS_NONE
	cam_mode_btn.text = "Shot cam: Shot 1 (V)"
	cam_mode_btn.tooltip_text = "Switch between the shot camera (what Capture takes) and a free work camera"
	cam_mode_btn.toggled.connect(func(on: bool) -> void: _set_cam_mode("work" if on else "shot"))
	bar.add_child(cam_mode_btn)
	fly_button = Button.new()
	fly_button.toggle_mode = true
	fly_button.focus_mode = Control.FOCUS_NONE
	fly_button.tooltip_text = "Right-drag to look, WASD to move, Q/E down/up, and scroll to adjust speed."
	fly_button.toggled.connect(_toggle_fly)
	bar.add_child(fly_button)
	_sync_fly_button()
	var place_btn := Button.new()
	place_btn.focus_mode = Control.FOCUS_NONE
	place_btn.text = "Place here (T)"
	place_btn.tooltip_text = "Move the selected character to the spot in the middle of the view, on the ground, facing you"
	place_btn.pressed.connect(_drop_here)
	bar.add_child(place_btn)
	var ring_btn := Button.new()
	ring_btn.toggle_mode = true
	ring_btn.focus_mode = Control.FOCUS_NONE
	ring_btn.text = "Ring"
	ring_btn.button_pressed = sel_ring_on
	ring_btn.tooltip_text = "Show or hide the yellow selection ring under the selected model (never shows in captures)"
	ring_btn.toggled.connect(func(on: bool) -> void:
		sel_ring_on = on
		sel_ring_sig = ""
		_update_sel_ring())
	bar.add_child(ring_btn)
	light_view_return = UIKit.button(bar, "Exit light (Esc)", _close_light_view)
	light_view_return.focus_mode = Control.FOCUS_NONE
	light_view_return.hide()


func _set_tool(i: int) -> void:
	tool_mode = i
	if i < tool_buttons.size():
		(tool_buttons[i] as Button).button_pressed = true


func _model_under(pos: Vector2) -> int:
	var origin := cam.project_ray_origin(pos)
	var dir := cam.project_ray_normal(pos)
	var best := -1
	var best_d := INF
	for i in models.size():
		var b := _model_aabb(models[i])
		var hit = b.intersects_ray(origin, dir)
		if hit != null:
			var d: float = origin.distance_to(hit)
			if d < best_d:
				best_d = d
				best = i
	return best


func _floor_point(pos: Vector2, y: float) -> Variant:
	var plane := Plane(Vector3.UP, y)
	return plane.intersects_ray(cam.project_ray_origin(pos), cam.project_ray_normal(pos))


# =========================================================================
# Library
# =========================================================================

## This computer's data folder (models, settings, exports): app/data_directory.txt if it exists
## (kept out of git, so every copy can point somewhere else), else the old project setting.
func _configured_data_dir() -> String:
	var f := ProjectSettings.globalize_path("res://data_directory.txt")
	if FileAccess.file_exists(f):
		var t := FileAccess.get_file_as_string(f).strip_edges()
		if t != "":
			return t
	return String(ProjectSettings.get_setting("reference_studio/data_directory", ""))


func _studio_data_dir() -> String:
	var configured := _configured_data_dir()
	if configured != "":
		return configured.replace("\\", "/").rstrip("/")
	return ProjectSettings.globalize_path("res://").rstrip("/\\").get_base_dir()


func _profile_path(relative: String) -> String:
	var root := "user://"
	if _configured_data_dir() != "":
		root = _studio_data_dir().path_join("Studio Settings")
	return root.path_join(relative)


func _load_settings() -> void:
	var cf := ConfigFile.new()
	var settings_path := _profile_path("settings.cfg")
	DirAccess.make_dir_recursive_absolute(settings_path.get_base_dir())
	if cf.load(settings_path) == OK:
		library_dir = cf.get_value("library", "dir", "")
		builder_game = cf.get_value("builder", "game", "")
		daz_dir = cf.get_value("daz", "dir", "")
	var beside := _studio_data_dir().path_join("models")
	var saved := library_dir.replace("\\", "/").rstrip("/")
	# Copies of this installation share settings. Use this copy's models when
	# the saved folder is the default library beside another copy.
	var same_installation_name := saved.get_base_dir().get_file().nocasecmp_to(beside.get_base_dir().get_file()) == 0
	var saved_default := saved.get_file().nocasecmp_to("models") == 0 and same_installation_name
	if library_dir != "" and not DirAccess.dir_exists_absolute(library_dir):
		library_dir = ""   # the studio was moved: use the models folder next to it
	if (library_dir == "" or saved_default) and DirAccess.dir_exists_absolute(beside):
		library_dir = beside
	if library_dir == "" and _configured_data_dir() == "":
		var guess := OS.get_system_dir(OS.SYSTEM_DIR_DESKTOP).path_join("studio models")
		if DirAccess.dir_exists_absolute(guess):
			library_dir = guess
	_scan_library()


func _save_settings() -> void:
	var cf := ConfigFile.new()
	cf.load(_profile_path("settings.cfg"))
	cf.set_value("library", "dir", library_dir)
	cf.set_value("builder", "game", builder_game)
	cf.set_value("daz", "dir", daz_dir)
	cf.save(_profile_path("settings.cfg"))


func _model_source(path: String) -> String:
	var rel := path.trim_prefix(library_dir).trim_prefix("/").trim_prefix("\\").replace("\\", "/")
	if not rel.contains("/"):
		if rel.get_file().get_basename().to_lower().contains("spartan"):
			return "Halo"
		return "Unsorted"
	var folder := rel.get_slice("/", 0)
	match folder.to_lower():
		"mtg-arena", "mtg arena":
			return "MTG Arena"
		"star-wars-battlefront-ii":
			return "Star Wars Battlefront II"
		"spider-man-2":
			return "Spider-Man 2"
		"spider-man-remastered":
			return "Spider-Man Remastered"
		"manastrike", "mana-strike", "mana strike":
			return "ManaStrike"
		"bg3", "baldur's gate 3":
			return "Baldur's Gate 3"
		_:
			return folder.replace("_", " ").replace("-", " ").capitalize()


func _is_priority_character(path: String) -> bool:
	var rel := path.trim_prefix(library_dir).trim_prefix("/").trim_prefix("\\").replace("\\", "/").to_lower()
	if not rel.begins_with("manastrike/characters/"):
		return false
	var pieces := rel.split("/")
	return pieces.size() >= 4 and pieces[-1].get_extension() in ["fbx", "glb", "gltf"] and pieces[-1].get_basename() == pieces[-2]


func _model_display_name(path: String) -> String:
	var base := path.get_file().get_basename()
	if _is_priority_character(path) and base.to_lower().begins_with("p_"):
		base = base.substr(2)
	return _with_nick(base.replace("_", " ").capitalize(), path)


# =========================================================================
# Library: games are listed first; a game's files are only scanned (or read
# from the cache) when you open that game.
# =========================================================================

const ROOT_GAME := "__root__"
var library_games: Array = []          # top-level folders (+ ROOT_GAME for loose files)
var game_files := {}                   # game -> Array[String] absolute paths
var game_trees := {}                   # game -> {"dirs": {}, "files": []}
# "Add a model" category tabs: tools\asset_categories.py writes <game folder>\_categories.json; the user's own
# "Move to" choices (profile asset_categories_user.json) win over it
const PICK_CATS := ["All", "Characters", "Creatures", "Weapons & Gear", "Vehicles", "Props", "Environment", "Maps", "Effects", "Unsorted"]
var picker_cat := "All"
var game_cats := {}                    # game -> {category: [absolute paths]}
var cat_trees := {}                    # "game|category" -> {"dirs": {}, "files": []}
var cat_overrides := {}                # absolute path -> category
var cat_overrides_loaded := false
var map_pending_overview := ""
var game_kits := {}                    # game -> builder index
var library_cache := {}                # persisted: {dir, games: {game: [rel paths]}}
var builder_game := ""
var search_token := 0


func _cache_path() -> String:
	return _profile_path("library_cache.json")


func _load_library_cache() -> void:
	library_cache = {}
	var txt := FileAccess.get_file_as_string(_cache_path())
	var d = JSON.parse_string(txt) if txt != "" else null
	if d is Dictionary and d.get("dir", "") == library_dir:
		library_cache = d
	if not library_cache.get("games") is Dictionary:
		library_cache = {"dir": library_dir, "games": {}}


func _save_library_cache() -> void:
	var f := FileAccess.open(_cache_path(), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(library_cache))


func _game_dir(game: String) -> String:
	if linked_games.has(game):
		return String(linked_games[game])
	return library_dir if game == ROOT_GAME else library_dir.path_join(game)


func _game_of(path: String) -> String:
	var rel := _rel_lib(path)
	return rel.get_slice("/", 0) if rel.contains("/") else ROOT_GAME


func _game_label(game: String) -> String:
	return "Other models" if game == ROOT_GAME else _model_folder_label(game)


## Quick: list the game folders only. Nothing inside them is scanned here.
func _scan_library() -> void:
	kits_dirty = true
	library_games.clear()
	game_files.clear()
	game_trees.clear()
	game_kits.clear()
	library_files.clear()
	if library_dir == "" or not DirAccess.dir_exists_absolute(library_dir):
		return
	_load_library_cache()
	var da := DirAccess.open(library_dir)
	if da == null:
		return
	var dirs := Array(da.get_directories())
	# games kept on another drive: models/_linked_games.json = {"marvel-rivals": "D:/marvel rivals export/library"}
	linked_games = {}
	var lj = JSON.parse_string(FileAccess.get_file_as_string(library_dir.path_join("_linked_games.json"))) if FileAccess.file_exists(library_dir.path_join("_linked_games.json")) else null
	if lj is Dictionary:
		for g in lj:
			if DirAccess.dir_exists_absolute(String(lj[g])):
				linked_games[String(g)] = String(lj[g])
				# Linked libraries can receive new exports between launches.
				library_cache.games.erase(String(g))
				if not dirs.has(g):
					dirs.append(String(g))
	dirs.sort_custom(func(a: String, b: String) -> bool: return _game_label(a).naturalnocasecmp_to(_game_label(b)) < 0)
	for d in dirs:
		if not d.begins_with("."):
			library_games.append(d)
	var loose := []
	for f in da.get_files():
		if f.get_extension().to_lower() in MODEL_EXTS:
			loose.append(library_dir.path_join(f))
	if not loose.is_empty():
		library_games.append(ROOT_GAME)
		game_files[ROOT_GAME] = loose
		library_files.append_array(loose)


## Forget cached file lists so the next open rescans the folders (after new exports).
func _refresh_library() -> void:
	fortnite_animation_dir = ""
	anim_list_cache.clear()
	builder_ok.clear()
	library_cache = {"dir": library_dir, "games": {}}
	_save_library_cache()
	_scan_library()
	_rebuild_all_tabs()
	_status("Library refreshed — games will be rescanned when you open them.")


## Files of one game: memory -> disk cache -> folder scan.
func _game_file_list(game: String) -> Array:
	if game_files.has(game):
		return game_files[game]
	var files := []
	var cached = library_cache.games.get(game, null)
	if cached is Array:
		for rel in cached:
			files.append(_abs_lib(rel))
	else:
		var found := []
		_scan_dir_into(_game_dir(game), 0, found)
		found.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
		files = found
		var rels := []
		for f in files:
			rels.append(_rel_lib(f))
		library_cache.games[game] = rels
		_save_library_cache()
	files = _drop_static_duplicates(files)
	game_files[game] = files
	library_files.append_array(files)
	return files


## A static .obj copy next to a rigged .fbx/.glb of the same name (ManaStrike ships both): list only
## the rigged one, which has the skeleton and the animations.
static func _drop_static_duplicates(files: Array) -> Array:
	var rigged := {}
	for f in files:
		if String(f).get_extension().to_lower() in ["fbx", "glb", "gltf"]:
			rigged[String(f).get_file().get_basename().to_lower()] = true
	if rigged.is_empty():
		return files
	return files.filter(func(f) -> bool:
		return String(f).get_extension().to_lower() != "obj" or not rigged.has(String(f).get_file().get_basename().to_lower()))


func _scan_dir_into(dir: String, depth: int, out: Array) -> void:
	if depth > 8:
		return
	var da := DirAccess.open(dir)
	if da == null:
		return
	da.include_hidden = false
	for f in da.get_files():
		if f.get_extension().to_lower() in MODEL_EXTS:
			out.append(dir.path_join(f))
	for d in da.get_directories():
		if d == "_anims" or d == "_animations" or d == "_effects" or d == "_maps":
			continue   # animation clips/sets and game effects, listed in the Pose tab instead
		_scan_dir_into(dir.path_join(d), depth + 1, out)


## Folder tree of one game, built once.
func _game_tree(game: String) -> Dictionary:
	if game_trees.has(game):
		return game_trees[game]
	var root := {"dirs": {}, "files": []}
	var base := _game_dir(game).replace("\\", "/").rstrip("/") + "/"
	for f in _game_file_list(game):
		var rel := (f as String).replace("\\", "/").trim_prefix(base)
		var parts := rel.split("/", false)
		var node := root
		for i in parts.size() - 1:
			if not node.dirs.has(parts[i]):
				node.dirs[parts[i]] = {"dirs": {}, "files": []}
			node = node.dirs[parts[i]]
		node.files.append(f)
	game_trees[game] = root
	return root


static func _count_tree(node: Dictionary) -> int:
	var n: int = (node.files as Array).size()
	for d in node.dirs:
		n += _count_tree(node.dirs[d])
	return n


func _add_placeholder(item: TreeItem) -> void:
	var ph := item.create_child()
	ph.set_text(0, "…")
	ph.set_metadata(0, "placeholder")
	item.collapsed = true


## Fill a Tree with the library. Empty query = games only (lazy); otherwise search results.
## A Baldur's Gate 3 named character from its preset: the body, then each piece attached to it (as the race
## builder does), so Karlach arrives with her own head, hair, horns, tail and outfit in one go.
func _load_bg3_preset(file: String) -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_string(file))
	if not (d is Dictionary):
		_status("Couldn't read that preset.")
		return
	var lib := file.get_base_dir().get_base_dir()
	var before := models.size()
	_load_model_file(lib.path_join(String(d.body)))
	if models.size() == before:
		_status("The body model for %s is missing (%s)." % [d.name, d.body])
		return
	var ch: Dictionary = models[-1]
	ch.name = String(d.name).replace("_", " ")
	var added := 0
	for part in d.get("parts", []):
		var f := lib.path_join(String(part.file))
		if not FileAccess.file_exists(f):
			continue
		sel_model = models.find(ch)
		_add_prop(f)
		added += 1
	sel_model = models.find(ch)
	_select_model(sel_model)
	_build_quick_tab()
	var miss: Array = d.get("missing", [])
	_status("%s: body + %d pieces%s." % [ch.name, added, (" (%d pieces weren't exported)" % miss.size()) if not miss.is_empty() else ""])


func _cat_load_overrides() -> void:
	if cat_overrides_loaded:
		return
	cat_overrides_loaded = true
	var v = JSON.parse_string(FileAccess.get_file_as_string(_profile_path("asset_categories_user.json")))
	if v is Dictionary:
		cat_overrides = v


## {category: [absolute paths]} for one game, from its _categories.json plus the user's moves.
func _game_categories(game: String) -> Dictionary:
	if game_cats.has(game):
		return game_cats[game]
	_cat_load_overrides()
	var gdir := _game_dir(game).replace("\\", "/").rstrip("/")
	var out := {}
	var v = JSON.parse_string(FileAccess.get_file_as_string(gdir + "/_categories.json"))
	if v is Dictionary and v.get("cats") is Dictionary:
		for c in v.cats:
			if not out.has(c):
				out[c] = []
			for rel in v.cats[c]:
				var ap := gdir + "/" + String(rel)
				var oc = cat_overrides.get(ap)
				var dest := String(oc) if oc != null else String(c)
				if not out.has(dest):
					out[dest] = []
				(out[dest] as Array).append(ap)
	game_cats[game] = out
	return out


func _cat_tree(game: String, cat: String) -> Dictionary:
	var key := game + "|" + cat
	if cat_trees.has(key):
		return cat_trees[key]
	var root := {"dirs": {}, "files": []}
	var base := _game_dir(game).replace("\\", "/").rstrip("/") + "/"
	for f in _game_categories(game).get(cat, []):
		var rel := String(f).trim_prefix(base)
		var parts := rel.split("/", false)
		var node := root
		for i in parts.size() - 1:
			if not node.dirs.has(parts[i]):
				node.dirs[parts[i]] = {"dirs": {}, "files": []}
			node = node.dirs[parts[i]]
		node.files.append(f)
	cat_trees[key] = root
	return root


## One category tab: game dropdowns holding only that kind of model (Maps: the game maps, opened in the explorer).
func _fill_cat_tree(tree: Tree, query: String) -> void:
	tree.clear()
	var root := tree.create_item()
	var q := query.strip_edges().to_lower()
	var shown := 0
	if picker_cat == "Maps":
		var groups := {}
		if q == "":
			# just the games; a game's maps are listed (indexed if needed) when its group is opened
			for g in _map_games():
				var gi := root.create_child()
				gi.set_text(0, _game_label(g))
				gi.set_metadata(0, {"mapgame": g})
				gi.collapsed = true
				_add_placeholder(gi)
				shown += 1
			if shown == 0:
				root.create_child().set_text(0, "No game maps yet.")
			return
		for e in _map_index_load_known():
			if q != "" and not String(e.get("hay", "")).contains(q):
				continue
			var g := String(e.get("game", ""))
			if not groups.has(g):
				var gi0 := root.create_child()
				gi0.set_text(0, String(e.get("game_label", g)))
				gi0.collapsed = q == ""
				groups[g] = gi0
			var it: TreeItem = (groups[g] as TreeItem).create_child()
			it.set_text(0, String(e.get("pretty", e.get("name", ""))))
			it.set_metadata(0, "mapov:" + String(e.get("path", "")))
			shown += 1
		if shown == 0:
			root.create_child().set_text(0, "No maps yet: open World > Game maps once (or Rescan) to index them." if q == "" else "No maps match \"%s\"" % query)
		return
	var missing := 0
	if picker_cat == "Characters":
		# Baldur's Gate 3 named characters (tools\bg3_presets.py): one click loads the body and every piece
		var bg := _bg3_game()
		if bg != "":
			var pdir := _game_dir(bg).replace("\\", "/").rstrip("/") + "/_presets"
			var pidx = JSON.parse_string(FileAccess.get_file_as_string(pdir + "/_index.json"))
			if pidx is Dictionary and not pidx.is_empty():
				var names: Array = pidx.keys()
				names.sort_custom(func(a, b) -> bool: return String(a).naturalnocasecmp_to(String(b)) < 0)
				var pg: TreeItem = null
				for nm in names:
					if q != "" and not String(nm).to_lower().contains(q):
						continue
					if pg == null:
						pg = root.create_child()
						pg.set_text(0, "Baldur's Gate 3 — Presets (named characters)")
						pg.collapsed = q == ""
					var it := pg.create_child()
					it.set_text(0, String(nm).replace("_", " "))
					it.set_tooltip_text(0, "Loads the whole character: body + every piece the game gives them")
					it.set_metadata(0, "bg3preset:" + pdir + "/" + String(pidx[nm]))
					shown += 1
	for game in library_games:
		var cats := _game_categories(game)
		if cats.is_empty():
			missing += 1
			continue
		var files: Array = cats.get(picker_cat, [])
		if files.is_empty():
			continue
		if q.length() >= 2:
			var gi: TreeItem = null
			for f in files:
				var label := _model_display_name(f)
				if not (label.to_lower().contains(q) or String(f).to_lower().get_file().contains(q)):
					continue
				if gi == null:
					gi = root.create_child()
					gi.set_text(0, _game_label(game))
				var it := gi.create_child()
				it.set_text(0, label)
				it.set_tooltip_text(0, _rel_lib(f))
				it.set_metadata(0, f)
				shown += 1
				if shown >= 400:
					break
		else:
			var gi := root.create_child()
			gi.set_text(0, "%s  (%d)" % [_game_label(game), files.size()])
			gi.set_metadata(0, {"game": game, "path": [], "cat": picker_cat})
			_add_placeholder(gi)
			shown += 1
		if shown >= 400:
			break
	if shown == 0:
		root.create_child().set_text(0, "Nothing here yet." if q == "" else "No %s match \"%s\"" % [picker_cat.to_lower(), query])
	if missing > 0:
		var n := root.create_child()
		n.set_text(0, "(%d games not sorted yet: run tools\\asset_categories.py, or use the All tab)" % missing)
		n.set_selectable(0, false)


func _fill_model_tree(tree: Tree, query: String) -> void:
	if tree == model_picker_list and picker_cat != "All":
		_fill_cat_tree(tree, query)
		return
	tree.clear()
	var root := tree.create_item()
	query = query.strip_edges().to_lower()
	if query.length() >= 2:
		var shown := 0
		var fnicks := _folder_nicks()
		for game in library_games:
			var gi: TreeItem = null
			for f in _game_file_list(game):
				var label := _model_display_name(f)
				var rel := _rel_lib(f)
				if not _search_hit(f, label, rel, query, fnicks):
					continue
				if gi == null:
					gi = root.create_child()
					gi.set_text(0, _game_label(game))
				var it := gi.create_child()
				it.set_text(0, label)
				it.set_tooltip_text(0, rel)
				it.set_metadata(0, f)
				shown += 1
				if shown >= 400:
					break
			if shown >= 400:
				var more := root.create_child()
				more.set_text(0, "…more results — type more of the name to narrow it down")
				break
		if shown == 0:
			root.create_child().set_text(0, "No models match \"%s\"" % query)
	else:
		for game in library_games:
			var gi := root.create_child()
			var cached = library_cache.get("games", {}).get(game, null)
			var count := ""
			if game_files.has(game):
				count = "  (%d)" % (game_files[game] as Array).size()
			elif cached is Array:
				count = "  (%d)" % (cached as Array).size()
			gi.set_text(0, _game_label(game) + count)
			gi.set_metadata(0, {"game": game, "path": []})
			_add_placeholder(gi)
		var bi := root.create_child()
		bi.set_text(0, "Built-in")
		var mi := bi.create_child()
		mi.set_text(0, "Mannequin")
		mi.set_metadata(0, "builtin:mannequin")


## Expand a game/folder item: create only its direct children.
func _expand_model_tree_item(item: TreeItem) -> void:
	if item == null or item.collapsed:
		return
	var first := item.get_first_child()
	if first == null or not (first.get_metadata(0) is String) or first.get_metadata(0) != "placeholder":
		return
	var meta = item.get_metadata(0)
	if not (meta is Dictionary):
		return
	item.remove_child(first)
	first.free()
	if meta.has("mapgame"):
		_fill_map_game_item(item, String(meta.mapgame))
		return
	if not meta.has("cat") and not game_files.has(meta.game) and not (library_cache.get("games", {}).get(meta.game) is Array):
		_expand_folder_lazily(item, meta)   # big libraries: list only this folder, never the whole game
		return
	var node := _cat_tree(meta.game, meta.cat) if meta.has("cat") else _game_tree(meta.game)
	for part in meta.path:
		node = node.dirs[part]
	var names: Array = (node.dirs as Dictionary).keys()
	names.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
	for d in names:
		var di := item.create_child()
		var p: Array = (meta.path as Array).duplicate()
		p.append(d)
		var dmeta := {"game": meta.game, "path": p}
		if meta.has("cat"):
			dmeta["cat"] = meta.cat
		var fnk := _folder_nick(dmeta)
		di.set_text(0, "%s%s  (%d)" % [_model_folder_label(d), (" (" + fnk + ")") if fnk != "" else "", _count_tree(node.dirs[d])])
		di.set_metadata(0, dmeta)
		_add_placeholder(di)
	var files: Array = (node.files as Array).duplicate()
	files.sort_custom(func(a: String, b: String) -> bool: return a.get_file().naturalnocasecmp_to(b.get_file()) < 0)
	for f in files:
		var fi := item.create_child()
		fi.set_text(0, ("★ " if _is_priority_character(f) else "") + _model_display_name(f))
		fi.set_tooltip_text(0, _rel_lib(f))
		fi.set_metadata(0, f)
	if not game_files.is_empty():
		var top := item
		while top.get_parent() != null and top.get_parent().get_parent() != null:
			top = top.get_parent()
		if (top.get_metadata(0) is Dictionary) and game_files.has(top.get_metadata(0).game):
			top.set_text(0, _game_label(top.get_metadata(0).game) + "  (%d)" % (game_files[top.get_metadata(0).game] as Array).size())


const LAZY_SKIP_DIRS := ["textures", "texture", "materials", "material", "animations", "anims", "logs"]


## One folder only: its subfolders and the models directly inside it.
func _expand_folder_lazily(item: TreeItem, meta: Dictionary) -> void:
	var dir := _game_dir(meta.game)
	for part in meta.path:
		dir = dir.path_join(part)
	var da := DirAccess.open(dir)
	if da == null:
		return
	da.include_hidden = false
	var subs := Array(da.get_directories())
	subs.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
	for d in subs:
		if String(d).begins_with("_") or String(d).begins_with(".") or String(d).to_lower() in LAZY_SKIP_DIRS:
			continue
		var di := item.create_child()
		var p: Array = (meta.path as Array).duplicate()
		p.append(d)
		var dmeta := {"game": meta.game, "path": p}
		if meta.has("cat"):
			dmeta["cat"] = meta.cat
		var fnk := _folder_nick(dmeta)
		di.set_text(0, "%s%s" % [_model_folder_label(d), (" (" + fnk + ")") if fnk != "" else ""])
		di.set_metadata(0, dmeta)
		_add_placeholder(di)
	var files := []
	for f in da.get_files():
		if f.get_extension().to_lower() in MODEL_EXTS:
			files.append(dir.path_join(f))
	files = _drop_static_duplicates(files)
	files.sort_custom(func(a: String, b: String) -> bool: return a.get_file().naturalnocasecmp_to(b.get_file()) < 0)
	for f in files:
		var fi := item.create_child()
		fi.set_text(0, ("★ " if _is_priority_character(f) else "") + _model_display_name(f))
		fi.set_tooltip_text(0, _rel_lib(f))
		fi.set_metadata(0, f)
	if subs.is_empty() and files.is_empty():
		item.create_child().set_text(0, "(no models here)")


## Hook a Tree + search box up to the lazy library. on_pick(path) is called on double-click.
func _wire_model_tree(tree: Tree, search: LineEdit, on_pick: Callable) -> void:
	tree.item_collapsed.connect(_expand_model_tree_item)
	tree.item_activated.connect(func() -> void:
		var it := tree.get_selected()
		if it == null:
			return
		var meta = it.get_metadata(0)
		if meta is String and meta != "placeholder":
			on_pick.call(meta)
		elif meta is Dictionary:
			it.collapsed = not it.collapsed)
	search.text_changed.connect(func(t: String) -> void:
		search_token += 1
		var tok := search_token
		get_tree().create_timer(0.3).timeout.connect(func() -> void:
			if tok == search_token and is_instance_valid(tree):
				_fill_model_tree(tree, t)))
	_fill_model_tree(tree, search.text)


## Version of a game's saved builder piece list (bumped when its piece rules change).
func _kit_cache_v(game: String) -> int:
	return 10 if _is_dd2_game(game) else (2 if _is_hl_game(game) else (1 if _is_dw_game(game) else (1 if _is_cd_game(game) else 3)))


func _game_kits_for(game: String) -> Dictionary:
	if game == "":
		return {}
	if game_kits.has(game):
		return game_kits[game]
	var files := _game_file_list(game)
	var cache_file := _profile_path("builder_%s.json" % game.validate_filename())
	var kits := {}
	var txt := FileAccess.get_file_as_string(cache_file)
	var d = JSON.parse_string(txt) if txt != "" else null
	if d is Dictionary and int(d.get("count", -1)) == files.size() and d.get("dir", "") == library_dir and int(d.get("v", 0)) == _kit_cache_v(game):
		var pieces := []
		for p in d.pieces:
			p.path = _abs_lib(p.path)
			pieces.append(p)
		kits = Builder.index_pieces(pieces)
	else:
		var pieces := _dune_pieces(files) if _is_dune_game(game) else (_dd2_pieces(files) if _is_dd2_game(game) else (_hl_pieces(files) if _is_hl_game(game) else (_dw_pieces(files) if _is_dw_game(game) else (_cd_pieces(files) if _is_cd_game(game) else Builder.parse_all(files)))))
		var save := []
		for p in pieces:
			var q: Dictionary = p.duplicate()
			q.path = _rel_lib(p.path)
			save.append(q)
		var f := FileAccess.open(cache_file, FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify({"v": _kit_cache_v(game), "dir": library_dir, "count": files.size(), "pieces": save}))
		kits = Builder.index_pieces(pieces)
	game_kits[game] = kits
	return kits


## Dune: Awakening character pieces from the organised library (Characters/Bodies, Heads, Hair,
## FacialHair, Clothing/<faction>/<outfit>). An outfit file holds every part of the outfit as its
## own material (…_Top, …_Gloves, …_Shoes, …_Helmet), so each part becomes its own piece
## ("<file>::<slot>"), and parts from different outfits can be mixed like in the game.
func _dune_pieces(files: Array) -> Array:
	var out := []
	for f in files:
		var path := String(f)
		if path.get_extension().to_lower() != "glb":
			continue
		var low := path.replace("\\", "/").to_lower()
		var ci := low.find("/characters/")
		if ci < 0:
			continue
		var rel := low.substr(ci + 12)
		var base := path.get_file().get_basename()
		var lb := base.to_lower()
		if lb.contains("lowpoly") or lb.contains("clippingmesh") or lb.contains("_lod"):
			continue
		var sex := Builder.dune_sex(base)
		var sexes := [sex] if sex != "" else ["M", "F"]
		var slot := ""
		var label := ""
		if rel.begins_with("bodies/"):
			slot = "Hands" if lb.contains("hands") else "Body"
			label = "Hands" if slot == "Hands" else "Body"
		elif rel.begins_with("heads/"):
			slot = "Head"
			label = base.replace("SK_Char_", "").replace("_", " ")
		elif rel.begins_with("hair/"):
			slot = "Hair"
			label = base.replace("SK_Char_Hair_Neut_", "").replace("_RigUpdate", "").replace("_Rigupdate", "").replace("_", " ")
		elif rel.begins_with("facialhair/"):
			slot = "Beard"
			label = base.replace("SK_Char_FacialHair_Neut_", "").replace("_RigUpdate", "").replace("_", " ")
		elif rel.begins_with("clothing/"):
			var parts := path.replace("\\", "/").substr(ci + 12).split("/")
			var outfit := (parts[1] + " " + parts[2].replace("_", " ")) if parts.size() > 3 else base
			var slots := {}
			for mn in _glb_material_names(path):
				var sl := Builder.dune_part_slot(mn)
				if sl != "":
					slots[sl] = true
			for sl in slots:
				for sx in sexes:
					out.append({"key": "DUNE_" + sx, "race": "DUNE", "sex": sx, "slot": sl, "label": outfit,
						"set": outfit, "path": path + "::" + sl, "cat": ""})
			continue
		else:
			continue
		for sx in sexes:
			out.append({"key": "DUNE_" + sx, "race": "DUNE", "sex": sx, "slot": slot, "label": label,
				"set": "", "path": path, "cat": ""})
	return out


## Material names of a .glb, read from its JSON header only (fast; no mesh data is loaded).
func _glb_material_names(path: String) -> Array:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 20:
		return []
	if f.get_32() != 0x46546C67:
		return []
	f.get_32()
	f.get_32()
	var n := f.get_32()
	f.get_32()
	var j = JSON.parse_string(f.get_buffer(n).get_string_from_utf8())
	var out := []
	if j is Dictionary:
		for m in j.get("materials", []):
			out.append(String((m as Dictionary).get("name", "")))
	return out


func _is_dune_game(game: String) -> bool:
	var g := game.to_lower()
	return g == "dune-awakening" or g.begins_with("dune")


## Games whose characters are put together in the game-style creator (Equipment slots etc.).
func _is_cc_game(game: String) -> bool:
	return _is_bg3_game(game) or _is_dune_game(game) or _is_dd2_game(game) or _is_hl_game(game)


func _is_cd_game(game: String) -> bool:
	return game.to_lower().contains("crimson")


## Crimson Desert character pieces (see Builder.cd_piece).
func _cd_pieces(files: Array) -> Array:
	var out := []
	for f in files:
		var p := Builder.cd_piece(String(f))
		if not p.is_empty():
			out.append(p)
	return out


func _is_dw_game(game: String) -> bool:
	return game.to_lower().contains("dawnwalker")


## The Blood of Dawnwalker pieces (see Builder.dw_piece).
func _dw_pieces(files: Array) -> Array:
	var out := []
	for f in files:
		var p := Builder.dw_piece(String(f))
		if not p.is_empty():
			out.append(p)
	return out


## A Dawnwalker kit's whole game characters {name: build}.
func _dw_characters(game: String, kit: String) -> Dictionary:
	return Builder.dw_characters(_kits(game), kit)


func _is_hl_game(game: String) -> bool:
	return game.to_lower().begins_with("hogwarts")


## Hogwarts Legacy pieces; pieces for both sexes go into both kits.
func _hl_pieces(files: Array) -> Array:
	var out := []
	for f in files:
		var p := Builder.hl_piece(String(f))
		if p.is_empty():
			continue
		for sx in ([p.sex] if String(p.sex) != "" else ["M", "F"]):
			var q: Dictionary = p.duplicate()
			q["sex"] = sx
			q["key"] = "HL_" + sx
			out.append(q)
	return out


func _is_dd2_game(game: String) -> bool:
	return game.to_lower().begins_with("dragons-dogma")


## Dragon's Dogma 2 character-creator pieces (character/_kit/…). Pieces made for both sexes
## (hair, beards) go into both kits.
func _dd2_pieces(files: Array) -> Array:
	var out := []
	var beast_twin := {}   # normal pieces that have a Beastren version: Beastren get only that version
	for f in files:
		var fs := String(f)
		if fs.get_basename().to_lower().ends_with("_beast"):
			beast_twin[fs.get_basename().substr(0, fs.get_basename().length() - 6) + "." + fs.get_extension()] = true
	for f in files:
		var p := Builder.dd2_piece(String(f))
		if p.is_empty():
			continue
		var sexes := [p.sex] if String(p.sex) != "" else ["M", "F"]
		var races := [p.race] if String(p.race) != "" else ["DD2", "DD2B"]
		# every weapon can go in either hand
		var slots := ["Weapon", "Off hand"] if String(p.slot) in ["Weapon", "Off hand"] else [p.slot]
		for sl in slots:
			for rc in races:
				if rc == "DD2B" and String(p.race) == "" and beast_twin.has(String(f)):
					continue
				for sx in sexes:
					var q: Dictionary = p.duplicate()
					q["sex"] = sx
					q["race"] = rc
					q["slot"] = sl
					q["key"] = rc + "_" + sx
					out.append(q)
	# Beastren only once their own faces are in the library (the human faces don't fit them)
	if not out.any(func(q) -> bool: return q.race == "DD2B" and q.slot == "Head"):
		out = out.filter(func(q) -> bool: return q.race != "DD2B")
	return out


func _build_library_tab() -> void:
	UIKit.clear(library_box)
	UIKit.header(library_box, "Model library")
	if library_dir == "":
		UIKit.note(library_box, "Pick the folder where you keep your exported models (.glb, .gltf, .fbx). Subfolders are included.")
	else:
		UIKit.note(library_box, "Folder: " + library_dir)
	var r := UIKit.row(library_box)
	UIKit.button(r, "Choose folder…", func() -> void:
		_open_dialog(FileDialog.FILE_MODE_OPEN_DIR, [], func(p: String) -> void:
			library_dir = p
			_save_settings()
			_scan_library()
			_build_library_tab()
			_status("Library: %d games found" % library_games.size())))
	UIKit.button(r, "Refresh", func() -> void: _refresh_library())
	UIKit.button(r, "Open folder", func() -> void:
		if library_dir != "":
			OS.shell_open(library_dir))
	if library_dir == "":
		return
	var filt := LineEdit.new()
	filt.placeholder_text = "Search models… (name or #tag)"
	filt.clear_button_enabled = true
	filt.text = library_filter
	library_box.add_child(filt)
	_tag_cloud(library_box, func(t: String) -> void:
		filt.text = t
		filt.text_changed.emit(t))
	var list := Tree.new()
	list.hide_root = true
	list.custom_minimum_size.y = 420
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	library_box.add_child(list)
	filt.text_changed.connect(func(t: String) -> void: library_filter = t)
	_wire_model_tree(list, filt, func(p: String) -> void:
		if p.begins_with("builtin:"):
			_add_builtin(p)
		else:
			_load_and_relate(p)
		_show_scene_character())
	r = UIKit.row(library_box)
	UIKit.button(r, "Add selected to scene", func() -> void:
		var item := list.get_selected()
		if item != null and item.get_metadata(0) is String and item.get_metadata(0) != "placeholder":
			var p: String = item.get_metadata(0)
			if p.begins_with("builtin:"):
				_add_builtin(p)
			else:
				_load_model_file(p)
			_show_scene_character())
	UIKit.note(library_box, "%d games. Open a game to browse its models (only that game is scanned). After exporting new models, press Refresh." % library_games.size())


# =========================================================================
# Parts (armor pieces / loadouts)
# =========================================================================

const PART_MODES := ["Smart", "By parent node", "Before : or |", "First word", "All but last word", "No groups"]


func _collect_parts(holder: Node3D) -> Array:
	var out := []
	for mi in holder.find_children("*", "MeshInstance3D", true, false):
		var node := mi as MeshInstance3D
		if node.mesh == null:
			continue
		var nm := String(node.get_meta("orig_name", node.name))
		var parent := node.get_parent()
		var pname := String(parent.get_meta("orig_name", parent.name))
		if (nm.begins_with("MeshInstance3D") or nm.to_lower().begins_with("mesh")) and parent != holder:
			nm = pname
		var top := parent == holder or (parent.get_parent() == holder and parent.get_child_count() == 1)
		out.append({"node": node, "path": String(holder.get_path_to(node)), "name": nm,
			"parent": "" if top else pname})
	_prepare_smart(out)
	return out


static func _prefix_of(name: String, seps: Array) -> String:
	var best := -1
	for sep in seps:
		var i := name.find(sep)
		if i > 0 and (best < 0 or i < best):
			best = i
	return name.substr(0, best) if best > 0 else ""


# ---- Smart grouping -------------------------------------------------------
# Names like "head:visor_a" are slot:piece. Loose pieces (e.g. "<Instances>:flair_l_shoulder_x__(variant)")
# are sorted into add-on slots by keywords in their names.

const ADDON_RULES := [
	["Helmet add-on", "helmet|head|_ear|brim|visor|comms|antenna|flare|_aug"],
	["Neck", "neck"],
	["Shoulder", "shoulder"],
	["Arm", "gauntlet|wrist|forearm|_arm_|arm_armor|bracer"],
	["Knee", "knee"],
	["Thigh", "thigh"],
	["Chest", "chest|torso"],
	["Back", "backpack|_pack_|_pack$|gear_pack"],
	["Gear", "knife|toolkit|tricorder|pistol|reloader|holster|tool"],
	["Belt & pouches", "belt|pelvis|pouch|ammo|packs|grenade"],
]


static func _tokens(s: String) -> PackedStringArray:
	var out := ""
	for ch in s.to_lower():
		out += ch if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") else "_"
	return out.split("_", false)


static func _pretty(s: String) -> String:
	var t := " ".join(_tokens(s))
	return t.capitalize() if t != "" else s


## Fills p.skey (slot), p.slabel (short piece name) and p.addon for every part.
static func _prepare_smart(parts: Array) -> void:
	var re_tag := RegEx.new()
	re_tag.compile("_*\\(([^)]*)\\)\\s*$")
	var tags := []
	for p in parts:
		var nm: String = p.name
		var tag := ""
		var mt := re_tag.search(nm)
		if mt:
			tag = mt.get_string(1)
			nm = nm.substr(0, mt.get_start())
		p["_core"] = nm
		p["_tag"] = tag
		if tag != "":
			tags.append(_tokens(tag))
	# tokens shared by (almost) every variant tag carry no information — drop them
	var common := {}
	if tags.size() > 2:
		var counts := {}
		for t in tags:
			var seen := {}
			for w in t:
				if not seen.has(w):
					counts[w] = counts.get(w, 0) + 1
					seen[w] = true
		for w in counts:
			if counts[w] >= tags.size() * 0.6:
				common[w] = true
	for p in parts:
		var core: String = p._core
		var colon := core.find(":")
		var region := core.substr(0, colon) if colon > 0 else ""
		var piece := core.substr(colon + 1) if colon >= 0 else core
		var tag_words := []
		for w in _tokens(p._tag):
			if not common.has(w):
				tag_words.append(w)
		var tag_txt := " ".join(tag_words)
		if region != "" and not region.begins_with("<"):
			p["skey"] = _pretty(region)
			p["addon"] = false
			p["slabel"] = " ".join(_tokens(piece))
		else:
			var words := []
			for w in _tokens(piece):
				if not (w in ["flair", "mesh", "render", "test", "obj", "geo"]):
					words.append(w)
			var low := "_" + "_".join(words) + "_"
			var slot := "Other add-on"
			for rule in ADDON_RULES:
				var r := RegEx.new()
				r.compile(rule[1])
				if r.search(low):
					slot = rule[0]
					break
			if slot in ["Shoulder", "Arm", "Knee", "Thigh"]:
				if words.has("l") or words.has("left"):
					slot = "Left " + slot.to_lower()
				elif words.has("r") or words.has("right"):
					slot = "Right " + slot.to_lower()
			p["skey"] = slot
			p["addon"] = true
			var lbl := " ".join(words)
			p["slabel"] = lbl + (" (" + tag_txt + ")" if tag_txt != "" and not lbl.contains(tag_txt) else "")
	# Within a slot, drop a leading word that most labels share (e.g. "player").
	var by_slot := {}
	for p in parts:
		if not by_slot.has(p.skey):
			by_slot[p.skey] = []
		by_slot[p.skey].append(p)
	for k in by_slot:
		var arr: Array = by_slot[k]
		if arr.size() < 3:
			continue
		var firsts := {}
		for p in arr:
			var t := (p.slabel as String).split(" ", false)
			if t.size() > 1:
				firsts[t[0]] = firsts.get(t[0], 0) + 1
		for w in firsts:
			if firsts[w] >= arr.size() * 0.5:
				for p in arr:
					var s: String = p.slabel
					if s.begins_with(w + " "):
						p.slabel = s.substr(w.length() + 1)
	for p in parts:
		p.erase("_core")
		p.erase("_tag")


static func _smart_useful(parts: Array) -> bool:
	var keys := {}
	for p in parts:
		if p.has("skey"):
			keys[p.skey] = true
	return keys.size() >= 2


## Show the "default" (or first) piece in every main slot and hide all add-ons.
func _clean_loadout(m: Dictionary) -> void:
	if m.part_mode != 0 or not _smart_useful(m.parts):
		return
	for g in _part_groups(m):
		var idxs: Array = g[1]
		var pick := -1
		var gname: String = g[0]
		if not (m.parts[idxs[0]].get("addon", false)) and idxs.size() > 1 and not gname.to_lower().contains("decal"):
			pick = idxs[0]
			for i in idxs:
				if (m.parts[i].slabel as String) == "default":
					pick = i
					break
		if pick < 0:
			continue   # single pieces, add-ons and decals stay as they are
		for i in idxs:
			(m.parts[i].node as Node3D).visible = i == pick
	# never leave a model invisible
	var any := false
	for p in m.parts:
		if (p.node as Node3D).visible:
			any = true
			break
	if not any:
		for p in m.parts:
			(p.node as Node3D).visible = true


## Returns an ordered Array of [group_name, Array[part index]].
func _part_groups(m: Dictionary) -> Array:
	var parts: Array = m.parts
	var mode: int = m.part_mode
	var smart := mode == 0 and _smart_useful(parts)
	if mode == 0 and not smart:
		mode = _auto_part_mode(parts)
	var groups := {}
	var order := []
	for i in parts.size():
		var key: String = parts[i].skey if smart else _group_key(parts[i], mode)
		if key == "":
			key = "Pieces" if mode == 5 else "Other"
		if not groups.has(key):
			groups[key] = []
			order.append(key)
		groups[key].append(i)
	var slot_rank := func(k: String) -> int:
		if not smart:
			return 0
		var p: Dictionary = parts[groups[k][0]]
		if p.get("addon", false):
			return 2 if k != "Other add-on" else 3
		return 0 if groups[k].size() > 1 else 1
	order.sort_custom(func(a: String, b: String) -> bool:
		var ra: int = slot_rank.call(a)
		var rb: int = slot_rank.call(b)
		return ra < rb if ra != rb else a.naturalnocasecmp_to(b) < 0)
	var out := []
	for k in order:
		var idxs: Array = groups[k]
		if smart:
			idxs.sort_custom(func(x: int, y: int) -> bool:
				var lx: String = parts[x].slabel
				var ly: String = parts[y].slabel
				if lx == "default" or ly == "default":
					return lx == "default" and ly != "default"
				return lx.naturalnocasecmp_to(ly) < 0)
		out.append([k, idxs])
	return out


const WORD_SEPS := [":", "|", ".", "_", "-", " "]


static func _group_key(p: Dictionary, mode: int) -> String:
	var nm: String = p.name
	match mode:
		1:
			return p.parent
		2:
			return _prefix_of(nm, [":", "|"])
		3:
			return _prefix_of(nm, WORD_SEPS)
		4:
			var cut := -1
			for sep in WORD_SEPS:
				cut = maxi(cut, nm.rfind(sep))
			return nm.substr(0, cut).rstrip(":|._- ") if cut > 0 else ""
	return ""


## Pick the grouping that gives the most slot-like groups (several groups, several pieces each).
static func _auto_part_mode(parts: Array) -> int:
	var best_mode := 5
	var best_score := 0.0
	for mode in [2, 1, 4, 3]:
		var counts := {}
		var missing := 0
		for p in parts:
			var k := _group_key(p, mode)
			if k == "":
				missing += 1
			counts[k] = counts.get(k, 0) + 1
		var n := counts.size()
		if n < 2 or n >= parts.size() or missing * 2 > parts.size():
			continue
		var score := float(n) * (1.0 - float(missing) / parts.size())
		if mode == 2 or mode == 1:
			score *= 1.5
		if score > best_score:
			best_score = score
			best_mode = mode
	return best_mode


func _part_label(m: Dictionary, i: int, group: String) -> String:
	if m.part_mode == 0 and m.parts[i].has("slabel") and _smart_useful(m.parts):
		var sl: String = m.parts[i].slabel
		return sl if sl != "" else String(m.parts[i].name)
	var nm: String = m.parts[i].name
	if nm.begins_with(group) and nm.length() > group.length() + 1:
		nm = nm.substr(group.length()).lstrip(":|._- ")
	return nm


func _hidden_parts(m: Dictionary) -> Array:
	var out := []
	for p in m.get("parts", []):
		if not (p.node as Node3D).visible:
			out.append(p.path)
	return out


func _apply_hidden_parts(m: Dictionary, hidden: Array) -> void:
	for p in m.get("parts", []):
		(p.node as Node3D).visible = not hidden.has(p.path)


func _loadout_file(m: Dictionary) -> String:
	return _profile_path("loadouts/%s.json" % (m.path as String).get_file().get_basename().validate_filename())


func _read_loadouts(m: Dictionary) -> Dictionary:
	var txt := FileAccess.get_file_as_string(_loadout_file(m))
	var d = JSON.parse_string(txt) if txt != "" else null
	return d if d is Dictionary else {}


func _write_loadouts(m: Dictionary, d: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(_profile_path("loadouts"))
	var f := FileAccess.open(_loadout_file(m), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d, "\t"))


func _shuffle_parts(m: Dictionary) -> void:
	for g in _part_groups(m):
		var idxs: Array = g[1]
		var pick: int = idxs[randi() % idxs.size()]
		for i in idxs:
			(m.parts[i].node as Node3D).visible = i == pick


func _build_parts_tab() -> void:
	UIKit.clear(parts_box)
	UIKit.header(parts_box, "Parts & loadouts")
	if sel_model < 0 or sel_model >= models.size():
		UIKit.note(parts_box, "Select a model first.")
		return
	var m: Dictionary = models[sel_model]
	var parts: Array = m.get("parts", [])
	if parts.size() < 2:
		UIKit.note(parts_box, "This model is a single piece. Export a model with all its pieces (every region and permutation ticked) and they'll show up here to mix and match.")
		return
	var shown := 0
	for p in parts:
		if (p.node as Node3D).visible:
			shown += 1
	UIKit.note(parts_box, "%s — %d pieces, %d showing." % [m.name, parts.size(), shown])
	UIKit.option(parts_box, "Group pieces", PART_MODES, m.part_mode, func(i: int) -> void:
		m.part_mode = i
		_build_parts_tab())
	var r := UIKit.row(parts_box)
	UIKit.button(r, "Show all", func() -> void:
		_apply_hidden_parts(m, [])
		_build_parts_tab())
	UIKit.button(r, "Hide all", func() -> void:
		for p in parts:
			(p.node as Node3D).visible = false
		_build_parts_tab())
	UIKit.button(r, "Shuffle", func() -> void:
		_shuffle_parts(m)
		_build_parts_tab())
	r = UIKit.row(parts_box)
	UIKit.button(r, "First of each", func() -> void:
		for g in _part_groups(m):
			for k in (g[1] as Array).size():
				(m.parts[g[1][k]].node as Node3D).visible = k == 0
		_build_parts_tab())
	UIKit.button(r, "Expand all", func() -> void:
		for g in _part_groups(m):
			m.part_open[g[0]] = true
		_build_parts_tab())
	UIKit.button(r, "Collapse all", func() -> void:
		m.part_open.clear()
		_build_parts_tab())

	# Saved loadouts
	UIKit.header(parts_box, "Saved loadouts")
	var saved := _read_loadouts(m)
	var names: Array = saved.keys()
	names.sort()
	if names.size() > 0:
		var pick := [0]
		r = UIKit.row(parts_box)
		var o := OptionButton.new()
		for n in names:
			o.add_item(n)
		o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		o.item_selected.connect(func(i: int) -> void: pick[0] = i)
		r.add_child(o)
		UIKit.button(r, "Wear", func() -> void:
			_apply_hidden_parts(m, saved[names[pick[0]]])
			_build_parts_tab())
		UIKit.button(r, "Delete", func() -> void:
			saved.erase(names[pick[0]])
			_write_loadouts(m, saved)
			_build_parts_tab())
	r = UIKit.row(parts_box)
	var name_edit := LineEdit.new()
	name_edit.placeholder_text = "Loadout name…"
	name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(name_edit)
	var save_cb := func(_t := "") -> void:
		var n := name_edit.text.strip_edges()
		if n == "":
			_status("Type a name for the loadout first.")
			return
		saved[n] = _hidden_parts(m)
		_write_loadouts(m, saved)
		_status("Saved loadout '%s'" % n)
		_build_parts_tab()
	name_edit.text_submitted.connect(save_cb)
	UIKit.button(r, "Save current", save_cb)

	# Pieces by group
	UIKit.header(parts_box, "Pieces")
	var filt := LineEdit.new()
	filt.placeholder_text = "Find a piece…"
	filt.clear_button_enabled = true
	filt.text = parts_filter
	parts_box.add_child(filt)
	filt.text_changed.connect(func(t: String) -> void:
		parts_filter = t
		_build_parts_tab.call_deferred())
	var f := parts_filter.strip_edges().to_lower()
	for g in _part_groups(m):
		var gname: String = g[0]
		var idxs: Array = g[1]
		var match_idxs := []
		for i in idxs:
			if f == "" or (m.parts[i].name as String).to_lower().contains(f) or gname.to_lower().contains(f):
				match_idxs.append(i)
		if match_idxs.is_empty():
			continue
		var on := 0
		for i in idxs:
			if (m.parts[i].node as Node3D).visible:
				on += 1
		var open: bool = m.part_open.get(gname, f != "")
		var gr := UIKit.row(parts_box)
		var tog := Button.new()
		tog.text = ("▼ " if open else "▶ ") + "%s  (%d/%d)" % [gname, on, idxs.size()]
		tog.flat = true
		tog.alignment = HORIZONTAL_ALIGNMENT_LEFT
		tog.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tog.pressed.connect(func() -> void:
			m.part_open[gname] = not open
			_build_parts_tab())
		gr.add_child(tog)
		# One-of picker for the slot
		var o := OptionButton.new()
		o.custom_minimum_size.x = 150
		o.fit_to_longest_item = false
		o.add_item("(mixed)" if on > 1 else ("(none)" if on == 0 else "—"))
		o.add_item("None")
		o.add_item("All")
		for i in idxs:
			o.add_item(_part_label(m, i, gname))
		var cur := 0
		if on == 1:
			for k in idxs.size():
				if (m.parts[idxs[k]].node as Node3D).visible:
					cur = k + 3
		o.select(cur)
		o.item_selected.connect(func(sel: int) -> void:
			for k in idxs.size():
				var vis := sel == 2 or (sel >= 3 and k == sel - 3)
				(m.parts[idxs[k]].node as Node3D).visible = vis
			_build_parts_tab())
		gr.add_child(o)
		if not open:
			continue
		var box := VBoxContainer.new()
		var mc := MarginContainer.new()
		mc.add_theme_constant_override("margin_left", 18)
		mc.add_child(box)
		parts_box.add_child(mc)
		for i in match_idxs:
			var node: Node3D = m.parts[i].node
			var c := UIKit.check(box, _part_label(m, i, gname), node.visible, func(b: bool) -> void:
				node.visible = b)
			c.tooltip_text = m.parts[i].path


# =========================================================================
# Drag & drop, save / load
# =========================================================================

func _on_files_dropped(files: PackedStringArray) -> void:
	for f in files:
		var ext := f.get_extension().to_lower()
		if ext in MODEL_EXTS:
			_load_model_file(f)
		elif ext in IMAGE_EXTS:
			_load_hdri(f)
		elif ext == "json":
			_load_scene(f)


func _capture_poses(m: Dictionary) -> Array:
	var out := []
	for s in m.skeletons:
		var skel := s as Skeleton3D
		var arr := []
		for b in skel.get_bone_count():
			var q := skel.get_bone_pose_rotation(b)
			var p := skel.get_bone_pose_position(b)
			arr.append([skel.get_bone_name(b), q.x, q.y, q.z, q.w, p.x, p.y, p.z])
		out.append(arr)
	return out


## The pose settings behind a character's pose (preset, head turn, hands, face, hand-moved joints), so a
## loaded scene can be re-posed (turning the head) without losing the pose.
const POSE_STATE_KEYS := ["base_pose", "lion_game_expr", "pose_dict", "pose_name", "pose_mix", "hand_l", "hand_r", "hand_amt", "look_cam", "head_add", "expr", "expr_amt", "jaw", "eye", "manual_pose", "anim_frame", "expr_custom"]


func _pose_state(m: Dictionary) -> Dictionary:
	var out := {}
	for k in POSE_STATE_KEYS:
		if m.has(k):
			out[k] = m[k]
	return out


func _restore_pose_state(m: Dictionary, txt: String) -> void:
	var ps = str_to_var(txt) if txt != "" else null
	if ps is Dictionary and not (ps as Dictionary).is_empty():
		for k in ps:
			m[k] = ps[k]
		if not m.has("base_pose"):
			_keep_loaded_pose(m)
		return
	_keep_loaded_pose(m)


## A loaded pose that no pose settings describe (a scene saved before they were kept, a frame from an
## animation, joints posed by hand): kept exactly as the base the head / hands / face tweaks build on,
## so touching any pose control no longer throws the pose away.
func _keep_loaded_pose(m: Dictionary) -> void:
	var skel := _main_skeleton(m)
	if skel == null or not (m.get("pose_dict", {}) as Dictionary).is_empty():
		return
	var rest_like := true
	for b in skel.get_bone_count():
		if not skel.get_bone_pose_rotation(b).is_equal_approx(skel.get_bone_rest(b).basis.get_rotation_quaternion()):
			rest_like = false
			break
	if rest_like:
		return
	m["base_pose"] = _capture_poses(m)
	m.erase("anim_frame")


func _apply_poses(m: Dictionary, poses: Array) -> void:
	for si in mini(poses.size(), m.skeletons.size()):
		var skel: Skeleton3D = m.skeletons[si]
		var arr: Array = poses[si]
		for ei in arr.size():
			var e: Array = arr[ei]
			var b := ei if ei < skel.get_bone_count() and skel.get_bone_name(ei) == String(e[0]) else skel.find_bone(e[0])
			if b < 0:
				continue
			skel.set_bone_pose_rotation(b, Quaternion(e[1], e[2], e[3], e[4]).normalized())
			skel.set_bone_pose_position(b, Vector3(e[5], e[6], e[7]))


func _enc(v):
	if v is Color:
		return "color:" + (v as Color).to_html(true)
	return v


func _dec(v):
	if v is String and (v as String).begins_with("color:"):
		return Color.html((v as String).substr(6))
	return v


func _tints_json(m: Dictionary) -> Dictionary:
	var out := {}
	var t: Dictionary = m.get("tints", {})
	for k in t:
		out[k] = _enc(t[k])
	return out


func _rel_build(m: Dictionary) -> Dictionary:
	var out := {}
	for slot in m.get("build", {}):
		out[slot] = _rel_lib(m.build[slot])
	return out


func _scene_asset_hints(asset: String, scene_path: String) -> Dictionary:
	var absolute := asset.replace("\\", "/").simplify_path()
	if not absolute.is_absolute_path():
		return {}
	var hints := {}
	var library_path := _rel_lib(absolute)
	if library_path != absolute:
		hints["library"] = library_path
	var scene_dir := scene_path.get_base_dir().replace("\\", "/").rstrip("/") + "/"
	if absolute.to_lower().begins_with(scene_dir.to_lower()):
		hints["beside"] = absolute.substr(scene_dir.length())
	var studio_dir := _studio_data_dir().replace("\\", "/") + "/"
	if absolute.to_lower().begins_with(studio_dir.to_lower()):
		hints["studio"] = absolute.substr(studio_dir.length())
	return hints


## Try the saved filename first, then locations that survive a studio or library move.
func _scene_asset(asset: String, hints: Dictionary, scene_path: String) -> String:
	if asset == "":
		return ""
	var saved := asset.replace("\\", "/")
	if saved.is_absolute_path() and FileAccess.file_exists(saved):
		return saved
	var candidates := []
	var scene_dir := scene_path.get_base_dir()
	if not saved.is_absolute_path():
		candidates.append(scene_dir.path_join(saved))
	if hints.has("beside"):
		candidates.append(scene_dir.path_join(String(hints.beside)))
	if hints.has("studio"):
		candidates.append(_studio_data_dir().path_join(String(hints.studio)))
	if hints.has("library"):
		candidates.append(_abs_lib(String(hints.library)))
	# Older scene files only have an absolute path. Recover the library-relative part
	# when the path was saved from a studio's original models folder.
	var marker := saved.to_lower().find("/models/")
	if marker >= 0 and library_dir != "":
		candidates.append(_abs_lib(saved.substr(marker + "/models/".length())))
	for candidate in candidates:
		if FileAccess.file_exists(candidate):
			return candidate
	return ""


func _save_scene(path: String) -> void:
	if path.get_extension().to_lower() != "json":
		path += ".json"
	var ms := []
	# pieces worn through the character creator are rebuilt from the character's build, not saved
	var saved := []
	for m in models:
		if not (m.get("bg3_slot_of") is Dictionary and models.has(m.bg3_slot_of)):
			saved.append(m)
	for m in saved:
		var n: Node3D = m.node
		var cc := {}
		if m.get("bg3_built", false):
			var enc_t := {}
			for k in (m.get("cloth_tints", {}) as Dictionary):
				enc_t[k] = _enc(m.cloth_tints[k])
			var enc_l := {}
			for k in (m.get("dune_look", {}) as Dictionary):
				enc_l[k] = _enc(m.dune_look[k])
			cc = {"kit": m.get("kit", ""), "game": m.get("game", ""), "build": _rel_build(m), "cloth_tints": enc_t, "dune_look": enc_l,
				"shape": m.get("shape", {}), "fur": m.get("fur", {}), "muscle": m.get("muscle", {}), "beast": m.get("beast", {}),
				"erased": m.get("erased", {}), "mesh_paint": m.get("mesh_paint", {}), "wep_scale": m.get("wep_scale", 1.0)}
		ms.append({
			"cc": cc,
			"path": m.path, "name": m.name,
			"pos": [n.position.x, n.position.y, n.position.z],
			"rot": [n.rotation_degrees.x, n.rotation_degrees.y, n.rotation_degrees.z],
			"scale": n.scale.x, "scale3": [n.scale.x, n.scale.y, n.scale.z], "poses": _capture_poses(m), "pose_state": var_to_str(_pose_state(m)),
			"image_plane": _image_plane_json(m),
			"hidden_parts": _hidden_parts(m), "part_mode": m.part_mode,
			"tints": _tints_json(m),
			"solid": m.get("solid", false),
			"texture_path": m.get("texture_path", ""),
			"build": _rel_build(m),
			"game": m.get("game", ""),
			"scenery": m.get("scenery", false),
			"prop": m.get("prop", false),
			"role": m.get("role", ""),
			"map": m.get("map", false),
			"map_src": m.get("map_src", ""),
			"asset_hints": {
				"model": _scene_asset_hints(m.path, path),
				"map": _scene_asset_hints(m.get("map_src", ""), path),
				"texture": _scene_asset_hints(m.get("texture_path", ""), path),
			},
			"deleted_parts": m.get("deleted_parts", []),
			"attach": {"to": saved.find(m.attach.to), "key": m.attach.key, "xf": var_to_str(n.transform)} if m.has("attach") else {},
		})
	var ls := []
	for d in lights:
		var l: Light3D = d.node
		ls.append({
			"type": d.type, "name": d.name, "az": d.az, "el": d.el, "dist": d.dist, "height": d.height,
			"soft": d.soft, "color": _enc(l.light_color), "energy": l.light_energy,
			"reach": d.reach, "glow_size": d.glow_size, "glow_opacity": d.glow_opacity,
			"pose_offset": var_to_str(d.pose_offset) if d.has("pose_offset") else "",
			"angle": (l as SpotLight3D).spot_angle if l is SpotLight3D else 30.0,
			"feather": (l as SpotLight3D).spot_angle_attenuation if l is SpotLight3D else 1.0,
			"shadows": l.shadow_enabled, "enabled": l.visible,
			"shape": d.get("shape", 0), "grad": d.get("grad", 0),
			"grad_a": _enc(d.get("grad_a", Color.WHITE)), "grad_b": _enc(d.get("grad_b", Color(0.3, 0.4, 1.0))),
		})
	var es := {}
	for k in env_state:
		es[k] = _enc(env_state[k])
	var data := {"version": 2, "models": ms, "lights": ls, "env": es, "view": view_state, "camera": (_shots_json()[shot_i] as Dictionary).get("cam", cam.to_dict()), "bookmarks": _bookmarks_json(),
		"shots": _shots_json(), "shot_i": shot_i, "work": work_state if cam_mode == "shot" else _cam_state(),
		"map_axis": map_axis, "background": bg_state,
		"asset_hints": {
			"background": _scene_asset_hints(bg_state.path, path),
			"hdri": _scene_asset_hints(env_state.hdri_path, path),
		}}
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		_status("Couldn't write " + path)
		return
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	_status("Saved scene → " + path)


# ---- Scenes placed into a map ------------------------------------------------------------------------
var placed_groups := []   # [{name, members: [model], base: [Transform3D], pivot0, pos, off, yaw}]


func _has_loaded_map() -> bool:
	for m in models:
		if m.get("map", false) and is_instance_valid(m.node):
			return true
	return false


## Where the camera is looking on the map: the first surface straight ahead of the camera (when the map
## has collision), else the orbit centre.
func _look_point() -> Vector3:
	var c := get_viewport().get_camera_3d()
	if c != null:
		var from := c.global_position
		var to := from - c.global_transform.basis.z * 2000.0
		var space := c.get_world_3d().direct_space_state
		if space != null:
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to))
			if not hit.is_empty():
				return hit.position
	return cam.target


## The look point, set down on the ground below it when the map has a floor there.
func _scene_drop_point() -> Vector3:
	var p := _look_point()
	var g = _ground_below(p + Vector3.UP * 2.0)
	return g if g != null else p


func _place_loaded_scene(path: String, old_models: Array) -> void:
	var members := []
	for m in models:
		if old_models.has(m) or m.has("attach") or m.get("map", false) or not is_instance_valid(m.node):
			continue
		members.append(m)
	if members.is_empty():
		return
	var c := Vector3.ZERO
	var lo := INF
	for m in members:
		var p := (m.node as Node3D).global_position
		c += p
		lo = minf(lo, p.y)
	c /= float(members.size())
	var grp := {"name": path.get_file().get_basename(), "members": members, "base": [], "pivot0": Vector3(c.x, lo, c.z),
		"pos": _scene_drop_point(), "off": Vector3.ZERO, "yaw": 0.0}
	for m in members:
		grp.base.append((m.node as Node3D).global_transform)
	placed_groups.append(grp)
	_apply_scene_group(grp)


func _apply_scene_group(grp: Dictionary) -> void:
	var xf := Transform3D(Basis(), grp.pos + grp.off) * Transform3D(Basis(Vector3.UP, deg_to_rad(float(grp.yaw))), Vector3.ZERO) * Transform3D(Basis(), -grp.pivot0)
	for i in (grp.members as Array).size():
		var m: Dictionary = grp.members[i]
		if not is_instance_valid(m.get("node")):
			continue
		(m.node as Node3D).global_transform = xf * (grp.base[i] as Transform3D)
	_bump_live()


func _placed_scenes_ui(box: Control) -> void:
	placed_groups = placed_groups.filter(func(g) -> bool: return (g.members as Array).any(func(m) -> bool: return models.has(m)))
	if placed_groups.is_empty():
		UIKit.note(box, "Load a game map, look at a spot, then Load scene: the scene is placed there (the map stays). It then shows up here to move or turn as a whole.")
		return
	for grp in placed_groups:
		UIKit.note(box, "%s (%d models)" % [grp.name, (grp.members as Array).size()])
		var r := UIKit.row(box)
		UIKit.button(r, "Move here (where I'm looking)", func() -> void:
			grp.pos = _scene_drop_point()
			grp.off = Vector3.ZERO
			_apply_scene_group(grp)
			_build_world_quick())
		UIKit.button(r, "Remove scene", func() -> void:
			for m in (grp.members as Array).duplicate():
				var i := models.find(m)
				if i >= 0:
					_delete_model(i)
			placed_groups.erase(grp)
			_rebuild_all_tabs())
		var o: Vector3 = grp.off
		for ax in [["Left / right (m)", 0], ["Up / down (m)", 1], ["Forward / back (m)", 2]]:
			UIKit.slider(box, ax[0], -20.0, 20.0, 0.05, o[ax[1]], func(v: float) -> void:
				var oo: Vector3 = grp.off
				oo[ax[1]] = v
				grp.off = oo
				_apply_scene_group(grp))
		UIKit.slider(box, "Turn (degrees)", -180.0, 180.0, 1.0, float(grp.yaw), func(v: float) -> void:
			grp.yaw = v
			_apply_scene_group(grp))


func _load_scene(path: String) -> void:
	var txt := FileAccess.get_file_as_string(path)
	var data = JSON.parse_string(txt)
	if not (data is Dictionary):
		_status("Not a valid scene file: " + path.get_file())
		return
	# with a game map loaded, a scene is placed into the map where you're looking (keeping the map,
	# its lighting and camera) instead of replacing everything
	var place := _has_loaded_map()
	var old_models := models.duplicate()
	if not place:
		for m in models:
			(m.node as Node).queue_free()
		models.clear()
		sel_model = -1
		sel_bone = -1
		_clear_lights()

	var missing: Array[String] = []
	var hints: Dictionary = data.get("asset_hints", {})
	if not place:
		var es: Dictionary = data.get("env", {})
		env_state.hdri_path = ""
		hdri_tex = null
		for k in es:
			env_state[k] = _dec(es[k])
		for k in ["sky_source", "tonemap", "backdrop"]:
			env_state[k] = int(env_state[k])
		var saved_hdri := String(env_state.hdri_path)
		if saved_hdri != "":
			var hdri := _scene_asset(saved_hdri, hints.get("hdri", {}), path)
			var img := Image.load_from_file(hdri) if hdri != "" else null
			if img != null and not img.is_empty():
				hdri_tex = ImageTexture.create_from_image(img)
				env_state.hdri_path = hdri
			else:
				missing.append("HDRI " + saved_hdri.get_file())

		var background: Dictionary = data.get("background", {})
		bg_state = {"path": "", "show": true, "fit": 0, "bright": 1.0}
		var saved_bg := String(background.get("path", ""))
		if saved_bg != "":
			var bg_path := _scene_asset(saved_bg, hints.get("background", {}), path)
			if bg_path != "" and _load_bg(bg_path, false):
				bg_state.show = background.get("show", true)
				bg_state.fit = clampi(int(background.get("fit", 0)), 0, 2)
				bg_state.bright = float(background.get("bright", 1.0))
			else:
				missing.append("background " + saved_bg.get_file())
		_update_bg()
		var vs: Dictionary = data.get("view", {})
		for k in vs:
			view_state[k] = vs[k]
		view_state.aspect = clampi(int(vs.get("aspect", 2)), 0, custom_canvas_index)
		view_state.canvas_width_in = _valid_canvas_inches(vs.get("canvas_width_in"), DEFAULT_CANVAS_WIDTH_IN)
		view_state.canvas_height_in = _valid_canvas_inches(vs.get("canvas_height_in"), DEFAULT_CANVAS_HEIGHT_IN)
		for k in ["guide", "capture_scale"]:
			view_state[k] = int(view_state[k])

		map_axis = clampi(int(data.get("map_axis", 0)), 0, MAP_AXES.size() - 1)
	var pending_attach := []
	var loaded_models := {}
	var saved_models: Array = data.get("models", [])
	for saved_index in saved_models.size():
		var md: Dictionary = saved_models[saved_index]
		var saved_path := String(md.path)
		var model_hints: Dictionary = md.get("asset_hints", {})
		var before := models.size()
		var asset_name := saved_path.get_file()
		if md.get("map", false) or saved_path.begins_with("builtin:map:"):
			if place:
				continue   # keep the map that's loaded
			var saved_map := String(md.get("map_src", ""))
			if saved_map == "":
				saved_map = saved_path.trim_prefix("builtin:map:")
			asset_name = saved_map.get_file()
			var map_path := _scene_asset(saved_map, model_hints.get("map", {}), path)
			if map_path != "":
				_load_map(map_path, false)
		elif not (md.get("cc", {}) as Dictionary).is_empty():
			# a character from the game-style creator (BG3 / Dune): rebuilt piece by piece
			var cc: Dictionary = md.cc
			var bd := {}
			for slot in cc.get("build", {}):
				var bp := _abs_lib(String(cc.build[slot]))
				if FileAccess.file_exists(bp.get_slice("::", 0)) or bp.begins_with("mod://"):
					bd[slot] = bp
				else:
					missing.append("character part " + String(cc.build[slot]).get_file())
			var ci := _bg3_new_character(String(cc.kit), String(cc.game), bd, String(md.name))
			if ci >= 0:
				var cm: Dictionary = models[ci]
				if cc.get("erased") is Dictionary:
					cm["erased"] = (cc.erased as Dictionary).duplicate(true)
				if cc.has("wep_scale"):
					cm["wep_scale"] = float(cc.wep_scale)
					_bg3_apply_wep_scale(cm)
				if cc.get("mesh_paint") is Dictionary:
					cm["mesh_paint"] = (cc.mesh_paint as Dictionary).duplicate(true)
					_bg3_apply_cloth_tints(cm)
					for sl in cm.build:
						_replay_erases(cm, String(sl))
					_bg3_hide_covered_body(cm)
				for key in ["cloth_tints", "dune_look"]:
					var dec := {}
					for k in (cc.get(key, {}) as Dictionary):
						dec[k] = _dec(cc[key][k])
					cm[key] = dec
				_bg3_apply_cloth_tints(cm)
				if _is_dune_game(String(cc.game)) or _is_dd2_game(String(cc.game)):
					_dune_apply_look(cm)
				if cc.get("muscle") is Dictionary:
					cm["muscle"] = (cc.muscle as Dictionary).duplicate()
				if cc.get("fur") is Dictionary:
					cm["fur"] = (cc.fur as Dictionary).duplicate()
				if cc.get("beast") is Dictionary:
					cm["beast"] = (cc.beast as Dictionary).duplicate()
					_bg3_beast_reload(cm)
				if _is_dd2_game(String(cc.game)):
					_dd2_apply_look(cm)
				if cc.get("shape") is Dictionary:
					cm["shape"] = (cc.shape as Dictionary).duplicate()
					# the saved transform already holds the height
					cm["shape_h"] = 1.0 + 0.12 * float(cm.shape.get("height", 0.0))
					_apply_shape(cm)
				models.erase(cm)
				models.append(cm)   # the character itself is the newest model (its pieces came first)
		elif saved_path.begins_with("build:"):
			var bd := {}
			for slot in md.get("build", {}):
				var bp := _abs_lib(md.build[slot])
				if FileAccess.file_exists(bp):
					bd[slot] = bp
				else:
					missing.append("character part " + String(md.build[slot]).get_file())
			_new_character(saved_path.trim_prefix("build:"), bd, md.name, md.get("game", ""))
		elif saved_path.begins_with("builtin:"):
			_add_builtin(saved_path)
		else:
			var model_path := _scene_asset(saved_path, model_hints.get("model", {}), path)
			if model_path != "":
				_load_model_file(model_path)
		if models.size() == before:
			missing.append("model " + asset_name)
			continue
		var m: Dictionary = models[-1]
		loaded_models[saved_index] = m
		m.name = md.name
		m["scenery"] = md.get("scenery", false)
		m["prop"] = md.get("prop", false)
		m["role"] = md.get("role", "")
		if m.get("map", false):
			m["scenery"] = true
			m["parts"] = []
		m["deleted_parts"] = md.get("deleted_parts", [])
		_apply_deleted_parts(m)
		if not (md.get("attach", {}) as Dictionary).is_empty():
			pending_attach.append([m, md.attach])
		var n: Node3D = m.node
		n.position = Vector3(md.pos[0], md.pos[1], md.pos[2])
		n.rotation_degrees = Vector3(md.rot[0], md.rot[1], md.rot[2])
		n.scale = Vector3.ONE * float(md.scale)
		var s3 = md.get("scale3")
		if s3 is Array and s3.size() == 3:
			n.scale = Vector3(float(s3[0]), float(s3[1]), float(s3[2]))
		if md.get("image_plane") is Dictionary and not (md.image_plane as Dictionary).is_empty() and m.has("image_plane"):
			for k in md.image_plane:
				m.image_plane[k] = md.image_plane[k]
			_image_plane_rebuild(m)
		_apply_poses(m, md.poses)
		_restore_pose_state(m, String(md.get("pose_state", "")))
		m.part_mode = int(md.get("part_mode", 0))
		_apply_hidden_parts(m, md.get("hidden_parts", []))
		var saved_texture := String(md.get("texture_path", ""))
		if saved_texture != "":
			var texture_path := _scene_asset(saved_texture, model_hints.get("texture", {}), path)
			if texture_path == "" or (texture_path != m.get("texture_path", "") and not _set_model_texture(m, texture_path)):
				missing.append("texture " + saved_texture.get_file())
		m["solid"] = md.get("solid", m.get("solid", false))
		var tints: Dictionary = md.get("tints", {})
		m["tints"] = {}
		for t in tints:
			m.tints[t] = _dec(tints[t])
		if m.solid or not tints.is_empty():
			_repaint(m)

	for pa in pending_attach:
		var ti: int = int(pa[1].get("to", -1))
		if loaded_models.has(ti) and String(pa[1].key) in ["sync", "head"] and _bone_sync_attach(pa[0], loaded_models[ti]):
			pa[0]["prop"] = true
			continue
		if loaded_models.has(ti) and _attach_prop(pa[0], loaded_models[ti], pa[1].key):
			var xv = str_to_var(String(pa[1].get("xf", "")))
			if xv is Transform3D:
				(pa[0].node as Node3D).transform = xv
	if place:
		_place_loaded_scene(path, old_models)
	for ld in (data.get("lights", []) if not place else []):
		var d := _add_light(ld.type, ld.name, ld.az, ld.el, ld.dist, _dec(ld.color), ld.energy, ld.height, ld.angle, ld.soft)
		d.reach = maxf(0.01, float(ld.get("reach", d.reach)))
		d.glow_size = maxf(0.0, float(ld.get("glow_size", 0.0)))
		d.glow_opacity = clampf(float(ld.get("glow_opacity", 0.65)), 0.0, 1.0)
		var saved_pose := String(ld.get("pose_offset", ""))
		if not saved_pose.is_empty():
			var offset = str_to_var(saved_pose)
			if offset is Transform3D and offset.is_finite():
				d["pose_offset"] = offset
		_place_light(d)
		var l: Light3D = d.node
		l.shadow_enabled = ld.get("shadows", true)
		l.visible = ld.get("enabled", true)
		if l is SpotLight3D:
			(l as SpotLight3D).spot_angle_attenuation = ld.get("feather", 0.6)
		d["shape"] = int(ld.get("shape", 0))
		d["grad"] = int(ld.get("grad", 0))
		if ld.has("grad_a"):
			d["grad_a"] = _dec(ld.grad_a)
			d["grad_b"] = _dec(ld.grad_b)
		if int(d.shape) > 0 or int(d.grad) > 0:
			_update_light_look(d)
	sel_light = 0 if lights.size() > 0 else -1
	if not place:
		cam.from_dict(data.get("camera", {}))
		_shots_from(data)
		_bookmarks_from(data.get("bookmarks", []))
		_set_clay(view_state.clay)
		_apply_env()
		_apply_camera()
		sel_model = 0 if models.size() > 0 else -1
	_rebuild_all_tabs()
	if place and missing.is_empty():
		_status("Placed scene %s into the map where you're looking. Move or turn it as a whole under World → Placed scenes." % path.get_file())
	elif missing.is_empty():
		_status("Loaded scene " + path.get_file())
	else:
		_status("Loaded scene with missing or unreadable assets: " + ", ".join(missing))


# =========================================================================
# Pieces that belong to a body: its own head, hair, shoes. Read from the game's data when the export
# folder has a _companions.json (Spider-Man 2: the game's outfit loadouts and actors), otherwise
# matched by folder (a head/ or heads/ folder beside the body — Spider-Man) or by name (a head named
# after the body — Fortnite's F_MED_X body and F_MED_X_Head_01).
# =========================================================================

var companion_index := {}      # folder -> parts dict from its _companions.json, or null
const COMPANION_LABELS := {"head": "Head", "hair": "Hair", "shoes": "Shoes", "outfit": "Outfit"}


func _companion_index_for(path: String) -> Array:
	var d := path.replace("\\", "/").get_base_dir()
	for _k in 8:
		if not companion_index.has(d):
			var f := d.path_join("_companions.json")
			var parsed = JSON.parse_string(FileAccess.get_file_as_string(f)) if FileAccess.file_exists(f) else null
			companion_index[d] = (parsed as Dictionary).get("parts", {}) if parsed is Dictionary else null
		if companion_index[d] != null:
			return [d, companion_index[d]]
		var up := d.get_base_dir()
		if up == d or up == "":
			break
		d = up
	return []


static func _companion_kind(file: String) -> String:
	var s := file.get_file().to_lower()
	if s.contains("hair") or s.begins_with("har_"):
		return "hair"
	if s.contains("head") and not (s.contains("headphone") or s.contains("headset") or s.contains("headband") or s.contains("headlamp")):
		return "head"
	return ""


## [{path, kind}] that go with a model (cached on it).
func _companions_for(m: Dictionary) -> Array:
	if m.has("companions"):
		return m.companions
	var out := []
	var path := String(m.get("path", "")).replace("\\", "/")
	if path != "" and not path.begins_with("builtin:") and not path.begins_with("build:") and FileAccess.file_exists(path):
		var seen := {path: true}
		var idx := _companion_index_for(path)
		if not idx.is_empty():
			var rel := path.trim_prefix(String(idx[0]) + "/")
			for e in (idx[1] as Dictionary).get(rel, []):
				var p := String(idx[0]).path_join(String(e.get("path", "")))
				if FileAccess.file_exists(p) and not seen.has(p):
					seen[p] = true
					out.append({"path": p, "kind": String(e.get("kind", "head"))})
		if out.is_empty():
			out = _companions_by_name(path, m, seen)
	m["companions"] = out
	return out


func _companions_by_name(path: String, m: Dictionary, seen: Dictionary) -> Array:
	var out := []
	if _companion_kind(path) != "":
		return out     # it is a head / hair piece itself
	var dir := path.get_base_dir()
	var char_dir := dir
	if dir.get_file().to_lower() in ["meshes", "mesh", "export", "exports", "skeletalmeshes", "skeletalmesh", "models"]:
		char_dir = dir.get_base_dir()
	# 1) a head / hair folder beside the body (Spider-Man: hero_x/head/, npc_x/heads/, heads/prop_hair/)
	for sub in DirAccess.get_directories_at(char_dir):
		var low := String(sub).to_lower()
		if low in ["head", "heads", "hair", "hairs", "face", "faces"]:
			var found := []
			_scan_dir_into(char_dir.path_join(sub), 0, found)
			for f in found:
				var k := _companion_kind(f)
				if k == "":
					k = "hair" if low.begins_with("hair") else "head"
				_companion_add(out, seen, String(f).replace("\\", "/"), k)
	# 2) a head named after the body somewhere in the same game (Fortnite)
	if out.is_empty():
		var cores := _body_name_cores(path, m)
		var game := _library_game_of(path)
		if not cores.is_empty() and game != "":
			for f in _game_file_list(game):
				var fl := String(f).replace("\\", "/")
				var k := _companion_kind(fl)
				if k == "":
					continue
				var name := fl.get_file().to_lower()
				var folder := fl.get_base_dir().to_lower()
				for c in cores:
					if name.contains(c) or folder.get_file().contains(c) or folder.get_base_dir().get_file().contains(c):
						_companion_add(out, seen, fl, k)
						break
				if out.size() >= 12:
					break
	return out


func _companion_add(out: Array, seen: Dictionary, p: String, kind: String) -> void:
	if seen.has(p):
		return
	seen[p] = true
	out.append({"path": p, "kind": kind})


## Distinctive name parts of a body: "F_MED_Ancient_Gladiator" -> "ancient_gladiator", from the file
## name and its mesh names ("M_MED_DoubleDuty_LOD0" -> "doubleduty").
func _body_name_cores(path: String, m: Dictionary) -> Array:
	var names := [path.get_file().get_basename()]
	if m.get("node") is Node:
		for mi in (m.node as Node).find_children("*", "MeshInstance3D", true, false):
			names.append(String(mi.name))
			if names.size() > 8:
				break
	var pre := RegEx.create_from_string("^(sk_|sm_)?([fm]_(med|sml|lrg|tal|mid)_|[fm]_|cp_)?")
	var suf := RegEx.create_from_string("(_body|_lod\\d*|_mesh|_\\d+|\\d+)+$")
	var generic := ["body", "bodies", "mesh", "default", "base", "character", "player", "outfit", "skin", "male", "female", "medium", "torso"]
	var cores := []
	for n in names:
		var s := String(n).to_lower().replace(" ", "_")
		s = pre.sub(s, "")
		s = suf.sub(s, "")
		if s.length() >= 5 and not (s in generic) and not (s in cores):
			cores.append(s)
	return cores


func _companions_section(box: Control, m: Dictionary) -> void:
	var items := _companions_for(m)
	if items.is_empty():
		return
	var inscene := {}
	for o in models:
		inscene[String(o.get("path", "")).replace("\\", "/")] = true
	for p in m.get("companions_added", []):
		inscene[String(p)] = true
	var parts := []
	var outfits := []
	for it in items:
		if inscene.has(String(it.path)):
			continue
		if it.kind == "outfit":
			outfits.append(it)
		else:
			parts.append(it)
	var rigged := not (m.get("skeletons", []) as Array).is_empty()
	if parts.is_empty() and (outfits.is_empty() or rigged):
		return
	UIKit.header(box, "Goes with %s" % m.name)
	if not rigged and not outfits.is_empty():
		UIKit.note(box, "This export of %s has no skeleton, so a head can't follow it. These outfits of the same character are rigged — load one and its head comes with it:" % m.name)
		var go := _grid(box, 2)
		for it in outfits.slice(0, 12):
			var ob := Button.new()
			ob.text = _model_label(String(it.path))
			ob.tooltip_text = String(it.path).get_file()
			ob.clip_text = true
			ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var op := String(it.path)
			ob.pressed.connect(func() -> void: _load_with_companions(op))
			go.add_child(ob)
	if parts.is_empty():
		return
	var g := _grid(box, 2)
	for it in parts.slice(0, 16):
		var b := Button.new()
		b.text = "%s: %s" % [COMPANION_LABELS.get(String(it.kind), "Piece"), _model_label(String(it.path))]
		b.tooltip_text = "Add %s — it snaps onto %s and follows every pose.\n%s" % [String(it.path).get_file(), m.name, it.path]
		b.clip_text = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var item: Dictionary = it
		b.pressed.connect(func() -> void:
			_add_companion(m, item)
			_rebuild_all_tabs())
		g.add_child(b)
	var kinds := {}
	for it in parts:
		kinds[it.kind] = true
	if parts.size() > 1 and kinds.size() > 1:
		var r := UIKit.row(box)
		UIKit.button(r, "Add " + " + ".join(PackedStringArray(kinds.keys().map(func(k): return String(COMPANION_LABELS.get(k, k)).to_lower()))), func() -> void:
			_add_default_companions(m)
			_rebuild_all_tabs())


func _add_companion(m: Dictionary, it: Dictionary) -> void:
	if not models.has(m):
		return
	var added: Array = m.get("companions_added", [])
	added.append(String(it.path))
	m["companions_added"] = added
	sel_model = models.find(m)
	_add_prop(String(it.path), m)
	if models.has(m):
		sel_model = models.find(m)


## The first head, hair and shoes that go with a body.
func _add_default_companions(m: Dictionary) -> int:
	var done := {}
	var n := 0
	for it in _companions_for(m):
		var k := String(it.kind)
		if k == "outfit" or done.has(k) or String(it.path) in m.get("companions_added", []):
			continue
		done[k] = true
		_add_companion(m, it)
		n += 1
	return n


func _load_with_companions(path: String) -> void:
	var before := models.size()
	_load_model_file(path)
	if models.size() <= before:
		return
	var m: Dictionary = models[models.size() - 1]
	sel_model = models.size() - 1
	var n := _add_default_companions(m)
	_rebuild_all_tabs()
	if n > 0:
		_status("Loaded %s with its head — it follows every pose." % m.name)


# =========================================================================
# Related props: for the selected character, the library items from the same game that go
# with it — vehicles/mounts/seats to ride (rigged seat + handlebar bones, or by name), things to
# hold (weapons, shields…), items skinned to the same rig (armour, hair, helmets) to wear, and
# other bodies on the same rig (outfits / skins). Found by reading only the glTF header of each
# file, in the background, cached per game in user://relations/.
# =========================================================================

var rel_info := {}            # game -> {path: {"sig", "joints": PackedStringArray, "humanoid", "seat", "handles"}}
var rel_scan := {"game": "", "running": false, "done": 0, "total": 0}
var rel_thread: Thread
var rel_open := {}            # group label -> expanded?

const REL_GROUPS := [
	["ride", "Ride / sit on"],
	["hold", "Hold / carry"],
	["wear", "Wear (fits the rig)"],
	["outfit", "Same rig — other bodies & outfits"],
]


func _rel_target() -> Dictionary:
	var chars := _character_models()
	if chars.is_empty():
		return {}
	var ch: Dictionary = models[sel_model] if sel_model in chars else models[chars[-1]]
	if String(ch.get("path", "")).begins_with("builtin:"):
		return {}
	return ch


func _related_props_section() -> void:
	var ch := _rel_target()
	if ch.is_empty():
		return
	var game := _library_game_of(ch.path)
	if game == "":
		return
	# Only look when asked: checking a big game folder (BG3 has 9,000+ files) on every
	# selection was costly. The choice is remembered per character for this session.
	var scope: String = ch.get("rel_scope", "")
	if scope == "":
		UIKit.header(quick_box, "Goes with %s" % ch.name)
		UIKit.note(quick_box, "Find vehicles, held items, wearable pieces and other bodies that fit %s?" % ch.name)
		var r0 := UIKit.row(quick_box)
		UIKit.button(r0, "Show from %s" % _game_label(game), func() -> void:
			ch["rel_scope"] = "game"
			_build_quick_tab())
		UIKit.button(r0, "Show from all games", func() -> void:
			ch["rel_scope"] = "all"
			_build_quick_tab())
		return
	var files: Array = []
	if scope == "all":
		for gname in library_games:
			if gname != ROOT_GAME:
				files.append_array(_game_file_list(gname))
		game = "_all"
	else:
		files = _game_file_list(game)
	if not rel_info.has(game):
		_rel_load_cache(game)
	var info: Dictionary = rel_info.get(game, {})
	var missing := 0
	for f in files:
		var e: Dictionary = info.get(f, {})
		if e.is_empty() or String(e.get("sig", "")) != _rel_sig(f):
			missing += 1
	UIKit.header(quick_box, "Goes with %s" % ch.name)
	if missing > 0:
		if not rel_scan.running:
			_rel_start_scan(game, files)
		UIKit.note(quick_box, "Checking %s for items that fit %s… %d / %d files (first time only; Hide to stop showing)." % ["all games" if game == "_all" else _game_label(game), ch.name, int(rel_scan.done), int(rel_scan.total)])
		return
	var gkey := "%s|%d" % [game, int(rel_info.get(game, {}).size())]
	if String(ch.get("rel_groups_key", "")) != gkey:
		ch["rel_groups"] = _related_for(ch, game, files)
		ch["rel_groups_key"] = gkey
	var groups: Dictionary = ch.rel_groups
	var any := false
	for gdef in REL_GROUPS:
		var items: Array = groups.get(gdef[0], [])
		if items.is_empty():
			continue
		any = true
		var key: String = gdef[0]
		var open: bool = rel_open.get(key, key == "ride" or key == "hold")
		var head := Button.new()
		head.text = ("▾ " if open else "▸ ") + "%s (%d)" % [gdef[1], items.size()]
		head.flat = true
		head.alignment = HORIZONTAL_ALIGNMENT_LEFT
		head.pressed.connect(func() -> void:
			rel_open[key] = not open
			_build_quick_tab())
		quick_box.add_child(head)
		if not open:
			continue
		var g := _grid(quick_box, 2)
		for it in items.slice(0, 40):
			var path: String = it[0]
			var b := Button.new()
			b.text = _model_label(path)
			b.tooltip_text = "%s\n%s" % [path.get_file(), it[1]]
			b.clip_text = true
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.pressed.connect(func() -> void: _add_related(ch, path, key))
			g.add_child(b)
		if items.size() > 40:
			UIKit.note(quick_box, "…and %d more — search them with 'Add a prop…'." % (items.size() - 40))
	if not any:
		UIKit.note(quick_box, "Nothing in %s is set up to go with %s (no vehicles, held items or pieces on the same rig)." % ["your library" if game == "_all" else _game_label(game), ch.name])
	var r := UIKit.row(quick_box)
	UIKit.button(r, "Hide", func() -> void:
		ch.erase("rel_scope")
		_build_quick_tab())
	UIKit.button(r, "Re-check files", func() -> void:
		rel_info.erase(game)
		DirAccess.remove_absolute(_rel_cache_path(game))
		rel_info[game] = {}
		_build_quick_tab())


func _add_related(ch: Dictionary, path: String, kind: String) -> void:
	if kind == "outfit":
		_load_model_file(path)
		_rebuild_model_tabs()
		_status("Added %s — it uses %s's rig, so poses carry over exactly." % [path.get_file(), ch.name])
		return
	sel_model = models.find(ch)
	var i := _add_prop(path)
	if i < 0:
		return
	var p: Dictionary = models[i]
	if kind == "ride" and models.has(ch):
		_ride(ch, p)
	_rebuild_model_tabs()


## {kind: [[path, why], ...]} for a character.
func _related_for(ch: Dictionary, game: String, files: Array) -> Dictionary:
	var info: Dictionary = rel_info.get(game, {})
	var bones := {}
	var skel := _main_skeleton(ch)
	if skel:
		for b in skel.get_bone_count():
			bones[skel.get_bone_name(b)] = true
	var out := {}
	for f in files:
		if f == ch.path:
			continue
		var e: Dictionary = info.get(f, {})
		var cls := _classify_asset(f)
		var joints: PackedStringArray = e.get("joints", PackedStringArray())
		var hit := 0
		for j in joints:
			if bones.has(j):
				hit += 1
		var fit := float(hit) / float(joints.size()) if joints.size() > 0 else 0.0
		var kind := ""
		var why := ""
		if bool(e.get("seat", false)) and bool(e.get("handles", false)) and not bool(e.get("humanoid", false)):
			kind = "ride"
			why = "Rigged with a seat and handlebars: the rider is placed on them automatically."
		elif cls.role in ["vehicle", "mount", "seat"] and not bool(e.get("humanoid", false)):
			kind = "ride"
			why = "Looks like a %s by its name." % cls.label
		elif cls.mount != "" and not bool(e.get("humanoid", false)):
			kind = "hold"
			why = "Looks like a %s: it goes to the %s." % [cls.label, String(cls.mount).replace("_", " ")]
		elif joints.size() > 0 and hit >= 3 and f.get_file().to_lower().contains("head") and (bones.has("head") or bones.has("Head") or bones.has("neck") or bones.has("Neck")) and not bool(e.get("humanoid", false)):
			kind = "wear"
			why = "A head for this body: its neck and head bones match (%d shared bones); its face bones come along." % hit
		elif fit >= 0.6 and joints.size() > 0:
			if bool(e.get("humanoid", false)):
				kind = "outfit"
				why = "A whole body on the same rig (%d%% of its bones match)." % int(fit * 100.0)
			else:
				kind = "wear"
				why = "Skinned to the same rig (%d%% of its bones match): it's worn and follows every pose." % int(fit * 100.0)
		if kind == "":
			continue
		if not out.has(kind):
			out[kind] = []
		out[kind].append([f, why])
	for k in out:
		(out[k] as Array).sort_custom(func(a, b) -> bool: return _model_label(a[0]).naturalnocasecmp_to(_model_label(b[0])) < 0)
	return out


static func _rel_sig(path: String) -> String:
	return str(FileAccess.get_modified_time(path))


func _rel_cache_path(game: String) -> String:
	return _profile_path("relations/%s.json" % game.validate_filename())


func _rel_load_cache(game: String) -> void:
	var d := {}
	var f := FileAccess.open(_rel_cache_path(game), FileAccess.READ)
	if f:
		var v = JSON.parse_string(f.get_as_text())
		if v is Dictionary:
			for k in v:
				var e: Dictionary = v[k]
				d[k] = {"sig": String(e.get("sig", "")), "joints": PackedStringArray(String(e.get("joints", "")).split("|", false)),
					"humanoid": bool(e.get("humanoid", false)), "seat": bool(e.get("seat", false)), "handles": bool(e.get("handles", false))}
	rel_info[game] = d


func _rel_save_cache(game: String) -> void:
	DirAccess.make_dir_recursive_absolute(_profile_path("relations"))
	var out := {}
	for k in rel_info.get(game, {}):
		var e: Dictionary = rel_info[game][k]
		out[k] = {"sig": e.sig, "joints": "|".join(e.joints), "humanoid": e.humanoid, "seat": e.seat, "handles": e.handles}
	var f := FileAccess.open(_rel_cache_path(game), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(out))


func _rel_start_scan(game: String, files: Array) -> void:
	if rel_thread and rel_thread.is_started():
		rel_thread.wait_to_finish()
	var info: Dictionary = rel_info.get(game, {})
	var todo := []
	for f in files:
		var e: Dictionary = info.get(f, {})
		if e.is_empty() or String(e.get("sig", "")) != _rel_sig(f):
			todo.append(f)
	rel_scan = {"game": game, "running": true, "done": 0, "total": todo.size()}
	rel_thread = Thread.new()
	rel_thread.start(func() -> void:
		var res := {}
		for f in todo:
			res[f] = _rel_read(f)
			rel_scan.done = int(rel_scan.done) + 1
			if int(rel_scan.done) % 250 == 0:
				call_deferred("_rel_progress")
		call_deferred("_rel_scan_done", game, res))


func _rel_progress() -> void:
	if tabs.current_tab == TAB_PROPS:
		_build_quick_tab()


func _rel_scan_done(game: String, res: Dictionary) -> void:
	if rel_thread:
		rel_thread.wait_to_finish()
	rel_scan.running = false
	if not rel_info.has(game):
		rel_info[game] = {}
	for k in res:
		rel_info[game][k] = res[k]
	_rel_save_cache(game)
	_build_quick_tab()


## Reads only a glTF's JSON header: skin joint names, and whether it's a whole body or has
## seat / handlebar bones. Thread-safe (file reads only).
static func _rel_read(path: String) -> Dictionary:
	var out := {"sig": _rel_sig(path), "joints": PackedStringArray(), "humanoid": false, "seat": false, "handles": false}
	var ext := path.get_extension().to_lower()
	var text := ""
	if ext == "glb":
		var f := FileAccess.open(path, FileAccess.READ)
		if f == null or f.get_length() < 20:
			return out
		if f.get_32() != 0x46546C67:
			return out
		f.get_32()
		f.get_32()
		var jlen := f.get_32()
		if f.get_32() != 0x4E4F534A or jlen <= 0 or jlen > 64 * 1024 * 1024:
			return out
		text = f.get_buffer(jlen).get_string_from_utf8()
	elif ext == "gltf":
		text = FileAccess.get_file_as_string(path)
	else:
		return out
	var j = JSON.parse_string(text)
	if not (j is Dictionary):
		return out
	var nodes: Array = j.get("nodes", [])
	var names := {}
	for sk in j.get("skins", []):
		for ji in (sk as Dictionary).get("joints", []):
			var idx := int(ji)
			if idx >= 0 and idx < nodes.size():
				names[String((nodes[idx] as Dictionary).get("name", ""))] = true
	var joints := PackedStringArray()
	for n in names:
		if n != "":
			joints.append(n)
	out.joints = joints
	var low := " ".join(joints).to_lower()
	var re_hips := RegEx.create_from_string("pelvis|hips?\\b|hip_c|spine")
	var re_head := RegEx.create_from_string("head|neck")
	var re_leg := RegEx.create_from_string("knee|calf|shin|lower_?leg|thigh")
	out.humanoid = re_hips.search(low) != null and re_head.search(low) != null and re_leg.search(low) != null
	out.seat = low.contains("seat") or low.contains("saddle")
	out.handles = low.contains("handle") or low.contains("grip")
	return out


# =========================================================================
# Pose by hand: drag joint dots in the view. Hands/feet pull their limb with two-bone IK,
# other joints swing the bone above them, right-drag twists. Edits are kept per bone
# (local rotations / hips offset) and re-applied after presets, riding and fitting.
# =========================================================================

func _hand_bones(m: Dictionary, skel: Skeleton3D) -> Dictionary:
	# the joints worth grabbing: the mapped body parts, plus finger/face/extra bones shown small
	if not m.has("pose_map"):
		m["pose_map"] = Poses.map_skeleton(skel)
	var big := {}
	for k in m.pose_map:
		big[int(m.pose_map[k])] = k
	for sd in ["l", "r"]:
		if not m.pose_map.has("hand_" + sd):
			var e := Poses.limb_end(skel, m.pose_map, "lower_arm_" + sd, "hand_" + sd)
			if e >= 0:
				big[e] = "hand_" + sd
	return big


func _draw_hand_joints() -> void:
	for mi in _posable_models():
		var m: Dictionary = models[mi]
		var skel := _main_skeleton(m)
		if skel == null:
			continue
		var big := _hand_bones(m, skel)
		var pts := _joint_screen_positions(skel)
		var active: bool = mi == sel_model
		var lc := Color(0.35, 0.8, 1.0, 0.6) if active else Color(0.7, 0.7, 0.7, 0.3)
		# skeleton lines between the big joints only (cleaner on 100+ bone rigs)
		for b in big:
			var pb := skel.get_bone_parent(b)
			while pb >= 0 and not big.has(pb):
				pb = skel.get_bone_parent(pb)
			if pb >= 0 and pts[b] != null and pts[pb] != null:
				overlay.draw_line(pts[pb], pts[b], lc, 2.0)
		if active:
			for b in pts.size():
				if pts[b] != null and not big.has(b):
					overlay.draw_circle(pts[b], 2.0, Color(0.8, 0.9, 1.0, 0.35))
		for b in big:
			if pts[b] == null:
				continue
			var sel: bool = active and b == sel_bone
			var role: String = big[b]
			var end := role.begins_with("hand") or role.begins_with("foot")
			var col := Color(1, 0.85, 0.2) if sel else (Color(1.0, 0.55, 0.3) if end else Color(0.4, 0.85, 1.0))
			overlay.draw_circle(pts[b], 8.0 if sel else (6.5 if active else 4.0), col)
			overlay.draw_circle(pts[b], 8.0 if sel else (6.5 if active else 4.0), Color(0, 0, 0, 0.8), false, 1.5)


func _hand_joint_at(pos: Vector2) -> Dictionary:
	var best := 16.0
	var out := {}
	for mi in _posable_models():
		var m: Dictionary = models[mi]
		var skel := _main_skeleton(m)
		if skel == null:
			continue
		var big := _hand_bones(m, skel)
		var pts := _joint_screen_positions(skel)
		for b in pts.size():
			if pts[b] == null:
				continue
			if not big.has(b) and mi != sel_model:
				continue
			var d: float = (pts[b] as Vector2).distance_to(pos) * (0.75 if big.has(b) else 1.6)
			if mi == sel_model:
				d *= 0.85
			if d < best:
				best = d
				out = {"m": m, "skel": skel, "b": b, "role": String(big.get(b, "")), "touched": {}}
	return out


func _mouse_on_plane(pos: Vector2, through: Vector3):
	var o := cam.project_ray_origin(pos)
	var d := cam.project_ray_normal(pos)
	var nrm := -cam.global_basis.z
	var den := d.dot(nrm)
	if absf(den) < 0.00001:
		return null
	var t := (through - o).dot(nrm) / den
	return o + d * t


func _drag_joint(mm: InputEventMouseMotion, slow: float) -> void:
	var m: Dictionary = joint_drag.m
	var skel: Skeleton3D = joint_drag.skel
	var b: int = joint_drag.b
	if not is_instance_valid(skel) or b < 0 or b >= skel.get_bone_count():
		joint_drag = {}
		return
	var touched: Dictionary = joint_drag.touched
	var g := skel.global_transform
	var inv := g.affine_inverse()
	var mp: Dictionary = m.get("pose_map", {})
	if joint_drag.twist:
		# twist around the bone's own length (toward its child, or from its parent)
		var here := skel.get_bone_global_pose(b).origin
		var axis := Vector3.ZERO
		var kids := skel.get_bone_children(b)
		if kids.size() > 0:
			axis = skel.get_bone_global_pose(kids[0]).origin - here
		elif skel.get_bone_parent(b) >= 0:
			axis = here - skel.get_bone_global_pose(skel.get_bone_parent(b)).origin
		if axis.length() > 0.00001:
			Poses._rotate_global(skel, b, axis.normalized(), mm.relative.x * 0.01 * slow)
			touched[b] = true
		return
	var wp: Vector3 = g * skel.get_bone_global_pose(b).origin
	var grabbed := wp
	if joint_drag.has("grab_offset"):
		grabbed = wp
	var target = _mouse_on_plane(mm.position, wp)
	if target == null:
		return
	if slow < 1.0:
		target = wp.lerp(target, slow)
	var role: String = joint_drag.get("role", "")
	var t_skel: Vector3 = inv * Vector3(target)
	# hand / foot: pull the whole limb (two-bone IK), keeping the current bend direction
	for pair in [["hand_", "upper_arm_", "lower_arm_"], ["foot_", "upper_leg_", "lower_leg_"]]:
		if role.begins_with(pair[0]):
			var sd := role.substr(role.length() - 1)
			if mp.has(pair[1] + sd) and mp.has(pair[2] + sd):
				var a: int = mp[pair[1] + sd]
				var mid: int = mp[pair[2] + sd]
				var pa := skel.get_bone_global_pose(a).origin
				var pm := skel.get_bone_global_pose(mid).origin
				var pe := skel.get_bone_global_pose(b).origin
				var pole := pm - (pa + pe) * 0.5
				if pole.length() < 0.0001:
					pole = Vector3.FORWARD
				Poses.two_bone_ik(skel, a, mid, b, t_skel, pole)
				touched[a] = true
				touched[mid] = true
				return
	var pb := skel.get_bone_parent(b)
	# hips / root: move the body (offset), everything else swings the bone above it
	if pb < 0 or (mp.has("hips") and b == int(mp.hips)):
		var delta: Vector3 = (Vector3(target) - wp)
		var local_delta: Vector3 = inv.basis * delta
		var parent_basis := skel.get_bone_global_pose(pb).basis if pb >= 0 else Basis()
		skel.set_bone_pose_position(b, skel.get_bone_pose_position(b) + parent_basis.inverse() * local_delta)
		touched[b] = true
		return
	Poses._aim(skel, pb, b, t_skel - skel.get_bone_global_pose(pb).origin)
	touched[pb] = true


func _remember_manual(m: Dictionary, touched: Dictionary) -> void:
	var skel := _main_skeleton(m)
	if skel == null or touched.is_empty():
		return
	var mp: Dictionary = m.get("manual_pose", {})
	for b in touched:
		mp[int(b)] = [skel.get_bone_pose_rotation(b), skel.get_bone_pose_position(b)]
	m["manual_pose"] = mp
	if String(m.get("pose_name", "")) != "" and not String(m.pose_name).ends_with(" (edited)"):
		m["pose_name"] = String(m.pose_name) + " (edited)"
	_bump_live()


func _apply_manual(m: Dictionary, skel: Skeleton3D) -> void:
	var mp: Dictionary = m.get("manual_pose", {})
	for b in mp:
		if int(b) < skel.get_bone_count():
			skel.set_bone_pose_rotation(int(b), mp[b][0])
			skel.set_bone_pose_position(int(b), mp[b][1])


# =========================================================================
# BG3 starter characters: the plain base body of each race and body type from the user's
# library, with modesty underwear, a hair and a head when the library has them. Elves,
# half-elves and drow use the human bodies in BG3; half-orcs use the strong human bodies.
# =========================================================================

const BG3_RACES := [
	["Human", "HUM", "HUM"], ["Elf", "ELF", "HUM"], ["Half-Elf", "HEL", "HUM"], ["Drow", "ELF", "HUM"],
	["Half-Orc", "HRC", "HUM_S"], ["Tiefling", "TIF", "TIF"], ["Githyanki", "GTY", "GTY"], ["Dwarf", "DWR", "DWR"],
	["Halfling", "HFL", "HFL"], ["Gnome", "GNO", "GNO"], ["Dragonborn", "DGB", "DGB"],
]
const BG3_BODIES := [["Female", "F"], ["Male", "M"], ["Female (strong)", "FS"], ["Male (strong)", "MS"]]
var bg3_pick := [0, 0]


func _is_bg3_game(game: String) -> bool:
	var name := game.to_lower()
	return name.begins_with("bg3") or name.contains("baldur")


func _bg3_game() -> String:
	for g in library_games:
		if _is_bg3_game(String(g)):
			return g
	return ""


func _bg3_starters_section(parent: Control, game: String, swatches_only := false) -> void:
	if swatches_only:
		UIKit.note(parent, "Swatches: skin (squares), hair (circles), eyes (small).")
	var r := UIKit.row(parent) if not swatches_only else HBoxContainer.new()
	var races := []
	for rc in BG3_RACES:
		races.append(rc[0])
	var bodies := []
	for b in BG3_BODIES:
		bodies.append(b[0])
	UIKit.option(r, "", races, bg3_pick[0], func(i: int) -> void: bg3_pick[0] = i)
	UIKit.option(r, "", bodies, bg3_pick[1], func(i: int) -> void: bg3_pick[1] = i)
	UIKit.button(r, "Add", func() -> void: _add_bg3_starter(game, BG3_RACES[bg3_pick[0]], BG3_BODIES[bg3_pick[1]][1]))
	if not swatches_only:
		UIKit.note(parent, "Base body + underwear + head + hair to dress from Props → Goes with. Swatches: skin (squares), hair (circles), eyes (small).")
	else:
		r.queue_free()
	var sk := _grid(parent, 9)
	for st in BG3_SKIN_TONES:
		var b := Button.new()
		b.custom_minimum_size = Vector2(26, 24)
		b.tooltip_text = "Skin: " + String(st[0])
		var sb := StyleBoxFlat.new()
		sb.bg_color = st[1]
		sb.set_corner_radius_all(4)
		b.add_theme_stylebox_override("normal", sb)
		var col: Color = st[1]
		b.pressed.connect(func() -> void: _bg3_set_skin(col))
		sk.add_child(b)
	_swatch_picker(sk, "Skin: pick any colour", bg3_skin, func(c: Color) -> void: _bg3_set_skin(c))
	var hk := _grid(parent, 9)
	for st in BG3_HAIR_COLOURS:
		var b := Button.new()
		b.custom_minimum_size = Vector2(26, 24)
		b.tooltip_text = "Hair: " + String(st[0])
		var sb := StyleBoxFlat.new()
		sb.bg_color = st[1]
		sb.set_corner_radius_all(12)
		b.add_theme_stylebox_override("normal", sb)
		var col: Color = st[1]
		b.pressed.connect(func() -> void: _bg3_set_param("bg3_hair", "hair_col", col))
		hk.add_child(b)
	_swatch_picker(hk, "Hair: pick any colour", bg3_colours.hair_col, func(c: Color) -> void: _bg3_set_param("bg3_hair", "hair_col", c))
	var ek := _grid(parent, 9)
	for st in BG3_EYE_COLOURS:
		var b := Button.new()
		b.custom_minimum_size = Vector2(26, 18)
		b.tooltip_text = "Eyes: " + String(st[0])
		var sb := StyleBoxFlat.new()
		sb.bg_color = st[1]
		sb.set_corner_radius_all(9)
		b.add_theme_stylebox_override("normal", sb)
		var col: Color = st[1]
		b.pressed.connect(func() -> void: _bg3_set_param("bg3_eye", "iris_col", col))
		ek.add_child(b)
	_swatch_picker(ek, "Eyes: pick any colour", bg3_colours.iris_col, func(c: Color) -> void: _bg3_set_param("bg3_eye", "iris_col", c))
	UIKit.option(parent, "Eyes", ["Round pupils", "Cat slits", "Pinpoint", "No pupils", "Blind (milky)", "Glowing"], bg3_eye_style,
		func(i: int) -> void:
			bg3_eye_style = i
			_bg3_eye_param("style", i))
	UIKit.slider(parent, "Pupil size", 0.4, 2.0, 0.05, bg3_pupil, func(v: float) -> void:
		bg3_pupil = v
		_bg3_eye_param("pupil", v))


var bg3_eye_style := 0
var bg3_pupil := 1.0


func _bg3_eye_param(param: String, v) -> void:
	for mm in models:
		for mi in (mm.node as Node).find_children("*", "MeshInstance3D", true, false):
			var node := mi as MeshInstance3D
			if node.mesh == null:
				continue
			for si in node.mesh.get_surface_count():
				var sm := node.get_surface_override_material(si)
				if sm is ShaderMaterial and sm.has_meta("bg3_eye"):
					sm.set_shader_parameter(param, v)
	_bump_live()


func _add_bg3_starter(game: String, race: Array, bt: String) -> void:
	var code: String = race[2]
	if code == "HUM_S":
		code = "HUM"
		if bt in ["F", "M"]:
			bt += "S"
	var files := _game_file_list(game)
	var find := func(prefix: String, part: String, avoid: Array) -> String:
		var best := ""
		for f in files:
			var fn := String(f).get_file()
			if not fn.begins_with(prefix + "_") or not fn.contains(part):
				continue
			var bad := false
			for a in avoid:
				if fn.contains(a):
					bad = true
					break
			if bad:
				continue
			if best == "" or fn.length() < best.get_file().length():
				best = f
		return best
	var bt0 := bt
	var pre := "%s_%s_NKD" % [code, bt]
	var body: String = find.call(pre, "_Body_A", ["Genital", "Leaf", "Nipple", "Pubes", "Torn", "Tail", "Metal"])
	if body == "" and bt.length() == 2:
		bt = bt.substr(0, 1)
		pre = "%s_%s_NKD" % [code, bt]
		body = find.call(pre, "_Body_A", ["Genital", "Leaf", "Nipple", "Pubes", "Torn", "Tail", "Metal"])
	if body == "":
		# newly converted bodies (e.g. SharedDev) may not be in the library list yet: refresh once
		(library_cache.get("games", {}) as Dictionary).erase(game)
		game_files.erase(game)
		var nf: Array = _game_file_list(game).duplicate()
		files.clear()   # the lookup lambda holds this same array
		files.append_array(nf)
		bt = bt0
		pre = "%s_%s_NKD" % [code, bt]
		body = find.call(pre, "_Body_A", ["Genital", "Leaf", "Nipple", "Pubes", "Torn", "Tail", "Metal"])
		if body == "" and bt.length() == 2:
			bt = bt.substr(0, 1)
			pre = "%s_%s_NKD" % [code, bt]
			body = find.call(pre, "_Body_A", ["Genital", "Leaf", "Nipple", "Pubes", "Torn", "Tail", "Metal"])
	if body == "":
		_status("No %s %s base body (%s_Body_A.glb) in your library yet. BG3 keeps Dragonborn, Half-Orc and some Tiefling bodies in its SharedDev folder: run tools\\BG3 GR2 Converter\\Convert BG3 SharedDev models.bat, then Library → Refresh." % [race[0], bt, pre])
		return
	# The library list may predate newly converted heads/hair: also look in the body's folder now.
	var fresh := {}
	for f in files:
		fresh[f] = true
	for dir in [body.get_base_dir(), body.get_base_dir().get_base_dir(), body.get_base_dir().get_base_dir().get_base_dir().path_join("_Hair"), body.get_base_dir().get_base_dir().get_base_dir().path_join("_Hair/Resources")]:
		var da := DirAccess.open(dir)
		if da == null:
			continue
		for fn in da.get_files():
			var full: String = String(dir).path_join(fn)
			if fn.get_extension().to_lower() == "glb" and not fresh.has(full):
				fresh[full] = true
				files.append(full)   # same array the lookups use (and the library list, now up to date)
	var before := models.size()
	_load_model_file(body)
	if models.size() == before:
		return
	var ch: Dictionary = models[-1]
	ch.name = "%s %s" % [race[0], {"F": "female", "M": "male", "FS": "female (strong)", "MS": "male (strong)"}.get(bt, bt)]
	sel_model = models.size() - 1
	var added := []
	var own: String = race[1]
	for part in [[pre, "_Body_Leaf"], ["%s_%s_NKD" % [own, bt], "_Head_"], [pre, "_Head_"], ["%s_%s_NKD" % [own, bt], "_Hair_"], [pre, "_Hair_"], [pre, "_Tail_"]]:
		if part[1] == "_Head_" and added.any(func(a): return String(a).contains("_Head_")):
			continue
		if part[1] == "_Hair_" and added.any(func(a): return String(a).contains("_Hair_") or String(a).begins_with("HAIR_")):
			continue
		var f := ""
		if part[1] == "_Hair_":
			f = find.call(part[0], part[1] + "", ["Circlet", "Crown", "Genital", "Beard", "Brow", "Eyelash"])
			# the real hair mesh: skip accessories and the tiny "_Base" physics stubs; prefer the
			# plainest name among files that actually hold a mesh
			var best_hair := ""
			var best_score := 0
			for cand in files:
				var fn := String(cand).get_file()
				var hair_pre := "HAIR_%s_%s_" % [own, bt]
				if not ((fn.begins_with(part[0] + "_") and fn.contains("_Hair_")) or fn.begins_with(hair_pre)):
					continue
				if fn.contains("Circlet") or fn.contains("Crown") or fn.contains("Beard") or fn.ends_with("_Base.glb"):
					continue
				var fa := FileAccess.open(String(cand), FileAccess.READ)
				if fa == null or fa.get_length() < 60000:
					continue
				# plain long straight hair first, named companions' styles last
				var score := fn.length()
				if fn.contains("Straight_Long") or fn.contains("Straight"):
					score -= 100
				for named in ["Shadowheart", "Orin", "Evil", "Karlach", "Laezel", "Minthara", "Jaheira", "Minsc", "Astarion", "Gale", "Wyll", "Halsin"]:
					if fn.contains(named):
						score += 200
				if best_hair == "" or score < best_score:
					best_hair = cand
					best_score = score
			f = best_hair
		elif part[1] == "_Body_Leaf":
			f = find.call(part[0], part[1], [])
		else:
			f = find.call(part[0], part[1], ["Spring", "Genital", "Eyesgouged", "Fangs", "Horns", "Zombie", "Vampire"])
		if f == "":
			continue
		sel_model = models.find(ch)
		_add_prop(f)
		added.append(f.get_file())
	if race[2] != race[1] and race[1] != "HUM":
		_status("%s: BG3 builds %ss on the %s body; added %s%s." % [ch.name, race[0], "human" if race[2] != "TIF" else race[2], body.get_file(), (" + " + ", ".join(added)) if not added.is_empty() else ""])
	else:
		_status("%s: added %s%s." % [ch.name, body.get_file(), (" + " + ", ".join(added)) if not added.is_empty() else ""])
	_rebuild_model_tabs()
	_build_quick_tab()


## Names shown in pickers: duplicates get numbers ("Mannequin 2"), so you can tell them apart.
func _scene_name(k: int) -> String:
	if k < 0 or k >= models.size():
		return "?"
	var base: String = models[k].name
	var nick := _nick(String(models[k].get("path", "")))
	if nick != "" and not base.contains(nick):
		base = "%s (%s)" % [base, nick]
	var count := 0
	for i in models.size():
		if models[i].name == models[k].name:
			count += 1
	if count > 1:
		var idx := 0
		for i in range(0, k + 1):
			if models[i].name == models[k].name:
				idx += 1
		base += " %d" % idx
	if models[k].get("prop", false):
		base += "  (prop)"
	elif models[k].get("scenery", false):
		base += "  (scenery)"
	return base


func _update_sel_ring() -> void:
	if sel_ring == null:
		return
	var show := sel_ring_on and not capturing and sel_model >= 0 and sel_model < models.size() and models.size() > 1
	if not show:
		sel_ring.visible = false
		return
	var n: Node3D = models[sel_model].node
	var key := "%d|%s|%s|%s" % [sel_model, n.global_transform, models.size(), live_gen]
	if key == sel_ring_sig and sel_ring.visible:
		return
	sel_ring_sig = key
	var b := _model_aabb(models[sel_model])
	var rad := maxf(maxf(b.size.x, b.size.z) * 0.6, 0.25)
	sel_ring.global_transform = Transform3D(Basis.from_scale(Vector3(rad, 1.0, rad)), Vector3(b.get_center().x, b.position.y + 0.01, b.get_center().z))
	sel_ring.visible = true


## Size as a real height in metres. (A raw scale slider broke on models stored in centimetres:
## a Smite god loads at ×0.011, so the slider's 0.01 steps meant ±100% jumps.)
func _height_slider(box: Control, m: Dictionary, floor_it: bool) -> void:
	var n: Node3D = m.node
	var h := maxf(_model_aabb(m).size.y, 0.001)
	var big := maxf(h, maxf(_model_aabb(m).size.x, _model_aabb(m).size.z))
	var label := "Height m" if floor_it else "Size m"
	var cur := h if floor_it else big
	UIKit.slider(box, label, 0.05, maxf(10.0, cur * 3.0), 0.01, cur, func(v: float) -> void:
		var bb := _model_aabb(m)
		var now := bb.size.y if floor_it else maxf(bb.size.y, maxf(bb.size.x, bb.size.z))
		if now < 0.0001 or v <= 0.0:
			return
		n.scale *= v / now
		if floor_it:
			_drop_to_floor(m))


# =========================================================================
# BG3 textures. Converted BG3 models carry no textures; models\bg3\_bg3_textures.json (built
# from the game's asset banks) says which virtual texture (skin, faces, most armour: a set of
# _0 colour, _1 normal, _2 physical .dds files in the virtual-texture folder) or which regular
# .dds textures each mesh uses. Bodies and heads are skin: BG3 colours them from the character's
# skin tone, so they get a skin colour plus the real normal and roughness detail.
# =========================================================================

const BG3_SKIN_TONES := [["Fair", Color(0.86, 0.69, 0.6)], ["Light", Color(0.8, 0.6, 0.5)], ["Tan", Color(0.69, 0.5, 0.38)],
	["Brown", Color(0.5, 0.34, 0.25)], ["Dark", Color(0.3, 0.2, 0.15)], ["Tiefling red", Color(0.62, 0.25, 0.24)],
	["Githyanki green", Color(0.62, 0.66, 0.45)], ["Drow grey", Color(0.36, 0.36, 0.44)], ["Pale blue", Color(0.62, 0.7, 0.8)]]
var bg3_map := {}
var bg3_map_loaded := false
var bg3_tex_cache := {}
var bg3_skin := Color(0.8, 0.6, 0.5)
var bg3_shader: Shader
var bg3_hair_shader: Shader
var bg3_eye_shader: Shader
var bg3_tex_ag := {}          # path -> true when a normal map stores X/Y in alpha+green (R is empty)
var bg3_mod_items := {}       # mod label -> [{name, slot, bodies: {kit: [{name, rel}]}, dye}] (_bg3_mod_items.json)
var bg3_lib_by_name := {}     # glb name -> library path (to find the game meshes a mod item reuses)
var bg3_dyes := {}            # visual -> mesh -> default dye set (from _bg3_dyes.json)
var bg3_colours := {"hair_col": Color(0.23, 0.15, 0.09), "iris_col": Color(0.33, 0.24, 0.13)}
const BG3_HAIR_COLOURS := [["Black", Color(0.05, 0.045, 0.04)], ["Dark brown", Color(0.13, 0.085, 0.055)], ["Brown", Color(0.23, 0.15, 0.09)], ["Auburn", Color(0.38, 0.15, 0.07)], ["Copper", Color(0.6, 0.27, 0.1)], ["Dark blonde", Color(0.48, 0.36, 0.22)], ["Blonde", Color(0.78, 0.64, 0.42)], ["Silver", Color(0.72, 0.72, 0.74)], ["White", Color(0.92, 0.91, 0.88)]]
const BG3_EYE_COLOURS := [["Brown", Color(0.33, 0.2, 0.1)], ["Hazel", Color(0.45, 0.36, 0.17)], ["Green", Color(0.25, 0.42, 0.22)], ["Blue", Color(0.25, 0.42, 0.65)], ["Grey", Color(0.5, 0.53, 0.55)], ["Amber", Color(0.75, 0.48, 0.12)], ["Violet", Color(0.45, 0.3, 0.6)], ["Red", Color(0.7, 0.12, 0.1)], ["White", Color(0.88, 0.88, 0.9)]]
const BG3_TEX_MAX := 1024   # textures are shrunk to this for the view (laptop VRAM); fine for reference


func _bg3_load_map() -> void:
	bg3_map_loaded = true
	var g := _bg3_game()
	if g == "":
		return
	var f := FileAccess.open(_game_dir(g).path_join("_bg3_textures.json"), FileAccess.READ)
	if f == null:
		return
	var v = JSON.parse_string(f.get_as_text())
	if v is Dictionary:
		bg3_map = v
	var fm := FileAccess.open(_game_dir(g).path_join("_bg3_mod_items.json"), FileAccess.READ)
	if fm:
		var mj = JSON.parse_string(fm.get_as_text())
		if mj is Dictionary:
			bg3_mod_items = mj.get("mods", {})
	var fd := FileAccess.open(_game_dir(g).path_join("_bg3_dyes.json"), FileAccess.READ)
	if fd:
		var d = JSON.parse_string(fd.get_as_text())
		if d is Dictionary:
			bg3_dyes = d


## Neutral dyes for a piece whose material colours weren't found (linear RGB, MSKcloth slot order).
const BG3_DYE_FALLBACK := [Vector3(0.18, 0.15, 0.11), Vector3(0.09, 0.07, 0.05), Vector3(0.4, 0.36, 0.3),
	Vector3(0.12, 0.06, 0.03), Vector3(0.06, 0.035, 0.02), Vector3(0.2, 0.12, 0.07),
	Vector3(0.5, 0.5, 0.5), Vector3(0.3, 0.3, 0.3), Vector3(0.65, 0.62, 0.58),
	Vector3(0.55, 0.4, 0.15), Vector3(0.5, 0.5, 0.5), Vector3(0.5, 0.5, 0.5)]


## The game's own dye colours for one piece (its material's Cloth / Leather / Metal … colours).
func _bg3_dye_defaults(visual: String, key: String) -> PackedVector3Array:
	var out := PackedVector3Array(BG3_DYE_FALLBACK)
	var vis: Dictionary = bg3_dyes.get("vis", {})
	var sets: Array = bg3_dyes.get("sets", [])
	var per = vis.get(visual)
	if not (per is Dictionary) or (per as Dictionary).is_empty():
		return out
	var ix = (per as Dictionary).get(key, (per as Dictionary).values()[0])
	if not (ix is float or ix is int) or int(ix) >= sets.size():
		return out
	var f: Array = sets[int(ix)]
	for i in 12:
		out[i] = Vector3(float(f[i * 3]), float(f[i * 3 + 1]), float(f[i * 3 + 2]))
	return out


## A picked colour used like a dye: the cloth and leather colours take its hue, each keeping how much
## lighter or darker it was than its group's primary; metal, trim and gems keep their own colours.
func _bg3_dye_with(def: PackedVector3Array, c: Color) -> PackedVector3Array:
	var out := def.duplicate()
	var lin := c.srgb_to_linear()
	var t := Vector3(lin.r, lin.g, lin.b)
	var lum := func(v: Vector3) -> float: return maxf(0.0005, v.x * 0.2126 + v.y * 0.7152 + v.z * 0.0722)
	for g0 in [0, 3]:
		var ref: float = lum.call(def[g0])
		for j in 3:
			var k := clampf(float(lum.call(def[g0 + j])) / ref, 0.3, 2.5)
			out[g0 + j] = (t * k).clamp(Vector3.ZERO, Vector3.ONE)
	return out


func _bg3_shader() -> Shader:
	if bg3_shader == null:
		bg3_shader = Shader.new()
		bg3_shader.code = """
shader_type spatial;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform bool use_albedo = false;
uniform vec4 tint : source_color = vec4(1.0);
uniform sampler2D normal_tex : filter_linear_mipmap_anisotropic;
uniform bool use_normal = false;
uniform bool normal_ag = false;
uniform sampler2D phys_tex : filter_linear_mipmap_anisotropic;
uniform bool use_phys = false;
uniform float rough = 0.6;
uniform sampler2D clea_tex : filter_linear_mipmap_anisotropic;
uniform bool use_clea = false;
uniform sampler2D hmvy_tex : filter_linear_mipmap_anisotropic;
uniform bool use_hmvy = false;
uniform sampler2D dye_mask : filter_linear_mipmap;
uniform bool use_dye = false;
uniform vec3 dye[12];
// BG3 MSKcloth region colours: cloth P/S/T, leather P/S/T, metal P/S/T, accent, custom 1, custom 2
const vec3 DP[12] = vec3[12](vec3(1.0, 0.5, 0.0), vec3(1.0, 0.0, 0.0), vec3(1.0, 0.5, 0.5),
	vec3(0.5, 0.0, 1.0), vec3(0.0, 0.0, 1.0), vec3(0.5, 0.5, 1.0),
	vec3(0.0, 1.0, 0.5), vec3(0.0, 1.0, 0.0), vec3(0.5, 1.0, 0.5),
	vec3(1.0, 0.0, 0.5), vec3(0.0, 0.5, 1.0), vec3(0.5, 1.0, 0.0));
void fragment() {
	vec3 c = tint.rgb;
	if (use_albedo) { c *= texture(albedo_tex, UV).rgb; }
	if (use_dye) {   // armour / clothes: the colour map is neutral, the dye mask says which dye goes where
		vec3 mk = texture(dye_mask, UV).rgb;
		vec3 acc = vec3(0.0);
		float ws = 0.0;
		for (int i = 0; i < 12; i++) {
			float w = max(0.0, 1.0 - distance(mk, DP[i]) / 0.35);
			acc += w * dye[i];
			ws += w;
		}
		if (ws > 0.0) { c *= mix(vec3(1.0), acc / ws, clamp(ws, 0.0, 1.0)); }
	}
	if (use_hmvy) {   // BG3 skin: R blood, G melanin, B veins, A yellowing - painted over the chosen tone
		vec4 h = texture(hmvy_tex, UV);
		c = mix(c, c * vec3(1.08, 0.78, 0.76), clamp((h.r - 0.3) * 1.2, 0.0, 0.6));
		c *= mix(0.92, 1.03, h.g);
		c = mix(c, c * vec3(0.85, 0.9, 1.05), h.b * 0.4);
		c = mix(c, c * vec3(1.04, 1.0, 0.85), h.a * 0.5);
	}
	if (use_clea) {   // R cavity, A ambient occlusion
		vec4 e = texture(clea_tex, UV);
		c *= mix(0.75, 1.0, e.r);
		AO = e.a;
	}
	ALBEDO = c;
	if (use_normal) {
		vec4 n = texture(normal_tex, UV);
		NORMAL_MAP = vec3(normal_ag ? n.ag : n.rg, 0.0);
	}
	// BG3 physical map: R metalness, G roughness, B ambient occlusion
	vec3 pm = use_phys ? texture(phys_tex, UV).rgb : vec3(0.0, rough, 1.0);
	ROUGHNESS = use_phys ? clamp(pm.g, 0.05, 1.0) : rough;
	METALLIC = use_phys ? clamp(pm.r, 0.0, 1.0) : 0.0;
}
"""
	return bg3_shader


func _bg3_hair_shader() -> Shader:
	if bg3_hair_shader == null:
		bg3_hair_shader = Shader.new()
		bg3_hair_shader.code = """
shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
uniform sampler2D mska : filter_linear_mipmap_anisotropic;
uniform vec4 hair_col : source_color = vec4(0.23, 0.15, 0.09, 1.0);
uniform float cutoff = 0.4;
uniform float dark_roots = 0.35;
void fragment() {
	vec4 m = texture(mska, UV);   // R strand id, G depth, B root->tip, A coverage
	vec3 c = hair_col.rgb * mix(0.8, 1.15, m.r);
	c *= mix(1.0 - dark_roots, 1.0, m.b);
	c *= mix(1.0, 0.7, m.g);
	ALBEDO = c;
	ALPHA = m.a;
	ALPHA_SCISSOR_THRESHOLD = cutoff;
	ROUGHNESS = 0.45;
	SPECULAR = 0.6;
	BACKLIGHT = c * 0.4;
}
"""
	return bg3_hair_shader


func _bg3_eye_shader() -> Shader:
	if bg3_eye_shader == null:
		bg3_eye_shader = Shader.new()
		bg3_eye_shader.code = """
shader_type spatial;
uniform sampler2D parts : filter_linear_mipmap_anisotropic;
uniform sampler2D region : filter_linear_mipmap_anisotropic;
uniform bool use_region = false;
uniform vec4 iris_col : source_color = vec4(0.33, 0.24, 0.13, 1.0);
uniform int style = 0;          // 0 round pupil, 1 cat slit, 2 pinpoint, 3 no pupil, 4 blind (milky), 5 glowing
uniform float pupil = 1.0;      // pupil size multiplier
void fragment() {
	// BG3's eye parts mask (measured): R = eyeball shading, G / A = iris fibres, B = limbal ring.
	// The iris is centred in UV space (radius ~0.19), the pupil is the empty middle (radius ~0.06).
	vec4 p = texture(parts, UV);
	vec2 q = UV - vec2(0.5);
	float d = length(q);
	vec3 sclera = vec3(0.86, 0.84, 0.8) * mix(0.75, 1.0, p.r);
	float iris = 1.0 - smoothstep(0.180, 0.197, d);
	vec3 ic = iris_col.rgb * (0.55 + 0.9 * max(p.g, p.a));
	ic = mix(ic, iris_col.rgb * 0.25, smoothstep(0.12, 0.17, d) * p.b * 0.8);   // dark limbal ring
	if (style == 4) { ic = mix(vec3(0.78, 0.8, 0.82), ic, 0.25); }
	vec3 c = mix(sclera, ic, iris);
	float pd = d;
	float pr = 0.058 * pupil;
	if (style == 1) { pd = length(q * vec2(3.2, 0.8)); pr = 0.06 * pupil; }
	if (style == 2) { pr = 0.022 * pupil; }
	float pu = (style == 3 || style == 4) ? 0.0 : 1.0 - smoothstep(pr - 0.006, pr + 0.004, pd);
	c = mix(c, vec3(0.015), pu * iris);
	if (use_region) { c *= mix(0.55, 1.0, texture(region, UV).r); }
	if (style == 5) { EMISSION = iris_col.rgb * iris * (1.0 - pu) * 2.5; }
	ALBEDO = c;
	ROUGHNESS = 0.08;
	SPECULAR = 0.7;
}
"""
	return bg3_eye_shader


## A .dds from disk as a view-sized texture with mipmaps (cached).
func _bg3_texture(path: String) -> Texture2D:
	if bg3_tex_cache.has(path):
		return bg3_tex_cache[path]
	var tex: Texture2D = null
	if FileAccess.file_exists(path):
		var b := FileAccess.get_file_as_bytes(path)
		if b.size() > 128:
			b.encode_u32(8, b.decode_u32(8) | 0x80000)   # LSLib leaves out the "linear size" flag
			var img := Image.new()
			if img.load_dds_from_buffer(b) == OK:
				if img.is_compressed():
					img.decompress()
				var big := maxi(img.get_width(), img.get_height())
				if big > BG3_TEX_MAX:
					var k := float(BG3_TEX_MAX) / float(big)
					img.resize(maxi(1, int(img.get_width() * k)), maxi(1, int(img.get_height() * k)), Image.INTERPOLATE_BILINEAR)
				var probe := img.duplicate() as Image
				probe.resize(16, 16, Image.INTERPOLATE_NEAREST)
				var rmax := 0.0
				for py in 16:
					for px in 16:
						rmax = maxf(rmax, probe.get_pixel(px, py).r)
				if rmax < 0.04:
					bg3_tex_ag[path] = true
				img.generate_mipmaps()
				tex = ImageTexture.create_from_image(img)
	bg3_tex_cache[path] = tex
	return tex


func _apply_bg3_textures(m: Dictionary) -> void:
	var path: String = m.get("path", "")
	var g := _bg3_game()
	if g == "" or _library_game_of(path) != g:
		return
	if not bg3_map_loaded:
		_bg3_load_map()
	var models_map: Dictionary = bg3_map.get("models", {})
	var base := path.get_file().get_basename()
	if not models_map.has(base):
		# a naked body / tail / horns piece the texture map doesn't cover (e.g. the Cambion bodies):
		# plain skin, so it isn't white and the skin swatches recolour it
		if base.contains("_NKD_") and not base.contains("_Hair") and not base.begins_with("HAIR_"):
			for mi in (m.node as Node).find_children("*", "MeshInstance3D", true, false):
				var nd := mi as MeshInstance3D
				if nd.mesh == null:
					continue
				var rn := String(nd.mesh.resource_name) + String(nd.name)
				if rn.contains("Eyes"):
					_bg3_eye_fallback(nd, base)
					continue
				var sk := ShaderMaterial.new()
				sk.shader = _bg3_shader()
				sk.set_shader_parameter("tint", bg3_skin)
				sk.set_shader_parameter("use_albedo", false)
				sk.set_meta("bg3", true)
				sk.set_meta("bg3_tint", bg3_skin)
				sk.set_meta("bg3_has_albedo", false)
				sk.set_meta("bg3_skin", true)
				for si in nd.mesh.get_surface_count():
					nd.set_surface_override_material(si, sk)
			m["bg3_textured"] = 1
		return
	var variant: Array = models_map[base][0]
	var meshes: Dictionary = variant[1]
	var studio_root := library_dir.get_base_dir()
	var vt_root: String = bg3_map.get("vt_root", "")
	var tex_roots: Array = []
	for r in bg3_map.get("tex_abs_roots", []):   # full texture extraction (D:\BG3 textures), searched first
		tex_roots.append(String(r))
	for r in bg3_map.get("tex_roots", []):
		tex_roots.append(studio_root.path_join(String(r)))
	var skin_default := base.contains("_NKD_") and not base.contains("_Hair") and not base.begins_with("HAIR_")
	var skin := skin_default
	var done := 0
	for mi in (m.node as Node).find_children("*", "MeshInstance3D", true, false):
		var node := mi as MeshInstance3D
		if node.mesh == null:
			continue
		var key := String(node.mesh.resource_name)
		if not meshes.has(key):
			for k in meshes:
				if key.ends_with(String(k)):
					key = k
					break
		if not meshes.has(key):
			key = String(node.name)
		if not meshes.has(key):
			if meshes.size() == 1 and not String(node.mesh.resource_name).contains("LOD"):
				key = meshes.keys()[0]
			else:
				var rn := String(node.mesh.resource_name)
				if rn.contains("Eyes") and not rn.contains("Eyeshadow") and _bg3_eye_fallback(node, base):
					done += 1
				elif rn.contains("Tearline"):
					node.visible = false   # wet-line strip; renders as a white rim without its shader
					done += 1
				elif rn.contains("Scalp"):
					var sc := ShaderMaterial.new()   # the hairline shadow under the hair: hair colour
					sc.shader = _bg3_shader()
					sc.set_shader_parameter("tint", bg3_colours.hair_col)
					sc.set_shader_parameter("rough", 0.8)
					sc.set_meta("bg3", true)
					sc.set_meta("bg3_has_albedo", true)
					sc.set_meta("bg3_skin", false)
					sc.set_meta("bg3_scalp", true)
					for si in node.mesh.get_surface_count():
						node.set_surface_override_material(si, sc)
					done += 1
				continue
		var e: Dictionary = meshes[key]
		skin = skin_default
		var tx0: Dictionary = e.get("tex", {})
		if _bg3_special(node, key, tx0, tex_roots):
			done += 1
			continue
		var albedo: Texture2D = null
		var normal: Texture2D = null
		var phys: Texture2D = null
		var normal_ag := false
		if e.has("vt") and vt_root != "":
			var stem := vt_root.path_join(String(e.vt))
			if not skin:
				albedo = _bg3_texture(stem + "_0.dds")
			normal = _bg3_texture(stem + "_1.dds")
			normal_ag = true
			phys = _bg3_texture(stem + "_2.dds")
		var tx: Dictionary = e.get("tex", {})
		var find := func(names: Array) -> Texture2D:
			for nm in names:
				if tx.has(nm):
					for r in tex_roots:
						var t := _bg3_texture(String(r).path_join(String(tx[nm])))
						if t:
							return t
			return null
		if albedo == null and not skin:
			albedo = find.call(["basecolor", "Body_color_texture", "BaseColor_NonSkin", "BaseColor"])
		if normal == null:
			normal = find.call(["normalmap", "normal_map_body", "NormalMap"])
			normal_ag = normal != null and bg3_tex_ag.has(_bg3_tex_path(normal))
		var clea: Texture2D = find.call(["CLEA"])
		var hmvy: Texture2D = find.call(["HMVY"])
		if hmvy:
			skin = true
		if phys == null:
			phys = find.call(["physicalmap", "PhysicalMap"])
		var dye_mask: Texture2D = null if skin else find.call(["MSKColor", "MSKcloth"])
		var dye_def := _bg3_dye_defaults(base, key) if dye_mask else PackedVector3Array()
		if albedo == null and normal == null and phys == null and hmvy == null:
			continue
		for si in node.mesh.get_surface_count():
			var sm := ShaderMaterial.new()
			sm.shader = _bg3_shader()
			var t: Color = bg3_skin if (skin or albedo == null) else Color.WHITE
			if dye_mask and albedo == null:
				t = Color(0.75, 0.75, 0.75)   # dyeable piece without its colour map: neutral cloth, not skin
			sm.set_shader_parameter("tint", t)
			sm.set_shader_parameter("use_albedo", albedo != null)
			if albedo:
				sm.set_shader_parameter("albedo_tex", albedo)
			sm.set_shader_parameter("use_normal", normal != null)
			if normal:
				sm.set_shader_parameter("normal_tex", normal)
			sm.set_shader_parameter("normal_ag", normal_ag)
			sm.set_shader_parameter("use_phys", phys != null)
			if phys:
				sm.set_shader_parameter("phys_tex", phys)
			sm.set_shader_parameter("use_clea", clea != null)
			if clea:
				sm.set_shader_parameter("clea_tex", clea)
			sm.set_shader_parameter("use_hmvy", hmvy != null)
			if hmvy:
				sm.set_shader_parameter("hmvy_tex", hmvy)
			sm.set_shader_parameter("use_dye", dye_mask != null)
			if dye_mask:
				sm.set_shader_parameter("dye_mask", dye_mask)
				sm.set_shader_parameter("dye", dye_def)
				sm.set_meta("bg3_dye_def", dye_def)
			sm.set_meta("bg3", true)
			sm.set_meta("bg3_tint", t)
			sm.set_meta("bg3_has_albedo", albedo != null)
			sm.set_meta("bg3_skin", skin)
			node.set_surface_override_material(si, sm)
		done += 1
	if done > 0:
		m["bg3_textured"] = done


func _bg3_tex_path(t: Texture2D) -> String:
	for k in bg3_tex_cache:
		if bg3_tex_cache[k] == t:
			return k
	return ""


func _bg3_find_tex(tx: Dictionary, nm: String, tex_roots: Array) -> Texture2D:
	if not tx.has(nm):
		return null
	for r in tex_roots:
		var t := _bg3_texture(String(r).path_join(String(tx[nm])))
		if t:
			return t
	return null


## Some heads (Mizora, other unique NPCs) have no eye textures listed: BG3 eyes share one layout, so
## borrow the eye masks of a regular head of the same body type (or any head).
func _bg3_eye_fallback(node: MeshInstance3D, base: String) -> bool:
	var models_map: Dictionary = bg3_map.get("models", {})
	var studio_root := library_dir.get_base_dir()
	var tex_roots: Array = []
	for r in bg3_map.get("tex_abs_roots", []):
		tex_roots.append(String(r))
	for r in bg3_map.get("tex_roots", []):
		tex_roots.append(studio_root.path_join(String(r)))
	var sex := "_F_" if base.contains("_F_") or base.contains("_FS_") else "_M_"
	var cands := ["HUM%sNKD_Head_B" % sex, "HUM%sNKD_Head_A" % sex, "HUM_F_NKD_Head_B", "HUM_M_NKD_Head_A"]
	for c in cands:
		if not models_map.has(c):
			continue
		var meshes: Dictionary = models_map[c][0][1]
		for k in meshes:
			if String(k).contains("Eyes") and not String(k).contains("Eyeshadow"):
				var tx: Dictionary = (meshes[k] as Dictionary).get("tex", {})
				if tx.has("ColorsMask") and _bg3_special(node, String(k), tx, tex_roots):
					return true
	return false


## Hair cards, lashes, make-up layers and eyes use masks rather than colour maps in BG3:
## give them their own materials. Returns true when the mesh was handled.
func _bg3_special(node: MeshInstance3D, key: String, tx: Dictionary, tex_roots: Array) -> bool:
	var sm: ShaderMaterial = null
	if tx.has("ID_Depth_Root_Alpha_MSKA"):
		if key.contains("Eyeshadow") or key.contains("Makeup") or key.contains("Tattoo"):
			node.visible = false   # empty make-up layer that would otherwise cover the face
			return true
		var mk := _bg3_find_tex(tx, "ID_Depth_Root_Alpha_MSKA", tex_roots)
		if mk == null:
			return false
		sm = ShaderMaterial.new()
		sm.shader = _bg3_hair_shader()
		sm.set_shader_parameter("mska", mk)
		var lashes := key.contains("Eyelash") or key.contains("Brow")
		var col: Color = Color(0.06, 0.045, 0.035) if key.contains("Eyelash") else bg3_colours.hair_col
		sm.set_shader_parameter("hair_col", col)
		if lashes:
			sm.set_shader_parameter("cutoff", 0.3)
		if not key.contains("Eyelash"):
			sm.set_meta("bg3_hair", true)
	elif tx.has("ColorsMask") and key.contains("Eye"):
		var parts := _bg3_find_tex(tx, "ColorsMask", tex_roots)
		if parts == null:
			return false
		sm = ShaderMaterial.new()
		sm.shader = _bg3_eye_shader()
		sm.set_shader_parameter("parts", parts)
		var reg := _bg3_find_tex(tx, "RegionMask", tex_roots)
		sm.set_shader_parameter("use_region", reg != null)
		if reg:
			sm.set_shader_parameter("region", reg)
		sm.set_shader_parameter("iris_col", bg3_colours.iris_col)
		sm.set_shader_parameter("style", bg3_eye_style)
		sm.set_shader_parameter("pupil", bg3_pupil)
		sm.set_meta("bg3_eye", true)
	else:
		return false
	sm.set_meta("bg3", true)
	sm.set_meta("bg3_has_albedo", true)
	sm.set_meta("bg3_skin", false)
	for si in node.mesh.get_surface_count():
		node.set_surface_override_material(si, sm)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return true


## Recolour every BG3 hair (meta "bg3_hair", param hair_col) or eye (meta "bg3_eye", param iris_col).
func _bg3_set_param(meta: String, param: String, c: Color) -> void:
	bg3_colours[param] = c
	for mm in models:
		for mi in (mm.node as Node).find_children("*", "MeshInstance3D", true, false):
			var node := mi as MeshInstance3D
			if node.mesh == null:
				continue
			for si in node.mesh.get_surface_count():
				var sm := node.get_surface_override_material(si)
				if sm is ShaderMaterial and sm.has_meta(meta):
					sm.set_shader_parameter(param, c)
				elif meta == "bg3_hair" and sm is ShaderMaterial and sm.has_meta("bg3_scalp"):
					sm.set_shader_parameter("tint", c)
	if meta == "bg3_hair":
		_beast_follow_swatch("mane_col", c)
	_bump_live()


# ---------------------------------------------------------------- Marvel Tokon (Arc System Works)
var tokon_shader: Shader
var tokon_outline_shader: Shader
var tokon_hide_shader: Shader
var loading_parts_guard := false


func _tokon_add_parts_done(m: Dictionary) -> void:
	if not models.has(m):
		return
	# Wearing a piece can re-pose the rig while it is assembled.
	var poses := _capture_poses(m)
	loading_parts_guard = true
	_tokon_add_parts(m)
	loading_parts_guard = false
	_apply_poses(m, poses)
	_tokon_setup_wep_follow(m)


## Tokon weapons hang off a grip bone under the body root. When a move doesn't use the weapon the game
## parks the grip at the root (on the floor between the feet) and doesn't draw it: do the same.
func _tokon_setup_wep_follow(m: Dictionary) -> void:
	var skel := _main_skeleton(m)
	if skel == null:
		return
	var grips := []
	var forms := []
	for b in skel.get_bone_count():
		var raw := skel.get_bone_name(b)
		var nm := raw.to_lower()
		var par := skel.get_bone_parent(b)
		if nm.contains("wep") and par >= 0 and not skel.get_bone_name(par).to_lower().contains("wep"):
			grips.append(b)
		# shape-shifter forms carried folded into the body (Carnage's arm / foot blades, axes, tentacle heads):
		# the game scales them in only for the moves that use them; FModel's animation files keep no scale
		if TOKON_FORM_ROOT.search(raw) != null:
			forms.append(b)
	if grips.is_empty() and forms.is_empty():
		return
	m["wep_follow"] = grips
	m["tokon_forms"] = forms
	# each form's whole chain of bones, to see which moves actually move it
	var fam := {}
	for f in forms:
		var names := []
		for b in skel.get_bone_count():
			var q := b
			while q >= 0 and q != f:
				q = skel.get_bone_parent(q)
			# the form's own chain from its second bone on (…_R2_, …_7_): the first chain bone and the wrist /
			# forearm helpers follow the arm in every move, the rest only move when the form is out
			if q == f and (FORM_CHAIN.search(skel.get_bone_name(b)) != null):
				names.append(skel.get_bone_name(b))
		fam[skel.get_bone_name(f)] = names
	m["tokon_form_family"] = fam
	_apply_wep_follow(m, skel)


static var FORM_CHAIN := RegEx.create_from_string("_[LR]?([2-9]|\\d\\d+)_(end)?$")
static var TOKON_FORM_ROOT := RegEx.create_from_string("^G[DS]?_CS\\d\\d_(lowarm|hand|arm|foot)(Blade|Axe|Head)_base|^G[DS]?_CS\\d\\d_tentacles_[A-Za-z]+_base$")


## Which of the folded-in forms (Carnage's blades, axes, tentacle heads) a move brings out: the game only
## animates a form's bones in the moves that use it, so a form whose bones really move in the clip (more
## than a few degrees or centimetres) is shown for that move. Cached on the clip.
func _tokon_forms_used(a: Dictionary, fam: Dictionary) -> Dictionary:
	if a.has("forms_used"):
		return a.forms_used
	var used := {}
	var nb: int = (a.get("bones", []) as Array).size()
	var nf: int = int(a.get("frames", 0))
	var keys: PackedByteArray = a.get("keys", PackedByteArray())
	if nb > 0 and nf > 1 and not a.has("anim"):
		var idx := {}
		for i in nb:
			idx[String(a.bones[i])] = i
		var first: int = int(a.get("first", 0))
		for root in fam:
			var moved := false
			for bn in fam[root]:
				if moved or not idx.has(bn):
					continue
				var bi: int = idx[bn]
				var o0: int = (first * nb + bi) * 32
				if o0 + 28 > keys.size():
					continue
				var q0 := Quaternion(keys.decode_float(o0 + 12), keys.decode_float(o0 + 16), keys.decode_float(o0 + 20), keys.decode_float(o0 + 24)).normalized()
				var p0 := Vector3(keys.decode_float(o0), keys.decode_float(o0 + 4), keys.decode_float(o0 + 8))
				for fi in range(1, nf, 2):
					var o: int = ((first + fi) * nb + bi) * 32
					if o + 28 > keys.size():
						break
					var q := Quaternion(keys.decode_float(o + 12), keys.decode_float(o + 16), keys.decode_float(o + 20), keys.decode_float(o + 24)).normalized()
					var p := Vector3(keys.decode_float(o), keys.decode_float(o + 4), keys.decode_float(o + 8))
					if rad_to_deg(2.0 * acos(clampf(absf(q.dot(q0)), 0.0, 1.0))) > 15.0 or p.distance_to(p0) > 5.0:
						moved = true
						break
			if moved:
				used[root] = true
	a["forms_used"] = used
	return used


func _apply_wep_follow(m: Dictionary, skel: Skeleton3D) -> void:
	var used := {}
	if not m.get("tokon_forms", []).is_empty() and String(m.get("tokon_anim", {}).get("name", "")) != "" and String(m.get("move_fx_clip", "")) != "":
		used = _tokon_forms_used(_psa_load(String(m.move_fx_clip)), m.get("tokon_form_family", {}))
	for f in m.get("tokon_forms", []):
		if int(f) < skel.get_bone_count():
			skel.set_bone_pose_scale(f, Vector3.ONE * (1.0 if used.has(skel.get_bone_name(f)) else 0.0001))
	for g in m.get("wep_follow", []):
		if int(g) >= skel.get_bone_count():
			continue
		var parked := skel.get_bone_global_pose(g).origin.length() < 0.05
		skel.set_bone_pose_scale(g, Vector3.ONE * (0.0001 if parked else 1.0))


func _tokon_shaders() -> void:
	if tokon_shader != null:
		return
	tokon_shader = Shader.new()
	tokon_shader.code = """
shader_type spatial;
render_mode specular_disabled;
// Keep the texture's ink and painted shadow colors while responding to each studio light.
// _ilm G shifts the cel threshold. Vertex colors add shadow (R) and soften the edge (G).
varying float cel_bias;
varying float cel_softness;
uniform sampler2D base_tex : source_color, filter_linear_mipmap;
uniform sampler2D sss_tex : source_color, filter_linear_mipmap;
uniform sampler2D ilm_tex : filter_linear_mipmap;
uniform bool has_base = false;
uniform bool has_sss = false;
uniform bool has_ilm = false;
uniform bool has_vcol = false;
uniform bool use_uv2 = false;   // cloth/cape "VDM" meshes keep UV1 for the cloth sim; the atlas is on UV2
uniform vec4 flat_lit : source_color = vec4(0.85, 0.85, 0.85, 1.0);
void fragment() {
	vec2 uv = use_uv2 ? UV2 : UV;
	vec4 b = has_base ? texture(base_tex, uv) : flat_lit;
	vec3 sh = has_sss ? texture(sss_tex, uv).rgb : b.rgb * vec3(0.62, 0.6, 0.72);
	float line = has_base ? b.a * b.a : 1.0;
	cel_bias = has_ilm ? texture(ilm_tex, uv).g - 0.5 : 0.0;
	cel_softness = 0.012;
	if (has_vcol) {
		cel_bias -= max(0.0, 0.84 - COLOR.r) * 1.5;
		cel_softness += COLOR.g * 0.12;
	}
	ALBEDO = b.rgb * line;
	EMISSION = sh * line * 0.3;
	SPECULAR = 0.0;
	ROUGHNESS = 1.0;
}

void light() {
	float facing = dot(NORMAL, LIGHT) * 0.5 + cel_bias;
	float lit = smoothstep(-cel_softness, cel_softness, facing);
	DIFFUSE_LIGHT += 0.7 * lit * ATTENUATION * LIGHT_COLOR / PI;
}
"""
	tokon_outline_shader = Shader.new()
	tokon_outline_shader.code = """
shader_type spatial;
render_mode cull_front, unshaded, shadows_disabled;
uniform float width = 0.008;
uniform bool has_vcol = false;
uniform vec4 colour : source_color = vec4(0.05, 0.04, 0.05, 1.0);
void vertex() { VERTEX += NORMAL * width * (has_vcol ? COLOR.a * 2.0 : 0.5); }
void fragment() { ALBEDO = colour.rgb; }
"""
	tokon_hide_shader = Shader.new()
	tokon_hide_shader.code = """
shader_type spatial;
render_mode unshaded, shadows_disabled;
void fragment() { discard; }
"""


## FModel writes Unreal's vertex colours as "_UE_COLOR_0", which Godot skips. Tokon keeps its
## shading/outline controls there, so rename it to COLOR_0 in memory before loading.
func _glb_with_ue_colours(path: String) -> PackedByteArray:
	var b := FileAccess.get_file_as_bytes(path)
	if b.size() < 20 or b.decode_u32(0) != 0x46546C67:
		return PackedByteArray()
	var jlen := b.decode_u32(12)
	var js := b.slice(20, 20 + jlen).get_string_from_utf8()
	if not js.contains("\"_UE_COLOR_0\""):
		return PackedByteArray()
	js = js.replace("\"_UE_COLOR_0\"", "\"COLOR_0\"")
	var jb := js.to_utf8_buffer()
	while jb.size() % 4 != 0:
		jb.append(0x20)
	var out := PackedByteArray()
	out.resize(20)
	out.encode_u32(0, 0x46546C67)
	out.encode_u32(4, 2)
	out.encode_u32(12, jb.size())
	out.encode_u32(16, 0x4E4F534A)
	out.append_array(jb)
	out.append_array(b.slice(20 + jlen))
	out.encode_u32(8, out.size())
	return out


## Loading a Tokon *_body also brings in that costume's cloaks and weapon (they share its rig).
static var TOKON_FX_PIECE := RegEx.create_from_string("meteo|web|bomb|effect|proj|bullet|beam|shockwave|_fx")


func _tokon_add_parts(character: Dictionary) -> void:
	var body_path: String = character.path
	var fn := body_path.get_file().get_basename()
	if not fn.ends_with("_body"):
		return
	var stem := fn.trim_suffix("_body")
	var added := []
	var da := DirAccess.open(body_path.get_base_dir())
	if da == null:
		return
	for f in da.get_files():
		if f.get_extension().to_lower() != "glb" or not f.begins_with(stem + "_") or f == body_path.get_file():
			continue
		if f.get_basename().ends_with("_S"):
			continue   # stowed / alternate weapon state
		if TOKON_FX_PIECE.search(f.get_basename().to_lower()) != null:
			continue   # projectiles and effects (Hulk's meteor, Spider-Man's web shots): add them from Props if wanted
		# A piece the game animates itself (_animations/<ID>/.../Wep_<piece>/) only appears in the moves
		# that have a clip for it there: worn now, hidden, and shown + animated by those moves only.
		var clips := _tokon_piece_clips(body_path, f.get_basename().trim_prefix(stem + "_"))
		var skel0 := _main_skeleton(character)
		var before := {}
		if skel0:
			for c in skel0.get_children():
				before[c.get_instance_id()] = true
		var n_before := models.size()
		var pi := _add_prop(body_path.get_base_dir().path_join(f), character)
		if not clips.is_empty() and skel0:
			var nodes := []
			for c in skel0.get_children():
				if c is MeshInstance3D and not before.has(c.get_instance_id()):
					nodes.append(c)   # worn on the body's skeleton
			var piece: Dictionary = models[pi] if pi >= n_before and pi < models.size() else {}
			if not piece.is_empty():
				nodes.append(piece.node)   # kept as its own model (bone-synced to the body)
			for nd in nodes:
				(nd as Node3D).visible = false
			var tp: Array = character.get("tokon_pieces", [])
			tp.append({"name": f.get_basename().trim_prefix(stem + "_"), "nodes": nodes, "piece": piece, "clips": clips})
			character["tokon_pieces"] = tp
			continue
		added.append(f.get_basename().trim_prefix(stem + "_"))
	if not added.is_empty():
		_status("%s: added its %s (they share its skeleton and follow every pose; remove under Scene → Pieces)." % [fn, ", ".join(added)])


## A piece's own clips: {"dsn440.psa": path} from _animations/<ID>/<Common|CostumeNN>/<group>/Wep_<piece>[N]/
## (the numbered folders are extra copies of the piece; the first one found per clip name wins).
func _tokon_piece_clips(body_path: String, suffix: String) -> Dictionary:
	var fn := body_path.get_file().get_basename()
	var id := fn.get_slice("_", 0).to_upper()
	var game_dir := library_dir.path_join(body_path.trim_prefix(library_dir).trim_prefix("/").get_slice("/", 0))
	var root := game_dir.path_join("_animations").path_join(id)
	var want := suffix.to_lower()
	var out := {}
	if not DirAccess.dir_exists_absolute(root):
		return out
	var digits := RegEx.create_from_string("\\d+$")
	for top in DirAccess.get_directories_at(root):
		for grp in DirAccess.get_directories_at(root.path_join(top)):
			var gdir := root.path_join(top).path_join(grp)
			var subs := Array(DirAccess.get_directories_at(gdir))
			subs.sort()
			for sub in subs:
				if digits.sub(String(sub).to_lower(), "") != want:
					continue
				for f in DirAccess.get_files_at(gdir.path_join(sub)):
					if f.get_extension().to_lower() != "psa":
						continue
					var full := gdir.path_join(sub).path_join(f)
					if not out.has(f.to_lower()):
						out[f.to_lower()] = full
					# the piece's clip for body move dsn440 can be named dsa440 (one per copy of the piece)
					var nk := "#" + _tokon_move_key(f)
					if not out.has(nk):
						out[nk] = full
	return out


static func _tokon_move_key(file: String) -> String:
	var b := file.get_basename().to_lower()
	var i := 0
	while i < b.length() and b[i] >= "a" and b[i] <= "z":
		i += 1
	return b.substr(i) if i > 0 and i < b.length() else b


## Show the animated pieces the current move uses and return their bone poses for this frame.
func _tokon_pieces_update(m: Dictionary, clip_path: String, frame: float, skel: Skeleton3D) -> Dictionary:
	var res := {}
	var key := clip_path.get_file().to_lower()
	for pc in m.get("tokon_pieces", []):
		var cp: String = ""
		if key != "":
			cp = (pc.clips as Dictionary).get(key, (pc.clips as Dictionary).get("#" + _tokon_move_key(key), ""))
		for n in pc.nodes:
			if is_instance_valid(n):
				(n as Node3D).visible = cp != ""
		if cp != "" and skel:
			var pa := _psa_load(cp)
			var pf := minf(frame, float(maxi(int(pa.frames) - 1, 0)))
			var pc_piece: Dictionary = pc.get("piece", {})
			var psk: Skeleton3D = _main_skeleton(pc_piece) if not pc_piece.is_empty() and models.has(pc_piece) else null
			if psk != null and psk != skel:
				# its own skeleton: pose the piece's bones there (shared body bones are synced from the body)
				var pp := _tokon_frame(pa, psk, pf)
				for b in pp:
					psk.set_bone_pose_rotation(b, pp[b][0])
					psk.set_bone_pose_position(b, pp[b][1])
			else:
				var pose := _tokon_frame(pa, skel, pf)
				for b in pose:
					res[b] = pose[b]
	return res


## All Tokon textures under the character's folder, grouped by stem: {"lkn_10_cloak": {"base": path, ...}}.
## For each stem/kind the best file wins: this costume's folder, default palette (Color01), not Preview.
func _tokon_tex_table(model_path: String) -> Dictionary:
	var fn := model_path.get_file().get_basename()
	var parts := fn.split("_")
	var costume := parts[1] if parts.size() > 1 and parts[1].is_valid_int() else "00"
	var found := []
	_scan_dir_into_ext(model_path.get_base_dir(), 0, found, ["png", "tga"])
	var table := {}
	var score := {}
	for f in found:
		var low := String(f).get_file().get_basename().to_lower()
		for kind in ["base", "sss", "ilm", "decal"]:
			if not low.ends_with("_" + kind):
				continue
			var stem := low.trim_suffix("_" + kind)
			var sc := 0
			if String(f).contains("/Costume" + costume + "/"):
				sc += 10
			if String(f).contains("/Color01/") or String(f).contains("/Color00/"):
				sc += 3
			if String(f).contains("/Preview"):
				sc -= 5
			var k: String = stem + "|" + kind
			if not score.has(k) or sc > score[k]:
				score[k] = sc
				if not table.has(stem):
					table[stem] = {}
				table[stem][kind] = f
	return table


## Which texture stem a surface uses: CharaBase -> <ID>, CharaBase_Wep -> <ID>_wep,
## LKN_10_cloak's CharaBase -> lkn_10_cloak. Never borrows another part's textures.
func _tokon_stem_for(model_path: String, mat_name: String, table: Dictionary) -> String:
	var fn := model_path.get_file().get_basename().to_lower()
	var parts := fn.split("_")
	var id := parts[0]
	var costume := parts[1] if parts.size() > 1 and parts[1].is_valid_int() else "00"
	var part := "_".join(parts.slice(2)) if parts.size() > 2 else ""   # body, cloak, wep_gun, weapon ...
	var suf := mat_name.to_lower()
	for pre in ["charabase", "charaglow"]:
		if suf.begins_with(pre):
			suf = suf.trim_prefix(pre).trim_prefix("_")
	var tries := []
	for s in [suf, part, part.get_slice("_", 0), "wep" if (suf.begins_with("wep") or part.begins_with("wep")) else "", "#"]:
		if s == "body" or s == "vdm" or s == "fur" or s == "":
			continue
		if s == "#":
			s = ""
		for prefix in [id + "_" + costume, id]:
			var st: String = prefix + ("_" + s if s != "" else "")
			if not tries.has(st):
				tries.append(st)
	for st in tries:
		if table.has(st) and table[st].has("base"):
			return st
	# an alternate body with no colour maps of its own (Ghost Rider's SAR body in SAN's folder)
	# wears the character's main body textures: same costume number first
	if part == "body" and (suf == "" or suf == "body"):
		var alt := ""
		for st in table:
			var sp := String(st).split("_")
			if not table[st].has("base") or sp[0].length() != 3:
				continue
			if sp.size() == 2 and sp[1] == costume:
				return st
			if sp.size() == 1 and alt == "":
				alt = st
		return alt
	return ""


func _scan_dir_into_ext(dir: String, depth: int, out: Array, exts: Array) -> void:
	if depth > 6:
		return
	var da := DirAccess.open(dir)
	if da == null:
		return
	for f in da.get_files():
		if f.get_extension().to_lower() in exts:
			out.append(dir.path_join(f))
	for d in da.get_directories():
		_scan_dir_into_ext(dir.path_join(d), depth + 1, out, exts)


func _tokon_load_tex(path: String) -> Texture2D:
	if bg3_tex_cache.has(path):
		return bg3_tex_cache[path]
	var img := Image.load_from_file(path)
	var tex: Texture2D = null
	if img:
		var big := maxi(img.get_width(), img.get_height())
		if big > 2048:   # 4K Tokon maps: halve for the laptop
			var k := 2048.0 / float(big)
			img.resize(int(img.get_width() * k), int(img.get_height() * k), Image.INTERPOLATE_BILINEAR)
		img.generate_mipmaps()
		tex = ImageTexture.create_from_image(img)
	bg3_tex_cache[path] = tex
	return tex


func _apply_tokon_materials(m: Dictionary) -> void:
	var path: String = m.get("path", "")
	if not _library_game_of(path).contains("tokon"):
		return
	_tokon_shaders()
	var table := _tokon_tex_table(path)
	var body_stem := _tokon_stem_for(path, "CharaBase", table)
	var tx: Dictionary = table.get(body_stem, {})
	var decal_t: Texture2D = null
	for st in table:
		if table[st].has("decal") and (st == body_stem or decal_t == null):
			decal_t = _tokon_load_tex(table[st].decal)
	if decal_t != null and decal_t.get_width() < 32:
		decal_t = null   # 8x8 placeholder: this costume has no decals
	var mats := 0
	for mi in (m.node as Node).find_children("*", "MeshInstance3D", true, false):
		var node := mi as MeshInstance3D
		if node.mesh == null:
			continue
		for si in node.mesh.get_surface_count():
			var src := node.mesh.surface_get_material(si)
			var nm := String(src.resource_name) if src else ""
			var sm := ShaderMaterial.new()
			var vcol: bool = (node.mesh.surface_get_format(si) & Mesh.ARRAY_FORMAT_COLOR) != 0
			if nm.begins_with("CharaOutline") or nm.contains("Outline"):
				sm.shader = tokon_outline_shader
			elif nm.contains("Decal") and decal_t != null:
				var dm := StandardMaterial3D.new()   # painted-on details (emblems, face marks)
				dm.albedo_texture = decal_t
				dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				dm.cull_mode = BaseMaterial3D.CULL_DISABLED
				dm.set_meta("tokon", true)
				node.set_surface_override_material(si, dm)
				continue
			elif nm.begins_with("Flash") or nm.contains("Decal") or nm.begins_with("bake"):
				sm.shader = tokon_hide_shader   # hit-flash shell, untextured decal cards, baked proxies
			elif nm.begins_with("CharaBase") or nm.begins_with("Chara"):
				var stx: Dictionary = table.get(_tokon_stem_for(path, nm, table), {})
				var base_t: Texture2D = _tokon_load_tex(stx.base) if stx.has("base") else null
				var sss_t: Texture2D = _tokon_load_tex(stx.sss) if stx.has("sss") else null
				var ilm_t: Texture2D = _tokon_load_tex(stx.ilm) if stx.has("ilm") else null
				sm.shader = tokon_shader
				sm.set_shader_parameter("use_uv2", nm.contains("VDM") and (node.mesh.surface_get_format(si) & Mesh.ARRAY_FORMAT_TEX_UV2) != 0)
				sm.set_shader_parameter("has_base", base_t != null)
				sm.set_shader_parameter("has_sss", sss_t != null)
				sm.set_shader_parameter("has_ilm", ilm_t != null)
				if base_t:
					sm.set_shader_parameter("base_tex", base_t)
				if sss_t:
					sm.set_shader_parameter("sss_tex", sss_t)
				if ilm_t:
					sm.set_shader_parameter("ilm_tex", ilm_t)
			else:
				continue
			sm.set_shader_parameter("has_vcol", vcol)
			sm.set_meta("tokon", true)
			node.set_surface_override_material(si, sm)
			mats += 1
	m["tokon_textured"] = tx.size()
	if tx.is_empty() and String(path.get_file()).ends_with("_body.glb"):
		_status("%s: no colour textures exported for this character yet (FModel → right-click its Chara folder → Save Folder's Packages Textures)." % path.get_file())
	if not loading_parts_guard:
		call_deferred("_tokon_add_parts_done", m)


# ---- Tokon game animations (.psa from FModel's ActorX export) ----
var tokon_anim_cache := {}
var anim_list_cache := {}
var linked_games := {}
var tokon_anim_ui := {}
var tokon_nicks := {}
var tokon_play := {}
var tokon_loop := true
var anim_in_place := true
var anim_autoplay := true
var anim_step := 0.25
var anim_speed := 1.0


## ActorX .psa: BONENAMES (120 B each), ANIMINFO (168 B), ANIMKEYS (pos3 quat4 time = 32 B,
## frame-major). Keys are Unreal-space centimetres; see _tokon_frame for the conversion.
func _psa_load(path: String) -> Dictionary:
	if tokon_anim_cache.has(path):
		return tokon_anim_cache[path]
	if path.begins_with("glbclip:"):
		return _glb_clip_load(path)
	var b := FileAccess.get_file_as_bytes(path)
	var out := {"bones": [], "frames": 0, "rate": 60.0, "keys": PackedByteArray(), "first": 0}
	var o := 0
	while o + 32 <= b.size():
		var cid := b.slice(o, o + 20).get_string_from_ascii()
		var sz := b.decode_s32(o + 24)
		var cnt := b.decode_s32(o + 28)
		o += 32
		var d := b.slice(o, o + sz * cnt)
		if cid.begins_with("BONENAMES"):
			for i in cnt:
				out.bones.append(d.slice(i * sz, i * sz + 64).get_string_from_ascii())
		elif cid.begins_with("ANIMINFO") and cnt > 0:
			out.rate = d.decode_float(152)
			out.first = d.decode_s32(160)
			out.frames = d.decode_s32(164)
		elif cid.begins_with("ANIMKEYS"):
			out.keys = d
		o += sz * cnt
	# Additive clips (hit reactions, turns, jump landings ...) store only the change from a base
	# pose for the bones they animate; played raw they fold the body flat.
	out["additive"] = _psa_is_additive(out)
	if out.additive:
		out["base"] = _psa_additive_base(path)
	tokon_anim_cache[path] = out
	if tokon_anim_cache.size() > 24:
		tokon_anim_cache.erase(tokon_anim_cache.keys()[0])
	return out


## One frame as {bone_index: [Quaternion, Vector3]} for this skeleton. Unreal -> this glTF:
## position (x, z, -y) / 100; rotation (-x, -z, y, w), root bone un-mirrored (x, z, -y, w).
## Worked out against the ref pose and static bones of LKN (exact on all 21 static bones).
func _tokon_frame(a: Dictionary, skel: Skeleton3D, frame: float) -> Dictionary:
	if a.has("anim"):
		return _glb_clip_frame(a, skel, frame)
	var res := {}
	var nb: int = a.bones.size()
	if nb == 0 or a.frames <= 0:
		return res
	frame = clampf(frame, 0.0, float(a.frames - 1))
	var f0 := int(floor(frame))
	var f1 := mini(f0 + 1, a.frames - 1)
	var w := frame - float(f0)   # between-frame blend: slerp rotations, lerp positions
	var keys: PackedByteArray = a.keys
	for bi in nb:
		var sb := skel.find_bone(a.bones[bi])
		if sb < 0:
			continue
		var o: int = ((a.first + f0) * nb + bi) * 32
		var o1: int = ((a.first + f1) * nb + bi) * 32
		if o1 + 28 > keys.size():
			break
		var q := _psa_q(keys, o, bi == 0)
		var pos := Vector3(keys.decode_float(o), keys.decode_float(o + 8), -keys.decode_float(o + 4)) * 0.01
		if w > 0.0001:
			q = q.slerp(_psa_q(keys, o1, bi == 0), w)
			pos = pos.lerp(Vector3(keys.decode_float(o1), keys.decode_float(o1 + 8), -keys.decode_float(o1 + 4)) * 0.01, w)
		if bi == 0:
			pos = skel.get_bone_rest(sb).origin   # keep the character where it stands
		res[sb] = [q, pos]
	if a.get("additive", false):
		# result = delta * base rotation, base + delta position (Unreal's additive accumulate);
		# bones the clip doesn't animate hold the reference pose and take the base instead.
		var base := {}
		var bp: String = a.get("base", "")
		if bp != "":
			var ba := _psa_load(bp)
			if not ba.get("additive", false):
				base = _tokon_frame(ba, skel, 0.0)
		for bi in nb:
			var sb := skel.find_bone(a.bones[bi])
			if sb < 0 or not res.has(sb):
				continue
			var bq: Quaternion
			var bpos: Vector3
			if base.has(sb):
				bq = base[sb][0]
				bpos = base[sb][1]
			else:
				var r := skel.get_bone_rest(sb)
				bq = r.basis.get_rotation_quaternion()
				bpos = r.origin
			var d: Array = res[sb]
			if bi == 0:
				res[sb] = [bq, skel.get_bone_rest(sb).origin]
			elif _psa_key_is_delta(d, skel, sb):
				res[sb] = [(d[0] * bq).normalized(), bpos + d[1]]
			else:
				res[sb] = [bq, bpos]
	return res


## Additive clip test: the main body bones' offsets are ~0 (only the change is stored).
func _psa_is_additive(a: Dictionary) -> bool:
	var nb: int = a.bones.size()
	if nb < 8 or a.frames <= 0:
		return false
	var keys: PackedByteArray = a.keys
	var idx := {}
	for i in nb:
		idx[String(a.bones[i]).to_lower()] = i
	var z := 0
	var n := 0
	for k in ["spine_01", "spine_02", "spine_03", "neck_01", "head", "thigh_l", "calf_l", "upperarm_l", "lowerarm_l"]:
		if not idx.has(k):
			continue
		var o: int = (a.first * nb + int(idx[k])) * 32
		if o + 12 > keys.size():
			continue
		n += 1
		if Vector3(keys.decode_float(o), keys.decode_float(o + 4), keys.decode_float(o + 8)).length() < 0.02:
			z += 1
	return n >= 3 and z >= mini(4, n)


## In an additive clip, is this key a change (delta) or a copy of the reference pose? A delta's
## offset sits near zero, a reference key's near the bone's rest offset.
func _psa_key_is_delta(d: Array, skel: Skeleton3D, sb: int) -> bool:
	var r := skel.get_bone_rest(sb)
	var pos: Vector3 = d[1]
	if r.origin.length() > 0.002:
		return pos.length() < (pos - r.origin).length()
	var rq := r.basis.get_rotation_quaternion()
	return not (absf(rq.dot(d[0])) > 0.99999 and rq.get_angle() > 0.02)


## Base pose for an additive clip: an idle in the same folder with the same stance
## (crouch / prone / swim / ...), else none (the skeleton's rest pose is used).
func _psa_additive_base(path: String) -> String:
	var dir := path.get_base_dir()
	var nm := path.get_file().get_basename().to_lower()
	var stance := ""
	for st in ["crouch", "prone", "swim", "sit", "kneel", "vehicle"]:
		if ("_" + st) in nm:
			stance = st
			break
	var best := ""
	var best_score := -1000
	for f in DirAccess.get_files_at(dir):
		var l := f.to_lower()
		if not l.ends_with(".psa") or not l.begins_with("a_") or not ("idle" in l):
			continue
		if "hit" in l or "flinch" in l or "additive" in l or "_add" in l:
			continue
		var score := 10
		if stance != "":
			score = 100 if ("_" + stance) in l else 0
		elif "crouch" in l or "prone" in l or "swim" in l:
			score = 0
		score -= l.length() / 8
		if score > best_score:
			best_score = score
			best = dir.path_join(f)
	return best


func _psa_q(keys: PackedByteArray, o: int, root: bool) -> Quaternion:
	var qx := keys.decode_float(o + 12)
	var qy := keys.decode_float(o + 16)
	var qz := keys.decode_float(o + 20)
	var qw := keys.decode_float(o + 24)
	return (Quaternion(qx, qz, -qy, qw) if root else Quaternion(-qx, -qz, qy, qw)).normalized()


# ---- Animation clips stored as .glb files (Metroid Prime 4 via Mocktroid) ------------------
# <game>/_animations/<rig>/<clip>.glb holds the skeleton plus one clip;
# <game>/_animations/_models/<model GUID>.json lists a model's clips:
#   {"model", "file" (the model's .glb name), "rig", "fps", "clips": [{"name", "file", "frames"}]}

var glb_clip_models := {}     # game dir -> {model file name (lower case) -> index dictionary}


func _clip_index_dir(model_path: String) -> String:
	var g := _library_game_of(model_path)
	if g == "":
		return ""
	var d := _game_dir(g).path_join("_animations/_models")
	return d if DirAccess.dir_exists_absolute(d) else ""


func _glb_clip_index(model_path: String) -> Dictionary:
	var d := _clip_index_dir(model_path)
	if d == "":
		return {}
	if not glb_clip_models.has(d):
		var m := {}
		for f in DirAccess.get_files_at(d):
			if f.get_extension().to_lower() != "json" or f.begins_with("_clips_"):
				continue   # "_clips_…" = shared clip lists, read only when a model uses one
			var v = JSON.parse_string(FileAccess.get_file_as_string(d.path_join(f)))
			if v is Dictionary and v.has("file"):
				m[String(v.file).get_file().to_lower()] = v
			elif v is Dictionary and v.has("files"):
				# Crimson Desert: one index per skeleton group lists every model that uses it
				for mf in v.files:
					m[String(mf).get_file().to_lower()] = v
		glb_clip_models[d] = m
	var hit: Dictionary = (glb_clip_models[d] as Dictionary).get(model_path.get_file().to_lower(), {})
	if hit.is_empty() and _library_game_of(model_path) == "bg3":
		# BG3: one index per skeleton (_rig_HUM_M.json), chosen from the model's race/body prefix
		var rig := _bg3_rig_of(model_path)
		if rig != "":
			if not glb_clip_models.has(d + "|rig|" + rig):
				var f := d.path_join("_rig_%s.json" % rig)
				var v = JSON.parse_string(FileAccess.get_file_as_string(f)) if FileAccess.file_exists(f) else null
				glb_clip_models[d + "|rig|" + rig] = v if v is Dictionary else {}
			hit = glb_clip_models[d + "|rig|" + rig]
	if hit.has("clips_from") and not hit.has("clips"):
		# Battlefront II: thousands of clips per rig, so each model's index names one shared list
		var key := d + "|from|" + String(hit.clips_from)
		if not glb_clip_models.has(key):
			var f := d.path_join(String(hit.clips_from))
			var v = JSON.parse_string(FileAccess.get_file_as_string(f)) if FileAccess.file_exists(f) else null
			glb_clip_models[key] = v if v is Dictionary else {}
		var shared: Dictionary = glb_clip_models[key]
		hit = hit.duplicate()
		hit["clips"] = shared.get("clips", [])
		if not hit.has("rig"):
			hit["rig"] = shared.get("rig", "")
	return hit


## BG3 body prefix -> animation skeleton. Elves, half-elves, tieflings, githyanki and drow use the
## human skeletons; half-orcs the "strong" human ones.
func _bg3_rig_of(model_path: String) -> String:
	var f := model_path.get_file().to_upper()
	var rx := RegEx.create_from_string("^(HUM|ELF|HEL|HEF|TIF|GTY|GTH|DRW|HRC|HOR|DWR|HFL|GNO|DGB|CHD|CAMBION|ZOM_HUM)_(MS|FS|M|F)_")
	var r := rx.search(f)
	if r == null:
		return ""
	var race := r.get_string(1)
	var body := r.get_string(2)
	var hum := "HUM_" + body
	var own := ""
	match race:
		"DWR", "HFL", "GNO":
			return race + "_" + body.left(1)
		"DGB":
			# dragonborn share the strong human skeleton bone for bone
			own = "DGB_" + body.left(1)
			hum = "HUM_" + body.left(1) + "S"
		"CAMBION":
			# cambions: female = human female skeleton, male = strong human male (checked bone for bone)
			hum = "HUM_F" if body.begins_with("F") else "HUM_MS"
		"HRC", "HOR":
			own = "HRC_" + body.left(1)
			hum = "HUM_" + body.left(1) + "S"
		"ELF":
			own = "ELF_" + body.left(1)
		"GTY", "GTH":
			own = "GTY_" + body.left(1)
	# races with their own animation set (elves, githyanki, half-orcs) use it when it was converted
	var d := _clip_index_dir(model_path)
	if own != "" and d != "" and FileAccess.file_exists(d.path_join("_rig_%s.json" % own)):
		return own
	return hum


## {"Group/Clip name": "glbclip:<path>|<frames>|<fps>"}. Groups come from the clips' name prefixes.
func _glb_clip_list(model_path: String) -> Dictionary:
	var e := _glb_clip_index(model_path)
	var own := _glb_clip_list_own(model_path, e) if not e.is_empty() else {}
	if not own.is_empty():
		return own   # a character with clips of its own gets just those, not other characters' moves
	var borrowed := _glb_clips_borrowed(model_path, String(e.get("rig", "")), own)
	for k in borrowed:
		own[k] = borrowed[k]
	return own


func _glb_clip_list_own(model_path: String, e: Dictionary) -> Dictionary:
	var rig_dir := _clip_index_dir(model_path).get_base_dir().path_join(String(e.get("rig", "")))
	var fps := float(e.get("fps", 60))
	var clips: Array = e.get("clips", [])
	var prefix_count := {}
	var extra_count := {}
	var extras := 0
	var cutscenes := 0
	for c in clips:
		var px := _clip_group(String(c.get("name", "")))
		if c.get("extra", false):
			extras += 1
			extra_count[px] = int(extra_count.get(px, 0)) + 1
			continue
		prefix_count[px] = int(prefix_count.get(px, 0)) + 1
		if _clip_cutscene_group(String(c.get("name", ""))) != "":
			cutscenes += 1
	var out := {}
	for c in clips:
		var nm := String(c.get("name", "")).replace("/", "_")
		if c.get("extra", false):
			# clips from the game's other character files with this skeleton (gameplay moves)
			var ex := _clip_group(nm)
			var eg := "Gameplay"
			if extras >= 30:
				eg = "Gameplay · " + (ex if int(extra_count.get(ex, 0)) >= 3 else "other")
			if cutscenes > 0 and _clip_combat_group(nm) != "":
				eg = "Combat & cannon"
			out["%s/%s" % [eg, nm]] = "glbclip:%s|%d|%s" % [rig_dir.path_join(String(c.get("file", ""))), int(c.get("frames", 1)), fps]
			continue
		var px := _clip_group(nm)
		var grp := px if int(prefix_count.get(px, 0)) >= 3 and prefix_count.size() > 1 else "Other"
		if cutscenes > 0:
			var cg := _clip_cutscene_group(nm)
			grp = cg if cg != "" else "Poses & moves"
		elif prefix_count.size() <= 1 or clips.size() < 12:
			grp = "All"
		if cutscenes > 0 and _clip_combat_group(nm) != "":
			grp = "Combat & cannon"
		var f := rig_dir.path_join(String(c.get("file", "")))
		out["%s/%s" % [grp, nm]] = "glbclip:%s|%d|%s" % [f, int(c.get("frames", 1)), fps]
	return out


## Clips that are fighting / cannon work (shooting, aiming, dodges, hits, grapples, Viola attacks)
## get their own group so they're easy to find among cutscenes and travel loops.
var _combat_rx: RegEx

func _clip_combat_group(nm: String) -> String:
	if _combat_rx == null:
		_combat_rx = RegEx.create_from_string("(?i)shoot|cannon|aim|dodge|impact|hit|attack|shield|punch|grapple|controlbeam|swipe|lockon|psychic_chain|grab|struggle|damage|melee|charge|missile|fire")
	if _clip_cutscene_group(nm) != "" or nm.to_lower().begins_with("zt_"):
		return ""
	return "Combat & cannon" if _combat_rx.search(nm) != null else ""


## Metroid Prime 4 cutscene shots are named <area>_<number>_<scene>_shotNN_…: one group per area.
const MP4_AREAS := {"fg": "Fury Green", "fp": "Flare Pool", "ib": "Ice Belt", "vf": "Volt Forge", "gm": "Great Mines",
	"ct": "Chrono Tower", "sv": "Sol Valley", "gf": "Federation ship"}
var _cut_rx: RegEx

func _clip_cutscene_group(nm: String) -> String:
	if _cut_rx == null:
		_cut_rx = RegEx.create_from_string("^([a-z]{2})_\\d{3,4}_.*shot")
	var m := _cut_rx.search(nm.to_lower())
	if m == null:
		return ""
	var code := m.get_string(1)
	return "Cutscenes · %s (%s)" % [MP4_AREAS[code], code] if MP4_AREAS.has(code) else "Cutscenes · %s" % code.to_upper()


## Clips another skeleton in the same game holds, offered to this model when that skeleton has
## most of this model's joints (Samus's cutscene skeleton and the player's gameplay skeleton share
## every body joint; only the face and effect markers differ). Bones are matched by name and
## rest-pose differences are corrected when a frame is sampled (_glb_clip_frame).
var glb_clip_rigs := {}       # clip index dir -> {rig: {"joints": [...], "models": [index dicts]}}

func _glb_rig_table(d: String) -> Dictionary:
	if glb_clip_rigs.has(d):
		return glb_clip_rigs[d]
	var models: Dictionary = {}
	for k in (glb_clip_models.get(d, {}) as Dictionary):
		var v: Dictionary = glb_clip_models[d][k]
		var rig := String(v.get("rig", ""))
		if rig == "":
			continue
		if not models.has(rig):
			models[rig] = []
		models[rig].append(v)
	var cache_path := _profile_path("clip_rigs_%s.json" % d.md5_text())
	var cached = JSON.parse_string(FileAccess.get_file_as_string(cache_path)) if FileAccess.file_exists(cache_path) else null
	var joints := {}
	if cached is Dictionary and int(cached.get("count", -1)) == models.size():
		joints = cached.get("joints", {})
	else:
		var root := d.get_base_dir()
		for rig in models:
			var first: Dictionary = (models[rig] as Array)[0]
			var cl: Array = first.get("clips", [])
			if cl.is_empty():
				continue
			joints[rig] = _glb_node_names(root.path_join(String(rig)).path_join(String(cl[0].get("file", ""))))
		var f := FileAccess.open(cache_path, FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify({"count": models.size(), "joints": joints}))
	var out := {}
	for rig in models:
		out[rig] = {"joints": joints.get(rig, []), "models": models[rig]}
	glb_clip_rigs[d] = out
	return out


## Node names in a .glb (reads only its JSON header).
func _glb_node_names(path: String) -> Array:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 20:
		return []
	f.seek(12)
	var n := f.get_32()
	f.seek(20)
	var j = JSON.parse_string(f.get_buffer(n).get_string_from_utf8())
	var out := []
	if j is Dictionary:
		for nd in j.get("nodes", []):
			if not (nd as Dictionary).has("mesh"):
				out.append(String(nd.get("name", "")))
	return out


## The model's skin joint names (from its .glb header).
func _glb_skin_joint_names(path: String) -> Array:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 20:
		return []
	f.seek(12)
	var n := f.get_32()
	f.seek(20)
	var j = JSON.parse_string(f.get_buffer(n).get_string_from_utf8())
	var out := []
	if j is Dictionary:
		var nodes: Array = j.get("nodes", [])
		for sk in j.get("skins", []):
			for ji in sk.get("joints", []):
				if int(ji) < nodes.size():
					out.append(String(nodes[int(ji)].get("name", "")))
		if out.is_empty():
			for nd in nodes:
				if not (nd as Dictionary).has("mesh"):
					out.append(String(nd.get("name", "")))
	return out


func _glb_clips_borrowed(model_path: String, own_rig: String, have: Dictionary) -> Dictionary:
	var d := _clip_index_dir(model_path)
	if d == "":
		return {}
	if _glb_clip_index(model_path).has("borrow"):
		return {}   # the index already lists the family clips it borrows (Spider-Man Remastered)
	_glb_clip_index(model_path)   # make sure the game's index is read
	var mine := {}
	for nm in _glb_skin_joint_names(model_path):
		mine[nm] = true
	if mine.size() < 20:
		return {}
	var table := _glb_rig_table(d)
	var picks := []
	# Chaotic: every creature has "Bip..." bones but each skeleton is built differently (bone axes, lengths),
	# so another creature's clips twist this one. Only its own variants (maxxor / maxxor_r) share clips.
	var own_family := ""
	if _library_game_of(model_path) == "chaotic":
		own_family = own_rig.trim_suffix("_r")
	for rig in table:
		if rig == own_rig:
			continue
		if _library_game_of(model_path) == "chaotic" and String(rig).trim_suffix("_r") != own_family:
			continue
		var shared := 0
		for jn in table[rig].joints:
			if mine.has(jn):
				shared += 1
		if shared >= 30 and shared >= mine.size() * 0.5:
			picks.append([shared, rig])
	picks.sort_custom(func(a, b) -> bool: return a[0] > b[0])
	var names := {}
	for k in have:
		names[String(k).get_slice("/", 1)] = true
	var root := d.get_base_dir()
	var out := {}
	var count := {}
	var entries := []
	for pk in picks:
		var rig: String = pk[1]
		for v in table[rig].models:
			var fps := float(v.get("fps", 60))
			for c in v.get("clips", []):
				var nm := String(c.get("name", "")).replace("/", "_")
				if names.has(nm):
					continue
				names[nm] = true
				var px := _clip_group(nm)
				count[px] = int(count.get(px, 0)) + 1
				entries.append([nm, px, "glbclip:%s|%d|%s" % [root.path_join(rig).path_join(String(c.get("file", ""))), int(c.get("frames", 1)), fps]])
	for e in entries:
		var cg := _clip_cutscene_group(String(e[0]))
		var g := cg if cg != "" else ("Gameplay · " + (String(e[1]) if int(count.get(e[1], 0)) >= 3 else "other") if entries.size() >= 30 else "Gameplay")
		if _clip_combat_group(String(e[0])) != "":
			g = "Combat & cannon"
		out["%s/%s" % [g, e[0]]] = e[2]
	return out


func _clip_group(nm: String) -> String:
	var t := nm.strip_edges()
	for sep in ["_", " ", "-", "."]:
		var i := t.find(sep)
		if i > 0:
			t = t.substr(0, i)
	return t.capitalize() if t != "" else "Other"


func _glb_clip_load(path: String) -> Dictionary:
	var parts := path.trim_prefix("glbclip:").split("|")
	var out := {"bones": ["-"], "frames": int(parts[1]) if parts.size() > 1 else 1,
		"rate": float(parts[2]) if parts.size() > 2 else 60.0, "first": 0}
	var f := String(parts[0])
	if f.get_extension().to_lower() == "json" and FileAccess.file_exists(f):
		out["anim"] = _json_clip_animation(f)   # BG3 clips: local bone keys straight from the game
	elif FileAccess.file_exists(f):
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		if doc.append_from_file(f, st) == OK:
			var sc := doc.generate_scene(st)
			if sc:
				for ap in sc.find_children("*", "AnimationPlayer", true, false):
					var lst := (ap as AnimationPlayer).get_animation_list()
					if lst.size() > 0:
						out["anim"] = (ap as AnimationPlayer).get_animation(lst[0])
						break
				var rests := {}
				for sk in sc.find_children("*", "Skeleton3D", true, false):
					var s3 := sk as Skeleton3D
					for bi in s3.get_bone_count():
						var r := s3.get_bone_rest(bi)
						rests[s3.get_bone_name(bi)] = [r.basis.get_rotation_quaternion(), r.origin]
				if out.has("anim") and rests.is_empty():
					# clip files with a plain node tree and no skin (Spider-Man Remastered): Godot keys
					# them by node path, so re-key each track by its bone name like skinned clips
					var an0: Animation = (out.anim as Animation).duplicate()
					for ti in an0.get_track_count():
						var tp := an0.track_get_path(ti)
						if String(tp.get_concatenated_subnames()) == "" and tp.get_name_count() > 0:
							an0.track_set_path(ti, NodePath("Skeleton3D:" + String(tp.get_name(tp.get_name_count() - 1))))
					out["anim"] = an0
					for nd in sc.find_children("*", "Node3D", true, false):
						var t3 := (nd as Node3D).transform
						rests[String(nd.name)] = [t3.basis.get_rotation_quaternion(), t3.origin]
				out["src_rest"] = rests
				sc.free()
	if not out.has("anim"):
		out["anim"] = Animation.new()   # no key data: stays in the bind pose
	tokon_anim_cache[path] = out
	if tokon_anim_cache.size() > 24:
		tokon_anim_cache.erase(tokon_anim_cache.keys()[0])
	return out


func _glb_clip_frame(a: Dictionary, skel: Skeleton3D, frame: float) -> Dictionary:
	var res := {}
	var an: Animation = a.anim
	var t := clampf(frame, 0.0, float(maxi(int(a.frames) - 1, 0))) / maxf(float(a.rate), 1.0)
	t = minf(t, an.length)
	for ti in an.get_track_count():
		var bname := String(an.track_get_path(ti).get_concatenated_subnames())
		if bname == "AITrajectory":
			continue   # Battlefront II: the game's facing / root-motion marker, keyed in its own axes (tips the body over)
		var b := skel.find_bone(bname)
		if b < 0:
			continue
		var rq := skel.get_bone_rest(b).basis.get_rotation_quaternion()
		var ro := skel.get_bone_rest(b).origin
		if not res.has(b):
			res[b] = [rq, ro]
		# clips made on another skeleton: apply the change from that skeleton's rest pose to ours
		var src = (a.get("src_rest", {}) as Dictionary).get(skel.get_bone_name(b))
		match an.track_get_type(ti):
			Animation.TYPE_ROTATION_3D:
				var q := an.rotation_track_interpolate(ti, t)
				res[b][0] = (rq * ((src[0] as Quaternion).inverse() * q)).normalized() if src != null else q
			Animation.TYPE_POSITION_3D:
				var p := an.position_track_interpolate(ti, t)
				res[b][1] = ro + (p - (src[1] as Vector3)) if src != null else p
	return res


## Animations for a Tokon model: models/<tokon>/_animations/<ID>/{Common,CostumeNN}/<group>/Body/*.psa
## The file a character's game animations are looked up by: the model itself, or for a character
## put together in the builder, its body (or any piece) - all pieces of a kit share one skeleton.
func _anim_path_of(m: Dictionary) -> String:
	var p := String(m.get("path", ""))
	if not p.begins_with("build:"):
		return p
	var b: Dictionary = m.get("build", {})
	for slot in ["Body", "Pants", "Outfit", "Head"]:
		if String(b.get(slot, "")) != "":
			return String(b[slot])
	for slot in b:
		if String(b[slot]) != "":
			return String(b[slot])
	return p


func _tokon_anim_list(model_path: String) -> Dictionary:
	if anim_list_cache.has(model_path):
		return anim_list_cache[model_path]
	var res := {}
	if _clip_index_dir(model_path) != "":
		res = _glb_clip_list(model_path)
	elif _library_game_of(model_path) == "dune-awakening":
		res = _dune_anim_list(model_path)
	elif _library_game_of(model_path).contains("tokon"):
		res = _tokon_anim_list_scan(model_path)
	else:
		res = _rivals_anim_list(model_path)
	anim_list_cache[model_path] = res
	return res


## Who owns a model's animations (nickname key): Tokon chara ID (LKN) or the hero folder (Hulk).
func _anim_owner_id(model_path: String) -> String:
	if _clip_index_dir(model_path) != "":
		var e: Dictionary = _glb_clip_index(model_path)
		return String(e.get("rig", model_path.get_file().get_basename()))
	if _library_game_of(model_path) == "dune-awakening":
		var dr := _dune_anim_root(model_path)
		return dr.get_file() if dr != "" else model_path.get_file().get_basename()
	if _library_game_of(model_path).contains("tokon"):
		return model_path.get_file().get_slice("_", 0).to_upper()
	var d := _anim_hero_dir(model_path)
	return d.get_file() if d != "" else model_path.get_file().get_basename()


## Dune: Awakening (FModel export organised by organize_dune_fmodel.py):
##   <library>/_animations/Humans/<group...>/*.psa      every human (they all share SK_Mannequin)
##   <library>/_animations/Creatures/<Name>/...*.psa    a creature, matched by name
var dune_creature_dirs := {}   # library root -> [creature folder names]
var dune_anim_lists := {}      # animation root -> {"Group/clip": path}


func _dune_anim_root(model_path: String) -> String:
	var root := _game_dir("dune-awakening").path_join("_animations")
	if not DirAccess.dir_exists_absolute(root):
		return ""
	var rel := _rel_lib(model_path).to_lower()
	if rel.contains("/creatures/"):
		var cr := root.path_join("Creatures")
		if not DirAccess.dir_exists_absolute(cr):
			return ""
		if not dune_creature_dirs.has(cr):
			var names := Array(DirAccess.get_directories_at(cr))
			names.sort_custom(func(x: String, y: String) -> bool: return x.length() > y.length())
			dune_creature_dirs[cr] = names
		var squashed := rel.replace("_", "").replace(" ", "")
		for n in dune_creature_dirs[cr]:
			if String(n).length() >= 3 and squashed.contains(String(n).to_lower().replace("_", "").replace(" ", "")):
				return cr.path_join(n)
		return ""
	for skip in ["/vehicles/", "/placables/", "/placeables/", "/environment/", "/tools/", "/consumables/", "/gadgetsabilities/", "/dungeons/", "/props/", "/weapons/"]:
		if rel.contains(skip):
			return ""
	var h := root.path_join("Humans")
	return h if DirAccess.dir_exists_absolute(h) else ""


func _dune_anim_list(model_path: String) -> Dictionary:
	var root := _dune_anim_root(model_path)
	if root == "":
		return {}
	if dune_anim_lists.has(root):
		return dune_anim_lists[root]
	var found := []
	_scan_dir_into_ext(root, 0, found, ["psa"])
	var out := {}
	dune_anim_lists[root] = out
	for f in found:
		var rel := String(f).trim_prefix(root + "/")
		var grp := rel.get_base_dir()
		if grp == "":
			grp = "General"
		grp = grp.replace("/", " › ")
		out["%s/%s" % [grp, String(f).get_file().get_basename()]] = f
	return out


## Marvel Rivals layout (organised library): <Hero>/<skin>/<form>.glb, <Hero>/_animations/<skin id>/<group...>/*.psa
func _anim_hero_dir(model_path: String) -> String:
	var d := model_path.get_base_dir()
	for i in 3:
		if DirAccess.dir_exists_absolute(d.path_join("_animations")):
			return d
		d = d.get_base_dir()
	return ""


func _rivals_anim_list(model_path: String) -> Dictionary:
	var hero := _anim_hero_dir(model_path)
	if hero == "":
		return {}
	var root := hero.path_join("_animations")
	var skins := Array(DirAccess.get_directories_at(root))
	skins.sort()
	# this skin's own animations win; the default skin (lowest id, ...001) supplies everything else
	var skin_dir := model_path.get_base_dir().get_file()
	var own := ""
	for sk in skins:
		if skin_dir.contains(String(sk)):
			own = sk
	var order := []
	for sk in skins:
		if String(sk).ends_with("001") and sk != own:
			order.append(sk)
	if own != "":
		order.append(own)
	var out := {}
	# multi-form heroes (Hulk: Bruce Banner / Hero Hulk / Monster Hulk) keep each form's animations in a
	# folder named after the form: show only this model's form
	var form := model_path.get_file().get_basename().trim_suffix(" (showcase)")
	for sk in order:
		var found := []
		_scan_dir_into_ext(root.path_join(sk), 0, found, ["psa"])
		var has_form := DirAccess.dir_exists_absolute(root.path_join(sk).path_join(form))
		for f in found:
			var rel := String(f).trim_prefix(root.path_join(sk) + "/")
			if has_form:
				if not rel.begins_with(form + "/"):
					continue
				rel = rel.trim_prefix(form + "/")
			var grp := rel.get_base_dir()
			if grp == "":
				grp = "General"
			grp = grp.replace("/", " › ")
			out["%s/%s" % [grp, String(f).get_file().get_basename()]] = f
	return out


func _tokon_anim_list_scan(model_path: String) -> Dictionary:
	var fn := model_path.get_file().get_basename()
	var parts := fn.split("_")
	var id := parts[0].to_upper()
	var costume := parts[1] if parts.size() > 1 and parts[1].is_valid_int() else "00"
	var game_dir := library_dir.path_join(model_path.trim_prefix(library_dir).trim_prefix("/").get_slice("/", 0))
	var root := game_dir.path_join("_animations").path_join(id)
	var found := []
	_scan_dir_into_ext(root, 0, found, ["psa"])
	var out := {}   # "Group/name" -> path; this costume's own version wins over Common
	for want_costume in [false, true]:
		for f in found:
			var rel := String(f).trim_prefix(root + "/")
			var own := rel.begins_with("Costume" + costume + "/")
			if own != want_costume or not rel.contains("/Body/"):
				continue
			if not own and not rel.begins_with("Common/"):
				continue
			var nm := String(f).get_file().get_basename()
			if nm.to_lower().contains("face") or nm.contains("mouth"):
				continue
			var grp := rel.get_slice("/", 1)
			if grp == "VS":
				grp = "VS " + rel.get_slice("/", 2)
			out["%s/%s" % [grp, nm]] = f
	return out


func _tokon_anim_nicks() -> Dictionary:
	if tokon_nicks.is_empty():
		var txt := FileAccess.get_file_as_string(_profile_path("tokon_anim_nicks.json"))
		var d = JSON.parse_string(txt) if txt != "" else null
		tokon_nicks = d if d is Dictionary else {"_": true}
	return tokon_nicks


func _tokon_save_nicks() -> void:
	var f := FileAccess.open(_profile_path("tokon_anim_nicks.json"), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(tokon_nicks))


func _tokon_anim_section(m: Dictionary, box: Control, rebuild: Callable) -> void:
	var lst := _tokon_anim_list(_anim_path_of(m))
	if lst.is_empty():
		return
	var id := _anim_owner_id(_anim_path_of(m))
	var nicks := _tokon_anim_nicks()
	var names := lst.keys()
	names.sort()
	var groups := []
	for n in names:
		var g := String(n).get_slice("/", 0)
		if not groups.has(g):
			groups.append(g)
	var first_group := groups.find("Default") if groups.has("Default") else (groups.find("Poses & moves") if groups.has("Poses & moves") else 0)
	for gi in groups.size():
		if String(groups[gi]).begins_with("Gameplay"):
			first_group = gi
			break
	if groups.has("Combat & cannon"):
		first_group = groups.find("Combat & cannon")
	var st: Dictionary = m.get("tokon_anim", {"group": first_group, "name": "", "frame": 0})
	m["tokon_anim"] = st
	st.group = clampi(int(st.group), 0, groups.size() - 1)
	var cur := []
	for n in names:
		if String(n).get_slice("/", 0) == groups[st.group]:
			cur.append(String(n).get_slice("/", 1))
	var label_of := func(nm: String) -> String:
		var k := id + "/" + nm
		return ("%s  (%s)" % [nicks[k], nm]) if nicks.has(k) and String(nicks[k]) != "" else nm
	UIKit.option(box, "Group", groups, st.group, func(i: int) -> void:
		_tokon_stop(m)
		st.group = i
		st.name = ""
		rebuild.call())
	var shown: Array = ["(choose)"]
	for nm in cur:
		shown.append(label_of.call(nm))
	var idx := cur.find(String(st.name)) + 1
	var pick := func(nm: String) -> void:
		_tokon_stop(m)
		st.name = nm
		st.frame = 0
		_tokon_show_frame(m, lst)
		if anim_autoplay:
			var key := "%s/%s" % [groups[st.group], nm]
			if lst.has(key):
				tokon_play = {"on": true, "m": m, "a": _psa_load(lst[key]), "t": 0.0, "slider": null, "lst": lst}
				OS.low_processor_usage_mode = false
		rebuild.call()
	UIKit.option(box, "Animation", shown, idx, func(i: int) -> void:
		if i > 0:
			pick.call(cur[i - 1]))
	_animation_arrows(box, func() -> int: return cur.size(),
		func() -> int: return cur.find(String(st.name)), func(i: int) -> void: pick.call(cur[i]))
	if String(st.name) == "":
		if _library_game_of(String(m.path)).contains("tokon"):
			UIKit.note(box, "Default = moves and stances (the numbers are the game's move IDs), BattleResult = win poses, CharaSelect = select-screen intros, Pose = victory/key poses.")
		else:
			UIKit.note(box, "General = abilities and movement, Emotes = emotes, MVP = MVP-screen poses, HeroDetails = hero gallery idles.")
		return
	var a := _psa_load(lst["%s/%s" % [groups[st.group], st.name]])
	var last: int = maxi(int(a.frames) - 1, 0)
	var pb_ref := [null]
	var fs := UIKit.slider(box, "Frame", 0, last, anim_step, st.frame, func(v: float) -> void:
		st.frame = v
		if tokon_play.get("on", false) and tokon_play.get("m") == m:
			_tokon_stop(m)   # grabbing the frame slider pauses playback on that frame
			if is_instance_valid(pb_ref[0]):
				(pb_ref[0] as Button).text = "▶ Play"
		_tokon_show_frame(m, lst))
	if tokon_play.get("on", false) and tokon_play.get("m") == m:
		tokon_play["slider"] = fs   # autoplay started before this slider existed
	var steps := ["Whole frames", "½ frames", "¼ frames", "⅛ frames"]
	var step_vals := [1.0, 0.5, 0.25, 0.125]
	var rr := UIKit.row(box)
	UIKit.option(rr, "Frame arrows step", steps, maxi(step_vals.find(anim_step), 0), func(i: int) -> void:
		anim_step = step_vals[i]
		rebuild.call())
	UIKit.slider(box, "Play speed", 0.05, 2.0, 0.05, anim_speed, func(v: float) -> void: anim_speed = v)
	var r2 := UIKit.row(box)
	var playing: bool = tokon_play.get("on", false) and tokon_play.get("m") == m
	var pb := UIKit.button(r2, "⏸ Pause" if playing else "▶ Play", func() -> void: pass)
	pb_ref[0] = pb
	pb.pressed.connect(func() -> void:
		if tokon_play.get("on", false):
			_tokon_stop(m)
			pb.text = "▶ Play"
		else:
			tokon_play = {"on": true, "m": m, "a": a, "t": float(st.frame) / maxf(a.rate, 1.0), "slider": fs, "lst": lst}
			OS.low_processor_usage_mode = false   # draw every frame while it plays
			pb.text = "⏸ Pause")
	var loop_cb := UIKit.check(r2, "Loop", tokon_loop, func(b2: bool) -> void: tokon_loop = b2)
	var ap := UIKit.check(r2, "Auto-play", anim_autoplay, func(b2: bool) -> void: anim_autoplay = b2)
	ap.tooltip_text = "Start playing as soon as you pick an animation (Prev/Next, the list), so you can browse moves in motion"
	var ip := UIKit.check(r2, "Stay in place", anim_in_place, func(b2: bool) -> void:
		anim_in_place = b2
		if not tokon_play.get("on", false):
			_tokon_show_frame(m, lst))
	ip.tooltip_text = "Cancel the move's travel across the stage so the character stays where you put it"
	if _move_fx_game(String(m.get("path", ""))):
		var mfx := UIKit.check(r2, "Move effects", move_fx_on, func(b2: bool) -> void:
			move_fx_on = b2
			for mm in models:
				if mm.has("move_fx_clip"):
					_move_fx_update(mm, String(mm.move_fx_clip), float(mm.get("tokon_anim", {}).get("frame", 0.0))))
		mfx.tooltip_text = "The game's own effects (flashes, smoke, beams, fire) on the frames the move fires them. Untick to hide them."
		if _is_bg3_game(_library_game_of(String(m.get("path", "")))):
			var sp_list := _bg3_spell_list(String(m.get("path", "")))
			var sp_names := ["Spell: from the animation's name"]
			var sp_ids := [""]
			for sp_e in sp_list:
				sp_names.append(String(sp_e.name))
				sp_ids.append(String(sp_e.id))
			var sp_cur := maxi(sp_ids.find(bg3_spell_pick), 0)
			var sp_opt := UIKit.option(box, "Spell effects", sp_names, sp_cur, func(i: int) -> void:
				bg3_spell_pick = String(sp_ids[i])
				for sp_m in models:
					if sp_m.has("move_fx_clip"):
						_move_fx_clear(sp_m)
						_move_fx_update(sp_m, String(sp_m.move_fx_clip), float(sp_m.get("tokon_anim", {}).get("frame", 0.0))))
			var sp_find := LineEdit.new()
			sp_find.placeholder_text = "Find a spell: type part of its name, press Enter (e.g. fire bolt)"
			sp_find.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			box.add_child(sp_find)
			sp_find.text_submitted.connect(func(t: String) -> void:
				var want := t.strip_edges().to_lower()
				if want == "":
					return
				var start := sp_opt.selected + 1
				for k in sp_names.size():
					var i2: int = (start + k) % sp_names.size()
					if i2 > 0 and String(sp_names[i2]).to_lower().contains(want):
						sp_opt.select(i2)
						sp_opt.item_selected.emit(i2)
						return
				_status("No spell named like '%s'." % t))
			sp_opt.tooltip_text = "Which spell's effects play on prepare / cast animations. The game shows a spell's own effects while you prepare and cast it; by default the spell is guessed from the animation's name (only some animations are named after a spell)."
	loop_cb.tooltip_text = "Off: stops on the last frame"
	var nr := UIKit.row(box)
	var le := LineEdit.new()
	le.placeholder_text = "Nickname for %s (e.g. 'jab', 'super start')" % st.name
	le.text = String(nicks.get(id + "/" + String(st.name), ""))
	le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nr.add_child(le)
	var save_nick := func(_t = "") -> void:
		nicks[id + "/" + String(st.name)] = le.text.strip_edges()
		_tokon_save_nicks()
		_status("Nickname saved for %s." % st.name)
		rebuild.call()
	le.text_submitted.connect(save_nick)
	UIKit.button(nr, "Save name", func() -> void: save_nick.call())
	UIKit.note(box, "%d frames at %d fps. Step frames with the arrows beside the Frame box. Whatever frame is showing is an ordinary pose: drag joints on top of it; picking a preset replaces it." % [a.frames, roundi(a.rate)])


## Keep the character over its spot: cancel the hips' sideways travel (and huge climbs, e.g. MVP fly-ins).
## The bone "Stay in place" slides: the hips, or, where the spine doesn't hang from the hips (3ds Max Biped:
## pelvis and spine are siblings under the root "Bip"), the bone that carries both. Sliding the pelvis alone
## there pulls the legs away from the waist as soon as the character moves.
func _in_place_bone(m: Dictionary, skel: Skeleton3D) -> int:
	if not m.has("pose_map"):
		m["pose_map"] = Poses.map_skeleton(skel)
	var hb: int = m.pose_map.get("hips", -1)
	var sb: int = m.pose_map.get("spine", m.pose_map.get("chest", -1))
	if hb < 0 or sb < 0:
		return hb
	var guard := 0
	while hb >= 0 and guard < 64:
		var b := sb
		while b >= 0 and b != hb:
			b = skel.get_bone_parent(b)
		if b == hb:
			return hb
		hb = skel.get_bone_parent(hb)
		guard += 1
	return m.pose_map.get("hips", -1)


func _anim_in_place(m: Dictionary, skel: Skeleton3D) -> void:
	if not anim_in_place:
		return
	if not m.has("pose_map"):
		m["pose_map"] = Poses.map_skeleton(skel)
	var hb := _in_place_bone(m, skel)
	if hb < 0:
		return
	var par := skel.get_bone_parent(hb)
	var par_g := skel.get_bone_global_pose(par) if par >= 0 else Transform3D.IDENTITY
	var rest_g := (skel.get_bone_global_rest(par) if par >= 0 else Transform3D.IDENTITY) * skel.get_bone_rest(hb)
	var now_g := par_g * Transform3D(Basis(skel.get_bone_pose_rotation(hb)), skel.get_bone_pose_position(hb))
	var d := now_g.origin - rest_g.origin
	var fix := Vector3(d.x, 0.0, d.z)
	if absf(d.y) > 1.5:
		fix.y = d.y
	if fix.length() < 0.001:
		return
	var local_fix := par_g.basis.inverse() * fix
	skel.set_bone_pose_position(hb, skel.get_bone_pose_position(hb) - local_fix)


func _tokon_stop(m: Dictionary) -> void:
	OS.low_processor_usage_mode = true
	if tokon_play.get("on", false):
		tokon_play["on"] = false
		var mm = tokon_play.get("m")
		if mm is Dictionary and models.has(mm):
			_tokon_show_frame(mm, tokon_play.lst)   # store the paused frame as the pose
	tokon_play = {}


## Playback: set the bones straight from the file each frame (the full re-pose runs on pause).
func _tokon_play_tick(dt: float) -> void:
	if not tokon_play.get("on", false):
		return
	var m = tokon_play.m
	if not (m is Dictionary) or not models.has(m):
		tokon_play = {}
		return
	var a: Dictionary = tokon_play.a
	var st: Dictionary = m.get("tokon_anim", {})
	tokon_play.t += dt * anim_speed
	var fr: float = float(tokon_play.t) * float(a.rate)
	if fr > float(a.frames - 1):
		if tokon_loop:
			tokon_play.t = 0.0
			fr = 0.0
		else:
			st.frame = float(a.frames - 1)
			_tokon_stop(m)
			_build_pose_quick()
			return
	tokon_play["shown"] = true
	st.frame = fr
	var skel := _main_skeleton(m)
	if skel:
		var pose := _tokon_frame(a, skel, fr)
		if m.has("tokon_pieces"):
			var pp := _tokon_pieces_update(m, String(m.get("move_fx_clip", "")), fr, skel)
			for b in pp:
				pose[b] = pp[b]
		for b in pose:
			skel.set_bone_pose_rotation(b, pose[b][0])
			skel.set_bone_pose_position(b, pose[b][1])
		_anim_in_place(m, skel)
		if m.has("wep_follow"):
			_apply_wep_follow(m, skel)
		if m.has("move_fx_clip"):
			_move_fx_update(m, String(m.move_fx_clip), fr)
			_anim_vis_update(m, String(m.move_fx_clip), fr)
	if is_instance_valid(tokon_play.get("slider")):
		UIKit.set_slider(tokon_play.slider, fr)


func _tokon_show_frame(m: Dictionary, lst: Dictionary) -> void:
	var st: Dictionary = m.get("tokon_anim", {})
	if String(st.get("name", "")) == "":
		return
	var skel := _main_skeleton(m)
	if skel == null:
		return
	var groups := []
	for n in lst.keys():
		var g := String(n).get_slice("/", 0)
		if not groups.has(g):
			groups.append(g)
	groups.sort()
	var key := "%s/%s" % [groups[clampi(int(st.group), 0, groups.size() - 1)], st.name]
	if not lst.has(key):
		return
	var a := _psa_load(lst[key])
	m["move_fx_clip"] = String(lst[key])
	var fr := _tokon_frame(a, skel, float(st.frame))
	if m.has("tokon_pieces"):
		var pp := _tokon_pieces_update(m, String(lst[key]), float(st.frame), skel)
		for b in pp:
			fr[b] = pp[b]
	var mp := {}
	for b in fr:
		mp[int(b)] = fr[b]
	if m.has("pose_prop"):
		_pose_prop(m, "")
	m["pose_dict"] = {}
	m["pose_name"] = "%s frame %s" % [st.name, str(snappedf(float(st.frame), 0.001))]
	m["anim_frame"] = true
	m["manual_pose"] = mp
	skel.reset_bone_poses()
	_repose(m)
	if anim_in_place:
		_anim_in_place(m, skel)
		var hb := _in_place_bone(m, skel)
		if hb >= 0:
			mp[hb] = [skel.get_bone_pose_rotation(hb), skel.get_bone_pose_position(hb)]
	_move_fx_update(m, String(lst[key]), float(st.frame))
	_anim_vis_update(m, String(lst[key]), float(st.frame))
	_bump_live()
	_status("%s — frame %s / %d" % [st.name, str(snappedf(float(st.frame), 0.001)), int(a.frames) - 1])


## Recolour the skin of every BG3 body / head in the scene.
func _bg3_set_skin(c: Color) -> void:
	bg3_skin = c
	for mm in models:
		for mi in (mm.node as Node).find_children("*", "MeshInstance3D", true, false):
			var node := mi as MeshInstance3D
			if node.mesh == null:
				continue
			for si in node.mesh.get_surface_count():
				var sm := node.get_surface_override_material(si)
				if sm is ShaderMaterial and sm.has_meta("bg3") and not sm.has_meta("bg3_dye_def") and (bool(sm.get_meta("bg3_skin")) or not bool(sm.get_meta("bg3_has_albedo"))):
					sm.set_meta("bg3_tint", c)
					sm.set_shader_parameter("tint", c)
	_beast_follow_swatch("col", c)
	_bump_live()


## The BG3 skin / hair swatches also colour a Beastren's fur / mane.
func _beast_follow_swatch(key: String, c: Color) -> void:
	for mm in models:
		if String((mm.get("build", {}) as Dictionary).get("BeastHead", "")) == "":
			continue
		if not mm.has("beast"):
			mm["beast"] = {}
		(mm.beast as Dictionary)[key] = c.to_html()
		_bg3_beast_fur(mm)



# =========================================================================
# Shot & work cameras
# The SHOT camera is what Capture takes. The WORK camera is a free view for
# setting things up without touching the framing. V switches between them.
# While on the work camera the shot camera is drawn in the scene (yellow
# frustum) and shown live in a corner preview; click the preview to look
# through it and steer it directly.
# =========================================================================

var cam_mode := "shot"
var shots: Array = [{"name": "Shot 1"}]   # {name, cam: OrbitCam dict, explore}
var shot_i := 0
var work_state := {}
var shot_gizmo: MeshInstance3D
var shot_gizmo_mesh: ImmediateMesh
var pip_vp: SubViewport
var pip_cam: Camera3D
var pip_rect: TextureRect
var pip_label: Label
var pip_on := true
var cam_mode_btn: Button
var fly_button: Button
const GIZMO_LAYER := 1 << 19
const PIP_W := 300.0


func _cam_state() -> Dictionary:
	return {"cam": cam.to_dict(), "explore": explore, "walk": explore_walk}


func _cam_restore(s: Dictionary) -> void:
	if not s.has("cam"):
		return
	explore = bool(s.get("explore", false))
	explore_walk = bool(s.get("walk", false))
	_sync_fly_button()
	cam.from_dict(s.cam)
	if explore and explore_walk:
		_ensure_map_collision()
	_build_world_quick()


func _shot_sync() -> void:
	if cam_mode == "shot":
		(shots[shot_i] as Dictionary).merge(_cam_state(), true)


func _shot_state() -> Dictionary:
	return _cam_state() if cam_mode == "shot" else shots[shot_i]


## [Transform3D, vertical fov] of the active shot camera, whichever view is on screen.
func _shot_xf() -> Array:
	if cam_mode == "shot" or not (shots[shot_i] as Dictionary).has("cam"):
		return [cam.global_transform, cam.fov]
	var d: Dictionary = shots[shot_i].cam
	var t: Array = d.get("target", [0, 1, 0])
	var b := Basis.from_euler(Vector3(float(d.get("pitch", 0.0)), float(d.get("yaw", 0.0)), 0.0))
	var bas := b * Basis(Vector3(0, 0, 1), float(d.get("roll", 0.0)))
	var pos := Vector3(t[0], t[1], t[2]) + b * Vector3(0, 0, float(d.get("distance", 3.0)))
	var fov := rad_to_deg(2.0 * atan(12.0 / maxf(float(d.get("focal", 50.0)), 1.0)))
	return [Transform3D(bas, pos), fov]


func _set_cam_mode(m: String) -> void:
	if _light_view_active():
		_close_light_view()
	if m == cam_mode:
		return
	if cam_mode == "shot":
		_shot_sync()
	else:
		work_state = _cam_state()
	cam_mode = m
	if m == "work":
		if work_state.is_empty():
			if not explore:
				cam.zoom(1.8)   # step back so the shot camera is in view
		else:
			_cam_restore(work_state)
		_status("WORK camera — move freely, the shot is kept. Yellow frame = shot camera. V or click the preview to look through it.")
	else:
		_cam_restore(shots[shot_i])
		_status("Looking through %s — moving the view now moves this shot camera. V = back to work camera." % shots[shot_i].name)
	_cam_mode_ui()


func _cam_mode_ui() -> void:
	if cam_mode_btn:
		cam_mode_btn.set_pressed_no_signal(cam_mode == "work")
		cam_mode_btn.text = "Work cam (V)" if cam_mode == "work" else "Shot cam: %s (V)" % shots[shot_i].name
	_build_cam_quick()
	_build_cam_tab()
	if overlay:
		overlay.queue_redraw()


func _select_shot(i: int) -> void:
	_shot_sync()
	shot_i = clampi(i, 0, shots.size() - 1)
	if cam_mode == "shot":
		_cam_restore(shots[shot_i])
	_status("Active shot: %s (this is what Capture takes)" % shots[shot_i].name)
	_cam_mode_ui()


func _new_shot_here() -> void:
	if _light_view_active():
		_status("Exit light view to edit the shot or work camera.")
		return
	_shot_sync()
	var s := _cam_state()
	if cam_mode == "work":
		work_state = s.duplicate(true)
	s["name"] = "Shot %d" % (shots.size() + 1)
	shots.append(s)
	shot_i = shots.size() - 1
	cam_mode = "shot"
	_status("%s made from this view — you're looking through it." % s.name)
	_cam_mode_ui()


func _shot_to_here() -> void:
	if _light_view_active():
		_status("Exit light view to edit the shot or work camera.")
		return
	(shots[shot_i] as Dictionary).merge(_cam_state(), true)
	_status("%s moved to the current view." % shots[shot_i].name)
	_cam_mode_ui()


func _work_to_shot() -> void:
	if _light_view_active():
		_status("Exit light view to edit the shot or work camera.")
		return
	_cam_restore(_shot_state())
	if not explore:
		cam.zoom(1.8)
	_status("Work camera moved behind %s." % shots[shot_i].name)


func _shots_json() -> Array:
	_shot_sync()
	return shots.duplicate(true)


func _shots_from(data: Dictionary) -> void:
	cam_mode = "shot"
	work_state = data.get("work", {}) if data.get("work") is Dictionary else {}
	var arr = data.get("shots")
	shots = arr.duplicate(true) if arr is Array and not arr.is_empty() else [{"name": "Shot 1"}]
	shot_i = clampi(int(data.get("shot_i", 0)), 0, shots.size() - 1)
	explore = bool(shots[shot_i].get("explore", false))
	explore_walk = bool(shots[shot_i].get("walk", false))
	_sync_fly_button()
	if explore and explore_walk:
		_ensure_map_collision()
	_build_world_quick()
	_shot_sync()   # the loaded "camera" is the active shot
	_cam_mode_ui()


func _build_shots_ui(parent: Control) -> void:
	UIKit.header(parent, "Shot & work cameras")
	var r := UIKit.row(parent)
	var bs := UIKit.button(r, "Look through shot", func() -> void: _set_cam_mode("shot"))
	var bw := UIKit.button(r, "Work camera", func() -> void: _set_cam_mode("work"))
	bs.toggle_mode = true
	bw.toggle_mode = true
	bs.set_pressed_no_signal(cam_mode == "shot")
	bw.set_pressed_no_signal(cam_mode == "work")
	var g := _grid(parent, 3)
	for i in shots.size():
		var b := Button.new()
		b.text = String(shots[i].name)
		b.toggle_mode = true
		b.clip_text = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.set_pressed_no_signal(i == shot_i)
		b.tooltip_text = "Make this the shot Capture takes"
		b.pressed.connect(func() -> void: _select_shot(i))
		g.add_child(b)
	r = UIKit.row(parent)
	UIKit.button(r, "New shot from this view", _new_shot_here)
	if cam_mode == "work":
		UIKit.button(r, "Put shot camera here", _shot_to_here)
		UIKit.button(parent, "Move work camera behind the shot", _work_to_shot)
	r = UIKit.row(parent)
	var nm := LineEdit.new()
	nm.text = String(shots[shot_i].name)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.tooltip_text = "Rename this shot (Enter)"
	nm.text_submitted.connect(func(t: String) -> void:
		if t.strip_edges() != "":
			shots[shot_i].name = t.strip_edges()
		_cam_mode_ui())
	r.add_child(nm)
	if shots.size() > 1:
		UIKit.button(r, "Delete shot", func() -> void:
			_shot_sync()
			shots.remove_at(shot_i)
			shot_i = mini(shot_i, shots.size() - 1)
			if cam_mode == "shot":
				_cam_restore(shots[shot_i])
			_cam_mode_ui())
	UIKit.check(parent, "Corner preview of the shot (on the work camera)", pip_on, func(b: bool) -> void: pip_on = b)
	UIKit.note(parent, "Capture always takes the active shot. On the work camera you can orbit, fly and pose without touching your framing; " +
		"look through the shot (V, or click the corner preview) to steer it exactly, then V again to step back out.")


func _build_pip(holder: Control) -> void:
	pip_vp = SubViewport.new()
	pip_vp.msaa_3d = Viewport.MSAA_2X
	pip_vp.size = Vector2i(int(PIP_W), 200)
	pip_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	pip_cam = Camera3D.new()
	pip_cam.near = 0.02
	pip_cam.far = 2000.0
	pip_cam.attributes = cam_attr
	pip_cam.cull_mask = pip_cam.cull_mask & ~GIZMO_LAYER
	pip_vp.add_child(pip_cam)
	add_child(pip_vp)
	pip_rect = TextureRect.new()
	pip_rect.texture = pip_vp.get_texture()
	pip_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pip_rect.stretch_mode = TextureRect.STRETCH_SCALE
	pip_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	pip_rect.tooltip_text = "Click to look through the shot camera (V)"
	pip_rect.visible = false
	pip_rect.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_set_cam_mode("shot"))
	holder.add_child(pip_rect)
	pip_label = Label.new()
	pip_label.add_theme_font_size_override("font_size", 11)
	pip_label.add_theme_color_override("font_color", Color(1, 0.85, 0.3))
	pip_label.add_theme_color_override("font_outline_color", Color.BLACK)
	pip_label.add_theme_constant_override("outline_size", 4)
	pip_label.position = Vector2(6, 4)
	pip_rect.add_child(pip_label)


func _shot_aspect() -> float:
	var vs := Vector2(view_vp.size)
	var r := _frame_rect(vs)
	return r.size.x / maxf(r.size.y, 1.0)


func _process_cams() -> void:
	var work := cam_mode == "work" and not capturing and not _light_view_active()
	# frustum gizmo
	if shot_gizmo == null:
		shot_gizmo_mesh = ImmediateMesh.new()
		shot_gizmo = MeshInstance3D.new()
		shot_gizmo.mesh = shot_gizmo_mesh
		shot_gizmo.top_level = true
		shot_gizmo.layers = GIZMO_LAYER
		shot_gizmo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var gm := StandardMaterial3D.new()
		gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gm.albedo_color = Color(1, 0.82, 0.2)
		gm.no_depth_test = true
		shot_gizmo.material_override = gm
		world_root.add_child(shot_gizmo)
		cam.cull_mask = cam.cull_mask | GIZMO_LAYER
		if cap_cam:
			cap_cam.cull_mask = cap_cam.cull_mask & ~GIZMO_LAYER
	shot_gizmo.visible = work
	if pip_rect:
		pip_rect.visible = work and pip_on
	if not work:
		if pip_vp and pip_vp.render_target_update_mode != SubViewport.UPDATE_DISABLED:
			pip_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	var sx := _shot_xf()
	var xf: Transform3D = sx[0]
	var fov: float = sx[1]
	var vs := Vector2(view_vp.size)
	if vs.x < 2.0 or vs.y < 2.0:
		return
	var fr := _frame_rect(vs)
	var ty := tan(deg_to_rad(fov) * 0.5)
	var hy := ty * fr.size.y / maxf(vs.y, 1.0)
	var hx := ty * fr.size.x / maxf(vs.y, 1.0)
	var L := clampf(cam.global_position.distance_to(xf.origin) * 0.12, 0.2, 3.0)
	var c := [xf * Vector3(-hx * L, hy * L, -L), xf * Vector3(hx * L, hy * L, -L),
		xf * Vector3(hx * L, -hy * L, -L), xf * Vector3(-hx * L, -hy * L, -L)]
	var im := shot_gizmo_mesh
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	for i in 4:
		im.surface_add_vertex(xf.origin)
		im.surface_add_vertex(c[i])
		im.surface_add_vertex(c[i])
		im.surface_add_vertex(c[(i + 1) % 4])
	var t1 := xf * Vector3(-hx * L * 0.5, hy * L * 1.15, -L)
	var t2 := xf * Vector3(hx * L * 0.5, hy * L * 1.15, -L)
	var t3 := xf * Vector3(0, hy * L * 1.6, -L)
	for p in [[t1, t2], [t2, t3], [t3, t1]]:
		im.surface_add_vertex(p[0])
		im.surface_add_vertex(p[1])
	im.surface_end()
	# corner preview
	if pip_on and pip_vp:
		var host := pip_rect.get_parent_control().size
		var max_width := PIP_W if fr.size.x >= fr.size.y else PIP_W * 0.7
		var max_height := maxf(host.y - 88.0, 2.0)
		var scale := minf(max_width / maxf(fr.size.x, 0.01), max_height / maxf(fr.size.y, 0.01))
		var want := Vector2i((fr.size * scale).round()).max(Vector2i(2, 2))
		if pip_vp.size != want:
			pip_vp.size = want
		# render the full viewport frustum, then the rect shows the canvas crop
		pip_cam.global_transform = xf
		pip_cam.fov = clampf(rad_to_deg(2.0 * atan(hy)), 1.0, 179.0)
		pip_cam.keep_aspect = Camera3D.KEEP_HEIGHT
		pip_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		pip_rect.size = Vector2(want)
		pip_rect.position = Vector2(12, host.y - want.y - 12)
		pip_label.text = "%s · click to look through" % shots[shot_i].name


# =========================================================================
# Material clean-up for rips whose exporter mislabelled or skipped textures.
# - "dummy_material_N" (Dune Awakening exports): debug rainbow colours -> neutral clay.
# - A normal map plugged in as base colour (Marvel's Avengers exports): move it to the
#   normal slot; a near-black mask plugged in as base colour: drop it.
# =========================================================================

static func _tex_mean(t: Texture2D) -> Array:
	if t == null:
		return []
	var img := t.get_image()
	if img == null or img.is_empty():
		return []
	img = img.duplicate()
	if img.is_compressed():
		if img.decompress() != OK:
			return []
	img.resize(16, 16, Image.INTERPOLATE_BILINEAR)
	var sum := Vector4.ZERO
	var sq := Vector4.ZERO
	for y in 16:
		for x in 16:
			var c := img.get_pixel(x, y)
			var v := Vector4(c.r, c.g, c.b, c.a)
			sum += v
			sq += v * v
	var mean := sum / 256.0
	var var4 := sq / 256.0 - mean * mean
	return [mean, Vector4(sqrt(maxf(var4.x, 0)), sqrt(maxf(var4.y, 0)), sqrt(maxf(var4.z, 0)), sqrt(maxf(var4.w, 0)))]


static func _looks_like_normal_map(st: Array) -> bool:
	if st.is_empty():
		return false
	var mn: Vector4 = st[0]
	return absf(mn.x - 0.5) < 0.08 and absf(mn.y - 0.5) < 0.08 and mn.z > 0.85


static func _looks_like_mirror_lens(nm: String, st: Array) -> bool:
	if st.is_empty():
		return false
	var low := nm.to_lower()
	if not (low.contains("lens") or low.contains("lense")) or low.contains("glasses"):
		return false
	var mn: Vector4 = st[0]
	var sd: Vector4 = st[1]
	return maxf(mn.x, maxf(mn.y, mn.z)) < 0.12 and maxf(sd.x, maxf(sd.y, sd.z)) < 0.02


var _lens_env: Texture2D = null
var _lens_shader: Shader = null


func _lens_mat(sm: StandardMaterial3D) -> Material:
	if _lens_env == null:
		var img := Image.load_from_file(ProjectSettings.globalize_path("res://data/lens_reflection.jpg"))
		if img == null or img.is_empty():
			return null
		_lens_env = ImageTexture.create_from_image(img)
	if _lens_shader == null:
		_lens_shader = Shader.new()
		_lens_shader.code = """shader_type spatial;
uniform sampler2D env : source_color, filter_linear;
uniform vec3 base : source_color = vec3(0.08);
uniform float strength = 1.8;
void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 r = reflect(-normalize(VIEW), n);
	vec2 uv = r.xy / (2.0 * sqrt(r.x * r.x + r.y * r.y + (r.z + 1.0) * (r.z + 1.0))) + 0.5;
	uv.y = 1.0 - uv.y;
	float f = 0.65 + 0.35 * pow(1.0 - clamp(dot(n, normalize(VIEW)), 0.0, 1.0), 3.0);
	ALBEDO = base;
	ROUGHNESS = 0.14;
	SPECULAR = 0.5;
	EMISSION = texture(env, uv).rgb * strength * f;
}
"""
	var m := ShaderMaterial.new()
	m.shader = _lens_shader
	m.set_shader_parameter("env", _lens_env)
	m.set_shader_parameter("base", Color(sm.albedo_color.r * 0.08, sm.albedo_color.g * 0.08, sm.albedo_color.b * 0.08))
	m.resource_name = "lens_reflection"
	return m


static func _looks_like_black_mask(st: Array) -> bool:
	if st.is_empty():
		return false
	var mn: Vector4 = st[0]
	return maxf(mn.x, maxf(mn.y, mn.z)) < 0.03


func _sanitize_materials(m: Dictionary) -> void:
	var clay := StandardMaterial3D.new()
	clay.albedo_color = Color(0.62, 0.6, 0.57)
	clay.roughness = 0.75
	var fixed := 0
	var seen := {}
	for mi in (m.node as Node).find_children("*", "MeshInstance3D", true, false):
		var node := mi as MeshInstance3D
		if node.mesh == null:
			continue
		for si in node.mesh.get_surface_count():
			if node.get_surface_override_material(si) != null:
				continue
			var mat := node.mesh.surface_get_material(si)
			if mat == null:
				continue
			# helper geometry the game never draws (Spider-Man 2's "Hair_wrapmesh_invisible" shell around a head)
			if String(mat.resource_name).to_lower().contains("invisible") or String(node.name).to_lower().contains("_invisible"):
				node.set_surface_override_material(si, _invisible_mat())
				fixed += 1
				continue
			if String(mat.resource_name).begins_with("dummy_material"):
				node.set_surface_override_material(si, clay)
				fixed += 1
				continue
			# fire (SMITE fire hair and the like): the game's animated fire shader isn't in the file, and the
			# mask it used would show as a flat white block; draw flickering flames instead
			var mlow := String(mat.resource_name).to_lower()
			if mlow.contains("firehair") or mlow.contains("fire_hair") or mlow.contains("flamehair") or mlow.contains("flame_hair") or mlow.ends_with("_fire") or mlow.contains("_fire_"):
				var fm := ShaderMaterial.new()
				fm.shader = GAME_FIRE_SHADER
				var bm := mat as BaseMaterial3D
				if bm != null and bm.albedo_texture != null:
					fm.set_shader_parameter("mask_tex", bm.albedo_texture)
					fm.set_shader_parameter("has_mask", true)
				fm.resource_name = mat.resource_name
				node.set_surface_override_material(si, fm)
				fixed += 1
				continue
			var sm := mat as StandardMaterial3D
			if sm == null or sm.albedo_texture == null:
				continue
			# Unreal rips (Blood of Dawnwalker's kobold): a material's emissive tint is exported with no
			# emissive mask, which lights the whole surface (a glowing mint-green body). Drop it.
			if sm.emission_enabled and sm.emission_texture == null and String(mat.resource_name).begins_with("MI_"):
				sm.emission_enabled = false
				fixed += 1
			var key := sm.get_instance_id()
			if seen.has(key):
				continue
			seen[key] = true
			var st := _tex_mean(sm.albedo_texture)
			if _looks_like_mirror_lens(String(mat.resource_name), st):
				# Insomniac lenses (Black Cat's mask): a flat dark base that the game's lens shader covers with a
				# glossy reflection of an HDR picture - shown with that same picture
				var lm := _lens_mat(sm)
				if lm:
					node.set_surface_override_material(si, lm)
					seen.erase(key)
					fixed += 1
					continue
			if _looks_like_normal_map(st):
				if sm.normal_texture == null:
					sm.normal_enabled = true
					sm.normal_texture = sm.albedo_texture
				sm.albedo_texture = null
				sm.albedo_color = Color(0.62, 0.6, 0.57)
				fixed += 1
			elif _looks_like_black_mask(st) and sm.metallic_texture == null:   # baked Avengers materials carry a metal/roughness map
				sm.albedo_texture = null
				sm.albedo_color = Color(0.62, 0.6, 0.57)
				sm.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
				fixed += 1
	if fixed > 0:
		m["materials_cleaned"] = fixed




# =========================================================================
# World tab, top: quick clean-up for setting up a shot. Studio backdrop on/off,
# map floors / ceilings / sky meshes textured, plain or hidden, reference images.
# =========================================================================

var map_view := {"floors": 0, "ceilings": 0, "walls": 0, "sky": 0}   # 0 textured, 1 plain, 2 hidden (sky: 0 show, 1 hide)
var map_class_cache := {}   # MeshInstance3D id -> "floor" | "ceiling" | "wall" | "sky" | "other"
const MAP_SKY_RX := "sky|backdrop|horizon|distant|vista|matte|skydome|cloud|_bg_|^bg_|panorama|farshell"
var map_plain_mat: StandardMaterial3D


func _shot_setup_section(parent: Control) -> void:
	UIKit.option(parent, "Studio backdrop", ["Curved wall", "Floor only", "Off"], env_state.backdrop, func(i: int) -> void:
		_env_set("backdrop", i)
		_build_env_quick())
	if _map_models().is_empty():
		UIKit.note(parent, "Load a game map below to get floor / ceiling / wall controls here.")
	else:
		var opts := ["Textured", "Plain grey", "Hidden"]
		UIKit.option(parent, "Map floors & ground", opts, map_view.floors, func(i: int) -> void:
			map_view.floors = i
			_apply_map_view())
		UIKit.option(parent, "Map ceilings & roofs", opts, map_view.ceilings, func(i: int) -> void:
			map_view.ceilings = i
			_apply_map_view())
		UIKit.option(parent, "Map walls & everything else", opts, map_view.walls, func(i: int) -> void:
			map_view.walls = i
			_apply_map_view())
		UIKit.option(parent, "Map sky & backdrop meshes", ["Show", "Hide"], map_view.sky, func(i: int) -> void:
			map_view.sky = i
			_apply_map_view())
		UIKit.note(parent, "Hidden ceilings let light and the camera in from above; plain grey floors make the character read clearly.")


func _map_models() -> Array:
	var out := []
	for m in models:
		if m.get("map", false):
			out.append(m)
	return out


## Sort one map mesh: mostly-up faces = floor, mostly-down = ceiling, sky/backdrop by name or size.
func _map_mesh_class(mi: MeshInstance3D) -> String:
	var id := mi.get_instance_id()
	if map_class_cache.has(id):
		return map_class_cache[id]
	var cls := "other"
	var nm := (String(mi.name) + " " + (String(mi.mesh.resource_name) if mi.mesh else "")).to_lower()
	var ab := mi.global_transform * mi.get_aabb()
	if RegEx.create_from_string(MAP_SKY_RX).search(nm) != null or ab.size.length() > 1500.0:
		cls = "sky"
	elif mi.mesh != null:
		if mi.has_meta("bg3_terrain") or nm.contains("terrain") or nm.contains("landscape"):
			cls = "floor"
		else:
			var up := 0.0
			var down := 0.0
			var total := 0.0
			var basis := mi.global_transform.basis
			for si in mini(mi.mesh.get_surface_count(), 4):
				var arr := mi.mesh.surface_get_arrays(si)
				var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var idx = arr[Mesh.ARRAY_INDEX]
				var tri: int = (idx.size() if idx is PackedInt32Array and idx.size() > 0 else v.size()) / 3
				var step := maxi(1, tri / 400)
				for t in range(0, tri, step):
					var a: int; var b: int; var c: int
					if idx is PackedInt32Array and idx.size() > 0:
						a = idx[t * 3]; b = idx[t * 3 + 1]; c = idx[t * 3 + 2]
					else:
						a = t * 3; b = t * 3 + 1; c = t * 3 + 2
					var n := (basis * (v[b] - v[a])).cross(basis * (v[c] - v[a]))
					var area := n.length()
					if area <= 0.0:
						continue
					# Godot winding is clockwise for front faces
					var ny := -n.y / area
					total += area
					if ny > 0.7:
						up += area
					elif ny < -0.7:
						down += area
			if total > 0.0:
				if up / total > 0.55:
					cls = "floor"
				elif down / total > 0.55:
					cls = "ceiling"
				else:
					cls = "wall"
	map_class_cache[id] = cls
	return cls


func _apply_map_view() -> void:
	if map_plain_mat == null:
		map_plain_mat = StandardMaterial3D.new()
		map_plain_mat.albedo_color = Color(0.55, 0.55, 0.55)
		map_plain_mat.roughness = 0.9
	var counts := {}
	for m in _map_models():
		for mi in (m.node as Node).find_children("*", "MeshInstance3D", true, false):
			var node := mi as MeshInstance3D
			if not node.visible and not node.has_meta("map_view_touched"):
				continue   # hidden by the map itself (LODs, blockers): leave alone
			node.set_meta("map_view_touched", true)
			var cls := _map_mesh_class(node)
			counts[cls] = int(counts.get(cls, 0)) + 1
			var mode := 0
			match cls:
				"floor": mode = map_view.floors
				"ceiling": mode = map_view.ceilings
				"sky": mode = 2 if map_view.sky == 1 else 0
				_: mode = map_view.walls
			node.visible = mode != 2
			node.material_override = map_plain_mat if mode == 1 else null
	_bump_live()
	_status("Map: %d floor, %d ceiling, %d wall/other, %d sky pieces." % [counts.get("floor", 0), counts.get("ceiling", 0), int(counts.get("wall", 0)) + int(counts.get("other", 0)), counts.get("sky", 0)])


# =========================================================================
# Lighting packages per artist (own dropdowns) and mix & match:
# angles from one setup, shadows from another, colour & mood from a third.
# =========================================================================

var light_pkg_pick := {}   # group -> index
var light_mix := {"angles": 0, "shadows": 0, "colour": 0}


## Every lighting setup as [group, name, spec]. Groups come from "Artist: name" prefixes.
func _all_light_packages() -> Array:
	var out := []
	for i in PRESETS.size() - 1:
		out.append(["Studio", String(PRESETS[i]), _light_preset_specs(i)])
	for pl in _painterly_lights():
		var nm := String(pl[0])
		var grp := "Gurney-inspired (natural light)"
		if nm.contains(": ") and nm.get_slice(": ", 0).length() < 24 and nm.get_slice(": ", 0)[0] == nm.get_slice(": ", 0)[0].to_upper():
			var pre := nm.get_slice(": ", 0)
			if pre in ["Golden hour", "Overcast"]:
				pre = "Gurney-inspired (natural light)"
			grp = pre
			if grp != "Gurney-inspired (natural light)":
				nm = nm.get_slice(": ", 1)
		out.append([grp, nm, pl[1]])
	return out


func _light_packages_ui(parent: Control) -> void:
	UIKit.header(parent, "Lighting packages")
	var pk := _all_light_packages()
	var groups := []
	for e in pk:
		if not groups.has(e[0]):
			groups.append(e[0])
	for grp in groups:
		var names := []
		var specs := []
		for e in pk:
			if e[0] == grp:
				names.append(e[1])
				specs.append(e[2])
		var r := UIKit.row(parent)
		var cur := int(light_pkg_pick.get(grp, 0))
		UIKit.option(r, String(grp), names, cur, func(i: int) -> void:
			light_pkg_pick[grp] = i
			_apply_light_spec(specs[i])
			_build_lights_tab()
			_build_env_tab()
			_status("Lighting: %s — %s" % [grp, names[i]]))


func _light_mix_ui(parent: Control) -> void:
	UIKit.header(parent, "Mix & match")
	var pk := _all_light_packages()
	var labels := []
	for e in pk:
		labels.append("%s · %s" % [e[0].get_slice(" (", 0), e[1]])
	for k in [["angles", "Light angles from"], ["shadows", "Shadows from"], ["colour", "Colour & mood from"]]:
		UIKit.option(parent, k[1], labels, clampi(int(light_mix[k[0]]), 0, labels.size() - 1), func(i: int) -> void:
			light_mix[k[0]] = i)
	var r := UIKit.row(parent)
	UIKit.button(r, "Apply mix", func() -> void:
		_apply_light_spec(_mix_light_specs(pk[light_mix.angles][2], pk[light_mix.shadows][2], pk[light_mix.colour][2]))
		_build_lights_tab()
		_build_env_tab()
		_status("Lighting mix: angles %s, shadows %s, colour %s" % [pk[light_mix.angles][1], pk[light_mix.shadows][1], pk[light_mix.colour][1]]))
	UIKit.button(r, "Random mix", func() -> void:
		for k in light_mix:
			light_mix[k] = randi() % pk.size()
		_apply_light_spec(_mix_light_specs(pk[light_mix.angles][2], pk[light_mix.shadows][2], pk[light_mix.colour][2]))
		_build_lights_tab()
		_build_env_tab()
		_build_light_quick())
	UIKit.note(parent, "e.g. Frazetta colour with a Rembrandt angle: positions & strengths come from the first, shadow hardness and how dark the shadows fall from the second, light colours, fog and sky from the third.")


## Light rows: [type, name, az, el, dist, colour, energy, height, cone angle, softness]
func _mix_light_specs(angles: Dictionary, shadows: Dictionary, colour: Dictionary) -> Dictionary:
	var out := {"lights": []}
	var sl: Array = shadows.get("lights", [])
	var cl: Array = colour.get("lights", [])
	var al: Array = angles.get("lights", [])
	for i in al.size():
		var row: Array = (al[i] as Array).duplicate()
		if not sl.is_empty():
			row[9] = (sl[mini(i, sl.size() - 1)] as Array)[9]
		if not cl.is_empty():
			var src: Array = cl[mini(i, cl.size() - 1)]
			row[5] = src[5]
			# keep the angle setup's balance but bring brightness toward the colour scheme's key
			if i == 0:
				row[6] = lerpf(float(row[6]), float(src[6]) * (float(row[6]) / maxf(float((al[0] as Array)[6]), 0.001)), 0.35)
		out.lights.append(row)
	# how dark shadows fall = ambient fill level of the shadow setup; its tint comes from the colour scheme
	out["ambient"] = float(shadows.get("ambient", angles.get("ambient", 0.3)))
	if colour.has("amb_color"):
		out["amb_color"] = colour.amb_color
	if colour.has("env"):
		out["env"] = (colour.env as Dictionary).duplicate()
	return out


# =========================================================================
# Atmosphere effects: particles that follow the subject, plus volumetric fog
# (light shafts). All of it shows in captures.
# =========================================================================

const FX_KINDS := ["Dust motes", "Smoke", "Ground mist", "Rain", "Snow", "Embers", "Ash", "Fireflies", "Sparks", "Falling leaves"]
var fx_nodes := {}      # kind -> GPUParticles3D
var fx_state := {}      # kind -> {"on", "amount", "size", "color"}
var fx_shafts := {"on": false, "density": 0.03, "glow": 1.0}
var fx_tex_cache := {}


func _fx_defaults(kind: String) -> Dictionary:
	match kind:
		"Dust motes": return {"amount": 0.5, "size": 0.5, "color": Color(1.0, 0.95, 0.85, 0.7)}
		"Smoke": return {"amount": 0.4, "size": 0.6, "color": Color(0.35, 0.35, 0.36, 0.35)}
		"Ground mist": return {"amount": 0.5, "size": 0.7, "color": Color(0.85, 0.88, 0.92, 0.22)}
		"Rain": return {"amount": 0.6, "size": 0.5, "color": Color(0.75, 0.8, 0.9, 0.45)}
		"Snow": return {"amount": 0.5, "size": 0.5, "color": Color(1, 1, 1, 0.9)}
		"Embers": return {"amount": 0.4, "size": 0.5, "color": Color(1.0, 0.45, 0.12, 1.0)}
		"Ash": return {"amount": 0.4, "size": 0.5, "color": Color(0.45, 0.43, 0.42, 0.85)}
		"Fireflies": return {"amount": 0.3, "size": 0.5, "color": Color(0.75, 1.0, 0.35, 1.0)}
		"Sparks": return {"amount": 0.4, "size": 0.4, "color": Color(1.0, 0.8, 0.4, 1.0)}
		"Falling leaves": return {"amount": 0.3, "size": 0.6, "color": Color(0.7, 0.42, 0.15, 1.0)}
	return {"amount": 0.5, "size": 0.5, "color": Color.WHITE}


func _fx_ui(box: Control) -> void:
	UIKit.note(box, "Effects gather around your subject and follow the camera's focus. They appear in captures.")
	var g := _grid(box, 2)
	for k in FX_KINDS:
		var st: Dictionary = fx_state.get(k, {})
		UIKit.check(g, k, st.get("on", false), func(b: bool) -> void:
			_fx_set(k, "on", b)
			_rebuild_fine("world_fx"))
	for k in FX_KINDS:
		var st: Dictionary = fx_state.get(k, {})
		if not st.get("on", false):
			continue
		UIKit.header(box, k)
		UIKit.slider(box, "Amount", 0.05, 1.0, 0.01, st.amount, func(v: float) -> void: _fx_set(k, "amount", v))
		UIKit.slider(box, "Size", 0.05, 1.0, 0.01, st.size, func(v: float) -> void: _fx_set(k, "size", v))
		UIKit.color(box, "Colour", st.color, func(c: Color) -> void: _fx_set(k, "color", c))
	UIKit.header(box, "Light shafts (volumetric fog)")
	UIKit.check(box, "Light shafts through the air", fx_shafts.on, func(b: bool) -> void:
		fx_shafts.on = b
		_fx_apply_shafts())
	UIKit.slider(box, "Air thickness", 0.002, 0.2, 0.001, fx_shafts.density, func(v: float) -> void:
		fx_shafts.density = v
		_fx_apply_shafts())
	UIKit.slider(box, "Shaft brightness", 0.0, 4.0, 0.05, fx_shafts.glow, func(v: float) -> void:
		fx_shafts.glow = v
		_fx_apply_shafts())
	UIKit.note(box, "Shafts need the default Forward+ renderer; spot lights and the sun cut beams through the air. Pair with Dust motes.")


func _rebuild_fine(key: String) -> void:
	if fine_boxes.has(key):
		var box: Control = fine_boxes[key][1]
		for c in box.get_children():
			c.queue_free()
		(fine_boxes[key][2] as Callable).call()
		await get_tree().process_frame
		(fine_boxes[key][2] as Callable).call()


func _fx_set(kind: String, key: String, v) -> void:
	if not fx_state.has(kind):
		fx_state[kind] = _fx_defaults(kind)
		fx_state[kind]["on"] = false
	fx_state[kind][key] = v
	_fx_build(kind)
	_bump_live()


func _fx_apply_shafts() -> void:
	env.volumetric_fog_enabled = fx_shafts.on
	env.volumetric_fog_density = fx_shafts.density
	env.volumetric_fog_albedo = Color(0.9, 0.9, 0.9)
	env.volumetric_fog_length = 40.0
	for d in lights:
		(d.node as Light3D).light_volumetric_fog_energy = fx_shafts.glow
	_bump_live()


func _fx_tex(kind: String) -> Texture2D:
	var key := "streak" if kind == "Rain" else ("leaf" if kind == "Falling leaves" else ("puff" if kind in ["Smoke", "Ground mist"] else "dot"))
	if fx_tex_cache.has(key):
		return fx_tex_cache[key]
	var w := 64
	var h := 64
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.08
	for y in h:
		for x in w:
			var u := (x + 0.5) / w * 2.0 - 1.0
			var v := (y + 0.5) / h * 2.0 - 1.0
			var a := 0.0
			match key:
				"dot":
					a = clampf(1.0 - sqrt(u * u + v * v), 0.0, 1.0)
					a = a * a
				"puff":
					var r := sqrt(u * u + v * v)
					a = clampf(1.0 - r, 0.0, 1.0)
					a = a * a * (0.6 + 0.4 * (noise.get_noise_2d(x, y) * 0.5 + 0.5))
				"streak":
					a = clampf(1.0 - absf(u) * 4.0, 0.0, 1.0) * clampf(1.0 - absf(v), 0.0, 1.0)
				"leaf":
					a = 1.0 if (u * u / 0.35 + v * v) < 0.8 else 0.0
			img.set_pixel(x, y, Color(1, 1, 1, a))
	var t := ImageTexture.create_from_image(img)
	fx_tex_cache[key] = t
	return t


func _fx_build(kind: String) -> void:
	var st: Dictionary = fx_state[kind]
	var p: GPUParticles3D = fx_nodes.get(kind)
	if not st.get("on", false):
		if p:
			p.queue_free()
			fx_nodes.erase(kind)
		return
	if p == null:
		p = GPUParticles3D.new()
		p.name = "FX_" + kind.validate_node_name()
		p.local_coords = false
		p.visibility_aabb = AABB(Vector3(-20, -10, -20), Vector3(40, 30, 40))
		world_root.add_child(p)
		fx_nodes[kind] = p
	var amt: float = st.amount
	var sz: float = st.size
	var col: Color = st.color
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.color = col
	var quad := QuadMesh.new()
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = _fx_tex(kind)
	mat.vertex_color_use_as_albedo = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var lifetime := 6.0
	var count := 200
	match kind:
		"Dust motes":
			pm.emission_box_extents = Vector3(4, 2, 4)
			pm.gravity = Vector3(0, 0.005, 0)
			pm.initial_velocity_min = 0.02
			pm.initial_velocity_max = 0.08
			pm.direction = Vector3(0, 0.2, 1)
			pm.spread = 180
			pm.turbulence_enabled = true
			pm.turbulence_noise_strength = 0.3
			pm.turbulence_noise_speed_random = 0.2
			quad.size = Vector2.ONE * lerpf(0.004, 0.03, sz)
			count = int(lerpf(200, 3000, amt))
			lifetime = 10.0
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
			mat.emission_enabled = true
			mat.emission = Color(col.r, col.g, col.b) * 0.3
		"Smoke":
			pm.emission_box_extents = Vector3(3, 0.3, 3)
			pm.gravity = Vector3(0, 0.12, 0)
			pm.initial_velocity_min = 0.05
			pm.initial_velocity_max = 0.2
			pm.direction = Vector3(0.3, 1, 0)
			pm.spread = 25
			pm.angle_min = -180
			pm.angle_max = 180
			pm.angular_velocity_min = -10
			pm.angular_velocity_max = 10
			pm.scale_min = 0.6
			pm.scale_max = 1.6
			var curve := Curve.new()
			curve.add_point(Vector2(0, 0.3))
			curve.add_point(Vector2(1, 1.6))
			var ct := CurveTexture.new()
			ct.curve = curve
			pm.scale_curve = ct
			var grad := Gradient.new()
			grad.set_color(0, Color(1, 1, 1, 0))
			grad.add_point(0.2, Color(1, 1, 1, 1))
			grad.set_color(grad.get_point_count() - 1, Color(1, 1, 1, 0))
			var gt := GradientTexture1D.new()
			gt.gradient = grad
			pm.color_ramp = gt
			quad.size = Vector2.ONE * lerpf(0.6, 3.0, sz)
			count = int(lerpf(30, 300, amt))
			lifetime = 12.0
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
		"Ground mist":
			pm.emission_box_extents = Vector3(6, 0.15, 6)
			pm.gravity = Vector3.ZERO
			pm.initial_velocity_min = 0.02
			pm.initial_velocity_max = 0.1
			pm.direction = Vector3(1, 0, 0.3)
			pm.spread = 40
			pm.angle_min = -180
			pm.angle_max = 180
			var grad2 := Gradient.new()
			grad2.set_color(0, Color(1, 1, 1, 0))
			grad2.add_point(0.3, Color(1, 1, 1, 1))
			grad2.set_color(grad2.get_point_count() - 1, Color(1, 1, 1, 0))
			var gt2 := GradientTexture1D.new()
			gt2.gradient = grad2
			pm.color_ramp = gt2
			quad.size = Vector2(lerpf(1.5, 5.0, sz), lerpf(0.5, 1.6, sz))
			count = int(lerpf(40, 400, amt))
			lifetime = 14.0
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
		"Rain":
			pm.emission_box_extents = Vector3(6, 0.5, 6)
			pm.gravity = Vector3(0, -30, 0)
			pm.initial_velocity_min = 6
			pm.initial_velocity_max = 9
			pm.direction = Vector3(0.05, -1, 0)
			pm.spread = 3
			quad.size = Vector2(lerpf(0.006, 0.02, sz), lerpf(0.25, 0.7, sz))
			mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
			count = int(lerpf(500, 8000, amt))
			lifetime = 0.9
		"Snow":
			pm.emission_box_extents = Vector3(6, 0.5, 6)
			pm.gravity = Vector3(0, -0.6, 0)
			pm.initial_velocity_min = 0.1
			pm.initial_velocity_max = 0.4
			pm.direction = Vector3(0.2, -1, 0)
			pm.spread = 30
			pm.turbulence_enabled = true
			pm.turbulence_noise_strength = 0.6
			quad.size = Vector2.ONE * lerpf(0.01, 0.06, sz)
			count = int(lerpf(300, 5000, amt))
			lifetime = 9.0
		"Embers", "Sparks":
			pm.emission_box_extents = Vector3(3, 0.2, 3) if kind == "Embers" else Vector3(0.5, 0.5, 0.5)
			pm.gravity = Vector3(0, 0.6, 0) if kind == "Embers" else Vector3(0, -6, 0)
			pm.initial_velocity_min = 0.2 if kind == "Embers" else 2.0
			pm.initial_velocity_max = 0.8 if kind == "Embers" else 6.0
			pm.direction = Vector3(0, 1, 0)
			pm.spread = 30 if kind == "Embers" else 80
			pm.turbulence_enabled = kind == "Embers"
			pm.turbulence_noise_strength = 0.8
			quad.size = Vector2.ONE * lerpf(0.01, 0.05, sz)
			count = int(lerpf(60, 900, amt))
			lifetime = 5.0 if kind == "Embers" else 1.2
			mat.emission_enabled = true
			mat.emission = Color(col.r, col.g, col.b)
			mat.emission_energy_multiplier = 4.0
		"Ash":
			pm.emission_box_extents = Vector3(5, 0.5, 5)
			pm.gravity = Vector3(0, -0.25, 0)
			pm.initial_velocity_min = 0.05
			pm.initial_velocity_max = 0.2
			pm.direction = Vector3(0.3, -1, 0)
			pm.spread = 50
			pm.turbulence_enabled = true
			pm.turbulence_noise_strength = 0.8
			pm.angle_min = -180
			pm.angle_max = 180
			quad.size = Vector2.ONE * lerpf(0.008, 0.04, sz)
			count = int(lerpf(200, 3000, amt))
			lifetime = 12.0
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
		"Fireflies":
			pm.emission_box_extents = Vector3(4, 1.2, 4)
			pm.gravity = Vector3.ZERO
			pm.initial_velocity_min = 0.05
			pm.initial_velocity_max = 0.2
			pm.spread = 180
			pm.turbulence_enabled = true
			pm.turbulence_noise_strength = 1.0
			quad.size = Vector2.ONE * lerpf(0.015, 0.06, sz)
			count = int(lerpf(20, 300, amt))
			lifetime = 8.0
			mat.emission_enabled = true
			mat.emission = Color(col.r, col.g, col.b)
			mat.emission_energy_multiplier = 5.0
		"Falling leaves":
			pm.emission_box_extents = Vector3(5, 0.5, 5)
			pm.gravity = Vector3(0, -0.5, 0)
			pm.initial_velocity_min = 0.1
			pm.initial_velocity_max = 0.4
			pm.direction = Vector3(0.4, -1, 0)
			pm.spread = 40
			pm.turbulence_enabled = true
			pm.turbulence_noise_strength = 1.0
			pm.angle_min = -180
			pm.angle_max = 180
			pm.angular_velocity_min = -90
			pm.angular_velocity_max = 90
			quad.size = Vector2.ONE * lerpf(0.04, 0.14, sz)
			count = int(lerpf(30, 500, amt))
			lifetime = 10.0
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
			mat.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	quad.material = mat
	p.draw_pass_1 = quad
	p.process_material = pm
	p.amount = maxi(count, 4)
	p.lifetime = lifetime
	p.preprocess = minf(lifetime, 4.0)
	p.emitting = true
	_fx_follow()


## Keep the emitters around what you're looking at.
func _fx_follow() -> void:
	if fx_nodes.is_empty():
		return
	var c: Vector3 = cam.target
	if sel_model >= 0 and sel_model < models.size() and not models[sel_model].get("map", false):
		var b := _model_aabb(models[sel_model])
		c = Vector3(b.get_center().x, b.position.y, b.get_center().z)
	for k in fx_nodes:
		var p: GPUParticles3D = fx_nodes[k]
		var y: float = c.y
		match k:
			"Rain", "Snow", "Ash", "Falling leaves": y += 6.0
			"Dust motes", "Fireflies": y += 1.4
			"Ground mist": y += 0.2
			"Smoke", "Embers": y += 0.1
			"Sparks": y += 1.2
		p.global_position = Vector3(c.x, y, c.z)


# =========================================================================
# Retexture: material presets for the whole model or one piece, with colour and sliders.
# Procedural surfaces (stone, marble, wood, ice) use triplanar mapping so any rip works.
# =========================================================================

const MAT_PRESETS := ["Original", "Metal", "Chrome", "Gold", "Bronze", "Copper", "Iron (dark, worn)", "Glass", "Ice", "Crystal",
	"Stone", "Marble", "Obsidian", "Wood", "Clay / plaster", "Ceramic", "Plastic", "Rubber", "Velvet / cloth", "Wax / skin",
	"Bronze statue (patina)", "Gold leaf statue", "Glowing", "Ghostly"]
var mat_tex_cache := {}
var retex_target := 0
var retex_cur := {"preset": 1, "color": Color(0.75, 0.75, 0.78), "shine": 0.6, "mirror": 0.5, "scale": 1.0}


func _retex_targets(m: Dictionary) -> Array:
	var t := [["Whole model", ""]]
	if (m.get("parts", []) as Array).size() >= 2:
		for g in _part_groups(m):
			t.append(["Piece: " + String(g[0]), "group:" + String(g[0])])
	var meshes := (m.node as Node).find_children("*", "MeshInstance3D", true, false)
	if meshes.size() > 1 and meshes.size() <= 60:
		for mi in meshes:
			t.append(["Mesh: " + String(mi.get_meta("orig_name", mi.name)), "mesh:" + str((m.node as Node).get_path_to(mi))])
	return t


func _retex_meshes(m: Dictionary, key: String) -> Array:
	if key == "":
		return (m.node as Node).find_children("*", "MeshInstance3D", true, false)
	if key.begins_with("group:"):
		var out := []
		for n in _meshes_for_tint(m, key.trim_prefix("group:")):
			if n is MeshInstance3D:
				out.append(n)
			if n is Node:
				out.append_array((n as Node).find_children("*", "MeshInstance3D", true, false))
		return out
	if key.begins_with("mesh:"):
		var n := (m.node as Node).get_node_or_null(NodePath(key.trim_prefix("mesh:")))
		return [n] if n is MeshInstance3D else []
	return []


func _retexture_ui(box: Control, m: Dictionary) -> void:
	var targets := _retex_targets(m)
	retex_target = clampi(retex_target, 0, targets.size() - 1)
	var names := []
	for t in targets:
		names.append(t[0])
	UIKit.option(box, "Apply to", names, retex_target, func(i: int) -> void: retex_target = i)
	UIKit.note(box, "Pick a piece from the list (Advanced: individual meshes are listed after the pieces).")
	var g := _grid(box, 3)
	for i in MAT_PRESETS.size():
		var b := Button.new()
		b.text = MAT_PRESETS[i]
		b.clip_text = true
		b.toggle_mode = true
		b.button_pressed = i == int(retex_cur.preset)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 12)
		b.pressed.connect(func() -> void:
			retex_cur.preset = i
			retex_cur.color = _mat_default_color(MAT_PRESETS[i])
			_retex_apply(m, targets[retex_target][1])
			_rebuild_fine("retexture"))
		g.add_child(b)
	UIKit.color(box, "Colour", retex_cur.color, func(c: Color) -> void:
		retex_cur.color = c
		_retex_apply(m, targets[retex_target][1]))
	UIKit.slider(box, "Shine (dull ↔ polished)", 0.0, 1.0, 0.01, retex_cur.shine, func(v: float) -> void:
		retex_cur.shine = v
		_retex_apply(m, targets[retex_target][1]))
	UIKit.slider(box, "Reflection (clear ↔ mirror)", 0.0, 1.0, 0.01, retex_cur.mirror, func(v: float) -> void:
		retex_cur.mirror = v
		_retex_apply(m, targets[retex_target][1]))
	UIKit.slider(box, "Pattern scale (stone, marble, wood)", 0.1, 4.0, 0.01, retex_cur.scale, func(v: float) -> void:
		retex_cur.scale = v
		_retex_apply(m, targets[retex_target][1]))
	var r := UIKit.row(box)
	UIKit.button(r, "Reset this piece", func() -> void:
		var mf: Dictionary = m.get("material_fx", {})
		mf.erase(targets[retex_target][1])
		_apply_material_fx(m))
	UIKit.button(r, "Reset all", func() -> void:
		m["material_fx"] = {}
		_apply_material_fx(m))


func _mat_default_color(p: String) -> Color:
	match p:
		"Gold", "Gold leaf statue": return Color(1.0, 0.78, 0.34)
		"Bronze": return Color(0.8, 0.5, 0.25)
		"Copper": return Color(0.95, 0.55, 0.4)
		"Iron (dark, worn)": return Color(0.35, 0.34, 0.33)
		"Glass": return Color(0.85, 0.92, 0.95)
		"Ice": return Color(0.75, 0.9, 1.0)
		"Crystal": return Color(0.75, 0.6, 1.0)
		"Stone": return Color(0.55, 0.53, 0.5)
		"Marble": return Color(0.93, 0.92, 0.9)
		"Obsidian": return Color(0.06, 0.05, 0.07)
		"Wood": return Color(0.55, 0.36, 0.2)
		"Clay / plaster": return Color(0.85, 0.8, 0.74)
		"Ceramic": return Color(0.96, 0.96, 0.95)
		"Plastic": return Color(0.8, 0.15, 0.12)
		"Rubber": return Color(0.12, 0.12, 0.12)
		"Velvet / cloth": return Color(0.45, 0.08, 0.14)
		"Wax / skin": return Color(0.95, 0.78, 0.66)
		"Bronze statue (patina)": return Color(0.35, 0.6, 0.5)
		"Glowing": return Color(0.4, 0.8, 1.0)
		"Ghostly": return Color(0.7, 0.9, 1.0)
	return Color(0.75, 0.75, 0.78)


func _retex_apply(m: Dictionary, key: String) -> void:
	if not m.has("material_fx"):
		m["material_fx"] = {}
	if int(retex_cur.preset) == 0:
		(m.material_fx as Dictionary).erase(key)
	else:
		m.material_fx[key] = retex_cur.duplicate()
	_apply_material_fx(m)


func _apply_material_fx(m: Dictionary) -> void:
	if not models.has(m):
		return
	for mi in (m.node as Node).find_children("*", "MeshInstance3D", true, false):
		if (mi as MeshInstance3D).has_meta("retex"):
			(mi as MeshInstance3D).material_override = null
			mi.remove_meta("retex")
	var mf: Dictionary = m.get("material_fx", {})
	# whole model first, then pieces, then single meshes (more specific wins)
	var keys := mf.keys()
	keys.sort_custom(func(a, b) -> bool: return String(a).length() < String(b).length())
	for k in keys:
		var mat := _make_preset_material(mf[k])
		for mi in _retex_meshes(m, k):
			(mi as MeshInstance3D).material_override = mat
			mi.set_meta("retex", true)
	_bump_live()


func _noise_tex(kind: String, seamless := true) -> Texture2D:
	if mat_tex_cache.has(kind):
		return mat_tex_cache[kind]
	var n := FastNoiseLite.new()
	var nt := NoiseTexture2D.new()
	nt.width = 512
	nt.height = 512
	nt.seamless = seamless
	match kind:
		"stone", "stone_n":
			n.noise_type = FastNoiseLite.TYPE_CELLULAR
			n.frequency = 0.02
			n.fractal_type = FastNoiseLite.FRACTAL_FBM
			n.fractal_octaves = 5
		"marble":
			n.noise_type = FastNoiseLite.TYPE_PERLIN
			n.frequency = 0.006
			n.fractal_type = FastNoiseLite.FRACTAL_RIDGED
			n.fractal_octaves = 6
			n.domain_warp_enabled = true
			n.domain_warp_amplitude = 40.0
		"wood":
			n.noise_type = FastNoiseLite.TYPE_PERLIN
			n.frequency = 0.004
			n.fractal_octaves = 3
			n.domain_warp_enabled = true
			n.domain_warp_amplitude = 25.0
			nt.width = 128
			nt.height = 1024
		"ice", "ice_n", "worn":
			n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
			n.frequency = 0.015
			n.fractal_type = FastNoiseLite.FRACTAL_FBM
			n.fractal_octaves = 6
	nt.noise = n
	if kind.ends_with("_n"):
		nt.as_normal_map = true
		nt.bump_strength = 6.0
	elif kind == "marble":
		var gr := Gradient.new()
		gr.set_color(0, Color(0.55, 0.55, 0.56))
		gr.set_color(1, Color(1, 1, 1))
		gr.add_point(0.12, Color(1, 1, 1))
		nt.color_ramp = gr
	elif kind == "wood":
		var gw := Gradient.new()
		gw.set_color(0, Color(0.6, 0.6, 0.6))
		gw.add_point(0.5, Color(1, 1, 1))
		gw.set_color(gw.get_point_count() - 1, Color(0.7, 0.7, 0.7))
		nt.color_ramp = gw
	mat_tex_cache[kind] = nt
	return nt


func _make_preset_material(st: Dictionary) -> Material:
	var p := String(MAT_PRESETS[clampi(int(st.preset), 0, MAT_PRESETS.size() - 1)])
	var col: Color = st.color
	var shine: float = st.shine
	var mirror: float = st.mirror
	var sc: float = st.scale
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = lerpf(0.9, 0.05, shine)
	var tri := func(tex_kind: String, normal := "") -> void:
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = false
		mat.uv1_scale = Vector3.ONE * (1.5 / maxf(sc, 0.05))
		if tex_kind != "":
			mat.albedo_texture = _noise_tex(tex_kind)
		if normal != "":
			mat.normal_enabled = true
			mat.normal_texture = _noise_tex(normal)
			mat.normal_scale = 0.8
	match p:
		"Metal", "Gold", "Bronze", "Copper":
			mat.metallic = 1.0
			mat.roughness = lerpf(0.75, 0.08, shine)
		"Chrome":
			mat.metallic = 1.0
			mat.roughness = lerpf(0.12, 0.0, shine)
		"Iron (dark, worn)":
			mat.metallic = 0.9
			mat.roughness = lerpf(0.85, 0.35, shine)
			tri.call("", "ice_n")
		"Glass", "Crystal":
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			col.a = lerpf(0.18, 0.55, mirror)
			mat.albedo_color = col
			mat.metallic = lerpf(0.0, 1.0, mirror)
			mat.metallic_specular = 1.0
			mat.roughness = lerpf(0.25, 0.0, shine)
			mat.refraction_enabled = p == "Crystal"
			mat.rim_enabled = true
			mat.rim = 0.5
			mat.cull_mode = BaseMaterial3D.CULL_BACK
		"Ice":
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			col.a = lerpf(0.55, 0.85, 1.0 - mirror)
			mat.albedo_color = col
			mat.metallic = lerpf(0.0, 0.6, mirror)
			mat.roughness = lerpf(0.4, 0.05, shine)
			mat.subsurf_scatter_enabled = true
			mat.subsurf_scatter_strength = 0.6
			mat.rim_enabled = true
			mat.rim = 0.7
			mat.rim_tint = 0.8
			tri.call("ice", "ice_n")
		"Stone":
			mat.roughness = lerpf(0.98, 0.6, shine)
			tri.call("stone", "stone_n")
		"Marble":
			mat.roughness = lerpf(0.6, 0.05, shine)
			mat.clearcoat_enabled = shine > 0.5
			tri.call("marble")
		"Obsidian":
			mat.roughness = lerpf(0.3, 0.0, shine)
			mat.metallic = 0.3
			mat.clearcoat_enabled = true
		"Wood":
			mat.roughness = lerpf(0.9, 0.35, shine)
			tri.call("wood", "stone_n")
			mat.normal_scale = 0.15
		"Clay / plaster":
			mat.roughness = 0.95
		"Ceramic":
			mat.roughness = lerpf(0.4, 0.03, shine)
			mat.clearcoat_enabled = true
			mat.clearcoat = 1.0
		"Plastic":
			mat.roughness = lerpf(0.6, 0.1, shine)
		"Rubber":
			mat.roughness = 0.95
		"Velvet / cloth":
			mat.roughness = 1.0
			mat.rim_enabled = true
			mat.rim = 0.9
			mat.rim_tint = 0.9
		"Wax / skin":
			mat.roughness = lerpf(0.7, 0.3, shine)
			mat.subsurf_scatter_enabled = true
			mat.subsurf_scatter_strength = 0.8
			mat.backlight_enabled = true
			mat.backlight = Color(0.9, 0.4, 0.3)
		"Bronze statue (patina)":
			mat.metallic = 0.6
			mat.roughness = lerpf(0.85, 0.4, shine)
			tri.call("worn", "ice_n")
		"Gold leaf statue":
			mat.metallic = 1.0
			mat.roughness = lerpf(0.5, 0.15, shine)
			tri.call("", "stone_n")
			mat.normal_scale = 0.25
		"Glowing":
			mat.emission_enabled = true
			mat.emission = col
			mat.emission_energy_multiplier = lerpf(0.5, 6.0, shine)
		"Ghostly":
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			col.a = 0.3
			mat.albedo_color = col
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.rim_enabled = true
			mat.emission_enabled = true
			mat.emission = col * 0.6
			mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	if p in ["Stone", "Marble", "Wood", "Ice", "Iron (dark, worn)", "Bronze statue (patina)"] and mat.albedo_texture != null:
		mat.albedo_color = col
	return mat


# =========================================================================
# Undo / redo (Ctrl+Z, Ctrl+Y or Ctrl+Shift+Z). After every click, drag or key the
# studio notes the scene (model placement, every joint, lights, world, camera) if it
# changed; undo steps back through those notes. Models added since are removed;
# deleted models can't be brought back.
# =========================================================================

var undo_stack: Array = []
var redo_stack: Array = []
var undo_last_sig := ""
var undo_pending := false
var undo_applying := false
const UNDO_MAX := 60


func _input(ev: InputEvent) -> void:
	if undo_applying:
		return
	var done := false
	if ev is InputEventMouseButton and not ev.pressed and ev.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
		done = true
	elif ev is InputEventKey and not ev.pressed and not (ev as InputEventKey).keycode in [KEY_CTRL, KEY_SHIFT, KEY_ALT, KEY_Z, KEY_Y]:
		done = true
	if done and not undo_pending:
		undo_pending = true
		get_tree().create_timer(0.15).timeout.connect(_undo_note)


func _undo_snapshot() -> Dictionary:
	var ms := []
	for m in models:
		var n: Node3D = m.node
		var sk := []
		for skel in m.get("skeletons", []):
			var bones := []
			var s3 := skel as Skeleton3D
			for b in s3.get_bone_count():
				bones.append([s3.get_bone_pose_position(b), s3.get_bone_pose_rotation(b), s3.get_bone_pose_scale(b)])
			sk.append(bones)
		ms.append({"id": n.get_instance_id(), "xf": n.transform, "vis": n.visible, "bones": sk, "pose_name": m.get("pose_name", ""),
			"dp": (m.get("deleted_parts", []) as Array).duplicate()})
	var ls := []
	for d in lights:
		var l: Light3D = d.node
		ls.append({"type": d.type, "name": d.name, "az": d.az, "el": d.el, "dist": d.dist, "height": d.height, "soft": d.soft,
			"col": l.light_color, "energy": l.light_energy, "angle": (l as SpotLight3D).spot_angle if l is SpotLight3D else 30.0,
			"shadows": l.shadow_enabled, "vis": l.visible, "xf": l.global_transform})
	return {"models": ms, "lights": ls, "env": env_state.duplicate(true), "cam": cam.to_dict()}


func _undo_note() -> void:
	undo_pending = false
	if undo_applying:
		return
	var snap := _undo_snapshot()
	var sig := var_to_str(snap).md5_text()
	if sig == undo_last_sig:
		return
	if undo_last_sig != "" and not undo_stack.is_empty():
		redo_stack.clear()
	undo_stack.append(snap)
	if undo_stack.size() > UNDO_MAX:
		undo_stack.pop_front()
	undo_last_sig = sig


func _undo() -> void:
	_undo_note()   # make sure the latest change is on the stack
	if undo_stack.size() < 2:
		_status("Nothing to undo.")
		return
	redo_stack.append(undo_stack.pop_back())
	_undo_restore(undo_stack[-1])
	_status("Undone (Ctrl+Y redoes). %d step(s) left." % (undo_stack.size() - 1))


func _redo() -> void:
	if redo_stack.is_empty():
		_status("Nothing to redo.")
		return
	var snap: Dictionary = redo_stack.pop_back()
	undo_stack.append(snap)
	_undo_restore(snap)
	_status("Redone.")


func _undo_restore(snap: Dictionary) -> void:
	undo_applying = true
	var by_id := {}
	for e in snap.models:
		by_id[e.id] = e
	# models added after this point go away
	for i in range(models.size() - 1, -1, -1):
		if not by_id.has((models[i].node as Node).get_instance_id()):
			_delete_model(i)
	# models deleted after this point come back
	var revived := 0
	for e in snap.models:
		var present := false
		for m in models:
			if (m.node as Node).get_instance_id() == e.id:
				present = true
				break
		if not present and _revive_model(e.id):
			revived += 1
	for m in models:
		var e2 = by_id.get((m.node as Node).get_instance_id())
		if e2 != null:
			_restore_parts(m, e2.get("dp", []))
	if revived > 0:
		_rebuild_model_tabs()
	for m in models:
		var e = by_id.get((m.node as Node).get_instance_id())
		if e == null:
			continue
		var n: Node3D = m.node
		n.transform = e.xf
		n.visible = e.vis
		m["pose_name"] = e.pose_name
		var sks: Array = m.get("skeletons", [])
		for si in mini(sks.size(), (e.bones as Array).size()):
			var s3 := sks[si] as Skeleton3D
			var bones: Array = e.bones[si]
			for b in mini(s3.get_bone_count(), bones.size()):
				s3.set_bone_pose_position(b, bones[b][0])
				s3.set_bone_pose_rotation(b, bones[b][1])
				s3.set_bone_pose_scale(b, bones[b][2])
	_clear_lights()
	for l in snap.lights:
		var d := _add_light(l.type, l.name, l.az, l.el, l.dist, l.col, l.energy, l.height, l.angle, l.soft)
		(d.node as Light3D).shadow_enabled = l.shadows
		(d.node as Light3D).visible = l.vis
		(d.node as Light3D).global_transform = l.xf
	sel_light = 0 if lights.size() > 0 else -1
	for k in snap.env:
		env_state[k] = snap.env[k]
	_apply_env()
	cam.from_dict(snap.cam)
	undo_last_sig = var_to_str(snap).md5_text()
	_bump_live()
	_rebuild_all_tabs()
	undo_applying = false


# =========================================================================
# Performers: any skeleton (another game's character, a BVH mocap file, a pose
# read from a picture) that the selected character copies joint for joint.
# The copy goes through the same direction-based retarget the preset poses use,
# so rigs from different games, mocap and photos all work on any character.
# =========================================================================

var beta_box: VBoxContainer
var other_game_pick := ""
var other_game_query := ""
var bvh_last := ""


## p: {skel: Skeleton3D, map, fm, holder: Node3D, name, frames?: Array, fps, frame, model?: Dictionary}
func _set_performer(m: Dictionary, p: Dictionary) -> void:
	var old = m.get("performer")
	if old is Dictionary and old.has("own_node") and old.own_node != p.get("own_node"):
		(old.own_node as Node).queue_free()
	if not p.has("map"):
		p["map"] = Poses.map_skeleton(p.skel)
	if not p.has("fm"):
		p["fm"] = Poses.map_fingers(p.skel)
	m["performer"] = p
	p["sig"] = ""
	_follow_now(m)


func _stop_performer(m: Dictionary) -> void:
	var p = m.get("performer")
	if p is Dictionary:
		if p.has("own_node") and is_instance_valid(p.own_node):
			(p.own_node as Node).queue_free()
		if p.has("model") and models.has(p.model):
			_delete_model(models.find(p.model))
	m.erase("performer")
	_build_pose_quick()


func _perf_sig(p: Dictionary) -> String:
	var sk: Skeleton3D = p.skel
	if not is_instance_valid(sk):
		return ""
	var acc := Vector4.ZERO
	var step := maxi(1, sk.get_bone_count() / 24)
	for b in range(0, sk.get_bone_count(), step):
		var q := sk.get_bone_pose_rotation(b)
		acc += Vector4(q.x, q.y, q.z, q.w) * float(b + 1)
	return str(acc) + str(sk.get_bone_pose_position(0))


func _follow_now(m: Dictionary) -> void:
	var p: Dictionary = m.performer
	if not is_instance_valid(p.skel):
		m.erase("performer")
		return
	var pose := Poses.extract(p.skel, p.map, p.holder, p.fm)
	m["pose_dict"] = pose
	m["pose_name"] = "Following " + String(p.get("name", "performer"))
	m.erase("manual_pose")
	m.erase("anim_frame")
	_repose(m)
	_bump_live()


func _process_performers() -> void:
	for m in models:
		var p = m.get("performer")
		if not (p is Dictionary):
			continue
		if p.has("frames") and p.get("playing", false):
			p["t"] = float(p.get("t", 0.0)) + get_process_delta_time()
			var f := int(p.t * float(p.fps)) % maxi((p.frames as Array).size(), 1)
			if f != int(p.get("frame", -1)):
				_bvh_set_frame(p, f)
		var sg := _perf_sig(p)
		if sg != String(p.get("sig", "")):
			p["sig"] = sg
			_follow_now(m)


# ---- another game's animations, in the Pose tab ------------------------------

var animated_chars := {}   # game -> Array of model paths that have playable animations
var other_char_query := ""


## Characters in a game whose animations the studio can play (PSA sets, clip glbs, SMITE sets, rigged FBX).
func _animated_characters(game: String) -> Array:
	if animated_chars.has(game):
		return animated_chars[game]
	var out := []
	var seen_dirs := {}
	for f in _game_file_list(game):
		var fs := String(f)
		var low := fs.to_lower()
		if low.contains("/_animations/") or low.contains("/_anims/") or low.contains("weapon") or low.contains("/props/"):
			continue
		var ok := false
		if game == "fortnite":
			ok = low.contains("outfit") or low.contains("bodies")
		elif not _tokon_anim_list(fs).is_empty():
			ok = true
		elif not _anim_set_files({"path": fs}).is_empty():
			ok = true
		elif fs.get_extension().to_lower() == "fbx":
			ok = true
		if ok:
			# one entry per character folder for PSA-style games (skins share the animations)
			var key := fs.get_base_dir() if game in ["marvel-rivals"] else fs
			if seen_dirs.has(key):
				continue
			seen_dirs[key] = true
			out.append(fs)
	if _is_smite_game(game):
		out = _smite_default_skins(out)
	animated_chars[game] = out
	return out


func _is_smite_game(game: String) -> bool:
	return game.to_lower().contains("smite")


## SMITE: one entry per god - its default skin (skl_god_<god>.glb, not a skin, effect, projectile
## or death/persona variant). The animations are the god's either way.
func _smite_default_skins(files: Array) -> Array:
	var best := {}
	var rx := RegEx.create_from_string("skin\\d+|_fx|fx_|_proj|proj_|_death|persona|_stage|vxg|_efx|efx_|inhand|wisps")
	for f in files:
		var fs := String(f)
		var n := fs.get_file().get_basename().to_lower()
		if not n.begins_with("skl_god_"):
			continue
		var d := fs.get_base_dir()
		if d.get_file().to_lower().ends_with(" skin"):
			continue   # cosmetic sets (wards, lobby bots), not gods
		var god := ""
		for ch in d.get_file().to_lower():
			if ch >= "a" and ch <= "z":
				god += ch
		var score := n.length() + (1000 if rx.search(n) != null else 0) - (500 if n.replace("_", "").contains(god) else 0)
		if not best.has(d) or score < int(best[d][0]):
			best[d] = [score, fs]
	var out := []
	for d in best:
		out.append(best[d][1])
	out.sort_custom(func(a: String, b: String) -> bool: return a.get_base_dir().get_file().naturalnocasecmp_to(b.get_base_dir().get_file()) < 0)
	return out


## The same animation controls a character gets in its own game, for any model dict.
func _game_anim_controls(box: Control, src: Dictionary) -> void:
	var any := false
	if _is_fortnite_pose_model(src):
		_fortnite_animation_picker(box, src)
		any = true
	elif not _tokon_anim_list(_anim_path_of(src)).is_empty():
		_tokon_anim_section(src, box, _build_pose_quick)
		any = true
	var sets := _anim_set_files(src)
	if not sets.is_empty():
		_auto_load_anim_sets(src)
		any = true
	if src.get("anim") is AnimationPlayer and not (src.anim as AnimationPlayer).get_animation_list().is_empty() and not _is_fortnite_pose_model(src):
		_anim_section(box, src)
		any = true

	if not any:
		UIKit.note(box, "%s has no animations the studio can play." % src.name)


func _other_game_anim_ui(box: Control, m: Dictionary) -> void:
	var here := _library_game_of(String(m.get("path", "")))
	var games := []
	for g in library_games:
		if g != here:
			games.append(g)
	var p = m.get("performer")
	var pm = p.model if p is Dictionary and p.has("model") and models.has(p.model) else null
	if pm != null and other_game_pick == "":
		other_game_pick = _library_game_of(String(pm.path))
	var names := ["Choose a game…"]
	for g in games:
		names.append(_game_label(g))
	UIKit.option(box, "Game", names, games.find(other_game_pick) + 1, func(i: int) -> void:
		other_game_pick = "" if i == 0 else String(games[i - 1])
		other_char_query = ""
		_build_pose_quick())
	if other_game_pick == "":
		UIKit.note(box, "Pick a game, then one of its characters. You get that game's animation controls here, and %s performs them." % m.name)
		return
	var chars := _animated_characters(other_game_pick)
	var shown := []
	for f in chars:
		if other_char_query == "" or _tag_search_hit(_rel_lib(String(f)), _model_display_name(String(f)) + " " + String(f).get_base_dir().get_file(), other_char_query.to_lower()):
			shown.append(f)
	var le := LineEdit.new()
	le.placeholder_text = "Filter %d characters (name or #tag)…" % chars.size()
	le.text = other_char_query
	le.clear_button_enabled = true
	le.text_submitted.connect(func(t: String) -> void:
		other_char_query = t.strip_edges()
		_build_pose_quick())
	box.add_child(le)
	var labels := ["Choose a character…"]
	for f in shown:
		var fol := String(f).get_base_dir().get_file()
		var nm := _model_display_name(String(f))
		if _is_smite_game(other_game_pick):
			labels.append(fol)   # the god; its default skin plays the animations
		else:
			labels.append(nm if fol.to_lower() in nm.to_lower() else "%s — %s" % [fol, nm])
	var cur := shown.find(String(pm.path)) + 1 if pm != null else 0
	# Fortnite emotes and animations are shared by every character: go straight to them, played by a
	# stand-in body (pick another character below only if you want its own extra animations)
	var shared := other_game_pick.to_lower().contains("fortnite")
	if shared and pm == null and not chars.is_empty() and not shared_auto_tried.has(m.get("path", "")):
		shared_auto_tried[m.get("path", "")] = true
		var pick := String(chars[0])
		for f in chars:
			var low := String(f).get_file().to_lower()
			if low.contains("mannequin") or low.contains("default") or low.contains("_body"):
				pick = f
				break
		_load_performer_model(m, pick)
		_build_pose_quick.call_deferred()
		UIKit.note(box, "Loading Fortnite's animations…")
		return
	UIKit.option(box, "Plays them (optional)" if shared else "Character", labels, cur, func(i: int) -> void:
		if i > 0:
			_load_performer_model(m, String(shown[i - 1])))
	if pm == null:
		return
	var r := UIKit.row(box)
	UIKit.button(r, "Keep this pose", func() -> void:
		var keep: Dictionary = m.get("pose_dict", {}).duplicate(true)
		_stop_performer(m)
		_apply_preset_pose(m, keep, "From " + String(pm.name)))
	UIKit.button(r, "Stop", func() -> void: _stop_performer(m))
	_game_anim_controls(box, pm)


var shared_auto_tried := {}   # characters a stand-in Fortnite body was already loaded for (no retry loops)


func _load_performer_model(m: Dictionary, path: String) -> void:
	if m.get("performer") is Dictionary:
		_stop_performer(m)   # one performer at a time: unload the previous one
	var keep_sel := models.find(m)
	var n0 := models.size()
	_load_model_file(path)
	if models.size() <= n0:
		return
	var pm: Dictionary = models[-1]
	var skel := _main_skeleton(pm)
	if skel == null:
		_delete_model(models.size() - 1)
		_status("That model has no skeleton to borrow animations from.")
		return
	(pm.node as Node3D).visible = false
	(pm.node as Node3D).position = (m.node as Node3D).position + Vector3(0, -50, 0)
	pm["is_performer"] = true
	sel_model = keep_sel
	_set_performer(m, {"skel": skel, "holder": pm.node, "name": pm.name, "model": pm})
	_status("%s now performs %s's animations (Pose → Animations from another game)." % [m.name, pm.name])
	fine_open["pose_other_game"] = true
	_build_pose_quick()


# ---- BVH mocap (RGB MoCap, Rokoko, Mixamo, CMU…) --------------------------------

## Parse a BVH file into {names, parents, offsets, channels, frames, fps}.
static func _bvh_parse(text: String) -> Dictionary:
	var tok := text.replace("\r", " ").replace("\n", " ").replace("\t", " ").split(" ", false)
	var i := 0
	var names := []
	var parents := []
	var offsets := []
	var chans := []
	var stack := []
	var pending_end := false
	while i < tok.size():
		var t := tok[i]
		if t == "ROOT" or t == "JOINT":
			names.append(tok[i + 1])
			parents.append(stack[-1] if not stack.is_empty() else -1)
			offsets.append(Vector3.ZERO)
			chans.append([])
			i += 2
			continue
		if t == "End":
			names.append(String(names[stack[-1]]) + "_end")
			parents.append(stack[-1])
			offsets.append(Vector3.ZERO)
			chans.append([])
			pending_end = true
			i += 2
			continue
		if t == "{":
			stack.append(names.size() - 1)
		elif t == "}":
			stack.pop_back()
		elif t == "OFFSET":
			offsets[names.size() - 1 if true else 0] = Vector3(float(tok[i + 1]), float(tok[i + 2]), float(tok[i + 3]))
			i += 4
			continue
		elif t == "CHANNELS":
			var n := int(tok[i + 1])
			var c := []
			for k in n:
				c.append(tok[i + 2 + k])
			chans[names.size() - 1] = c
			i += 2 + n
			continue
		elif t == "MOTION":
			i += 1
			break
		i += 1
	var nframes := 0
	var ft := 1.0 / 30.0
	while i < tok.size():
		if tok[i] == "Frames:":
			nframes = int(tok[i + 1])
			i += 2
		elif tok[i] == "Frame" and i + 2 < tok.size() and tok[i + 1] == "Time:":
			ft = float(tok[i + 2])
			i += 3
			break
		else:
			i += 1
	var per := 0
	for c in chans:
		per += (c as Array).size()
	var frames := []
	for f in nframes:
		if i + per > tok.size():
			break
		var row := PackedFloat32Array()
		row.resize(per)
		for k in per:
			row[k] = float(tok[i + k])
		frames.append(row)
		i += per
	return {"names": names, "parents": parents, "offsets": offsets, "channels": chans, "frames": frames, "fps": 1.0 / maxf(ft, 0.001)}


func _bvh_performer(path: String) -> Dictionary:
	var d := _bvh_parse(FileAccess.get_file_as_string(path))
	if (d.names as Array).is_empty():
		return {}
	var holder := Node3D.new()
	holder.name = "BVH performer"
	holder.visible = false
	world_root.add_child(holder)
	var sk := Skeleton3D.new()
	holder.add_child(sk)
	# BVH is usually in centimetres; scale to metres so the frame helpers behave
	var sc := 0.01 if (d.offsets as Array).reduce(func(a, o): return maxf(a, (o as Vector3).length()), 0.0) > 5.0 else 1.0
	for bi in (d.names as Array).size():
		sk.add_bone(String(d.names[bi]))
		if int(d.parents[bi]) >= 0:
			sk.set_bone_parent(bi, int(d.parents[bi]))
		sk.set_bone_rest(bi, Transform3D(Basis(), (d.offsets[bi] as Vector3) * sc))
	sk.reset_bone_poses()
	var p := {"skel": sk, "holder": holder, "own_node": holder, "name": path.get_file().get_basename(), "frames": d.frames,
		"fps": d.fps, "channels": d.channels, "offsets": d.offsets, "scale": sc, "frame": -1, "playing": false}
	_bvh_set_frame(p, 0)
	return p


func _bvh_set_frame(p: Dictionary, f: int) -> void:
	var frames: Array = p.frames
	if frames.is_empty():
		return
	f = clampi(f, 0, frames.size() - 1)
	p["frame"] = f
	var row: PackedFloat32Array = frames[f]
	var sk: Skeleton3D = p.skel
	var k := 0
	for bi in (p.channels as Array).size():
		var pos: Vector3 = (p.offsets[bi] as Vector3) * float(p.scale)
		var q := Quaternion.IDENTITY
		for c in p.channels[bi]:
			var v := row[k]
			k += 1
			match String(c).to_lower():
				"xposition": pos.x = v * float(p.scale)
				"yposition": pos.y = v * float(p.scale)
				"zposition": pos.z = v * float(p.scale)
				"xrotation": q = q * Quaternion(Vector3.RIGHT, deg_to_rad(v))
				"yrotation": q = q * Quaternion(Vector3.UP, deg_to_rad(v))
				"zrotation": q = q * Quaternion(Vector3.BACK, deg_to_rad(v))
		sk.set_bone_pose_position(bi, pos)
		sk.set_bone_pose_rotation(bi, q)


# ---- a pose read from a picture (MediaPipe, free and offline after setup) ----------

const PIC_POSE_BONES := [
	# [bone, parent, landmark(s) whose mean is the joint]
	["Hips", "", [23, 24]], ["Spine", "Hips", [23, 24, 11, 12]], ["Chest", "Spine", [11, 12, 11, 12, 23, 24]],
	["Neck", "Chest", [11, 12]], ["Head", "Neck", [7, 8]], ["HeadTop", "Head", [0]],
	["LeftShoulder", "Chest", [11, 12, 11]], ["LeftArm", "LeftShoulder", [11]], ["LeftForeArm", "LeftArm", [13]], ["LeftHand", "LeftForeArm", [15]], ["LeftHandEnd", "LeftHand", [19]],
	["RightShoulder", "Chest", [12, 11, 12]], ["RightArm", "RightShoulder", [12]], ["RightForeArm", "RightArm", [14]], ["RightHand", "RightForeArm", [16]], ["RightHandEnd", "RightHand", [20]],
	["LeftUpLeg", "Hips", [23]], ["LeftLeg", "LeftUpLeg", [25]], ["LeftFoot", "LeftLeg", [27]], ["LeftToeBase", "LeftFoot", [31]],
	["RightUpLeg", "Hips", [24]], ["RightLeg", "RightUpLeg", [26]], ["RightFoot", "RightLeg", [28]], ["RightToeBase", "RightFoot", [32]],
]


## lms: 33 [x, y, z] MediaPipe world landmarks (metres, y down, z away from camera).
func _picture_performer(lms: Array, label: String) -> Dictionary:
	var pts := []
	for l in lms:
		pts.append(Vector3(float(l[0]), -float(l[1]), -float(l[2])))
	var holder := Node3D.new()
	holder.name = "Picture performer"
	holder.visible = false
	world_root.add_child(holder)
	var sk := Skeleton3D.new()
	holder.add_child(sk)
	var glob := {}
	for e in PIC_POSE_BONES:
		var acc := Vector3.ZERO
		for li in e[2]:
			acc += pts[int(li)]
		glob[e[0]] = acc / float((e[2] as Array).size())
	var lift := 0.0
	for e in PIC_POSE_BONES:
		lift = maxf(lift, -(glob[e[0]] as Vector3).y)
	for i in PIC_POSE_BONES.size():
		var e: Array = PIC_POSE_BONES[i]
		sk.add_bone(e[0])
		var par := -1 if e[1] == "" else sk.find_bone(e[1])
		if par >= 0:
			sk.set_bone_parent(i, par)
		var local: Vector3 = (glob[e[0]] as Vector3) + Vector3(0, lift, 0) if par < 0 else (glob[e[0]] as Vector3) - (glob[e[1]] as Vector3)
		sk.set_bone_rest(i, Transform3D(Basis(), local))
	sk.reset_bone_poses()
	return {"skel": sk, "holder": holder, "own_node": holder, "name": label}


func _beta_dir() -> String:
	return ProjectSettings.globalize_path("res://").path_join("../tools/Beta").simplify_path()


func _pose_from_picture(m: Dictionary, image_path: String) -> void:
	var helper := _beta_dir().path_join("pose_from_picture.py")
	if not FileAccess.file_exists(helper):
		_status("The picture-to-pose helper isn't installed (tools\\Beta\\pose_from_picture.py).")
		return
	var out_json := OS.get_user_data_dir().path_join("picture_pose.json")
	var outp := []
	_status("Reading the pose from %s…" % image_path.get_file())
	var py_txt := FileAccess.get_file_as_string(_beta_dir().path_join("python_path.txt")).strip_edges()
	var code: int
	if py_txt != "" and FileAccess.file_exists(py_txt):
		code = OS.execute(py_txt, [helper, image_path, out_json], outp, true)
	else:
		code = OS.execute("py", ["-3", helper, image_path, out_json], outp, true)
	if code != 0 or not FileAccess.file_exists(out_json):
		var msg := "\n".join(outp).strip_edges()
		_status("Couldn't read a pose: " + (msg.right(300) if msg != "" else "is Python installed? Run tools\\Beta\\Set up picture-to-pose.bat once."))
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(out_json))
	if not (d is Dictionary) or not (d.get("people", []) as Array).size():
		_status("No person found in that picture.")
		return
	var lms: Array = d.people[0]
	_set_performer(m, _picture_performer(lms, image_path.get_file().get_basename()))
	var keep: Dictionary = m.get("pose_dict", {}).duplicate(true)
	_stop_performer(m)
	_apply_preset_pose(m, keep, "From picture: " + image_path.get_file())
	_add_ref(image_path)
	_status("Posed %s from %s. Fine-tune in the Pose tab; the picture is in your reference images." % [m.name, image_path.get_file()])


# ---- the Beta tab ------------------------------------------------------------------

func _build_beta_tab() -> void:
	UIKit.clear(beta_box)
	UIKit.header(beta_box, "Beta: capture poses from the real world")
	UIKit.note(beta_box, "These are experimental. Everything here is free and runs on your PC.")
	var m = models[sel_model] if sel_model >= 0 and sel_model < models.size() and _main_skeleton(models[sel_model]) != null else null
	if m == null:
		UIKit.note(beta_box, "Select a character in the scene first (anything with a skeleton).")
	else:
		UIKit.note(beta_box, "Target: " + String(m.name))
	UIKit.header(beta_box, "Pose from a picture")
	UIKit.note(beta_box, "Pick a screenshot or photo (a YouTube frame works). The studio finds the person's 3D joint positions and poses your character to match. One-time setup: run tools\\Beta\\Set up picture-to-pose.bat.")
	var b1 := UIKit.button(beta_box, "Choose a picture…", func() -> void:
		_open_dialog(FileDialog.FILE_MODE_OPEN_FILE, ["*.png, *.jpg, *.jpeg, *.webp, *.bmp ; Pictures"], func(pth: String) -> void:
			_pose_from_picture(models[sel_model], pth)))
	b1.disabled = m == null
	UIKit.header(beta_box, "Expression from a photo")
	UIKit.note(beta_box, "Pick a close-up of a face. The studio reads 52 facial muscles (smile, brows, jaw, squint, sneer…) plus head turn and puts them on your character's face. Works on rigs with face shapes or a jaw bone; same one-time setup as above.")
	var b4 := UIKit.button(beta_box, "Choose a face photo…", func() -> void:
		_open_dialog(FileDialog.FILE_MODE_OPEN_FILE, ["*.png, *.jpg, *.jpeg, *.webp, *.bmp ; Pictures"], func(pth: String) -> void:
			_face_from_picture(models[sel_model], pth)))
	b4.disabled = m == null
	UIKit.header(beta_box, "Motion capture (RGB MoCap and other BVH files)")
	UIKit.note(beta_box, "Record yourself with toyxyz RGB MoCap (or any mocap app), export BVH, then load it here. Your character performs it; scrub to the frame you want and keep it as a pose.")
	var b2 := UIKit.button(beta_box, "Load a BVH file…", func() -> void:
		_open_dialog(FileDialog.FILE_MODE_OPEN_FILE, ["*.bvh ; BVH motion"], func(pth: String) -> void:
			var p := _bvh_performer(pth)
			if p.is_empty():
				_status("Couldn't read that BVH file.")
				return
			bvh_last = pth
			_set_performer(models[sel_model], p)
			_build_beta_tab()))
	b2.disabled = m == null
	if m != null and m.get("performer") is Dictionary and (m.performer as Dictionary).has("frames"):
		var p: Dictionary = m.performer
		var n := (p.frames as Array).size()
		UIKit.note(beta_box, "Playing %s: %d frames at %d fps." % [p.name, n, int(p.fps)])
		UIKit.slider(beta_box, "Frame", 0, maxi(n - 1, 0), 1, int(p.frame), func(v: float) -> void:
			p["playing"] = false
			_bvh_set_frame(p, int(v)))
		var r := UIKit.row(beta_box)
		UIKit.button(r, "Play / pause", func() -> void:
			p["playing"] = not p.get("playing", false)
			p["t"] = float(p.frame) / maxf(float(p.fps), 1.0))
		UIKit.button(r, "Keep this frame as the pose", func() -> void:
			var keep: Dictionary = m.get("pose_dict", {}).duplicate(true)
			_stop_performer(m)
			_apply_preset_pose(m, keep, "Mocap: %s frame %d" % [p.name, int(p.frame)])
			_build_beta_tab())
		UIKit.button(r, "Stop", func() -> void:
			_stop_performer(m)
			_build_beta_tab())
	UIKit.header(beta_box, "Pose from a 3D body (.glb)")
	UIKit.note(beta_box, "Any rigged .glb works as a pose source, e.g. a body made by SAM 3D Body. Your character copies its pose.")
	var b3 := UIKit.button(beta_box, "Load a 3D body…", func() -> void:
		_open_dialog(FileDialog.FILE_MODE_OPEN_FILE, ["*.glb, *.gltf, *.fbx ; 3D body"], func(pth: String) -> void:
			_load_performer_model(models[sel_model], pth)))
	b3.disabled = m == null


## Animation-set .glb files that sit in an "_anims" folder beside (or above) the model:
## SMITE sets made by tools\umodel_win32\Convert SMITE animations.bat.
func _anim_set_files(m: Dictionary) -> Array:
	var p := String(m.get("path", ""))
	if p == "" or p.begins_with("builtin:"):
		return []
	var d := p.get_base_dir()
	for i in 4:
		var ad := d.path_join("_anims")
		if not DirAccess.dir_exists_absolute(ad) and i == 3:
			ad = d.path_join("Characters").path_join("_anims")   # Marvel's Avengers: enemies / gear share the heroes' sets
		if DirAccess.dir_exists_absolute(ad):
			var out := []
			for f in DirAccess.get_files_at(ad):
				if f.get_extension().to_lower() == "glb":
					out.append(ad.path_join(f))
			out.sort()
			# the god's base set (as_god_godNN) first
			out.sort_custom(func(a: String, b: String) -> bool: return int(not a.get_file().contains("overrides")) > int(not b.get_file().contains("overrides")))
			return out
		d = d.get_base_dir()
	return []


## MediaPipe face blendshape (ARKit names) -> studio face channel
const MP_FACE_MAP := {
	"mouthSmileLeft": "smile_l", "mouthSmileRight": "smile_r", "mouthFrownLeft": "frown_l", "mouthFrownRight": "frown_r",
	"browInnerUp": "brow_inner_up", "browDownLeft": "brow_down_l", "browDownRight": "brow_down_r",
	"browOuterUpLeft": "brow_outer_up_l", "browOuterUpRight": "brow_outer_up_r", "eyeWideLeft": "eye_wide_l", "eyeWideRight": "eye_wide_r",
	"eyeSquintLeft": "squint_l", "eyeSquintRight": "squint_r", "eyeBlinkLeft": "blink_l", "eyeBlinkRight": "blink_r",
	"jawOpen": "jaw_open", "mouthFunnel": "funnel", "mouthPressLeft": "press", "mouthStretchLeft": "stretch",
	"mouthUpperUpLeft": "upper_up", "noseSneerLeft": "sneer_l", "noseSneerRight": "sneer_r", "cheekPuff": "cheek_puff",
}


func _run_beta_helper(args: Array) -> Array:
	var helper := _beta_dir().path_join("pose_from_picture.py")
	if not FileAccess.file_exists(helper):
		return [-1, "The helper isn't installed (tools\\Beta\\pose_from_picture.py)."]
	var outp := []
	var py_txt := FileAccess.get_file_as_string(_beta_dir().path_join("python_path.txt")).strip_edges()
	var code: int
	if py_txt != "" and FileAccess.file_exists(py_txt):
		code = OS.execute(py_txt, [helper] + args, outp, true)
	else:
		code = OS.execute("py", ["-3", helper] + args, outp, true)
	return [code, "\n".join(outp).strip_edges()]


func _face_from_picture(m: Dictionary, image_path: String) -> void:
	var out_json := OS.get_user_data_dir().path_join("picture_face.json")
	if FileAccess.file_exists(out_json):
		DirAccess.remove_absolute(out_json)
	_status("Reading the face in %s…" % image_path.get_file())
	var r := _run_beta_helper(["--face", image_path, out_json])
	if int(r[0]) != 0 or not FileAccess.file_exists(out_json):
		_status("Couldn't read a face: " + (String(r[1]).right(300) if String(r[1]) != "" else "run tools\\Beta\\Set up picture-to-pose.bat once."))
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(out_json))
	if not (d is Dictionary) or not (d.get("faces", []) as Array).size():
		_status("No face found in that picture.")
		return
	var f: Dictionary = d.faces[0]
	var spec := {}
	var bs: Dictionary = f.get("blendshapes", {})
	for k in bs:
		if MP_FACE_MAP.has(k):
			var ch: String = MP_FACE_MAP[k]
			spec[ch] = maxf(float(spec.get(ch, 0.0)), float(bs[k]))
	m["expr_custom"] = spec
	m["expr"] = "From photo"
	m["expr_amt"] = 1.0
	m["jaw"] = 0.0
	if f.has("head"):
		var h: Array = f.head   # [yaw, pitch, roll] degrees, camera view
		m["head_add"] = Vector3(clampf(float(h[0]), -60, 60), clampf(float(h[1]), -45, 45), clampf(float(h[2]), -40, 40))
	_repose(m)
	_add_ref(image_path)
	var info := _face_info(m)
	if (info.targets as Dictionary).is_empty() and int(info.jaw) < 0:
		_status("Read the face, but %s has no face shapes or jaw bone to show it (head turn applied)." % m.name)
	else:
		_status("Expression from %s applied to %s. Adjust strength in Pose → Head & face." % [image_path.get_file(), m.name])


## Rips that mix skinned and unskinned pieces (Spider-Man 2's Kraven: pelts, fur and belts stored
## both ways): an unskinned copy of a skinned piece is a duplicate and is hidden; any other loose
## piece rides on the nearest bone so it moves with poses and animations instead of floating at rest.
## Also: shadow-card meshes are hidden, and texture-less materials borrow their sibling's texture
## (peltsFur -> pelts) so they don't render pure white.
const SkinFollow := preload("res://scripts/skin_follow.gd")


## Skin-only bone chains that should copy the base chain's animation (see skin_follow.gd).
func _add_skin_follow(m: Dictionary) -> void:
	if m.get("map", false):
		return
	var sk := _main_skeleton(m)
	if sk == null:
		return
	var pairs: Array = SkinFollow.find_pairs(sk)
	if pairs.is_empty():
		return
	var mod: SkeletonModifier3D = SkinFollow.new()
	mod.name = "SkinFollow"
	mod.set("pairs", pairs)
	sk.add_child(mod)


func _fix_loose_pieces(m: Dictionary) -> void:
	if m.get("map", false):
		return
	var node: Node = m.node
	var meshes := node.find_children("*", "MeshInstance3D", true, false)
	var base_rx := RegEx.create_from_string("[ _.-]*\\d+$")
	var skinned := {}
	for mi in meshes:
		var n := mi as MeshInstance3D
		var low := String(n.name).to_lower()
		if low.contains("volumetric_soft_shadow") or low.contains("shadowproxy") or low.contains("shadow_proxy") or low.contains("shadowcard"):
			n.visible = false
			continue
		if n.skin != null:
			skinned[base_rx.sub(low, "", true)] = true
	var skel := _main_skeleton(m)
	if skel != null and not skinned.is_empty():
		# bones the real skin uses (deform bones), not IK / sync / helper bones
		var deform := {}
		for mi in meshes:
			var sk2 := (mi as MeshInstance3D).skin
			if sk2:
				for bi in sk2.get_bind_count():
					var bb := sk2.get_bind_bone(bi)
					if bb < 0:
						bb = skel.find_bone(sk2.get_bind_name(bi))
					if bb >= 0:
						deform[bb] = true
		for mi in meshes:
			var n := mi as MeshInstance3D
			if n.skin != null or not n.visible or n.get_parent() is BoneAttachment3D or skel.is_ancestor_of(n):
				continue
			var low := String(n.name).to_lower()
			if skinned.has(base_rx.sub(low, "", true)):
				n.visible = false   # unskinned duplicate of a skinned piece
				continue
			_auto_skin_piece(n, skel, deform)
	# texture-less materials borrow from the closest-named textured sibling
	var textured := {}
	var bare := []
	for mi in meshes:
		var n := mi as MeshInstance3D
		if n.mesh == null:
			continue
		for si in n.mesh.get_surface_count():
			var sm := n.mesh.surface_get_material(si) as StandardMaterial3D
			if sm == null:
				continue
			if sm.albedo_texture != null:
				textured[String(sm.resource_name).to_lower()] = sm
			elif sm.albedo_color.a < 0.05 or String(sm.resource_name).to_lower().contains("occlusion"):
				# invisible on purpose (Dune / MetaHuman eye shadow shells, cloth-sim proxies): keep it hidden
				sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				sm.alpha_scissor_threshold = 0.5
				sm.albedo_color = Color(1, 1, 1, 0)
			elif sm.albedo_color.v > 0.95 and sm.albedo_color.s < 0.05:
				bare.append(sm)
	if textured.is_empty():
		return
	for sm in bare:
		var nm := String(sm.resource_name).to_lower()
		var pick: StandardMaterial3D = null
		var plen := 0
		for k in textured:
			var common := 0
			while common < mini(k.length(), nm.length()) and k[common] == nm[common]:
				common += 1
			if common > plen and common >= 6:
				plen = common
				pick = textured[k]
		if pick != null and plen >= nm.length() * 0.6:
			sm.albedo_texture = pick.albedo_texture
			sm.albedo_color = pick.albedo_color
		elif nm.contains("teeth") or nm.contains("tongue"):
			sm.albedo_color = Color(0.82, 0.77, 0.7)
		else:
			sm.albedo_color = Color(0.32, 0.29, 0.26)


## Skin a loose mesh to the skeleton: every vertex follows the deform bone segment nearest to it
## (so one "boots" mesh splits onto both feet).
func _auto_skin_piece(n: MeshInstance3D, skel: Skeleton3D, deform: Dictionary) -> void:
	var bones: Array = deform.keys()
	if bones.is_empty() or n.mesh == null:
		return
	var sg := skel.global_transform
	var segs := []   # [bone, a, b]
	for b in bones:
		var a: Vector3 = sg * skel.get_bone_global_rest(b).origin
		var kids := []
		for c in skel.get_bone_children(b):
			if deform.has(c):
				kids.append(c)
		if kids.is_empty():
			segs.append([b, a, a])
		for c in kids:
			segs.append([b, a, sg * skel.get_bone_global_rest(c).origin])
	var to_world := n.global_transform
	var am := ArrayMesh.new()
	var used := {}
	var surfaces := []
	var total := 0
	for si in n.mesh.get_surface_count():
		total += (n.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	if total > 60000:
		return
	for si in n.mesh.get_surface_count():
		var arr := n.mesh.surface_get_arrays(si)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var bi := PackedInt32Array()
		var bw := PackedFloat32Array()
		bi.resize(v.size() * 4)
		bw.resize(v.size() * 4)
		for k in v.size():
			var p := to_world * v[k]
			var best := 0
			var bd := INF
			for sgi in segs.size():
				var e: Array = segs[sgi]
				var d := p.distance_squared_to(Geometry3D.get_closest_point_to_segment(p, e[1], e[2]))
				if d < bd:
					bd = d
					best = int(e[0])
			if not used.has(best):
				used[best] = used.size()
			bi[k * 4] = used[best]
			bw[k * 4] = 1.0
		surfaces.append([arr, bi, bw, n.mesh.surface_get_material(si)])
	for e in surfaces:
		var arr: Array = e[0]
		arr[Mesh.ARRAY_BONES] = e[1]
		arr[Mesh.ARRAY_WEIGHTS] = e[2]
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		am.surface_set_material(am.get_surface_count() - 1, e[3])
	var skin := Skin.new()
	var order := used.keys()
	order.sort_custom(func(a, b) -> bool: return int(used[a]) < int(used[b]))
	# bind pose: mesh space -> bone space at rest
	for b in order:
		var bone_global: Transform3D = sg * skel.get_bone_global_rest(b)
		skin.add_named_bind(skel.get_bone_name(b), bone_global.affine_inverse() * to_world)
	var keep := n.global_transform
	n.mesh = am
	n.skin = skin
	if n.get_parent() != skel.get_parent():
		n.reparent(skel.get_parent(), true)
	n.global_transform = keep
	n.skeleton = n.get_path_to(skel)
	n.set_meta("auto_skinned", true)


## {"fps", "frames", "bones": {bone: {"t": [...], "r": [x,y,z,w,...], "p": [x,y,z,...]}}} -> Animation
## with "Skeleton:bone" tracks (the clip player matches tracks to bones by name).
func _json_clip_animation(path: String) -> Animation:
	var an := Animation.new()
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (d is Dictionary):
		return an
	var bones: Dictionary = d.get("bones", {})
	for bn in bones:
		var e: Dictionary = bones[bn]
		var ts: Array = e.get("t", [])
		var r: Array = e.get("r", [])
		var pp: Array = e.get("p", [])
		var rt := an.add_track(Animation.TYPE_ROTATION_3D)
		an.track_set_path(rt, NodePath("Skeleton:" + String(bn)))
		var pt := an.add_track(Animation.TYPE_POSITION_3D)
		an.track_set_path(pt, NodePath("Skeleton:" + String(bn)))
		for k in ts.size():
			if r.size() >= 4 * k + 4:
				an.rotation_track_insert_key(rt, float(ts[k]), Quaternion(r[4 * k], r[4 * k + 1], r[4 * k + 2], r[4 * k + 3]).normalized())
			if pp.size() >= 3 * k + 3:
				an.position_track_insert_key(pt, float(ts[k]), Vector3(pp[3 * k], pp[3 * k + 1], pp[3 * k + 2]))
	an.length = maxf(float(d.get("length", 0.0)), 0.001)
	return an


# =========================================================================
# Game effects: the games' own effects (Battlefront II muzzle flashes, blaster bolts, lightsaber blades,
# impacts, hero abilities…) converted by tools\FrostyModExport\build_swbf2_fx.py into <game>/_effects,
# played by game_fx.gd on a character's weapon, hand or the ground. Any moment can be frozen for painting.
# =========================================================================

var gfx_index_cache = null
var gfx_nodes := {}          # effect id -> [model dict, GameFx node]
var gfx_next_id := 1
var gfx_freeze := false

# ---- Smash moves: the game's own effects on the frames its move scripts fire them ----------------
# <smash lib>/_effects/_moves/<Fighter>.json = {"<animation>": [{"f", "fx", "bone", "pos", "rot", "scale", "follow"}
# or {"f", "off"}]}, made from the decompiled effect scripts. Played in step with the animation frame.
var move_fx_on := true
var move_fx := {}             # model instance id -> {"clip", "nodes": {event index: GameFx}}
var move_fx_tables := {}      # fighter folder -> {animation: events}
var move_fx_specs := {}       # effect file -> parsed spec
var gfx_by_effect = null      # "SAMUS_ATK_BOMB" -> index entry


# ---- Smash moves: faces, eyelids, hands and parts the animation switches on / off --------------------
# _animations/<rig>/_vis.json = {"<animation>": {"<mesh key>": [[frame, 0|1], ...]}} (smash_vis.py).
var anim_vis_tables := {}     # rig folder -> table
var anim_vis_nodes := {}      # model instance id -> {"map": {key: [MeshInstance3D]}, "def": {key: bool}, "on": {key: true}}
var _mesh_key_re: RegEx = null


func _smash_mesh_key(n: String) -> String:
	var s := n.to_lower()
	if s.ends_with("shape"):
		s = s.left(-5)
	var i := s.find("_vis")
	if i >= 0:
		s = s.left(i)
	if _mesh_key_re == null:
		_mesh_key_re = RegEx.create_from_string("(_o_[a-z0-9]+)+$")
	return _mesh_key_re.sub(s, "")


func _anim_vis_update(m: Dictionary, clip_path: String, frame: float) -> void:
	if not (m.get("node") is Node) or not _library_game_of(String(m.get("path", ""))).begins_with("smash"):
		return
	var cp := clip_path.trim_prefix("glbclip:").get_slice("|", 0)
	var rd := cp.get_base_dir()
	if not anim_vis_tables.has(rd):
		var f := rd.path_join("_vis.json")
		var v = JSON.parse_string(FileAccess.get_file_as_string(f)) if FileAccess.file_exists(f) else null
		anim_vis_tables[rd] = v if v is Dictionary else {}
	var tab = (anim_vis_tables[rd] as Dictionary).get(cp.get_file().get_basename(), {})
	if not (tab is Dictionary):
		tab = {}
	var id: int = (m.node as Node).get_instance_id()
	if not anim_vis_nodes.has(id):
		var mp := {}
		var def := {}
		for n in (m.node as Node).find_children("*", "MeshInstance3D", true, false):
			var k := _smash_mesh_key(String(n.name))
			if not mp.has(k):
				mp[k] = []
				def[k] = (n as Node3D).visible
			(mp[k] as Array).append(n)
		anim_vis_nodes[id] = {"map": mp, "def": def, "on": {}}
	var st: Dictionary = anim_vis_nodes[id]
	var on: Dictionary = st.on
	for k in on.keys():
		if not tab.has(k):
			for n in st.map.get(k, []):
				if is_instance_valid(n):
					(n as Node3D).visible = bool(st.def.get(k, true))
			on.erase(k)
	var fr := int(floor(frame + 0.001))
	for k in tab:
		if not st.map.has(k):
			continue
		var vis := true
		for r in tab[k]:
			if int(r[0]) <= fr:
				vis = int(r[1]) != 0
			else:
				break
		for n in st.map[k]:
			if is_instance_valid(n):
				(n as Node3D).visible = vis
		on[k] = true


func _move_fx_events(m: Dictionary, clip_path: String) -> Array:
	var mp := String(m.get("path", ""))
	if not _move_fx_game(mp):
		return []
	if _is_bg3_game(_library_game_of(mp)):
		return _bg3_spell_events(mp, clip_path)
	var fighter := mp.get_base_dir().get_file()
	if fighter == "Parts":
		return []
	if not move_fx_tables.has(fighter):
		var f := _game_dir(_library_game_of(mp)).path_join("_effects/_moves").path_join(fighter + ".json")
		var v = JSON.parse_string(FileAccess.get_file_as_string(f)) if FileAccess.file_exists(f) else null
		move_fx_tables[fighter] = v if v is Dictionary else {}
	var stem := clip_path.trim_prefix("glbclip:").get_slice("|", 0).get_file().get_basename()
	var evs = (move_fx_tables[fighter] as Dictionary).get(stem, [])
	return evs if evs is Array else []


## Games whose animations come with move-effect tables (<game>/_effects/_moves/<model folder>.json).
func _move_fx_game(model_path: String) -> bool:
	var g := _library_game_of(model_path)
	return g.begins_with("smash") or g == "chaotic" or _is_bg3_game(g)


# ---- Baldur's Gate 3: a spell's own effects on its prepare / cast animations ---------------------------
# _effects/_spells.json (tools/BG3 Effects/bg3_spells.py): for each spell, the effects the game shows while
# preparing it and when casting it, and the body point each one sits on.
var bg3_spells = null
var bg3_spell_pick := ""        # spell id chosen in the animation player; "" = pick from the animation's name


func _bg3_spell_list(model_path: String) -> Array:
	if bg3_spells == null:
		var f := _game_dir(_library_game_of(model_path)).path_join("_effects/_spells.json")
		var v = JSON.parse_string(FileAccess.get_file_as_string(f)) if FileAccess.file_exists(f) else null
		bg3_spells = (v.get("spells", []) as Array) if v is Dictionary else []
	return bg3_spells


static func _compact(s: String) -> String:
	return s.to_lower().replace("_", "").replace(" ", "").replace("-", "")


func _bg3_clip_spell(model_path: String, stem: String) -> Dictionary:
	var lst := _bg3_spell_list(model_path)
	if bg3_spell_pick != "":
		for s in lst:
			if String(s.id) == bg3_spell_pick:
				return s
	# from the animation's name: HUM_M_Rig_1HPSH_SPL_ArmorOfHexes_01_Cast -> the spell whose name it contains
	var c := _compact(stem)
	var best := {}
	var best_len := 5
	for s in lst:
		var sid := String(s.id)
		var rest := sid.substr(sid.find("_") + 1) if sid.contains("_") else sid
		# the spell's whole name scores above a match on its first word only (DirtyTrick_Disarm vs DirtyTrick_Blind)
		for key in [_compact(rest), _compact(rest.get_slice("_", 0))]:
			var score: int = (key as String).length() + (100 if key == _compact(rest) else 0)
			if (key as String).length() > 5 and c.contains(key) and score > best_len:
				best = s
				best_len = score
	return best


func _bg3_spell_events(model_path: String, clip_path: String) -> Array:
	var parts := clip_path.trim_prefix("glbclip:").split("|")
	var stem := String(parts[0]).get_file().get_basename()
	var frames := float(parts[1]) if parts.size() > 1 else 30.0
	var rate := float(parts[2]) if parts.size() > 2 else 30.0
	var low := stem.to_lower()
	var phase := ""
	if low.contains("prepare") or low.ends_with("_loop") or low.contains("antic") or low.contains("_channel"):
		phase = "prepare"
	elif low.contains("cast") or low.contains("attack") or low.contains("release") or low.contains("_fire"):
		phase = "cast"
	if phase == "":
		return []
	var sp := _bg3_clip_spell(model_path, stem)
	if sp.is_empty():
		return []
	var out := []
	for ev in sp.get(phase, []):
		var e: Dictionary = (ev as Dictionary).duplicate()
		# the game starts some at a text key inside the clip; the clips carry no keys, so about a third of the way in
		e["f"] = frames * 0.35 if e.has("key") else 0.0
		e["rate"] = 60.0 / maxf(rate, 1.0)   # event frames are clip frames
		out.append(e)
	return out


func _move_fx_entry(fx_name: String, game: String = "") -> Dictionary:
	if gfx_by_effect == null:
		gfx_by_effect = {}
		for e in _gfx_index():
			if e.has("effect"):
				gfx_by_effect[String(e.effect)] = e
			elif String(e.get("game", "")) == "chaotic":
				gfx_by_effect["chaotic:" + String(e.name)] = e   # Chaotic tables name effects by file name
	if gfx_by_effect.has(fx_name):
		return gfx_by_effect[fx_name]
	return gfx_by_effect.get(game + ":" + fx_name, {})


func _move_fx_clear(m: Dictionary) -> void:
	var st = move_fx.get(m.node.get_instance_id() if m.get("node") is Node else 0)
	if st is Dictionary:
		for k in st.nodes:
			if is_instance_valid(st.nodes[k]):
				(st.nodes[k] as Node).queue_free()
	move_fx.erase(m.node.get_instance_id() if m.get("node") is Node else 0)


func _move_fx_bone(m: Dictionary, skel: Skeleton3D, bone: String) -> Transform3D:
	var node: Node3D = m.node
	if skel and bone != "" and bone != "top":
		var bi := skel.find_bone(bone)
		if bi < 0:
			for i in skel.get_bone_count():
				if skel.get_bone_name(i).to_lower() == bone.to_lower():
					bi = i
					break
		if bi >= 0:
			return skel.global_transform * skel.get_bone_global_pose(bi)
	return node.global_transform


## Show the effects that are alive at `frame` of the clip, each at its own age.
func _move_fx_update(m: Dictionary, clip_path: String, frame: float) -> void:
	if not (m.get("node") is Node):
		return
	var id: int = m.node.get_instance_id()
	var evs: Array = _move_fx_events(m, clip_path) if move_fx_on else []
	var st = move_fx.get(id)
	if not (st is Dictionary) or st.clip != clip_path:
		_move_fx_clear(m)
		if evs.is_empty():
			return
		st = {"clip": clip_path, "nodes": {}}
		move_fx[id] = st
	if evs.is_empty():
		_move_fx_clear(m)
		return
	var skel := _main_skeleton(m)
	var alive := {}
	for i in evs.size():
		var ev: Dictionary = evs[i]
		if not ev.has("fx"):
			continue
		var f0 := float(ev.get("f", 0.0))
		if frame < f0:
			continue
		var entry := _move_fx_entry(String(ev.fx), _library_game_of(String(m.get("path", ""))))
		if entry.is_empty():
			continue
		var file := String(entry.dir).path_join(String(entry.file))
		if not move_fx_specs.has(file):
			var sp = JSON.parse_string(FileAccess.get_file_as_string(file))
			move_fx_specs[file] = sp if sp is Dictionary else {}
		var spec: Dictionary = move_fx_specs[file]
		if spec.is_empty():
			continue
		var rate := maxf(float(ev.get("rate", 1.0)), 0.05)
		var age := (frame - f0) / 60.0 * rate
		var dur := float(spec.get("duration", 1.0))
		var ends := dur + 0.3
		if bool(spec.get("loop", false)):
			ends = 1.0e9
		for j in range(i + 1, evs.size()):
			var o: Dictionary = evs[j]
			if String(o.get("off", "")) == String(ev.fx) and float(o.f) >= f0:
				ends = minf(ends, (float(o.f) - f0) / 60.0 * rate + 0.25)
				break
		if age > ends:
			continue
		alive[i] = true
		var n = (st.nodes as Dictionary).get(i)
		if not is_instance_valid(n):
			n = GameFx.new()
			n.name = "MoveFx_%d" % i
			world_root.add_child(n)
			n.setup(spec, String(entry.dir), cam, func(p: String) -> Node: return _gltf_scene(p))
			n.speed = 0.0
			st.nodes[i] = n
			if not env_state.get("glow", false):
				_env_set("glow", true)
		var r: Array = ev.get("rot", [0, 0, 0])
		var pv: Array = ev.get("pos", [0, 0, 0])
		var bas := Basis.from_euler(Vector3(deg_to_rad(r[0]), deg_to_rad(r[1]), deg_to_rad(r[2])))
		var qv: Array = ev.get("q", [])
		if qv.size() == 4:
			bas = Basis(Quaternion(float(qv[0]), float(qv[1]), float(qv[2]), float(qv[3])).normalized())
		var local := Transform3D(bas, Vector3(pv[0], pv[1], pv[2]))
		var xf := _move_fx_bone(m, skel, String(ev.get("bone", "top"))) * local
		var k := xf.basis.get_scale().x
		(n as Node3D).global_transform = Transform3D(xf.basis.orthonormalized(), xf.origin)
		n.scale_k = float(ev.get("scale", 1.0)) * maxf(k, 0.0001)
		n.cam = cam
		n.t = age
		n._update()
	for i in (st.nodes as Dictionary).keys():
		if not alive.has(i):
			if is_instance_valid(st.nodes[i]):
				(st.nodes[i] as Node).queue_free()
			(st.nodes as Dictionary).erase(i)
var gfx_speed := 1.0
var gfx_pick := {"cat": "", "i": 0}
const GFX_ATTACH := ["Weapon (held)", "Right hand", "Left hand", "Head", "Chest", "Feet / ground", "In front of the character"]
const GFX_AIM := ["Along the weapon / arm", "Where the character faces", "Toward the camera", "Straight up"]


func _gfx_index() -> Array:
	if gfx_index_cache is Array:
		return gfx_index_cache
	var out := []
	var games := library_games.duplicate()
	for g in linked_games:
		if not games.has(g):
			games.append(g)
	for g in games:
		var d := _game_dir(String(g)).path_join("_effects")
		var txt := FileAccess.get_file_as_string(d.path_join("_index.json"))
		if txt == "":
			continue
		var arr = JSON.parse_string(txt)
		if not (arr is Array):
			continue
		for e in arr:
			if e is Dictionary:
				var q: Dictionary = e.duplicate()
				q["game"] = g
				q["dir"] = d
				q["label"] = _game_label(String(g))
				out.append(q)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.category != b.category:
			return String(a.category).naturalnocasecmp_to(b.category) < 0
		return String(a.name).naturalnocasecmp_to(b.name) < 0)
	gfx_index_cache = out
	return out


func _gfx_defaults(entry: Dictionary) -> Dictionary:
	var cat := String(entry.get("category", ""))
	var d := {"id": gfx_next_id, "file": String(entry.dir).path_join(String(entry.file)), "dir": entry.dir, "name": entry.name,
		"category": cat, "attach": "Weapon (held)", "aim": "Along the weapon / arm", "every": 0.0, "moment": -1.0,
		"size": 1.0, "bright": 1.0, "travel": 0.0, "offset": 0.0}
	gfx_next_id += 1
	match cat:
		"Blaster bolts":
			d.every = 0.6
			d.travel = 30.0
		"Muzzle flashes":
			d.every = 0.6
		"Blaster impacts":
			d.attach = "In front of the character"
			d.aim = "Straight up"
			d.every = 1.0
	if cat.begins_with("Hero abilities"):
		d.attach = "Right hand"
		d.every = 2.0
	if cat.begins_with("BG3 "):
		# Baldur's Gate 3 effects are made upright in the world (+Y up), placed on the body by the game
		d.aim = "Straight up"
		if cat.begins_with("BG3 Weapons") or cat.begins_with("BG3 Weapon swings"):
			d.attach = "Weapon (held)"
			d.aim = "Along the weapon / arm"
		elif cat.begins_with("BG3 Spells/Cast") or cat.begins_with("BG3 Spells/Prepare") or cat.begins_with("BG3 Actions") or cat.begins_with("BG3 Beams"):
			d.attach = "Right hand"
		elif cat.begins_with("BG3 Projectiles"):
			d.attach = "Right hand"
			d.aim = "Where the character faces"
			d.travel = 12.0
			d.every = 1.5
		elif cat.begins_with("BG3 Status") or cat.begins_with("BG3 Spells/Status") or cat.begins_with("BG3 Characters") or cat.begins_with("BG3 Enemies"):
			d.attach = "Chest"
		else:
			d.attach = "Feet / ground"
		var nm := String(entry.name).to_lower()
		if nm.contains("weapon") or nm.contains("_wpn_") or nm.contains("flameblade") or nm.contains("_blade_"):
			d.attach = "Weapon (held)"       # weapon enchants (Elemental Weapon, dipped, smites) sit on the blade
			d.aim = "Along the weapon / arm"
	return d


func _gfx_add(m: Dictionary, entry: Dictionary) -> void:
	var cfg := _gfx_defaults(entry)
	var list: Array = m.get("gfx", [])
	list.append(cfg)
	m["gfx"] = list
	_gfx_build(m, cfg)
	if not env_state.get("glow", false):
		_env_set("glow", true)   # effects are brighter than white; Glow makes them bloom
	_status("%s added to %s. Freeze effects and slide 'Moment' to pick the frame to paint." % [cfg.name, m.name])


func _gfx_build(m: Dictionary, cfg: Dictionary) -> void:
	var old = gfx_nodes.get(cfg.id)
	if old is Array and is_instance_valid(old[1]):
		(old[1] as Node).queue_free()
	var txt := FileAccess.get_file_as_string(String(cfg.file))
	var spec = JSON.parse_string(txt) if txt != "" else null
	if not (spec is Dictionary):
		_status("Couldn't read effect " + String(cfg.file).get_file())
		return
	var n := GameFx.new()
	n.name = "GameFx_%d" % int(cfg.id)
	world_root.add_child(n)
	n.setup(spec, String(cfg.dir), cam, func(p: String) -> Node: return _gltf_scene(p))
	gfx_nodes[cfg.id] = [m, n]
	_gfx_apply(m, cfg)


func _gfx_apply(m: Dictionary, cfg: Dictionary) -> void:
	var pair = gfx_nodes.get(cfg.id)
	if not (pair is Array) or not is_instance_valid(pair[1]):
		return
	var n = pair[1]
	n.period = float(cfg.every)
	n.bright = float(cfg.bright)
	n.travel = float(cfg.travel)
	if float(cfg.moment) >= 0.0:
		n.t = float(cfg.moment) * (float(cfg.every) if float(cfg.every) > 0.0 else n.shot_length())


func _gfx_remove(m: Dictionary, cfg: Dictionary) -> void:
	var pair = gfx_nodes.get(cfg.id)
	if pair is Array and is_instance_valid(pair[1]):
		(pair[1] as Node).queue_free()
	gfx_nodes.erase(cfg.id)
	var list: Array = m.get("gfx", [])
	list.erase(cfg)


## Each frame: follow the hand / weapon, run or freeze the clocks, and drop effects of deleted models.
func _gfx_tick() -> void:
	for id in move_fx.keys():
		if not is_instance_valid(instance_from_id(int(id))):
			for k in move_fx[id].nodes:
				if is_instance_valid(move_fx[id].nodes[k]):
					(move_fx[id].nodes[k] as Node).queue_free()
			move_fx.erase(id)
	if gfx_nodes.is_empty():
		return
	for id in gfx_nodes.keys():
		var pair: Array = gfx_nodes[id]
		var m: Dictionary = pair[0]
		var n = pair[1]
		if not is_instance_valid(n) or not models.has(m):
			if is_instance_valid(n):
				(n as Node).queue_free()
			gfx_nodes.erase(id)
			continue
		var cfg: Dictionary = {}
		for c in m.get("gfx", []):
			if int(c.id) == int(id):
				cfg = c
		if cfg.is_empty():
			continue
		var a := _gfx_anchor(m, String(cfg.attach), String(cfg.aim))
		var o: Vector3 = a[0] + (a[1] as Vector3) * float(cfg.offset) * float(a[2])
		var y: Vector3 = (a[1] as Vector3).normalized()
		var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.FORWARD).normalized()
		var z := x.cross(y).normalized()
		(n as Node3D).global_transform = Transform3D(Basis(x, y, z), o)
		n.scale_k = float(cfg.size) * float(a[2])
		n.speed = 0.0 if gfx_freeze else gfx_speed
		n.cam = cam


## [origin, direction, character scale] for an attach point.
func _gfx_anchor(m: Dictionary, attach: String, aim: String) -> Array:
	var node: Node3D = m.node
	var bb := _gfx_body_box(m)
	var k := maxf(bb.size.y / 1.8, 0.05)
	var facing := node.global_transform.basis.z
	facing.y = 0.0
	facing = facing.normalized() if facing.length() > 0.001 else Vector3.BACK
	var skel := _main_skeleton(m)
	var mp: Dictionary = {}
	if skel:
		if not m.has("pose_map"):
			m["pose_map"] = Poses.map_skeleton(skel)
		mp = m.pose_map
	var bw := func(key: String) -> Vector3:
		if skel and mp.has(key):
			return skel.global_transform * skel.get_bone_global_pose(mp[key]).origin
		return Vector3.INF
	var o := bb.get_center()
	var d := facing
	var side := "r"
	match attach:
		"Weapon (held)", "Right hand", "Left hand":
			side = "l" if attach == "Left hand" else "r"
			var hand: Vector3 = bw.call("hand_" + side)
			var fore: Vector3 = bw.call("lower_arm_" + side)
			if attach == "Weapon (held)":
				var tip := _gfx_weapon_tip(m, facing)
				if not tip.is_empty():
					o = tip[0]
					d = tip[1]
					return [o, _gfx_aim(aim, o, d, facing), k]
				if hand == Vector3.INF:
					hand = bw.call("hand_l")
					fore = bw.call("lower_arm_l")
			if hand != Vector3.INF:
				d = (hand - fore).normalized() if fore != Vector3.INF else facing
				o = hand + d * 0.08 * k
		"Head":
			var h: Vector3 = bw.call("head")
			if h != Vector3.INF:
				o = h
		"Chest":
			var c: Vector3 = bw.call("chest")
			if c == Vector3.INF:
				c = bw.call("spine")
			if c != Vector3.INF:
				o = c + facing * 0.15 * k
		"Feet / ground":
			o = Vector3(bb.get_center().x, bb.position.y, bb.get_center().z)
		"In front of the character":
			o = Vector3(bb.get_center().x, bb.position.y, bb.get_center().z) + facing * 1.2 * k
	return [o, _gfx_aim(aim, o, d, facing), k]


func _gfx_aim(aim: String, o: Vector3, d: Vector3, facing: Vector3) -> Vector3:
	match aim:
		"Where the character faces":
			return facing
		"Toward the camera":
			return (cam.global_position - o).normalized()
		"Straight up":
			return Vector3.UP
	return d.normalized() if d.length() > 0.001 else facing


func _gfx_body_box(m: Dictionary) -> AABB:
	var now := Time.get_ticks_msec()
	if m.has("gfx_box") and now - int(m.get("gfx_box_t", 0)) < 1000:
		return m.gfx_box
	var b := _model_aabb(m)
	m["gfx_box"] = b
	m["gfx_box_t"] = now
	return b


## The far end of the weapon the character holds (its muzzle / blade end) and the direction it points.
func _gfx_weapon_tip(m: Dictionary, facing: Vector3) -> Array:
	for p in models:
		if not p.has("attach") or p.attach.get("to") != m:
			continue
		var key := String(p.attach.get("key", ""))
		if not key.begins_with("hand"):
			continue
		var pn: Node3D = p.node
		if not p.has("gfx_axis"):
			# longest side of the weapon, in its own space (cached: the shape doesn't change)
			var box := AABB()
			var have := false
			var inv := pn.global_transform.affine_inverse()
			for mi in pn.find_children("*", "MeshInstance3D", true, false):
				var g := mi as MeshInstance3D
				if g.mesh == null:
					continue
				var lb: AABB = (inv * g.global_transform) * g.get_aabb()
				box = lb if not have else box.merge(lb)
				have = true
			if not have:
				continue
			var ax := 0
			for i in 3:
				if box.size[i] > box.size[ax]:
					ax = i
			var a := box.get_center()
			var b := box.get_center()
			a[ax] = box.position[ax]
			b[ax] = box.end[ax]
			p["gfx_axis"] = [a, b]
		var ends: Array = p.gfx_axis
		var wa: Vector3 = pn.global_transform * (ends[0] as Vector3)
		var wb: Vector3 = pn.global_transform * (ends[1] as Vector3)
		var skel := _main_skeleton(m)
		var hand := pn.global_position
		var mp: Dictionary = m.get("pose_map", {})
		var hk := "hand_" + key.substr(5)
		if skel and mp.has(hk):
			hand = skel.global_transform * skel.get_bone_global_pose(mp[hk]).origin
		# the muzzle / blade end: farther from the hand, preferring the end pointing ahead
		var sa := (wa - hand).length() + (wa - hand).normalized().dot(facing) * 0.05
		var sb := (wb - hand).length() + (wb - hand).normalized().dot(facing) * 0.05
		var tip := wb if sb >= sa else wa
		var other := wa if sb >= sa else wb
		return [tip, (tip - other).normalized()]
	return []


func _gfx_ui(box: Control, m: Dictionary) -> void:
	var idx := _gfx_index()
	var cats := []
	for e in idx:
		if not cats.has(e.category):
			cats.append(e.category)
	if gfx_pick.cat == "" or not cats.has(gfx_pick.cat):
		gfx_pick.cat = cats[0] if not cats.is_empty() else ""
	var labels := []
	for c in cats:
		var nn := 0
		for e in idx:
			nn += int(e.category == c)
		labels.append("%s (%d)" % [String(c).replace("/", " → "), nn])
	UIKit.option(box, "Category", labels, cats.find(gfx_pick.cat), func(i: int) -> void:
		gfx_pick.cat = cats[i]
		gfx_pick.i = 0
		_rebuild_fine("pose_game_fx"))
	var items := []
	for e in idx:
		if e.category == gfx_pick.cat:
			items.append(e)
	if items.is_empty():
		return
	gfx_pick.i = clampi(int(gfx_pick.i), 0, items.size() - 1)
	var names := []
	for e in items:
		names.append(String(e.name).trim_prefix("FX_").replace("_", " "))
	var r := UIKit.row(box)
	UIKit.button(r, "◀", func() -> void:
		gfx_pick.i = posmod(int(gfx_pick.i) - 1, items.size())
		_rebuild_fine("pose_game_fx"))
	var ob := OptionButton.new()
	ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ob.clip_text = true
	ob.fit_to_longest_item = false
	for nm in names:
		ob.add_item(nm)
	ob.select(gfx_pick.i)
	ob.item_selected.connect(func(i: int) -> void: gfx_pick.i = i)
	r.add_child(ob)
	UIKit.button(r, "▶", func() -> void:
		gfx_pick.i = posmod(int(gfx_pick.i) + 1, items.size())
		_rebuild_fine("pose_game_fx"))
	UIKit.button(box, "Add this effect to %s" % m.name, func() -> void:
		_gfx_add(m, items[int(gfx_pick.i)])
		_build_pose_quick())
	var r2 := UIKit.row(box)
	UIKit.check(r2, "Freeze effects", gfx_freeze, func(b: bool) -> void: gfx_freeze = b)
	UIKit.slider(box, "Effect speed", 0.05, 2.0, 0.05, gfx_speed, func(v: float) -> void: gfx_speed = v)
	for cfg in (m.get("gfx", []) as Array).duplicate():
		UIKit.header(box, String(cfg.name).trim_prefix("FX_").replace("_", " "))
		UIKit.option(box, "On", GFX_ATTACH, maxi(GFX_ATTACH.find(cfg.attach), 0), func(i: int) -> void: cfg.attach = GFX_ATTACH[i])
		UIKit.option(box, "Aim", GFX_AIM, maxi(GFX_AIM.find(cfg.aim), 0), func(i: int) -> void: cfg.aim = GFX_AIM[i])
		UIKit.slider(box, "Fire every (s, 0 = once)", 0.0, 5.0, 0.05, float(cfg.every), func(v: float) -> void:
			cfg.every = v
			_gfx_apply(m, cfg))
		UIKit.slider(box, "Moment (freeze to use)", 0.0, 1.0, 0.005, maxf(float(cfg.moment), 0.0), func(v: float) -> void:
			cfg.moment = v
			gfx_freeze = true
			_gfx_apply(m, cfg))
		UIKit.slider(box, "Size", 0.1, 4.0, 0.05, float(cfg.size), func(v: float) -> void: cfg.size = v)
		UIKit.slider(box, "Brightness", 0.0, 4.0, 0.05, float(cfg.bright), func(v: float) -> void:
			cfg.bright = v
			_gfx_apply(m, cfg))
		UIKit.slider(box, "Move along aim (m/s)", 0.0, 80.0, 0.5, float(cfg.travel), func(v: float) -> void:
			cfg.travel = v
			_gfx_apply(m, cfg))
		UIKit.slider(box, "Offset along aim", -1.0, 2.0, 0.01, float(cfg.offset), func(v: float) -> void: cfg.offset = v)
		UIKit.button(box, "Remove " + String(cfg.name).trim_prefix("FX_").replace("_", " "), func() -> void:
			_gfx_remove(m, cfg)
			_build_pose_quick())


# ---- Space backdrops: a sky shader with stars, nebulae, a galaxy band, a planet and moons ------------

const SPACE_PRESETS := [
	{"name": "Starfield", "stars": 1.0, "neb": 0.05, "neb_a": Color(0.2, 0.25, 0.5), "neb_b": Color(0.4, 0.2, 0.5), "band": 0.35, "band_col": Color(0.7, 0.72, 0.85)},
	{"name": "Nebula", "stars": 0.9, "neb": 1.0, "neb_a": Color(0.55, 0.15, 0.6), "neb_b": Color(0.05, 0.55, 0.65), "band": 0.0},
	{"name": "Red nebula", "stars": 0.8, "neb": 1.0, "neb_a": Color(0.8, 0.2, 0.1), "neb_b": Color(0.9, 0.55, 0.2), "band": 0.0},
	{"name": "Galaxy core", "stars": 1.2, "neb": 0.35, "neb_a": Color(0.6, 0.35, 0.2), "neb_b": Color(0.25, 0.3, 0.6), "band": 1.4, "band_col": Color(1.0, 0.82, 0.6)},
	{"name": "Arrakis from orbit", "stars": 0.9, "neb": 0.05, "neb_a": Color(0.2, 0.2, 0.3), "neb_b": Color(0.3, 0.2, 0.2), "band": 0.2, "band_col": Color(0.7, 0.7, 0.8),
		"planet": [0.0, -0.9, -0.43], "planet_r": 1.0, "planet_a": Color(0.82, 0.6, 0.36), "planet_b": Color(0.55, 0.36, 0.2), "atmo": Color(1.0, 0.75, 0.5), "sun": [0.4, 0.5, -0.75]},
	{"name": "Arrakis night, two moons", "stars": 1.0, "neb": 0.08, "neb_a": Color(0.15, 0.2, 0.4), "neb_b": Color(0.3, 0.2, 0.4), "band": 0.45, "band_col": Color(0.75, 0.75, 0.9),
		"moon1": [0.25, 0.14, -0.96], "moon1_r": 0.05, "moon2": [-0.3, 0.2, -0.93], "moon2_r": 0.03, "sun": [0.6, 0.3, 0.75], "horizon": Color(0.08, 0.06, 0.1)},
	{"name": "Ringed gas giant", "stars": 1.0, "neb": 0.15, "neb_a": Color(0.2, 0.25, 0.45), "neb_b": Color(0.35, 0.25, 0.4), "band": 0.25, "band_col": Color(0.7, 0.72, 0.85),
		"planet": [0.2, 0.16, -0.97], "planet_r": 0.2, "planet_a": Color(0.75, 0.62, 0.45), "planet_b": Color(0.55, 0.38, 0.3), "atmo": Color(0.9, 0.8, 0.6), "sun": [-0.7, 0.3, 0.6], "rings": 1.0},
	{"name": "Blue planet", "stars": 0.9, "neb": 0.05, "neb_a": Color(0.2, 0.2, 0.3), "neb_b": Color(0.2, 0.25, 0.35), "band": 0.2, "band_col": Color(0.7, 0.7, 0.8),
		"planet": [0.0, -0.9, -0.43], "planet_r": 1.0, "planet_a": Color(0.15, 0.35, 0.7), "planet_b": Color(0.85, 0.88, 0.9), "atmo": Color(0.45, 0.7, 1.0), "sun": [-0.4, 0.5, -0.75]},
]
var _space_mats := {}


func _space_sky(i: int) -> ShaderMaterial:
	i = clampi(i, 0, SPACE_PRESETS.size() - 1)
	if _space_mats.has(i):
		return _space_mats[i]
	var p: Dictionary = SPACE_PRESETS[i]
	var sh := Shader.new()
	sh.code = """shader_type sky;
uniform float stars = 1.0;
uniform float neb = 0.5;
uniform vec3 neb_a : source_color;
uniform vec3 neb_b : source_color;
uniform float band = 0.0;
uniform vec3 band_col : source_color = vec3(0.7);
uniform vec3 planet_dir = vec3(0.0, -1.0, 0.0);
uniform float planet_r = 0.0;
uniform vec3 planet_a : source_color;
uniform vec3 planet_b : source_color;
uniform vec3 atmo : source_color = vec3(1.0);
uniform vec3 sun_dir = vec3(1.0, 0.3, 0.0);
uniform float rings = 0.0;
uniform vec3 moon1 = vec3(0.0, 1.0, 0.0);
uniform float moon1_r = 0.0;
uniform vec3 moon2 = vec3(0.0, 1.0, 0.0);
uniform float moon2_r = 0.0;
uniform vec3 horizon : source_color = vec3(0.0);
float hash(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float noise(vec3 x) { vec3 i = floor(x); vec3 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1,0,0)), f.x), mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), f.x), mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), f.x), f.y), f.z); }
float fbm(vec3 p) { float v = 0.0; float a = 0.5; for (int k = 0; k < 6; k++) { v += a * noise(p); p *= 2.03; a *= 0.5; } return v; }
float star_layer(vec3 d, float scale, float thresh) {
	vec3 p = d * scale; vec3 c = floor(p); float h = hash(c);
	vec3 o = vec3(hash(c + 3.1), hash(c + 7.7), hash(c + 1.3)) - 0.5;
	float dist = length(fract(p) - 0.5 - o * 0.6);
	return step(thresh, h) * smoothstep(0.2, 0.0, dist) * (1.5 + 5.0 * (h - thresh) / (1.0 - thresh));
}
vec3 body(vec3 d, vec3 c, float r, vec3 ca, vec3 cb, vec3 glow, float detail, inout float hit) {
	vec3 pd = normalize(c);
	float cosd = dot(d, pd);
	float ang = acos(clamp(cosd, -1.0, 1.0));
	if (ang > r * 1.08) { return vec3(0.0); }
	vec3 t = d - pd * cosd;
	float q = clamp(length(t) / sin(r), 0.0, 1.0);
	if (ang > r) {
		float g = smoothstep(r * 1.08, r, ang);
		return glow * g * g * 0.6 * max(dot(normalize(t), normalize(sun_dir)) * 0.5 + 0.5, 0.15);
	}
	hit = 1.0;
	vec3 n = normalize(t / max(sin(r), 0.0001) - pd * sqrt(1.0 - q * q));
	float lit = clamp(dot(n, normalize(sun_dir)), 0.0, 1.0);
	float pat = fbm(n * detail + vec3(3.0)) * 0.9 + 0.35 * sin(n.y * 30.0 + fbm(n * 4.0) * 6.0) * 0.5 - 0.15;
	vec3 col = mix(ca, cb, clamp(pat, 0.0, 1.0));
	vec3 rim = glow * pow(q, 6.0) * (lit * 0.8 + 0.1);
	return col * (lit * 0.95 + 0.04) + rim * 0.45;
}
void sky() {
	vec3 d = normalize(EYEDIR);
	vec3 col = horizon * (1.0 - smoothstep(-0.05, 0.35, d.y));
	// galaxy band across the sky
	vec3 bn = normalize(vec3(0.3, 0.8, 0.5));
	float bd = dot(d, bn);
	float bandv = exp(-bd * bd * 18.0) * band;
	float dust = fbm(d * 6.0);
	col += band_col * bandv * (0.25 + 0.6 * dust) * (1.0 - 0.6 * smoothstep(0.55, 0.75, fbm(d * 11.0 + 5.0)));
	// nebula clouds
	float n1 = fbm(d * 2.2 + vec3(1.7, 0.2, 4.1));
	float n2 = fbm(d * 3.7 + vec3(8.0, 2.0, 1.0));
	float nm = smoothstep(0.45, 0.85, n1) * neb;
	col += mix(neb_a, neb_b, smoothstep(0.3, 0.75, n2)) * nm * 0.9;
	col += neb_b * smoothstep(0.7, 0.95, n2) * nm * 0.4;
	// stars: three sizes, more along the band
	float s = star_layer(d, 220.0, 1.0 - 0.012 * stars * (1.0 + bandv * 2.0)) + star_layer(d, 90.0, 1.0 - 0.004 * stars) * 1.6 + star_layer(d, 450.0, 1.0 - 0.02 * stars) * 0.6;
	vec3 sc = mix(vec3(0.75, 0.85, 1.0), vec3(1.0, 0.85, 0.7), hash(floor(d * 220.0)));
	col += sc * s * stars;
	// planet, rings and moons hide what is behind them
	float hit = 0.0;
	if (planet_r > 0.0) {
		vec3 pc = body(d, planet_dir, planet_r, planet_a, planet_b, atmo, 5.0, hit);
		if (hit > 0.5) { col = pc; } else { col += pc; }
		if (rings > 0.0) {
			// rings: an ellipse around the planet (tilted ring plane seen from afar)
			vec3 pd = normalize(planet_dir);
			vec3 e1 = normalize(cross(pd, vec3(0.0, 1.0, 0.0)));
			vec3 e2 = normalize(cross(e1, pd));
			vec3 rel = d - pd * dot(d, pd);
			float x = dot(rel, e1) * cos(0.35) + dot(rel, e2) * sin(0.35);
			float y = -dot(rel, e1) * sin(0.35) + dot(rel, e2) * cos(0.35);
			float rr = length(vec2(x, y / 0.22)) / sin(planet_r);
			float ring = smoothstep(1.3, 1.36, rr) * (1.0 - smoothstep(2.15, 2.25, rr)) * (0.55 + 0.45 * sin(rr * 55.0)) * (1.0 - 0.6 * smoothstep(1.75, 1.8, rr) * (1.0 - smoothstep(1.85, 1.9, rr)));
			bool behind = hit > 0.5 && y > 0.0;
			if (!behind) { col = mix(col, planet_a * 0.85, clamp(ring, 0.0, 1.0) * 0.85); }
		}
	}
	if (moon1_r > 0.0) {
		float h1 = 0.0;
		vec3 m1 = body(d, moon1, moon1_r, vec3(0.75, 0.73, 0.7), vec3(0.45, 0.43, 0.42), vec3(0.4), 9.0, h1);
		if (h1 > 0.5) { col = m1; } else { col += m1 * 0.5; }
	}
	if (moon2_r > 0.0) {
		float h2 = 0.0;
		vec3 m2 = body(d, moon2, moon2_r, vec3(0.7, 0.62, 0.55), vec3(0.4, 0.36, 0.33), vec3(0.4), 9.0, h2);
		if (h2 > 0.5) { col = m2; } else { col += m2 * 0.5; }
	}
	COLOR = col;
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("stars", float(p.get("stars", 1.0)))
	m.set_shader_parameter("neb", float(p.get("neb", 0.0)))
	m.set_shader_parameter("neb_a", p.get("neb_a", Color.BLACK))
	m.set_shader_parameter("neb_b", p.get("neb_b", Color.BLACK))
	m.set_shader_parameter("band", float(p.get("band", 0.0)))
	m.set_shader_parameter("band_col", p.get("band_col", Color(0.7, 0.7, 0.8)))
	m.set_shader_parameter("horizon", p.get("horizon", Color.BLACK))
	for key in ["planet", "moon1", "moon2", "sun"]:
		if p.has(key):
			var v: Array = p[key]
			m.set_shader_parameter(key + "_dir" if key in ["planet", "sun"] else key, Vector3(v[0], v[1], v[2]).normalized())
	m.set_shader_parameter("planet_r", float(p.get("planet_r", 0.0)))
	m.set_shader_parameter("planet_a", p.get("planet_a", Color.WHITE))
	m.set_shader_parameter("planet_b", p.get("planet_b", Color.WHITE))
	m.set_shader_parameter("atmo", p.get("atmo", Color.WHITE))
	m.set_shader_parameter("rings", float(p.get("rings", 0.0)))
	m.set_shader_parameter("moon1_r", float(p.get("moon1_r", 0.0)))
	m.set_shader_parameter("moon2_r", float(p.get("moon2_r", 0.0)))
	_space_mats[i] = m
	return m


# =========================================================================
# Images in the scene: a picture on a plane (ground, wall, backdrop card) that can be moved, tilted,
# scaled, stretched and warped corner by corner (perspective-correct), e.g. a chess board as the land.
# =========================================================================

var image_plane_shaders := {}


func _image_planes_ui(box: Control) -> void:
	UIKit.header(box, "Pictures in the scene")
	UIKit.note(box, "A picture placed in 3D: lay it down as ground (a chess board as the land) or stand it up as a wall or backdrop card. It shows in captures; move, tilt, scale and warp it under \"Move, tilt & scale\".")
	var r := UIKit.row(box)
	UIKit.button(r, "Add picture as ground…", func() -> void:
		_open_dialog(FileDialog.FILE_MODE_OPEN_FILE, ["*.png, *.jpg, *.jpeg, *.webp, *.bmp ; Images"], func(p: String) -> void:
			_add_image_plane(p, true)
			fine_open["w_scene"] = true
			_build_quick_tab()))
	UIKit.button(r, "Add picture standing up…", func() -> void:
		_open_dialog(FileDialog.FILE_MODE_OPEN_FILE, ["*.png, *.jpg, *.jpeg, *.webp, *.bmp ; Images"], func(p: String) -> void:
			_add_image_plane(p, false)
			fine_open["w_scene"] = true
			_build_quick_tab()))
	var have := 0
	for m in models:
		if m.has("image_plane"):
			have += 1
	if have > 0:
		UIKit.note(box, "%d picture(s) in the scene — pick one under \"Move, tilt & scale scenery, maps & images\"." % have)


func _image_plane_defaults(path: String) -> Dictionary:
	return {"path": path, "width": 2.0, "aspect": 1.0, "opacity": 1.0, "lit": true, "shadows": false,
		"tiles": [1.0, 1.0], "mirror": false, "key_v": 0.0, "key_h": 0.0,
		"warp": [[0.0, 0.0], [0.0, 0.0], [0.0, 0.0], [0.0, 0.0]], "tint": [1.0, 1.0, 1.0]}


func _add_image_plane(path: String, flat: bool, place := true) -> int:
	var img := Image.load_from_file(path)
	if img == null or img.is_empty():
		_status("Couldn't open the picture " + path.get_file())
		return -1
	var root := Node3D.new()
	root.name = ("Picture_" + path.get_file().get_basename()).validate_node_name()
	var mi := MeshInstance3D.new()
	mi.name = "Picture"
	root.add_child(mi)
	var i := _add_model_node(root, "builtin:image:" + path, path.get_file().get_basename())
	if i < 0:
		return -1
	var m: Dictionary = models[i]
	m["scenery"] = true
	var st := _image_plane_defaults(path)
	st["aspect"] = float(img.get_width()) / maxf(float(img.get_height()), 1.0)
	m["image_plane"] = st
	_image_plane_rebuild(m)
	if place:
		var n: Node3D = m.node
		n.position = Vector3(cam.target.x, 0.0, cam.target.z)
		if flat:
			n.rotation_degrees = Vector3(-90, 0, 0)
			n.position.y = 0.01
		else:
			n.position.y = float(st.width) / float(st.aspect) * 0.5
	_select_model(i)
	_bump_live()
	_status("Added %s to the scene. Move, tilt, scale and warp it in World → Move, tilt & scale." % path.get_file())
	return i


func _image_plane_json(m: Dictionary) -> Dictionary:
	return (m.get("image_plane", {}) as Dictionary).duplicate(true)


## Corner positions (bottom-left, bottom-right, top-right, top-left) in the picture's own plane.
func _image_plane_corners(st: Dictionary) -> Array:
	var w := float(st.width)
	var h := w / maxf(float(st.aspect), 0.0001)
	var c := [Vector2(-w * 0.5, -h * 0.5), Vector2(w * 0.5, -h * 0.5), Vector2(w * 0.5, h * 0.5), Vector2(-w * 0.5, h * 0.5)]
	var kv := float(st.get("key_v", 0.0))
	if kv > 0.0:      # far (top) edge narrower: the classic look of a floor going away from the camera
		c[2].x *= 1.0 - kv
		c[3].x *= 1.0 - kv
	elif kv < 0.0:
		c[0].x *= 1.0 + kv
		c[1].x *= 1.0 + kv
	var kh := float(st.get("key_h", 0.0))
	if kh > 0.0:      # right edge shorter
		c[1].y *= 1.0 - kh
		c[2].y *= 1.0 - kh
	elif kh < 0.0:
		c[0].y *= 1.0 + kh
		c[3].y *= 1.0 + kh
	var wp: Array = st.get("warp", [])
	for k in 4:
		if k < wp.size():
			c[k] += Vector2(float(wp[k][0]) * w, float(wp[k][1]) * h)
	return c


func _image_plane_shader(lit: bool, transparent: bool) -> Shader:
	var key := Vector2i(int(lit), int(transparent))
	if image_plane_shaders.has(key):
		return image_plane_shaders[key]
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_disabled%s;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float opacity = 1.0;
uniform vec3 tint = vec3(1.0);
uniform vec2 tiles = vec2(1.0);
uniform bool mirror = false;
void fragment() {
	vec2 uv = UV / max(UV2.x, 0.00001);   // projective UVs: the picture stays straight when the corners are warped
	if (mirror) { uv.x = 1.0 - uv.x; }
	vec4 c = texture(tex, uv * tiles);
	ALBEDO = c.rgb * tint;
	ROUGHNESS = 0.85;
	SPECULAR = 0.2;
	%s
}
""" % [", unshaded" if not lit else "", "ALPHA = c.a * opacity;" if transparent else ""]
	image_plane_shaders[key] = sh
	return sh


func _image_plane_rebuild(m: Dictionary) -> void:
	var st: Dictionary = m.get("image_plane", {})
	if st.is_empty() or not (m.get("node") is Node3D):
		return
	var mi := (m.node as Node).find_child("Picture", true, false) as MeshInstance3D
	if mi == null:
		return
	var c := _image_plane_corners(st)
	# q per corner from where the diagonals cross, so the texture is perspective-correct on any quad
	var q := [1.0, 1.0, 1.0, 1.0]
	var d1: Vector2 = c[2] - c[0]
	var d2: Vector2 = c[3] - c[1]
	var den := d1.x * d2.y - d1.y * d2.x
	if absf(den) > 1e-9:
		var t: float = ((c[1].x - c[0].x) * d2.y - (c[1].y - c[0].y) * d2.x) / den
		var u: float = ((c[1].x - c[0].x) * d1.y - (c[1].y - c[0].y) * d1.x) / den
		if t > 0.0 and t < 1.0 and u > 0.0 and u < 1.0:
			var x: Vector2 = c[0] + d1 * t
			var dd := [(c[0] - x).length(), (c[1] - x).length(), (c[2] - x).length(), (c[3] - x).length()]
			for k in 4:
				var o: float = dd[(k + 2) % 4]
				q[k] = (dd[k] + o) / maxf(o, 1e-6)
	var uvs := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
	var verts := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var nrm := PackedVector3Array()
	for k in 4:
		verts.append(Vector3(c[k].x, c[k].y, 0.0))
		uv.append(uvs[k] * float(q[k]))
		uv2.append(Vector2(float(q[k]), 0.0))
		nrm.append(Vector3(0, 0, 1))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 2, 1, 0, 3, 2])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mi.mesh = mesh
	var tx = m.get("image_plane_tex")
	if not (tx is Texture2D) or String(m.get("image_plane_tex_path", "")) != String(st.path):
		var img := Image.load_from_file(String(st.path))
		tx = null
		if img and not img.is_empty():
			m["image_plane_alpha"] = img.detect_alpha() != Image.ALPHA_NONE
			img.generate_mipmaps()
			tx = ImageTexture.create_from_image(img)
		m["image_plane_tex"] = tx
		m["image_plane_tex_path"] = String(st.path)
	var transparent: bool = float(st.opacity) < 0.999 or bool(m.get("image_plane_alpha", false))
	var mat := ShaderMaterial.new()
	mat.shader = _image_plane_shader(bool(st.lit), transparent)
	if tx is Texture2D:
		mat.set_shader_parameter("tex", tx)
	mat.set_shader_parameter("opacity", float(st.opacity))
	var ti: Array = st.get("tint", [1, 1, 1])
	mat.set_shader_parameter("tint", Vector3(float(ti[0]), float(ti[1]), float(ti[2])))
	var tl: Array = st.get("tiles", [1, 1])
	mat.set_shader_parameter("tiles", Vector2(float(tl[0]), float(tl[1])))
	mat.set_shader_parameter("mirror", bool(st.get("mirror", false)))
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if bool(st.get("shadows", false)) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bump_live()


func _image_plane_ui(box: Control, m: Dictionary) -> void:
	var st: Dictionary = m.image_plane
	var n: Node3D = m.node
	var upd := func() -> void: _image_plane_rebuild(m)
	UIKit.header(box, "Picture: " + String(st.path).get_file())
	var r := UIKit.row(box)
	UIKit.button(r, "Lay flat (ground)", func() -> void:
		n.rotation_degrees = Vector3(-90, n.rotation_degrees.y, 0)
		n.position.y = 0.01
		_bump_live()
		_rebuild_fine("w_scene"))
	UIKit.button(r, "Stand up", func() -> void:
		n.rotation_degrees = Vector3(0, n.rotation_degrees.y, 0)
		n.position.y = float(st.width) / float(st.aspect) * 0.5 * n.scale.y
		_bump_live()
		_rebuild_fine("w_scene"))
	UIKit.button(r, "Replace picture…", func() -> void:
		_open_dialog(FileDialog.FILE_MODE_OPEN_FILE, ["*.png, *.jpg, *.jpeg, *.webp, *.bmp ; Images"], func(p: String) -> void:
			var img := Image.load_from_file(p)
			if img and not img.is_empty():
				st.path = p
				st.aspect = float(img.get_width()) / maxf(float(img.get_height()), 1.0)
				m.path = "builtin:image:" + p
				upd.call()
				_rebuild_fine("w_scene")))
	UIKit.slider(box, "Width (m)", 0.1, 100.0, 0.01, float(st.width), func(v: float) -> void:
		st.width = maxf(v, 0.001)
		upd.call())
	UIKit.header(box, "Perspective warp")
	UIKit.note(box, "Narrow the far edge to fake a floor going away from the camera, or drag single corners to line the picture up with your shot. The picture stays straight inside (no bent seam).")
	UIKit.slider(box, "Narrow far edge (top)", -0.95, 0.95, 0.005, float(st.key_v), func(v: float) -> void:
		st.key_v = v
		upd.call())
	UIKit.slider(box, "Narrow right side", -0.95, 0.95, 0.005, float(st.key_h), func(v: float) -> void:
		st.key_h = v
		upd.call())
	var cb := _fine_section(box, "w_img_corners", "Move each corner")
	var labels := ["Bottom-left", "Bottom-right", "Top-right", "Top-left"]
	for k in 4:
		var ci: int = k
		UIKit.slider(cb, labels[ci] + " ←→", -1.0, 1.0, 0.005, float(st.warp[ci][0]), func(v: float) -> void:
			st.warp[ci][0] = v
			upd.call())
		UIKit.slider(cb, labels[ci] + " ↑↓", -1.0, 1.0, 0.005, float(st.warp[ci][1]), func(v: float) -> void:
			st.warp[ci][1] = v
			upd.call())
	UIKit.button(box, "Reset warp", func() -> void:
		st.key_v = 0.0
		st.key_h = 0.0
		st.warp = [[0.0, 0.0], [0.0, 0.0], [0.0, 0.0], [0.0, 0.0]]
		upd.call()
		_rebuild_fine("w_scene"))
	UIKit.header(box, "Look")
	UIKit.slider(box, "Repeat across", 1.0, 32.0, 1.0, float(st.tiles[0]), func(v: float) -> void:
		st.tiles[0] = v
		upd.call())
	UIKit.slider(box, "Repeat down", 1.0, 32.0, 1.0, float(st.tiles[1]), func(v: float) -> void:
		st.tiles[1] = v
		upd.call())
	UIKit.slider(box, "Opacity", 0.05, 1.0, 0.01, float(st.opacity), func(v: float) -> void:
		st.opacity = v
		upd.call())
	UIKit.slider(box, "Brightness", 0.0, 3.0, 0.01, float(st.tint[0]), func(v: float) -> void:
		st.tint = [v, v, v]
		upd.call())
	r = UIKit.row(box)
	UIKit.check(r, "Lit by scene lights", bool(st.lit), func(b: bool) -> void:
		st.lit = b
		upd.call())
	UIKit.check(r, "Casts shadows", bool(st.shadows), func(b: bool) -> void:
		st.shadows = b
		upd.call())
	UIKit.check(r, "Mirror", bool(st.mirror), func(b: bool) -> void:
		st.mirror = b
		upd.call())


## Writes <data dir>/Studio Settings/diagnose.txt: what the studio thinks of the selected model (nodes,
## skins, skeleton, materials) and whether the GPU actually draws it (screen with / without it).
func _diagnose_model(m: Dictionary) -> void:
	var out := PackedStringArray()
	out.append("Godot %s | %s | %s" % [Engine.get_version_info().string, RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_method()])
	out.append("model %s | path %s" % [m.name, m.path])
	var root: Node3D = m.node
	out.append("node pos %s rot %s scale %s visible %s in_tree_visible %s" % [root.global_position, root.global_rotation_degrees, root.scale, root.visible, root.is_visible_in_tree()])
	out.append("aabb %s" % _model_aabb(m))
	out.append("camera pos %s near %s far %s cull %d" % [cam.global_position, cam.near, cam.far, cam.cull_mask])
	var n_vis := 0
	var n_all := 0
	for sk in root.find_children("*", "Skeleton3D", true, false):
		var skel: Skeleton3D = sk
		var bad := 0
		var far := 0.0
		for b in skel.get_bone_count():
			var g := skel.get_bone_global_pose(b)
			if not g.origin.is_finite() or not g.basis.x.is_finite():
				bad += 1
			else:
				far = maxf(far, g.origin.length())
		out.append("skeleton %s bones %d nonfinite %d furthest %.3f xf %s modifiers %d" % [root.get_path_to(skel), skel.get_bone_count(), bad, far, skel.global_transform, skel.get_child_count()])
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var g: MeshInstance3D = mi
		n_all += 1
		if g.is_visible_in_tree():
			n_vis += 1
		var info := "mesh %s vis %s layers %d tr %.2f" % [g.name, g.is_visible_in_tree(), g.layers, g.transparency]
		if g.mesh:
			info += " surfaces %d fmt %d verts %d" % [g.mesh.get_surface_count(), g.mesh.surface_get_format(0) if g.mesh.get_surface_count() > 0 and g.mesh is ArrayMesh else -1,
				(g.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() if g.mesh.get_surface_count() > 0 else 0]
		if g.skin:
			var sk := g.get_node_or_null(g.skeleton) as Skeleton3D
			var worst := 0.0
			var missing := 0
			for bi in g.skin.get_bind_count():
				var bn := g.skin.get_bind_name(bi)
				var idx := (sk.find_bone(bn) if bn != "" else g.skin.get_bind_bone(bi)) if sk else -1
				if idx < 0:
					missing += 1
					continue
				var xf := sk.get_bone_global_pose(idx) * g.skin.get_bind_pose(bi)
				worst = maxf(worst, xf.origin.length() if xf.origin.is_finite() else 1e30)
			info += " skin binds %d missing %d skeleton_ok %s max_skin_offset %.4f" % [g.skin.get_bind_count(), missing, sk != null, worst]
		var mat = g.material_override if g.material_override else g.get_active_material(0)
		if mat is BaseMaterial3D:
			info += " mat tr %d alpha %.2f cull %d shading %d" % [mat.transparency, mat.albedo_color.a, mat.cull_mode, mat.shading_mode]
		elif mat:
			info += " mat " + mat.get_class()
		info += " aabb " + str(g.global_transform * g.get_aabb())
		out.append(info)
	out.append("meshes %d visible %d" % [n_all, n_vis])
	# does the GPU draw it? frame it, grab the view with and without the model
	_focus_on_model(m)
	for k in 4:
		await RenderingServer.frame_post_draw
	var with_img := get_viewport().get_texture().get_image()
	var was := root.visible
	root.visible = false
	for k in 4:
		await RenderingServer.frame_post_draw
	var without_img := get_viewport().get_texture().get_image()
	root.visible = was
	var diff := 0
	var total := 0
	for y in range(0, with_img.get_height(), 6):
		for x in range(0, with_img.get_width(), 6):
			total += 1
			var a := with_img.get_pixel(x, y)
			var b := without_img.get_pixel(x, y)
			if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > 0.1:
				diff += 1
	out.append("screen pixels changed by the model: %d of %d sampled" % [diff, total])
	var dir := _studio_data_dir().path_join("Studio Settings")
	DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(dir.path_join("diagnose.txt"), FileAccess.WRITE)
	if f:
		f.store_string("\n".join(out))
		f.close()
	_status("Diagnosis written to %s (%d of %d sampled pixels show the model)." % [dir.path_join("diagnose.txt"), diff, total])


# ---- Body shape: thin <-> heavy, frail <-> muscular, short <-> tall ----------------------------
# Works on any built character: every skinned piece's bind poses get a per-bone "girth" scale
# (across the bone, never along it), so the flesh around each bone gets wider or narrower while the
# joints stay where they are. Clothes and armour use the same bone names, so they reshape with the
# body and keep fitting. Height scales the whole character.

const SHAPE_PRESETS := [["Skinny", -0.85, -0.35], ["Lean", -0.45, 0.15], ["Average", 0.0, 0.0],
	["Athletic", -0.15, 0.55], ["Beefy", 0.3, 1.0], ["Heavy", 0.75, 0.25], ["Fat", 1.0, -0.15]]
## [weight (fat) influence, muscle influence] per body region
const SHAPE_W := {"hips": [0.30, 0.10], "neck": [0.15, 0.20], "upper_arm": [0.26, 0.42], "lower_arm": [0.12, 0.26],
	"upper_leg": [0.28, 0.24], "lower_leg": [0.12, 0.18]}
const SHAPE_NEXT := {"upper_arm": "lower_arm", "lower_arm": "hand", "upper_leg": "lower_leg", "lower_leg": "foot"}


## {bone name: Vector3 scale in the bone's own axes} for a shape {fat, muscle} on this skeleton.
func _shape_scales(skel: Skeleton3D, shape: Dictionary) -> Dictionary:
	var fat := float(shape.get("fat", 0.0))
	var mus := float(shape.get("muscle", 0.0))
	var out := {}
	var any_part := false
	for k in shape:
		if (String(k).begins_with("p_") or String(k).begins_with("g_")) and absf(float(shape[k])) > 0.001:
			any_part = true
	if absf(fat) < 0.001 and absf(mus) < 0.001 and not any_part:
		return out
	var bmap := Poses.map_skeleton(skel)
	var gpos := func(b: int) -> Vector3: return skel.get_bone_global_rest(b).origin
	var torso_dir := Vector3.UP
	if bmap.has("neck") and bmap.has("hips"):
		var d: Vector3 = gpos.call(bmap["neck"]) - gpos.call(bmap["hips"])
		if d.length() > 0.0001:
			torso_dir = d.normalized()
	var region := {}   # bone -> [fat w, muscle w, length direction in skeleton space]
	var stop := {}
	for k in bmap:
		var ks := String(k)
		var side := ""
		var base := ks
		if ks.ends_with("_l") or ks.ends_with("_r"):
			side = ks.substr(ks.length() - 2)
			base = ks.substr(0, ks.length() - 2)
		if base in ["hand", "foot", "head"]:
			stop[bmap[k]] = true
		elif SHAPE_W.has(base):
			var dir := torso_dir
			var nxt: String = SHAPE_NEXT.get(base, "")
			if nxt != "" and bmap.has(nxt + side):
				var d2: Vector3 = gpos.call(bmap[nxt + side]) - gpos.call(bmap[k])
				if d2.length() > 0.0001:
					dir = d2.normalized()
			region[bmap[k]] = [SHAPE_W[base][0], SHAPE_W[base][1], dir, base]
	if bmap.has("neck") and bmap.has("hips"):
		var chain := []
		var b := skel.get_bone_parent(bmap["neck"])
		while b >= 0 and b != bmap["hips"] and chain.size() < 12:
			chain.push_front(b)
			b = skel.get_bone_parent(b)
		for i in chain.size():
			var t := float(i + 1) / float(chain.size() + 1)
			region[chain[i]] = [0.32 * (1.0 - 0.45 * t), 0.06 + 0.26 * t, torso_dir, "chest" if t > 0.5 else "waist"]
	for b in skel.get_bone_count():
		# a bone takes the region of its nearest shaped ancestor (twist / muscle helpers included)
		var a := b
		var r = null
		while a >= 0:
			if stop.has(a):
				break
			if region.has(a):
				r = region[a]
				break
			a = skel.get_bone_parent(a)
		var grp := _muscle_group_scale(skel.get_bone_name(b), shape, mus)
		if r == null:
			if absf(grp - 1.0) > 0.001:
				out[skel.get_bone_name(b)] = Vector3.ONE * grp
			continue
		# per-part sizes (Body shape → Body parts) multiply on top of weight and muscle
		var part_k := 1.0 + 0.45 * float(shape.get("p_" + String(r[3]), 0.0))
		var g := clampf((1.0 + fat * float(r[0]) + mus * float(r[1])) * part_k, 0.5, 2.6)
		var local: Vector3 = skel.get_bone_global_rest(b).basis.inverse() * (r[2] as Vector3)
		var ax := local.abs().max_axis_index()
		var sc := Vector3(g, g, g)
		sc[ax] = 1.0
		out[skel.get_bone_name(b)] = sc * grp
	return out


## Reshape a character (and everything it wears) to m.shape.
func _apply_shape(m: Dictionary) -> void:
	var shape: Dictionary = m.get("shape", {})
	var skel := _main_skeleton(m) if m.has("skeletons") else null
	var scales := {} if skel == null else _shape_scales(skel, shape)
	for mi in (m.node as Node).find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D
		if g.skin == null:
			continue
		var orig = g.get_meta("shape_binds", null)
		if orig == null:
			if scales.is_empty():
				continue
			g.skin = g.skin.duplicate()
			orig = []
			for i in g.skin.get_bind_count():
				orig.append(g.skin.get_bind_pose(i))
			g.set_meta("shape_binds", orig)
		var sk := g.get_node_or_null(g.skeleton) as Skeleton3D
		for i in mini(g.skin.get_bind_count(), (orig as Array).size()):
			var nm := String(g.skin.get_bind_name(i))
			if nm == "" and sk:
				var bi := g.skin.get_bind_bone(i)
				if bi >= 0 and bi < sk.get_bone_count():
					nm = sk.get_bone_name(bi)
			var bp: Transform3D = orig[i]
			if scales.has(nm):
				g.skin.set_bind_pose(i, Transform3D(Basis.from_scale(scales[nm]), Vector3.ZERO) * bp)
			else:
				g.skin.set_bind_pose(i, bp)
	_apply_head_size(m, float(shape.get("p_head", 0.0)))
	var h := 1.0 + 0.12 * float(shape.get("height", 0.0))
	var old := float(m.get("shape_h", 1.0))
	if absf(h - old) > 0.0001:
		var n: Node3D = m.node
		n.scale = n.scale / old * h
		m["shape_h"] = h
	_bump_live()


func _shape_ui(parent: Control, m: Dictionary) -> void:
	if not fine_open.has("cc_Shape"):
		fine_open["cc_Shape"] = true
	var sec := _fine_section(parent, "cc_Shape", "Body shape")
	if not m.has("shape"):
		m["shape"] = {}
	var sh: Dictionary = m.shape
	UIKit.note(sec, "Pick a build, then fine-tune. Clothes and armour reshape with the body.")
	var r := UIKit.row(sec)
	var n := 0
	for p in SHAPE_PRESETS:
		if n == 4:
			r = UIKit.row(sec)
		n += 1
		var pr: Array = p
		UIKit.button(r, String(pr[0]), func() -> void:
			sh["fat"] = pr[1]
			sh["muscle"] = pr[2]
			_apply_shape(m)
			_build_quick_tab.call_deferred())
	UIKit.slider(sec, "Weight (thin ↔ heavy)", -1.0, 1.0, 0.05, float(sh.get("fat", 0.0)), func(v: float) -> void:
		sh["fat"] = v
		_apply_shape(m))
	UIKit.slider(sec, "Muscle (frail ↔ huge)", -1.0, 2.0, 0.05, float(sh.get("muscle", 0.0)), func(v: float) -> void:
		sh["muscle"] = v
		_apply_shape(m))
	UIKit.slider(sec, "Height (short ↔ tall)", -1.0, 1.0, 0.05, float(sh.get("height", 0.0)), func(v: float) -> void:
		sh["height"] = v
		_apply_shape(m))
	UIKit.note(sec, "Body parts (like the game's Upper / Lower Body sliders):")
	for row in [["Chest / upper body", "p_chest"], ["Neck & traps", "p_neck"], ["Upper arms & shoulders", "p_upper_arm"],
			["Forearms", "p_lower_arm"], ["Waist", "p_waist"], ["Rear / hips", "p_hips"], ["Thighs", "p_upper_leg"],
			["Calves", "p_lower_leg"], ["Head size", "p_head"]]:
		var key: String = row[1]
		UIKit.slider(sec, String(row[0]), -1.0, 2.0, 0.05, float(sh.get(key, 0.0)), func(v: float) -> void:
			sh[key] = v
			_apply_shape(m))
	UIKit.note(sec, "Muscle groups (the game's own muscle bones - pecs, abs, delts…):")
	for grp in MUSCLE_GROUPS:
		var gkey: String = grp[1]
		UIKit.slider(sec, String(grp[0]), -1.0, 3.0, 0.05, float(sh.get(gkey, 0.0)), func(v: float) -> void:
			sh[gkey] = v
			_apply_shape(m))
	var rr := UIKit.row(sec)
	UIKit.button(rr, "Reset body parts", func() -> void:
		for k in sh.keys():
			if String(k).begins_with("p_") or String(k).begins_with("g_"):
				sh.erase(k)
		_apply_shape(m)
		_build_quick_tab.call_deferred())



# ---- Dragon's Dogma 2 looks: skin, hair (also beards / brows / lashes) and eye colours -------------
# The game colours skin, hair and eyes in its shaders, so most of its character materials come out
# a flat grey; the chosen colour is put on them (textured ones, like Beastren faces, are tinted).
const DD2_DEFAULT_LOOK := {"skin": Color(0.86, 0.68, 0.57), "hair": Color(0.17, 0.11, 0.07), "eye": Color(0.36, 0.24, 0.14)}
const DD2B_DEFAULT_LOOK := {"skin": Color(0.78, 0.6, 0.4), "hair": Color(0.45, 0.32, 0.18), "eye": Color(0.62, 0.48, 0.16)}


static func _dd2_mat_kind(mn: String) -> String:
	var l := mn.to_lower()
	if l.contains("eye") and not l.contains("lash") and not l.contains("brow"):
		return "eye"
	if l.contains("hair") or l.contains("beard") or l.contains("brow") or l.contains("lash") or l.contains("mustache"):
		return "hair"
	if l.begins_with("body") or l.begins_with("hand") or l.begins_with("head") or l.begins_with("nail") or l.contains("skin"):
		return "skin"
	return ""


func _dd2_apply_look(m: Dictionary) -> void:
	var look: Dictionary = m.get("dune_look", {})
	var beast := String(m.get("kit", "")).begins_with("DD2B")
	var defaults: Dictionary = DD2B_DEFAULT_LOOK if beast else DD2_DEFAULT_LOOK
	for mi in (m.node as Node).find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D
		if g.mesh == null or g.is_queued_for_deletion():
			continue
		var slot := String(g.get_meta("bg3_slot", ""))
		if not (slot in ["", "Head", "Hair", "Beard", "Eyebrows", "Body"]):
			continue   # armour keeps its own colours
		for si in g.mesh.get_surface_count():
			var base_mat := g.mesh.surface_get_material(si)
			var sm := g.get_surface_override_material(si)
			if not (base_mat is BaseMaterial3D):
				continue
			var kind := _dd2_mat_kind(String(base_mat.resource_name))
			if kind == "":
				continue
			if sm == null or not sm.has_meta("dune_orig"):
				sm = (base_mat as BaseMaterial3D).duplicate()
				sm.resource_name = base_mat.resource_name
				sm.set_meta("dune_orig", (base_mat as BaseMaterial3D).albedo_color)
				g.set_surface_override_material(si, sm)
			# hair textures only hold the strand cut-out (white), so hair always takes a colour
			var textured := (sm as BaseMaterial3D).albedo_texture != null and kind != "hair"
			var c = look.get(kind)
			if c is Color:
				(sm as BaseMaterial3D).albedo_color = c
			elif textured:
				(sm as BaseMaterial3D).albedo_color = sm.get_meta("dune_orig")
			else:
				(sm as BaseMaterial3D).albedo_color = defaults[kind]
	_dd2_apply_muscle(m)
	_dd2_apply_fur(m)
	_bump_live()



# ---- Beastren fur: shell fur on the skin (body, hands, face) with a longer mane ------------------
# Dragon's Dogma 2 draws Beastren fur as shells over the skin, shaped by a "groom" length map
# (character/_kit/fur/groom/groom_00N_<part>_<sex>). Here each skin surface gets a chain of
# FUR_LAYERS shell passes (next_pass); the length map makes the mane around the face / neck long.
const FUR_SHADER := preload("res://shaders/shell_fur.gdshader")
const ACO_MANE_SHADER := preload("res://shaders/aco_mane.gdshader")
const GAME_FIRE_SHADER := preload("res://shaders/game_fire.gdshader")
const FUR_LAYERS := 14
var fur_tex_cache := {}


func _dd2_fur_tex(game: String, groom: int, part: String, sex: String) -> Texture2D:
	var key := "%s|%d|%s|%s" % [game, groom, part, sex]
	if fur_tex_cache.has(key):
		return fur_tex_cache[key]
	var tex: Texture2D = null
	for ext in ["png", "dds"]:
		var p := _game_dir(game).path_join("character/_kit/fur/groom/groom_%03d/groom_%03d_%s_%s.%s" % [groom, groom, part, sex, ext])
		if not FileAccess.file_exists(p):
			continue
		var img := _load_image_any(p)
		if img:
			if img.is_compressed():
				img.decompress()
			img.generate_mipmaps()
			tex = ImageTexture.create_from_image(img)
			break
	fur_tex_cache[key] = tex
	return tex


func _dd2_apply_fur(m: Dictionary) -> void:
	if not _is_dd2_game(String(m.get("game", ""))):
		return
	var beast := String(m.get("kit", "")).begins_with("DD2B")
	var fur: Dictionary = m.get("fur", {})
	var on := beast and bool(fur.get("on", true))
	var flen := 0.003 + 0.02 * float(fur.get("len", 0.5))
	var mane := 0.12 * float(fur.get("mane", 0.5))
	var groom := int(fur.get("groom", 0))
	var sex := "f" if String(m.get("kit", "")).ends_with("_F") else "m"
	for mi in (m.node as Node).find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D
		if g.mesh == null or g.is_queued_for_deletion():
			continue
		var slot := String(g.get_meta("bg3_slot", ""))
		if not (slot in ["", "Head", "Body"]):
			continue
		for si in g.mesh.get_surface_count():
			var sm := g.get_surface_override_material(si) as BaseMaterial3D
			if sm == null:
				continue
			var mn := String(sm.resource_name).to_lower()
			var part := "head" if mn.begins_with("head") else ("hand" if mn.begins_with("hand") else ("body" if mn.begins_with("body") else ""))
			if part == "":
				continue
			if not on:
				sm.next_pass = null
				continue
			var lt := _dd2_fur_tex(String(m.game), groom, part, sex)
			var first: ShaderMaterial = null
			var prev: ShaderMaterial = null
			for i in FUR_LAYERS:
				var fm := ShaderMaterial.new()
				fm.shader = FUR_SHADER
				fm.set_shader_parameter("layer", float(i + 1) / float(FUR_LAYERS))
				fm.set_shader_parameter("fur_len", flen * (0.5 if part == "hand" else 1.0))
				fm.set_shader_parameter("mane_len", 0.0 if part == "hand" else mane)
				fm.set_shader_parameter("tint", sm.albedo_color)
				if sm.albedo_texture:
					fm.set_shader_parameter("albedo_tex", sm.albedo_texture)
				fm.set_shader_parameter("use_length_tex", lt != null)
				fm.set_shader_parameter("use_normal_tex", sm.normal_enabled and sm.normal_texture != null)
				if sm.normal_enabled and sm.normal_texture:
					fm.set_shader_parameter("normal_tex", sm.normal_texture)
					fm.set_shader_parameter("normal_depth", sm.normal_scale)
				if lt:
					fm.set_shader_parameter("length_tex", lt)
				if prev:
					prev.next_pass = fm
				else:
					first = fm
				prev = fm
			sm.next_pass = first
	_bump_live()


func _dd2_fur_ui(box: Control, m: Dictionary) -> void:
	if not m.has("fur"):
		m["fur"] = {}
	var fur: Dictionary = m.fur
	UIKit.check(box, "Fur on", bool(fur.get("on", true)), func(v: bool) -> void:
		fur["on"] = v
		_dd2_apply_fur(m))
	UIKit.option(box, "Fur style", ["Groom 1", "Groom 2", "Groom 3"], int(fur.get("groom", 0)), func(i: int) -> void:
		fur["groom"] = i
		_dd2_apply_fur(m))
	UIKit.slider(box, "Fur length", 0.0, 1.0, 0.05, float(fur.get("len", 0.5)), func(v: float) -> void:
		fur["len"] = v
		_dd2_apply_fur(m))
	UIKit.slider(box, "Mane length", 0.0, 1.0, 0.05, float(fur.get("mane", 0.5)), func(v: float) -> void:
		fur["mane"] = v
		_dd2_apply_fur(m))



# ---- Dragon's Dogma 2 muscles & skin --------------------------------------------------------------
# The game's "muscle style" picks one of its body skins (character/_kit/body/body_NNN_<sex>): each has
# its own muscle normal map (…_low_nrm) and skin colour map (…_alb); "muscle strength" sets how
# strongly that relief shows. Here: a style list, a definition slider and an optional skin swap.
var dd2_tex_cache := {}


## Load a .png / .dds into an Image (Image.load_from_file has no DDS loader, so DDS goes via the buffer API).
func _load_image_any(path: String) -> Image:
	if path.get_extension().to_lower() == "dds":
		var bytes := FileAccess.get_file_as_bytes(path)
		if bytes.size() < 128:
			return null
		# the converted game textures keep fewer mip levels than their header says: count the
		# levels the data really holds and fix the header, or Godot refuses the file
		var w := bytes.decode_u32(16)
		var h := bytes.decode_u32(12)
		var head := 128
		var bsize := 16
		if bytes.slice(84, 88).get_string_from_ascii() == "DX10":
			head = 148
			var fmt := bytes.decode_u32(128)
			if fmt in [70, 71, 72, 79, 80, 81]:
				bsize = 8   # BC1 / BC4
		else:
			var cc := bytes.slice(84, 88).get_string_from_ascii()
			if cc == "DXT1" or cc == "ATI1" or cc == "BC4U":
				bsize = 8
		var avail := bytes.size() - head
		var mips := 0
		var used := 0
		var mw := w
		var mh := h
		while mw >= 1 and mh >= 1:
			var sz := maxi(1, (mw + 3) / 4) * maxi(1, (mh + 3) / 4) * bsize
			if used + sz > avail:
				break
			used += sz
			mips += 1
			if mw == 1 and mh == 1:
				break
			mw = maxi(1, mw / 2)
			mh = maxi(1, mh / 2)
		if mips >= 1:
			# Godot only takes a complete mip chain or none: keep the full-size level only
			if mips > 1:
				used = maxi(1, (w + 3) / 4) * maxi(1, (h + 3) / 4) * bsize
				mips = 1
			bytes.encode_u32(28, mips)
			bytes.encode_u32(8, bytes.decode_u32(8) | 0x20000)
			bytes = bytes.slice(0, head + used)
		var img := Image.new()
		if img.load_dds_from_buffer(bytes) != OK:
			return null
		return img
	return Image.load_from_file(path)


## Normal maps need tangents; the exported bodies have none, so build them once (SurfaceTool keeps
## the skin weights).
func _ensure_tangents(mi: MeshInstance3D) -> void:
	if mi.has_meta("tangents_done") or not (mi.mesh is ArrayMesh):
		return
	mi.set_meta("tangents_done", true)
	var src := mi.mesh as ArrayMesh
	var need := false
	for si in src.get_surface_count():
		if src.surface_get_arrays(si)[Mesh.ARRAY_TANGENT] == null:
			need = true
	if not need:
		return
	var out := ArrayMesh.new()
	for bi in src.get_blend_shape_count():
		out.add_blend_shape(src.get_blend_shape_name(bi))
	out.blend_shape_mode = src.blend_shape_mode
	for si in src.get_surface_count():
		var arrays := src.surface_get_arrays(si)
		if arrays[Mesh.ARRAY_TANGENT] == null and arrays[Mesh.ARRAY_TEX_UV] != null and arrays[Mesh.ARRAY_NORMAL] != null:
			var st := SurfaceTool.new()
			st.create_from(src, si)
			st.generate_tangents()
			var na := st.commit_to_arrays()
			if na[Mesh.ARRAY_TANGENT] != null:
				arrays = na
		out.add_surface_from_arrays(src.surface_get_primitive_type(si), arrays, src.surface_get_blend_shape_arrays(si) if src.get_blend_shape_count() > 0 else [], {}, src.surface_get_format(si) & ~Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		out.surface_set_material(si, src.surface_get_material(si))
		out.surface_set_name(si, src.surface_get_name(si))
	var overrides := []
	for si in src.get_surface_count():
		overrides.append(mi.get_surface_override_material(si))
	mi.mesh = out
	for si in overrides.size():
		mi.set_surface_override_material(si, overrides[si])


func _dd2_tex(path: String) -> Texture2D:
	if dd2_tex_cache.has(path):
		return dd2_tex_cache[path]
	var tex: Texture2D = null
	for ext in [".png", ".dds"]:
		if not FileAccess.file_exists(path + ext):
			continue
		var img := _load_image_any(path + ext)
		if img:
			if img.is_compressed():
				img.decompress()
			img.generate_mipmaps()
			tex = ImageTexture.create_from_image(img)
			break
	dd2_tex_cache[path] = tex
	return tex


## Body styles that have a muscle map for this sex: ["body_001_m", …]
func _dd2_body_styles(game: String, sex: String) -> Array:
	var key := game + "|" + sex
	if dd2_tex_cache.has(key):
		return dd2_tex_cache[key]
	var out := []
	var root := _game_dir(game).path_join("character/_kit/body")
	var da := DirAccess.open(root)
	if da:
		for d in da.get_directories():
			if d.ends_with("_" + sex) and (FileAccess.file_exists(root.path_join(d).path_join(d + "_low_nrm.dds")) or FileAccess.file_exists(root.path_join(d).path_join(d + "_low_nrm.png"))):
				out.append(d)
	out.sort()
	dd2_tex_cache[key] = out
	return out


func _dd2_apply_muscle(m: Dictionary) -> void:
	var mus: Dictionary = m.get("muscle", {})
	var style := String(mus.get("style", ""))
	var strength := float(mus.get("def", 1.0))
	var use_skin := bool(mus.get("skin", false))
	var root := _game_dir(String(m.game)).path_join("character/_kit/body")
	for mi in (m.node as Node).find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D
		if g.mesh == null or g.is_queued_for_deletion():
			continue
		if not (String(g.get_meta("bg3_slot", "")) in ["", "Body"]):
			continue
		if style != "":
			_ensure_tangents(g)
		for si in g.mesh.get_surface_count():
			var sm := g.get_surface_override_material(si) as BaseMaterial3D
			if sm == null:
				continue
			var mn := String(sm.resource_name).to_lower()
			var part := "hand" if mn.begins_with("hand") else ("body" if mn.begins_with("body") else "")
			if part == "":
				continue
			if not sm.has_meta("orig_normal"):
				sm.set_meta("orig_normal", [sm.normal_enabled, sm.normal_texture, sm.normal_scale, sm.albedo_texture])
			var orig: Array = sm.get_meta("orig_normal")
			if style == "":
				sm.normal_enabled = orig[0]
				sm.normal_texture = orig[1]
				sm.normal_scale = orig[2]
				sm.albedo_texture = orig[3]
				continue
			var base := root.path_join(style).path_join(style.replace("body_", part + "_"))
			var nt := _dd2_tex(base + "_low_nrm")
			var abs_k := float(mus.get("abs", 0.0))
			if nt and part == "body" and abs_k > 0.01:
				nt = _dd2_abs_normal(g, si, base + "_low_nrm", nt, abs_k)
			if nt:
				sm.normal_enabled = true
				sm.normal_texture = nt
				sm.normal_scale = strength
			var at := _dd2_tex(base + "_alb") if use_skin else null
			sm.albedo_texture = at if at else orig[3]
	if String(m.get("kit", "")).begins_with("DD2B") and not fur_refreshing:
		fur_refreshing = true
		_dd2_apply_fur(m)
		fur_refreshing = false
	_bump_live()


func _dd2_muscle_ui(box: Control, m: Dictionary) -> void:
	if not m.has("muscle"):
		m["muscle"] = {}
	var mus: Dictionary = m.muscle
	var sex := "f" if String(m.get("kit", "")).ends_with("_F") else "m"
	var styles := _dd2_body_styles(String(m.game), sex)
	if styles.is_empty():
		UIKit.note(box, "The game's muscle maps aren't converted yet (job 646). They show up here once they are.")
		return
	UIKit.note(box, "Muscle style = the game's body relief (pecs, abs, arms). Pair it with Body shape → Muscle for size.")
	var labels := ["None (smooth)"]
	for st in styles:
		labels.append("Style " + String(st).get_slice("_", 1))
	var cur := styles.find(String(mus.get("style", ""))) + 1
	var pick := func(i: int) -> void:
		mus["style"] = "" if i <= 0 else styles[i - 1]
		if i > 0 and not mus.has("def"):
			mus["def"] = 1.5
		_dd2_apply_muscle(m)
	var opt := UIKit.option(box, "Muscle style", labels, cur, pick)
	var sr := UIKit.row(box)
	UIKit.button(sr, "◀ Previous style", func() -> void:
		var i := (opt.selected - 1 + labels.size()) % labels.size()
		opt.select(i)
		pick.call(i))
	UIKit.button(sr, "Next style ▶", func() -> void:
		var i := (opt.selected + 1) % labels.size()
		opt.select(i)
		pick.call(i))
	UIKit.slider(box, "Muscle definition", 0.0, 8.0, 0.1, float(mus.get("def", 1.5)), func(v: float) -> void:
		mus["def"] = v
		_dd2_apply_muscle(m))
	UIKit.slider(box, "Ab definition", 0.0, 4.0, 0.1, float(mus.get("abs", 0.0)), func(v: float) -> void:
		mus["abs"] = v
		# rebuilding the stomach relief takes a moment: do it once the slider settles
		abs_token += 1
		var tok := abs_token
		get_tree().create_timer(0.35).timeout.connect(func() -> void:
			if tok == abs_token:
				_dd2_apply_muscle(m)))
	UIKit.check(box, "Use that body's skin texture", bool(mus.get("skin", false)), func(v: bool) -> void:
		mus["skin"] = v
		_dd2_apply_muscle(m)
		_dd2_apply_fur(m))



# ---- Trim armour: click a worn piece to erase just the bit under the cursor ----------------------
# A "bit" is one connected chunk of the piece's mesh (a single pauldron, one bracer, a strap), so
# armour can be thinned out or kept on one arm only. Erased bits are remembered per slot and
# re-applied when the character is loaded again; Undo / Restore bring them back.
var erase_pick := false
var paint_pick := false
var paint_col := Color(0.55, 0.1, 0.1)
var paint_reset := false
var erase_undo: Array = []   # [MeshInstance3D, previous mesh, model, slot]


func _erase_ui(parent: Control, m: Dictionary) -> void:
	if not fine_open.has("cc_Trim"):
		fine_open["cc_Trim"] = true
	var box := _fine_section(parent, "cc_Trim", "Trim armour (erase bits)")
	UIKit.note(box, "Turn on, then click a bit of armour or clothing to erase it (one shoulder plate, one bracer, a strap…). Esc or the button turns it off.")
	var r := UIKit.row(box)
	UIKit.button(r, "✂ Done trimming" if erase_pick else "✂ Click to erase bits", func() -> void:
		erase_pick = not erase_pick
		if erase_pick:
			piece_pick = false
			sel_model = models.find(m)
		_status("Trimming ON: click a bit of armour to erase it. Esc when done." if erase_pick else "Trimming off.")
		_build_quick_tab())
	var r2 := UIKit.row(box)
	UIKit.button(r2, "Undo last erase", func() -> void: _erase_undo_last())
	UIKit.button(r2, "Restore everything erased", func() -> void: _erase_restore_all(m))
	# paint brush: recolour just the piece you click (never the body, head or fur)
	if not fine_open.has("cc_Paint"):
		fine_open["cc_Paint"] = true
	var pb := _fine_section(parent, "cc_Paint", "Paint brush (recolour one piece)")
	UIKit.note(pb, "Pick a colour, turn the brush on, then click any piece of armour or clothing to paint just that piece. Cloth and leather take the colour like a dye; metal keeps its shine.")
	var r3 := UIKit.row(pb)
	UIKit.button(r3, "🖌 Done painting" if paint_pick else "🖌 Click to paint pieces", func() -> void:
		paint_pick = not paint_pick
		if paint_pick:
			erase_pick = false
			piece_pick = false
			sel_model = models.find(m)
		_status("Paint brush ON: click a piece to paint it. Esc when done." if paint_pick else "Paint brush off.")
		_build_quick_tab())
	var cp := ColorPickerButton.new()
	cp.custom_minimum_size = Vector2(60, 26)
	cp.edit_alpha = false
	cp.color = paint_col
	cp.tooltip_text = "Brush colour"
	cp.color_changed.connect(func(c: Color) -> void: paint_col = c)
	r3.add_child(cp)
	UIKit.check(pb, "Brush puts the original colour back", paint_reset, func(v: bool) -> void: paint_reset = v)
	UIKit.button(pb, "Clear all painting", func() -> void:
		m.erase("mesh_paint")
		_bg3_apply_cloth_tints(m))


## World-space positions of a surface's vertices as currently posed (skinned on the CPU).
func _posed_verts(mi: MeshInstance3D, s: int) -> PackedVector3Array:
	var arr := mi.mesh.surface_get_arrays(s)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var out := PackedVector3Array()
	out.resize(v.size())
	var sk := mi.get_node_or_null(mi.skeleton) as Skeleton3D if mi.skin else null
	var bones = arr[Mesh.ARRAY_BONES]
	var wts = arr[Mesh.ARRAY_WEIGHTS]
	if sk == null or bones == null or wts == null or (bones as Array).is_empty():
		var xf := mi.global_transform
		for k in v.size():
			out[k] = xf * v[k]
		return out
	var mats := []
	for i in mi.skin.get_bind_count():
		var b := mi.skin.get_bind_bone(i)
		if b < 0:
			b = sk.find_bone(mi.skin.get_bind_name(i))
		var bx := sk.get_bone_global_pose(b) if b >= 0 else Transform3D.IDENTITY
		mats.append(sk.global_transform * bx * mi.skin.get_bind_pose(i))
	var per: int = (bones as Array).size() / maxi(v.size(), 1)
	for k in v.size():
		var acc := Vector3.ZERO
		var wsum := 0.0
		for j in per:
			var w: float = wts[k * per + j]
			if w <= 0.0:
				continue
			var bi: int = bones[k * per + j]
			if bi < mats.size():
				acc += w * ((mats[bi] as Transform3D) * v[k])
				wsum += w
		out[k] = acc / wsum if wsum > 0.0 else mi.global_transform * v[k]
	return out


func _erase_bit(pos: Vector2) -> void:
	if sel_model < 0 or sel_model >= models.size():
		return
	var m: Dictionary = models[sel_model]
	var origin := cam.project_ray_origin(pos)
	var dir := cam.project_ray_normal(pos)
	var best := INF
	var hit: Array = []   # [mi, surface, triangle]
	for node in (m.node as Node).find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree() or not (mi.mesh is ArrayMesh):
			continue
		var slot := String(mi.get_meta("bg3_slot", ""))
		if slot in ["", "Body", "Head", "Hair", "Beard", "Eyebrows", "BeastHead", "Horns", "Tail", "Genitals"] or mi.has_meta("beast_part"):
			continue   # only worn pieces (armour, clothes, gear) - never the face, head, hair or body
		for s in mi.mesh.get_surface_count():
			var wv := _posed_verts(mi, s)
			var idx = mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX]
			if idx == null:
				continue
			for t in range(0, (idx as PackedInt32Array).size() - 2, 3):
				var h = Geometry3D.ray_intersects_triangle(origin, dir, wv[idx[t]], wv[idx[t + 1]], wv[idx[t + 2]])
				if h == null:
					h = Geometry3D.ray_intersects_triangle(origin, dir, wv[idx[t]], wv[idx[t + 2]], wv[idx[t + 1]])
				if h != null:
					var d := origin.distance_to(h)
					if d < best:
						best = d
						hit = [mi, s, t / 3]
	if hit.is_empty():
		_status("Nothing to erase there (only worn armour / clothes can be trimmed).")
		return
	var mi: MeshInstance3D = hit[0]
	var slot := String(mi.get_meta("bg3_slot", ""))
	var orig_tri := _erase_component(mi, hit[1], hit[2])
	if orig_tri < 0:
		return
	if not m.has("erased"):
		m["erased"] = {}
	var lst: Array = (m.erased as Dictionary).get(slot, [])
	lst.append([String(mi.get_meta("orig_name", mi.name)), int(hit[1]), orig_tri])
	m.erased[slot] = lst
	m.erased[slot + "@"] = String(m.get("build", {}).get(slot, ""))
	_bg3_hide_covered_body(m)   # skin that was under the erased bit shows again
	_status("Erased a bit of %s. Click more, Undo, or Esc when done." % slot)


## Paint brush: find the worn piece under the mouse and give it the brush colour (kept per piece in
## m.mesh_paint, re-applied after the slot colours).
func _paint_bit(pos: Vector2) -> void:
	if sel_model < 0 or sel_model >= models.size():
		return
	var m: Dictionary = models[sel_model]
	var origin := cam.project_ray_origin(pos)
	var dir := cam.project_ray_normal(pos)
	var best := INF
	var hit: MeshInstance3D = null
	var nodes := (m.node as Node).find_children("*", "MeshInstance3D", true, false)
	for other in models:
		if other.get("bg3_slot_of") == m and String(other.get("bg3_slot", "")) != "BeastHead":
			nodes.append_array((other.node as Node).find_children("*", "MeshInstance3D", true, false))
	for node in nodes:
		var mi := node as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var slot := String(mi.get_meta("bg3_slot", ""))
		if slot in ["", "Body", "Head", "Hair", "Beard", "Eyebrows", "BeastHead", "Horns", "Tail", "Genitals", "Hands"] or mi.has_meta("beast_part"):
			continue
		for s in mi.mesh.get_surface_count():
			var wv := _posed_verts(mi, s)
			var idx = mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX]
			if idx == null:
				continue
			for t in range(0, (idx as PackedInt32Array).size() - 2, 3):
				var h = Geometry3D.ray_intersects_triangle(origin, dir, wv[idx[t]], wv[idx[t + 1]], wv[idx[t + 2]])
				if h == null:
					h = Geometry3D.ray_intersects_triangle(origin, dir, wv[idx[t]], wv[idx[t + 2]], wv[idx[t + 1]])
				if h != null and origin.distance_to(h) < best:
					best = origin.distance_to(h)
					hit = mi
	if hit == null:
		_status("Nothing to paint there (only armour and clothes can be painted).")
		return
	var key := String(hit.get_meta("orig_name", hit.name))
	var mp: Dictionary = m.get("mesh_paint", {})
	if paint_reset:
		mp.erase(key)
	else:
		mp[key] = paint_col.to_html(false)
	m["mesh_paint"] = mp
	_bg3_apply_cloth_tints(m)
	_status("Painted %s." % key if not paint_reset else "Put back the original colour of %s." % key)


## Apply the paint brush colours on top of the slot colours.
func _apply_mesh_paint(m: Dictionary) -> void:
	var mp: Dictionary = m.get("mesh_paint", {})
	var nodes := (m.node as Node).find_children("*", "MeshInstance3D", true, false)
	for other in models:
		if other.get("bg3_slot_of") == m:
			nodes.append_array((other.node as Node).find_children("*", "MeshInstance3D", true, false))
	for node in nodes:
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			continue
		var key := String(mi.get_meta("orig_name", mi.name))
		var painted := mp.has(key)
		if not painted and not mi.has_meta("painted"):
			continue
		var c: Color = Color.html(String(mp[key])) if painted else Color(1, 1, 1)
		for si in mi.mesh.get_surface_count():
			var sm := mi.get_surface_override_material(si)
			if sm == null:
				var base := mi.mesh.surface_get_material(si)
				if not (base is BaseMaterial3D):
					continue
				sm = (base as BaseMaterial3D).duplicate()
				sm.set_meta("bg3_orig_albedo", (base as BaseMaterial3D).albedo_color)
				mi.set_surface_override_material(si, sm)
			elif not mi.has_meta("painted"):
				# a private copy, so painting one piece doesn't recolour others sharing the material
				sm = sm.duplicate()
				mi.set_surface_override_material(si, sm)
			if sm is ShaderMaterial and sm.has_meta("bg3_dye_def"):
				var def: PackedVector3Array = sm.get_meta("bg3_dye_def")
				sm.set_shader_parameter("dye", _bg3_dye_with(def, c) if painted else def)
			elif sm is ShaderMaterial and sm.has_meta("bg3"):
				var o = sm.get_meta("bg3_tint", Color(1, 1, 1))
				sm.set_shader_parameter("tint", (o as Color) * c if painted else o)
			elif sm is BaseMaterial3D:
				var oa: Color = sm.get_meta("bg3_orig_albedo", (sm as BaseMaterial3D).albedo_color)
				if not sm.has_meta("bg3_orig_albedo"):
					sm.set_meta("bg3_orig_albedo", oa)
				(sm as BaseMaterial3D).albedo_color = oa * c if painted else oa
		if painted:
			mi.set_meta("painted", true)
		else:
			mi.remove_meta("painted")


## Remove the connected chunk containing triangle `tri` of surface `s`. Returns the triangle's
## number in the piece's original mesh (for saving), or -1.
func _erase_component(mi: MeshInstance3D, s: int, tri: int) -> int:
	var src := mi.mesh as ArrayMesh
	var arrays := src.surface_get_arrays(s)
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var ids: Array = mi.get_meta("tri_ids_%d" % s, [])
	if ids.size() != idx.size() / 3:
		ids = range(idx.size() / 3)
	# weld vertices by position so UV seams don't split a chunk apart
	var weld := {}
	var wid := PackedInt32Array()
	wid.resize(v.size())
	for k in v.size():
		var key := Vector3i(roundi(v[k].x * 5000.0), roundi(v[k].y * 5000.0), roundi(v[k].z * 5000.0))
		if not weld.has(key):
			weld[key] = weld.size()
		wid[k] = weld[key]
	var parent := []   # an Array (shared by reference with the lambda below)
	parent.resize(weld.size())
	for k in weld.size():
		parent[k] = k
	var find := func(x: int) -> int:
		while parent[x] != x:
			parent[x] = parent[parent[x]]
			x = parent[x]
		return x
	for t in range(0, idx.size() - 2, 3):
		var a: int = find.call(wid[idx[t]])
		for j in [1, 2]:
			var b: int = find.call(wid[idx[t + j]])
			if a != b:
				parent[b] = a
	var target: int = find.call(wid[idx[tri * 3]])
	var keep := PackedInt32Array()
	var keep_ids := []
	var removed := 0
	for t in range(0, idx.size() - 2, 3):
		if find.call(wid[idx[t]]) == target:
			removed += 1
			continue
		keep.append(idx[t])
		keep.append(idx[t + 1])
		keep.append(idx[t + 2])
		keep_ids.append(ids[t / 3])
	if removed == 0:
		return -1
	if keep.is_empty():
		keep = PackedInt32Array([0, 0, 0])
		keep_ids = [-1]
	arrays[Mesh.ARRAY_INDEX] = keep
	var out := ArrayMesh.new()
	for bi in src.get_blend_shape_count():
		out.add_blend_shape(src.get_blend_shape_name(bi))
	out.blend_shape_mode = src.blend_shape_mode
	for si in src.get_surface_count():
		var a2 := arrays if si == s else src.surface_get_arrays(si)
		var bs := src.surface_get_blend_shape_arrays(si)
		out.add_surface_from_arrays(src.surface_get_primitive_type(si), a2, bs, {}, src.surface_get_format(si) & ~Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		out.surface_set_material(si, src.surface_get_material(si))
		out.surface_set_name(si, src.surface_get_name(si))
	erase_undo.append([mi, src, mi.get_meta("tri_ids_%d" % s, null), s])
	if not mi.has_meta("erase_orig"):
		mi.set_meta("erase_orig", src)
	mi.mesh = out
	mi.set_meta("tri_ids_%d" % s, keep_ids)
	_bump_live()
	return int(ids[tri])


func _erase_undo_last() -> void:
	while not erase_undo.is_empty():
		var e: Array = erase_undo.pop_back()
		var mi = e[0]
		if not is_instance_valid(mi):
			continue
		(mi as MeshInstance3D).mesh = e[1]
		if e[2] == null:
			mi.remove_meta("tri_ids_%d" % int(e[3]))
		else:
			mi.set_meta("tri_ids_%d" % int(e[3]), e[2])
		if sel_model >= 0 and sel_model < models.size():
			var m: Dictionary = models[sel_model]
			var slot := String(mi.get_meta("bg3_slot", ""))
			var lst: Array = (m.get("erased", {}) as Dictionary).get(slot, [])
			if not lst.is_empty():
				lst.pop_back()
			_bg3_hide_covered_body(m)
		_status("Undid the last erase.")
		_bump_live()
		return
	_status("Nothing to undo.")


func _erase_restore_all(m: Dictionary) -> void:
	for node in (m.node as Node).find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.has_meta("erase_orig"):
			mi.mesh = mi.get_meta("erase_orig")
			mi.remove_meta("erase_orig")
			for s in 16:
				if mi.has_meta("tri_ids_%d" % s):
					mi.remove_meta("tri_ids_%d" % s)
	m.erase("erased")
	erase_undo.clear()
	_bg3_hide_covered_body(m)
	_status("Restored every erased bit.")
	_bump_live()


## Re-apply the bits erased from a slot's piece (after loading a saved character).
func _replay_erases(m: Dictionary, slot: String) -> void:
	var lst: Array = (m.get("erased", {}) as Dictionary).get(slot, [])
	if lst.is_empty():
		return
	for node in (m.node as Node).find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if String(mi.get_meta("bg3_slot", "")) != slot or mi.mesh == null:
			continue
		var nm := String(mi.get_meta("orig_name", mi.name))
		for e in lst:
			if String(e[0]) != nm:
				continue
			var s := int(e[1])
			if s >= mi.mesh.get_surface_count():
				continue
			var ids: Array = mi.get_meta("tri_ids_%d" % s, range(mi.mesh.surface_get_array_index_len(s) / 3))
			var cur := ids.find(int(e[2]))
			if cur >= 0:
				_erase_component(mi, s, cur)
	erase_undo.clear()



# ---- Underwear under clothes: hide the parts that would poke through -----------------------------
# Underwear is one piece (briefs, or a bra + briefs). Its separate chunks are sorted by height
# against the hips: the lower chunks hide while legs / skirt / full outfit are worn, the upper ones
# while body armour or a top is worn. Rebuilt from the original each time, so nothing is lost.
func _fit_underwear(m: Dictionary) -> void:
	var build: Dictionary = m.get("build", {})
	var cover_low := build.has("Pants") or build.has("Skirt")
	var cover_high := build.has("Outfit")
	for node in (m.node as Node).find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if String(mi.get_meta("bg3_slot", "")) != "Underwear" or mi.mesh == null or not (mi.mesh is ArrayMesh):
			continue
		if not mi.has_meta("uw_orig"):
			mi.set_meta("uw_orig", mi.mesh)
		var src: ArrayMesh = mi.get_meta("uw_orig")
		if not cover_low and not cover_high:
			mi.mesh = src
			mi.visible = true
			continue
		# hips and up direction in the mesh's own space (from the skin's bind poses)
		var hip := Vector3.ZERO
		var up := Vector3.UP
		var sk := mi.get_node_or_null(mi.skeleton) as Skeleton3D if mi.skin else null
		if sk and mi.skin:
			var bmap := Poses.map_skeleton(sk)
			var pos_of := func(bone: int) -> Variant:
				for i in mi.skin.get_bind_count():
					var b := mi.skin.get_bind_bone(i)
					if b < 0:
						b = sk.find_bone(mi.skin.get_bind_name(i))
					if b == bone:
						return mi.skin.get_bind_pose(i).affine_inverse().origin
				return null
			var hp = pos_of.call(bmap.get("hips", -1))
			var np = pos_of.call(bmap.get("neck", -1))
			if hp != null:
				hip = hp
				if np != null and (np - hp).length() > 0.01:
					up = (np - hp).normalized()
		var out := ArrayMesh.new()
		for bi in src.get_blend_shape_count():
			out.add_blend_shape(src.get_blend_shape_name(bi))
		out.blend_shape_mode = src.blend_shape_mode
		var kept_any := false
		for si in src.get_surface_count():
			var arrays := src.surface_get_arrays(si)
			var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			# connected chunks (welded by position)
			var weld := {}
			var wid := PackedInt32Array()
			wid.resize(v.size())
			for k in v.size():
				var key := Vector3i(roundi(v[k].x * 5000.0), roundi(v[k].y * 5000.0), roundi(v[k].z * 5000.0))
				if not weld.has(key):
					weld[key] = weld.size()
				wid[k] = weld[key]
			var parent := []
			parent.resize(weld.size())
			for k in weld.size():
				parent[k] = k
			var find := func(x: int) -> int:
				while parent[x] != x:
					parent[x] = parent[parent[x]]
					x = parent[x]
				return x
			for t in range(0, idx.size() - 2, 3):
				var a: int = find.call(wid[idx[t]])
				for j in [1, 2]:
					var b: int = find.call(wid[idx[t + j]])
					if a != b:
						parent[b] = a
			var hsum := {}
			var hcnt := {}
			for t in range(0, idx.size() - 2, 3):
				var c: int = find.call(wid[idx[t]])
				var h := (v[idx[t]] - hip).dot(up)
				hsum[c] = float(hsum.get(c, 0.0)) + h
				hcnt[c] = int(hcnt.get(c, 0)) + 1
			var keep := PackedInt32Array()
			for t in range(0, idx.size() - 2, 3):
				var c: int = find.call(wid[idx[t]])
				var mean := float(hsum[c]) / float(hcnt[c])
				var upper := mean > 0.12   # well above the hips = chest (a bra / top)
				if (upper and cover_high) or (not upper and cover_low):
					continue
				keep.append(idx[t])
				keep.append(idx[t + 1])
				keep.append(idx[t + 2])
			if keep.is_empty():
				keep = PackedInt32Array([0, 0, 0])
			else:
				kept_any = true
			arrays[Mesh.ARRAY_INDEX] = keep
			out.add_surface_from_arrays(src.surface_get_primitive_type(si), arrays, src.surface_get_blend_shape_arrays(si), {}, src.surface_get_format(si) & ~Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
			out.surface_set_material(si, src.surface_get_material(si))
			out.surface_set_name(si, src.surface_get_name(si))
		mi.mesh = out
		mi.visible = kept_any



## Picker Maps tab: list one game's maps under its group (indexing that game first if needed).
func _fill_map_game_item(item: TreeItem, g: String) -> void:
	var wait := item.create_child()
	wait.set_text(0, "Indexing…")
	var entries: Array = await _map_index_game(g)
	if not is_instance_valid(item) or item.get_tree() == null:
		return
	if is_instance_valid(wait):
		wait.free()
	var sorted := entries.duplicate()
	sorted.sort_custom(func(a, b) -> bool: return String(a.get("pretty", a.get("name", ""))).naturalnocasecmp_to(String(b.get("pretty", b.get("name", "")))) < 0)
	for e in sorted:
		var it := item.create_child()
		it.set_text(0, String(e.get("pretty", e.get("name", ""))))
		it.set_metadata(0, "mapov:" + String(e.get("path", "")))
	if sorted.is_empty():
		item.create_child().set_text(0, "(no maps)")



## Head size: scale everything skinned to the head (and the bones under it: face, jaw, eyes) around
## the head joint, for every worn piece (hair, helmets) too.
func _apply_head_size(m: Dictionary, v: float) -> void:
	var skel := _main_skeleton(m) if m.has("skeletons") else null
	if skel == null:
		return
	var bmap := Poses.map_skeleton(skel)
	if not bmap.has("head"):
		return
	var hb: int = bmap["head"]
	var under := {}
	for b in skel.get_bone_count():
		var a := b
		while a >= 0:
			if a == hb:
				under[skel.get_bone_name(b)] = true
				break
			a = skel.get_bone_parent(a)
	var head_name := skel.get_bone_name(hb)
	var k := clampf(1.0 + 0.25 * v, 0.6, 1.6)
	for node in (m.node as Node).find_children("*", "MeshInstance3D", true, false):
		var g := node as MeshInstance3D
		if g.skin == null:
			continue
		var sk := g.get_node_or_null(g.skeleton) as Skeleton3D
		# where the head joint is in this mesh's own space
		var hpos = null
		for i in g.skin.get_bind_count():
			var nm := String(g.skin.get_bind_name(i))
			if nm == "" and sk:
				nm = sk.get_bone_name(g.skin.get_bind_bone(i))
			if nm == head_name:
				var orig = g.get_meta("shape_binds", null)
				var bp: Transform3D = (orig[i] if orig != null else g.skin.get_bind_pose(i))
				hpos = bp.affine_inverse().origin
				break
		if hpos == null:
			continue
		if absf(k - 1.0) < 0.001 and not g.has_meta("head_scaled"):
			continue
		if not g.has_meta("shape_binds"):
			g.skin = g.skin.duplicate()
			var o := []
			for i in g.skin.get_bind_count():
				o.append(g.skin.get_bind_pose(i))
			g.set_meta("shape_binds", o)
		var about := Transform3D(Basis.IDENTITY, hpos) * Transform3D(Basis.from_scale(Vector3.ONE * k), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -hpos)
		for i in g.skin.get_bind_count():
			var nm := String(g.skin.get_bind_name(i))
			if nm == "" and sk:
				nm = sk.get_bone_name(g.skin.get_bind_bone(i))
			if under.has(nm):
				# bind poses were just rebuilt by _apply_shape (girth); head bones carry no girth, so
				# start from the original and add the head scale
				g.skin.set_bind_pose(i, (g.get_meta("shape_binds")[i] as Transform3D) * about)
		g.set_meta("head_scaled", true)


## True if the node or any parent up to `stop` is queued for deletion (taken off this frame).
func _being_removed(n: Node, stop: Node) -> bool:
	var a := n
	while a != null and a != stop:
		if a.is_queued_for_deletion():
			return true
		a = a.get_parent()
	return false



# ---- Muscle groups: the game's own muscle helper bones -------------------------------------------
# Dragon's Dogma 2 bodies carry helper bones its creator uses to sculpt muscle (L_Pec_A, L_Delt_Side_A,
# L_Lat_A, L_Arm_Edit_Biceps_A, C_Spine_2_Edit_Traps_A, C_Spine_1_Edit_BellyRounding…). Growing one
# swells the flesh tied to it, so pecs, delts, lats and arms really bulge. Other rigs with similarly
# named helpers get the same; the Muscle slider drives all of them a little as well.
const MUSCLE_GROUPS := [
	["Pecs", "g_pecs", ["_pec_"]],
	["Belly (round ↔ flat & tight)", "g_abs", ["bellyrounding", "subcutaneous", "edit_muscle"]],
	["Delts (shoulders)", "g_delts", ["_delt_", "shoulder_muscle"]],
	["Biceps", "g_biceps", ["biceps"]],
	["Triceps", "g_triceps", ["triceps"]],
	["Lats (back width)", "g_lats", ["_lat_"]],
	["Traps", "g_traps", ["traps"]],
	["Thigh muscle", "g_thighs", ["edit_thigh"]],
	["Glutes", "g_glutes", ["rear", "glute"]],
]


func _muscle_group_scale(bone: String, shape: Dictionary, mus: float) -> float:
	var n := "_" + bone.to_lower() + "_"
	for grp in MUSCLE_GROUPS:
		for word in grp[2]:
			if n.contains(word):
				var v := float(shape.get(grp[1], 0.0)) + 0.5 * maxf(mus, 0.0)
				if grp[1] == "g_abs":
					# abs: the belly-rounding / fat-under-skin helpers shrink, the abdominal muscle helper grows
					if word == "edit_muscle":
						return clampf(1.0 + 0.35 * v, 0.5, 2.5)
					return clampf(1.0 - 0.25 * v, 0.4, 1.6)
				return clampf(1.0 + 0.5 * v, 0.4, 3.0)
	return 1.0



# ---- Ab definition: deepen the muscle relief on the stomach only ----------------------------------
# The muscle style's relief map is boosted inside a mask of the stomach (and lower back): the body
# triangles skinned to the lower spine / belly helper bones, drawn into the texture's UV space.
var abs_token := 0
var fur_refreshing := false
var abs_cache := {}


func _dd2_abs_normal(g: MeshInstance3D, si: int, key: String, src_tex: Texture2D, k: float) -> Texture2D:
	var ck := "%s|%.1f|%d" % [key, k, g.mesh.get_instance_id()]
	if abs_cache.has(ck):
		return abs_cache[ck]
	var mesh: Mesh = g.get_meta("tangents_src", g.mesh)
	var arr := g.mesh.surface_get_arrays(si)
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var bones = arr[Mesh.ARRAY_BONES]
	var wts = arr[Mesh.ARRAY_WEIGHTS]
	var idx = arr[Mesh.ARRAY_INDEX]
	var sk := g.get_node_or_null(g.skeleton) as Skeleton3D
	if uv.is_empty() or bones == null or wts == null or idx == null or sk == null or g.skin == null:
		return src_tex
	# which skin binds are stomach / lower-back bones
	var core := {}
	for i in g.skin.get_bind_count():
		var b := g.skin.get_bind_bone(i)
		var nm := (sk.get_bone_name(b) if b >= 0 else String(g.skin.get_bind_name(i))).to_lower()
		if nm in ["spine_0", "spine_1"] or nm.contains("bellyrounding") or nm.contains("backfill") or nm.contains("spine_2_edit_muscle"):
			core[i] = true
	var nv := uv.size()
	var per: int = (bones as PackedInt32Array).size() / maxi(nv, 1)
	var vm := PackedFloat32Array()
	vm.resize(nv)
	for v in nv:
		var w := 0.0
		for j in per:
			if core.has(bones[v * per + j]):
				w += wts[v * per + j]
		vm[v] = w
	# mask in a 256² grid over UV space
	const MS := 256
	var mask := PackedFloat32Array()
	mask.resize(MS * MS)
	for t in range(0, (idx as PackedInt32Array).size() - 2, 3):
		var a: int = idx[t]
		var b2: int = idx[t + 1]
		var c: int = idx[t + 2]
		var mw := (vm[a] + vm[b2] + vm[c]) / 3.0
		if mw < 0.25:
			continue
		var pa := uv[a] * MS
		var pb := uv[b2] * MS
		var pc := uv[c] * MS
		var lo := pa.min(pb).min(pc).floor()
		var hi := pa.max(pb).max(pc).ceil()
		for y in range(maxi(0, int(lo.y)), mini(MS, int(hi.y) + 1)):
			for x in range(maxi(0, int(lo.x)), mini(MS, int(hi.x) + 1)):
				if Geometry2D.point_is_inside_triangle(Vector2(x + 0.5, y + 0.5), pa, pb, pc):
					mask[y * MS + x] = maxf(mask[y * MS + x], minf(1.0, mw * 1.3))
	var img := (src_tex as ImageTexture).get_image() if src_tex is ImageTexture else src_tex.get_image()
	if img == null:
		return src_tex
	img = img.duplicate()
	if img.has_mipmaps():
		img.clear_mipmaps()
	img.convert(Image.FORMAT_RGBA8)
	var W := img.get_width()
	var H := img.get_height()
	var data := img.get_data()
	for y in H:
		var my := mini(MS - 1, y * MS / H)
		for x in W:
			var mk := mask[my * MS + mini(MS - 1, x * MS / W)]
			if mk <= 0.0:
				continue
			var o := (y * W + x) * 4
			var nx := (data[o] / 255.0) * 2.0 - 1.0
			var ny := (data[o + 1] / 255.0) * 2.0 - 1.0
			var gain := 1.0 + k * mk
			nx *= gain
			ny *= gain
			var nz := sqrt(maxf(0.02, 1.0 - minf(0.98, nx * nx + ny * ny)))
			var ln := sqrt(nx * nx + ny * ny + nz * nz)
			data[o] = clampi(int((nx / ln * 0.5 + 0.5) * 255.0), 0, 255)
			data[o + 1] = clampi(int((ny / ln * 0.5 + 0.5) * 255.0), 0, 255)
			data[o + 2] = clampi(int((nz / ln * 0.5 + 0.5) * 255.0), 0, 255)
	var out := Image.create_from_data(W, H, false, Image.FORMAT_RGBA8, data)
	out.generate_mipmaps()
	var tex := ImageTexture.create_from_image(out)
	abs_cache[ck] = tex
	return tex
