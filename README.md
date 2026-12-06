# Reference Studio (v0.3)

A small Godot 4 app for placing, posing and lighting characters to use as painting reference.

## Quick start

Double-click **Run Reference Studio.bat**. The **Quick** tab has everything for fast reference building, top to bottom:

1. **Scene**: *Add a model…* lists every model in the `models` folder. *Add a block…* adds crates, walls, pillars, ramps and so on to build a set.
   - Use **2 Move** / **3 Turn** at the top of the view (or keys 2 / 3) and drag a model. **1 Camera** (key 1) goes back to orbiting.
   - Click a model in the view to select it. Delete removes it.
2. **Pose**: one-click poses (stand, contrapposto, walk, run, weapon ready, aim, crouch, kneel, sit…). Tick **Mirror** to flip left/right.
3. **Armor pieces**: ◀ ▶ arrows cycle each slot (helmet, chest, shoulders…). **Shuffle all** gives a random loadout.
4. **Color**: pick a swatch for the whole model or one slot. **Original colors** resets.
5. **Lighting**: one-click presets, plus Brighter / Darker / Spin / Warm / Cool.
6. **Camera & capture**: angle buttons, lens, canvas shape, grayscale/clay checks, and **Capture**.

The fine-tuning tools (joint-by-joint posing, light-by-light editing, etc.) are under **Advanced**.

## Folder layout

```
Run Reference Studio.bat   start here
models\                    finished .glb models (listed in Quick → Add a model and in Library)
source files\              Reclaimer exports (.rmf + textures) for re-exporting from Blender
app\                       the studio itself
```

## Setup (if you're opening it in the Godot editor instead)

1. Install **Godot 4.5 or newer**, the *standard* build (not .NET): https://godotengine.org/download
2. Unzip this folder somewhere.
3. Open Godot → **Import** → select `app\project.godot` → **Import & Edit**.
4. Press **F5** (or the ▶ button, top right) to run.

The first launch shows a wooden mannequin on a grey studio backdrop with three-point lighting.

## Getting models in

- **Drag and drop** a `.glb`, `.gltf` or `.fbx` file onto the window, or use **Models → Load model…**.
- Game rips often come in odd units. Use **Fit to height** (1.8 m ≈ a person) to fix the scale.
- If a model came with animations, **Models → Starting pose from animation** lets you scrub to a frame and then refine it in the Pose tab.
- Drop a panorama (`.hdr`, `.exr`, `.png`, `.jpg`) onto the window to use it as an HDRI sky and environment light.
- Drop a `.json` scene file to reopen a saved setup.

## Controls (3D view)

| Action | Input |
|---|---|
| Orbit | Left-drag |
| Pan | Right-drag or middle-drag |
| Zoom | Mouse wheel (hold Shift for fine control) |
| Fine drag | Hold Shift while dragging |
| Select a joint | Click a joint dot |
| Frame the selected model | F |
| Capture PNG | F12 or P |
| Hide the side panel | H |
| Grayscale / clay mode | G / C |
| Save scene | Ctrl+S |

## Library and Parts (new in v0.2)

- **Library tab:** click **Choose folder…** and pick the folder where you keep exported models (for example `Desktop\studio models`). Every `.glb`/`.gltf`/`.fbx` in it, including subfolders, is listed. Double-click one to add it to the scene. The folder is remembered between runs.
- **Parts tab:** export a model with *all* of its pieces at once, and the studio groups them into slots (head, body, shoulders…). For each slot you can:
  - pick one piece from its dropdown, choose **None**/**All**, or tick pieces individually;
  - **Shuffle** for a random loadout, or **First of each** for a quick clean start;
  - type a name and **Save current** to store a loadout, then **Wear** it any time later.
- If the slots look wrong, change **Group pieces**:
  - *Before : or |* for names like `head:helmet_a`;
  - *By parent node* when pieces sit under named empties;
  - *First word* / *All but last word* for names like `helmet_base_a`.
- Saved scenes remember which pieces are showing.

**Blender export tip for all-pieces models:** leave every piece visible, then File → Export → glTF 2.0 (.glb) with **Skinning** on and no "Selected/Visible only" filter.

## Tabs

- **Library**: browse your model folder and add models with one click.
- **Models**: load, duplicate, delete; position, rotation and scale; fit to height; starting pose from an animation.
- **Parts**: mix and match a model's pieces, shuffle, and save loadouts.
- **Pose**: bone tree with a filter box; Bend/Twist/Swing per joint; joint offset (for hips/root); mirror left↔right; reset.
- **Lights**: presets (three-point, Rembrandt, split, rim, overhead, under-light, outdoor sun); spot/omni/directional lights placed by azimuth/elevation/distance around the subject; color swatches; intensity; cone; shadow softness.
- **Set**: studio cyc / floor / none; backdrop color; gradient sky or HDRI; ambient fill; fog; glow; tonemapper; exposure; SSAO/SSIL/SDFGI.
- **Camera**: focal length (24/35/50/85/135 presets); angle presets; depth of field; painter tools (grayscale, clay, contrast, saturation); canvas aspect frame and guides; capture size (1–4× the view).

Captures go to the **Shots** folder beside the Reference Studio launcher. Use **Camera → Open shots folder** to find them.

## Notes

- Scenes save the *file path* of each model, so keep your extracted models in a stable folder.
- FBX loads at runtime through Godot's built-in FBX support. If a particular FBX misbehaves, open it in Blender and export it as `.glb`.
- Rig axes differ between games, so "Bend" on one rig may be "Swing" on another. Watch the joint while you drag.
