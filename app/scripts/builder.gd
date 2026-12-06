extends RefCounted
## Character builder for games that assemble characters from pieces (body, head, hair, outfit…).
## Pieces are recognised from file names like  HUM_M_ARM_Bandit_A_Body,  HAIR_HUM_F_Braids_Long_A,
## TIF_M_NKD_Horns_C,  CHD_HUM_M_CLT_Shirt_A  (Baldur's Gate 3 / Larian style), and grouped into
## "kits" (race + body type) and slots. All pieces of a kit share one skeleton, so they can be
## bound onto a single body and posed together.

const RACES := {
	"HUM": "Human", "ELF": "Elf", "HEL": "Half-Elf", "DRW": "Drow", "TIF": "Tiefling",
	"DGB": "Dragonborn", "DWR": "Dwarf", "GTY": "Githyanki", "GNO": "Gnome", "HFL": "Halfling",
	"HRC": "Half-Orc", "GOB": "Goblin", "CAMBION": "Cambion", "SKEL": "Skeleton", "DUNE": "Human",
	"DD2": "Human", "DD2B": "Beastren", "HL": "Witch / wizard", "DW": "Human", "DWK": "Kobold", "DWU": "Undead", "CDH": "Human",
}
const SEXES := {"M": "Male", "F": "Female", "MS": "Male (strong)", "FS": "Female (strong)", "CHD": "Child"}
## Body types that wear another body type's clothes (same skeleton).
const SHARES := {
	"TIF_M": ["HUM_M"], "TIF_F": ["HUM_F"], "TIF_MS": ["HUM_MS"], "TIF_FS": ["HUM_FS"],
	"ELF_M": ["HUM_M"], "ELF_F": ["HUM_F"], "HEL_M": ["HUM_M"], "HEL_F": ["HUM_F"],
	"DRW_M": ["HUM_M"], "DRW_F": ["HUM_F"], "HUM_CHD": ["CHD_HUM_M", "CHD_HUM_F"], "TIF_CHD": ["HUM_CHD", "CHD_HUM_M", "CHD_HUM_F"],
	# checked bone for bone against the human bodies in the library (identical skeletons)
	"CAMBION_F": ["HUM_F"], "CAMBION_M": ["HUM_MS"], "GTY_F": ["HUM_F"],
	"DGB_F": ["HUM_FS"], "DGB_M": ["HUM_MS"], "HRC_F": ["HUM_FS"], "HRC_M": ["HUM_MS"],
}
## Slots in display order. [name, regex on the lower-cased name tail, default state]
const SLOTS := [
	["Body", "", "first"],
	["Head", "head(?!wear)|face", "first"],
	["Hair", "hair", "none"],
	["Beard", "beard", "none"],
	["Horns", "horn", "first"],
	["Hands", "", "first"],
	["Tail", "tail", "first"],
	["Outfit", "body|torso|chest|robe|jacket|coat|shirt|vest|corset|tabard|dress|top|tunic|armou?r|cuirass|breastplate|harness", "none"],
	["Pants", "pants|trouser|legging|leg_guard|greave", "none"],
	["Skirt", "skirt|loincloth|kilt", "none"],
	["Footwear", "footwear|boot|shoe|sandal", "none"],
	["Gloves", "glove|gauntlet|hand", "none"],
	["Bracers", "bracer|sleeve|vambrace|forearm", "none"],
	["Shoulders", "shoulder|pauldron|spaulder", "none"],
	["Belt", "belt|sash|pouch|girdle", "none"],
	["Neck", "collar|scarf|neck|amulet|gorget|necklace", "none"],
	["Cape", "cape|cloak|mantle", "none"],
	["Headwear", "headwear|helmet|hat|hood|mask|circlet|crown|helm|cowl|veil", "none"],
	["Piercings", "piercing|earring", "none"],
	["Underwear", "underwear|loin", "none"],
	["Genitals", "genital", "none"],
	# only filled by games that name these parts themselves (Dragon's Dogma 2)
	["Eyebrows", "", "none"],
	["Arms", "", "none"],
	["Waist", "", "none"],
	["Facewear", "", "none"],
	["Back", "", "none"],
	["Weapon", "", "none"],
	["Off hand", "", "none"],
	["Accessories", ".", "none"],
]
## Order slots are tested in (specific words before broad ones like "body").
const MATCH_ORDER := ["Genitals", "Hair", "Beard", "Horns", "Tail", "Headwear", "Head", "Cape", "Gloves",
	"Footwear", "Pants", "Skirt", "Belt", "Shoulders", "Bracers", "Neck", "Piercings", "Underwear", "Outfit"]
const SKIP_PATH := ["/_workfiles/", "/_preprod", "/_reference/", "/_helpers/", "/_rigs/", "/_anims/"]
const SKIP_NAME := ["_lod1", "_lod2", "_lod3", "_temp", "_proxy", "_rig_", "_cine", "_test"]
## name endings of pieces that hold no visible mesh (BG3 hair physics stubs "..._Spring_Base")
const SKIP_END := ["_base"]

static var _regs := {}


static func _re(p: String) -> RegEx:
	if not _regs.has(p):
		var r := RegEx.new()
		r.compile(p)
		_regs[p] = r
	return _regs[p]


static func _slot_regex(name: String) -> String:
	for s in SLOTS:
		if s[0] == name:
			return s[1]
	return ""


static func slot_names() -> Array:
	var out := []
	for s in SLOTS:
		out.append(s[0])
	return out


static func default_for(slot: String) -> String:
	for s in SLOTS:
		if s[0] == slot:
			return s[2]
	return "none"


## Parse one file. Returns {} if it isn't a recognised piece.
## {key, race, sex, slot, label, set, path}
static func parse(path: String) -> Dictionary:
	var low_path := path.replace("\\", "/").to_lower()
	for s in SKIP_PATH:
		if low_path.contains(s):
			return {}
	var base := path.get_file().get_basename()
	var lb := base.to_lower()
	for s in SKIP_NAME:
		if lb.contains(s):
			return {}
	for s in SKIP_END:
		if lb.ends_with(s):
			return {}
	var t := base.split("_", false)
	if t.size() < 3:
		return {}
	var up0 := t[0].to_upper()
	var race := ""
	var sex := ""
	var rest: PackedStringArray
	var kind := ""
	if up0 in ["HAIR", "BEARD"] and t.size() >= 4:
		kind = up0
		race = t[1].to_upper()
		sex = t[2].to_upper()
		rest = t.slice(3)
		if race == "CHD":
			return {}
	elif up0 == "CHD" and t.size() >= 4 and RACES.has(t[1].to_upper()):
		race = "CHD_" + t[1].to_upper()
		sex = t[2].to_upper()
		rest = t.slice(3)
	elif RACES.has(up0) and SEXES.has(t[1].to_upper()):
		race = up0
		sex = t[1].to_upper()
		rest = t.slice(2)
	else:
		return {}
	if not SEXES.has(sex):
		return {}
	var cat := rest[0].to_upper() if rest.size() > 0 else ""
	var tail := rest.slice(1) if cat in ["ARM", "CLT", "NKD", "HAIR", "ACC", "UND", "PRC"] else rest
	var tail_low := ("_" + "_".join(tail) + "_").to_lower()
	var slot := ""
	if kind == "HAIR" or cat == "HAIR":
		slot = "Hair"
	elif kind == "BEARD":
		slot = "Beard"
	elif tail_low.contains("genital"):
		slot = "Genitals"
	elif cat == "NKD" and _re("^_body(_[a-z0-9]{1,2})?_$").search(tail_low):
		slot = "Body"
	elif cat == "NKD" and tail_low.contains("_body_") and tail_low.contains("tail"):
		slot = "Body"
	else:
		for name in MATCH_ORDER:
			var rx := _slot_regex(name)
			if rx != "" and _re(rx).search(tail_low):
				slot = name
				break
	if slot == "":
		slot = "Accessories"
	# Outfit set = words before the slot word, e.g. "Bandit_A" from ARM_Bandit_A_Body
	var set_name := ""
	if cat in ["ARM", "CLT"]:
		var words := []
		for w in tail:
			var wl := "_" + w.to_lower() + "_"
			var hit := false
			for s in SLOTS:
				if s[1] != "" and s[1] != "." and _re(s[1]).search(wl):
					hit = true
					break
			if hit:
				break
			words.append(w)
		set_name = " ".join(words)
	var label := " ".join(tail) if not tail.is_empty() else base
	if kind != "" or cat == "HAIR":
		label = " ".join(rest.slice(1) if cat == "HAIR" else rest)
	return {"key": race + "_" + sex, "race": race, "sex": sex, "slot": slot, "label": label.replace("  ", " "),
		"set": set_name, "path": path, "cat": cat if cat in ["ARM", "CLT", "NKD", "HAIR", "ACC", "UND", "PRC"] else ""}


static func kit_name(key: String) -> String:
	var parts := key.split("_")
	var sex: String = parts[-1]
	var race := "_".join(parts.slice(0, parts.size() - 1))
	var rn: String = RACES.get(race, "")
	if race.begins_with("CHD_"):
		rn = "Child " + RACES.get(race.substr(4), race.substr(4))
	if rn == "":
		rn = race.capitalize()
	return "%s — %s" % [rn, SEXES.get(sex, sex)]


## Parse every file; returns the list of recognised pieces.
static func parse_all(files: Array) -> Array:
	var out := []
	for f in files:
		var ext := (f as String).get_extension().to_lower()
		if not (ext in ["glb", "gltf", "fbx"]):
			continue
		var p := parse(f)
		if not p.is_empty():
			out.append(p)
	return out


## Build the index from a list of files. Returns {key: {name, slots: {slot: Array[piece]}}}
static func index(files: Array) -> Dictionary:
	return index_pieces(parse_all(files))


static func index_pieces(pieces: Array) -> Dictionary:
	var kits := {}
	for p in pieces:
		if not kits.has(p.key):
			kits[p.key] = {"key": p.key, "name": kit_name(p.key), "slots": {}}
		var slots: Dictionary = kits[p.key].slots
		if not slots.has(p.slot):
			slots[p.slot] = []
		slots[p.slot].append(p)
	for k in kits:
		for s in kits[k].slots:
			(kits[k].slots[s] as Array).sort_custom(func(a, b) -> bool: return (a.label as String).naturalnocasecmp_to(b.label) < 0)
	return kits


## Pieces available to a kit for a slot (own pieces first, then shared body types).
static func pieces_for(kits: Dictionary, key: String, slot: String) -> Array:
	var out := []
	if kits.has(key):
		out.append_array(kits[key].slots.get(slot, []))
	if slot != "Body":
		for other in SHARES.get(key, []):
			if kits.has(other):
				out.append_array(kits[other].slots.get(slot, []))
	return out


## Kits that can be built (have a body, or at least an outfit), playable races first.
static func buildable(kits: Dictionary) -> Array:
	var keys := []
	for k in kits:
		var s: Dictionary = kits[k].slots
		if s.has("Body") or s.size() >= 3:
			keys.append(k)
	keys.sort_custom(func(a: String, b: String) -> bool:
		var pa := 0 if kits[a].slots.has("Body") else 1
		var pb := 0 if kits[b].slots.has("Body") else 1
		if pa != pb:
			return pa < pb
		return String(kits[a].name).naturalnocasecmp_to(kits[b].name) < 0)
	return keys


## Outfit sets for a kit: {set name: {slot: path}} with at least 2 pieces.
static func outfit_sets(kits: Dictionary, key: String) -> Dictionary:
	var sets := {}
	var srcs := [key]
	srcs.append_array(SHARES.get(key, []))
	for k in srcs:
		if not kits.has(k):
			continue
		for slot in kits[k].slots:
			for p in kits[k].slots[slot]:
				if p.set == "" or slot in ["Body", "Head", "Hands", "Hair", "Beard", "Horns", "Tail", "Genitals"]:
					continue
				if not sets.has(p.set):
					sets[p.set] = {}
				if not sets[p.set].has(slot):
					sets[p.set][slot] = p.path
	var out := {}
	for s in sets:
		if (sets[s] as Dictionary).size() >= 2:
			out[s] = sets[s]
	return out


## Baldur's Gate 3's own equipment screen, mapped onto the builder's slots.
## [section, [[label shown, builder slot, piece category filter ("" = any, "ARM" armour, "CLT" camp clothing)]]]
## Armour and Camp clothes share the body ("Outfit") slot, as in the game where only one is worn at a time;
## Boots and Camp shoes share the feet.
const BG3_LAYOUT := [
	["Appearance", [["Body", "Body", ""], ["Head", "Head", ""], ["Hair", "Hair", ""], ["Beard", "Beard", ""],
		["Horns", "Horns", ""], ["Tail", "Tail", ""], ["Piercings", "Piercings", ""], ["Genitals", "Genitals", ""]]],
	["Equipment", [["Helmet", "Headwear", ""], ["Cloak", "Cape", ""], ["Armour", "Outfit", "!CLT"], ["Armour layer 2", "Outfit2", "!CLT"], ["Pants", "Pants", ""], ["Gloves", "Gloves", ""],
		["Boots", "Footwear", "!CLT"], ["Amulet", "Neck", ""], ["Underwear", "Underwear", ""]]],
	["Camp clothes", [["Camp clothes", "Outfit", "CLT"], ["Camp shoes", "Footwear", "CLT"]]],
	["Extra pieces", [["Armour layer 3", "Outfit3", "!CLT"], ["Skirt", "Skirt", ""], ["Shoulders", "Shoulders", ""], ["Bracers", "Bracers", ""],
		["Belt", "Belt", ""], ["Accessories", "Accessories", ""]]],
	["Weapons", [["Right hand", "Weapon", ""], ["Left hand", "Off hand", ""]]],
]


## Dune: Awakening's character screen: appearance, then the five armour slots (head, chest,
## hands, legs, feet) plus the back / cape and extra bits that some outfits have.
const DUNE_LAYOUT := [
	["Appearance", [["Head", "Head", ""], ["Hands", "Hands", ""], ["Hair", "Hair", ""], ["Facial hair", "Beard", ""]]],
	["Equipment", [["Head", "Headwear", ""], ["Chest", "Outfit", ""], ["Hands", "Gloves", ""], ["Legs", "Pants", ""],
		["Feet", "Footwear", ""], ["Back / cape", "Cape", ""]]],
	["Extra pieces", [["Belt", "Belt", ""], ["Accessories", "Accessories", ""]]],
]

## Dragon's Dogma 2's character screen. Its armour comes in parts: a "tops" item is body + arms + belt +
## waist pieces (…_bd / _am / _bt / _wb) and "pants" are legs + leg wrap (…_lg / _wl); each item's
## parts form an outfit set so a whole piece of armour goes on at once.
const DD2_LAYOUT := [
	["Appearance", [["Head", "Head", ""], ["Hair", "Hair", ""], ["Beard", "Beard", ""], ["Eyebrows", "Eyebrows", ""]]],
	["Equipment", [["Helmet", "Headwear", ""], ["Face", "Facewear", ""], ["Body armour", "Outfit", ""], ["Arms", "Arms", ""],
		["Belt", "Belt", ""], ["Waist", "Waist", ""], ["Legs", "Pants", ""], ["Leg wrap", "Skirt", ""], ["Cloak", "Cape", ""],
		["Underwear", "Underwear", ""], ["Backpack", "Back", ""]]],
	["Weapons", [["Right hand", "Weapon", ""], ["Left hand", "Off hand", ""]]],
]
## character/wp/wpNN: weapon kinds (worked out from their shapes: length / width of each family)
const DD2_WEAPONS := {"wp00": "Sword", "wp01": "Shield", "wp02": "Greatsword", "wp03": "Dagger", "wp04": "Bow",
	"wp05": "Magick bow", "wp06": "Staff", "wp07": "Weapon type 07", "wp08": "Archistaff", "wp09": "Duospear",
	"wp10": "Censer", "wp11": "Arrow"}
const DD2_PARTS := {"tops": {"bd": "Outfit", "am": "Arms", "bt": "Belt", "wb": "Waist"},
	"pants": {"lg": "Pants", "wl": "Skirt"}}
const DD2_KINDS := {"helm": "Headwear", "facewear": "Facewear", "mantle": "Cape", "underwear": "Underwear", "backpack": "Back"}


## One Dragon's Dogma 2 character-creator piece from character/_kit/… ({} = not a piece).
## "sex" is "M", "F" or "" (fits both).
static func dd2_piece(path: String) -> Dictionary:
	var low := path.replace("\\", "/").to_lower()
	var wi := low.find("/character/wp/")
	if wi >= 0 and low.ends_with(".glb"):
		var fam := low.substr(wi + 14).get_slice("/", 0)
		if not DD2_WEAPONS.has(fam):
			return {}
		var wnum := path.get_file().get_basename().get_slice("_", 1)
		var kind: String = DD2_WEAPONS[fam]
		var wslot := "Off hand" if fam in ["wp01", "wp03"] else "Weapon"
		return {"race": "", "sex": "", "slot": wslot, "label": "%s %s" % [kind, wnum], "set": "", "path": path, "cat": ""}
	var ki := low.find("/character/_kit/")
	if ki < 0 or not low.ends_with(".glb"):
		return {}
	var rel := low.substr(ki + 16)
	var lb := path.get_file().get_basename().to_lower()
	if lb.contains("blendtarget"):
		return {}
	# Beastren: their own faces (head_6xx) and "_beast" versions of helmets / face gear that fit the muzzle
	var race := ""
	if lb.ends_with("_beast"):
		race = "DD2B"
		lb = lb.trim_suffix("_beast")
	var t := lb.split("_", false)
	if t.size() < 2:
		return {}
	var sex := ""
	if t[t.size() - 1] in ["m", "f"]:
		sex = t[t.size() - 1].to_upper()
	var num: String = t[1]
	var slot := ""
	var label := ""
	var set_name := ""
	if rel.begins_with("body/"):
		slot = "Body"
		label = "Body " + num
		# body_8xx = the shared body mesh wearing a Beastren fur skin
		race = "DD2B" if num.begins_with("8") else "DD2"
	elif rel.begins_with("head/"):
		slot = "Head"
		label = "Face " + num
		# the 8xx faces are the Beastren ones (their own, larger head mesh: muzzle and ears)
		race = "DD2B" if num.begins_with("8") else "DD2"
	elif rel.begins_with("hair/"):
		slot = "Hair"
		label = "Hair " + num
	elif rel.begins_with("beard/"):
		slot = "Beard"
		label = "Beard " + num
	elif rel.begins_with("eyebrows/"):
		slot = "Eyebrows"
		label = "Eyebrows " + num
	elif rel.begins_with("_equipment/"):
		var kind: String = t[0]
		if DD2_PARTS.has(kind):
			if t.size() < 3:
				return {}
			slot = (DD2_PARTS[kind] as Dictionary).get(t[2], "")
			set_name = "%s %s" % [kind.capitalize(), num]
			label = set_name
		elif DD2_KINDS.has(kind):
			slot = DD2_KINDS[kind]
			label = "%s %s" % [kind.capitalize(), num]
	if slot == "":
		return {}
	# race "" = fits both humans and Beastren (same body and skeleton)
	return {"race": race, "sex": sex, "slot": slot, "label": label, "set": set_name, "path": path, "cat": ""}


## Hogwarts Legacy's wardrobe (RiggedObjects/Characters/Human): appearance, then the gear slots.
## "Full outfits" are the game's combined costumes (one mesh for the whole outfit).
const HL_LAYOUT := [
	["Appearance", [["Head", "Head", ""], ["Hair", "Hair", ""], ["Facial hair", "Beard", ""], ["Arms / sleeves", "Arms", ""]]],
	["Equipment", [["Hat", "Headwear", ""], ["Upper", "Outfit", "!CMB"], ["Robe", "Cape", ""], ["Lower", "Pants", ""],
		["Socks", "Underwear", ""], ["Shoes", "Footwear", ""], ["Gloves", "Gloves", ""], ["Glasses / mask", "Facewear", ""],
		["Scarf", "Neck", ""]]],
	["Full outfits", [["Outfit", "Outfit", "CMB"]]],
	["Extra pieces", [["Accessories", "Accessories", ""]]],
]
const HL_CLOTHING := {"upper": "Outfit", "lower": "Pants", "robe": "Cape", "shoes": "Footwear", "socks": "Underwear",
	"hat": "Headwear", "combined": "Outfit"}
const HL_ACCESSORY := {"glasses": "Facewear", "mask": "Facewear", "gloves": "Gloves", "scarf": "Neck"}


## One Hogwarts Legacy character piece ({} = not a piece). "sex" is "M", "F" or "" (both).
static func hl_piece(path: String) -> Dictionary:
	var low := path.replace("\\", "/").to_lower()
	var ci := low.find("/characters/human/")
	if ci < 0 or not low.ends_with(".glb"):
		return {}
	var rel := low.substr(ci + 18)
	var parts := rel.split("/")
	if parts.size() < 3:
		return {}
	var lb := path.get_file().get_basename().to_lower()
	if lb.contains("_lod") or lb.contains("headless") or lb.contains("physics"):
		return {}
	var sex := ""
	var rx := _re("(^|[/_])(y|a|o)?(f|m)(?=[/_]|$)")
	var mm := rx.search(rel.substr(0, rel.length() - lb.length() - 4) + "/")
	if mm:
		sex = mm.get_string(3).to_upper()
	var top: String = parts[0]
	var item: String = parts[parts.size() - 2]
	var nice := item.replace("ava_", "").replace("npc_", "").replace("_", " ").capitalize()
	var variant := ""
	var vi := lb.rfind("_master")
	if vi >= 0 and vi + 7 < lb.length():
		variant = " " + lb.substr(vi + 7).replace("_", " ").strip_edges().capitalize()
	var slot := ""
	var cat := ""
	match top:
		"body":
			if not parts[1].begins_with("arms"):
				return {}
			slot = "Arms"
			if lb.ends_with("_master"):
				slot = "Body"
		"heads":
			slot = "Head"
		"hair":
			slot = "Hair"
		"facial_hair":
			slot = "Beard"
			sex = "M"
		"clothing":
			var kind: String = parts[1].get_slice("_", 0)
			if kind == "accessory":
				var ak: String = parts[2].get_slice("_", 0) if parts.size() > 3 else ""
				slot = HL_ACCESSORY.get(ak, "Accessories")
				item = parts[parts.size() - 2]
			else:
				slot = HL_CLOTHING.get(kind, "")
				if kind == "combined":
					cat = "CMB"
		_:
			return {}
	if slot == "":
		return {}
	var label := (nice + variant).strip_edges()
	if slot == "Body":
		label = "Bare arms " + nice
	return {"race": "HL", "sex": sex, "slot": slot, "label": label, "set": "", "path": path, "cat": cat}


## Which equipment slot a Dune clothing material belongs to, from its name
## (ML_Char_Clothing_Atre_Scout01_Gloves_Male -> "Gloves"); "" = not a clothing part (sim proxies,
## the body copy some outfits carry).
const DUNE_PART_WORDS := {
	"helmet": "Headwear", "hood": "Headwear", "mask": "Headwear", "hat": "Headwear", "headwear": "Headwear",
	"head": "Headwear", "headwrap": "Headwear", "turban": "Headwear", "visor": "Headwear", "wrap": "Headwear",
	"cap": "Headwear", "blindfold": "Headwear", "lenses": "Headwear", "headscarf": "Headwear", "goggles": "Headwear",
	"cape": "Cape", "cloak": "Cape", "scarf": "Cape", "cappa": "Cape", "mantle": "Cape", "poncho": "Cape",
	"gloves": "Gloves", "glove": "Gloves", "hands": "Gloves", "gauntlets": "Gloves",
	"shoes": "Footwear", "boots": "Footwear", "boot": "Footwear", "feet": "Footwear",
	"bottom": "Pants", "pants": "Pants", "pant": "Pants", "legs": "Pants", "bot": "Pants", "skirt": "Pants",
	"kneepads": "Pants", "trousers": "Pants",
	"belt": "Belt",
	"top": "Outfit", "torso": "Outfit", "jacket": "Outfit", "jacketextension": "Outfit", "coat": "Outfit",
	"suit": "Outfit", "body": "Outfit", "shirt": "Outfit", "vest": "Outfit", "upperbody": "Outfit",
	"clothes": "Outfit", "sweater": "Outfit", "straps": "Outfit", "shoulder": "Outfit", "shoulderpads": "Outfit",
	"cloth": "Outfit", "dress": "Outfit", "clothing": "Outfit",
	"bag": "Accessories", "jewelry": "Accessories", "kit": "Accessories", "accessories": "Accessories", "pouch": "Accessories",
}


static func dune_part_slot(mat_name: String) -> String:
	var low := mat_name.to_lower()
	if low.contains("simproxy") or low.contains("invisible") or low.begins_with("dummy") or low.contains("clipping"):
		return ""
	if low.contains("_char_body_") or low.contains("_skin") or low.contains("body_cc"):
		return ""
	var t := low.split("_", false)
	for i in range(t.size() - 1, 0, -1):
		var w: String = t[i]
		while w.length() > 1 and w[w.length() - 1] >= "0" and w[w.length() - 1] <= "9":
			w = w.substr(0, w.length() - 1)
		if DUNE_PART_WORDS.has(w):
			return DUNE_PART_WORDS[w]
	return "Outfit"


## Sex of a Dune character file from its name: "M", "F" or "" (both).
static func dune_sex(base: String) -> String:
	var t := base.to_lower().split("_", false)
	for i in range(t.size() - 1, -1, -1):
		var w: String = t[i]
		while w.length() > 1 and w[w.length() - 1] >= "0" and w[w.length() - 1] <= "9":
			w = w.substr(0, w.length() - 1)
		if w in ["male", "m"]:
			return "M"
		if w in ["female", "f"]:
			return "F"
	return ""


static func generic_layout() -> Array:
	var rows := []
	for s in SLOTS:
		rows.append([s[0], s[0], ""])
	return [["Pieces", rows]]


static func filter_cat(pieces: Array, cat: String) -> Array:
	if cat == "":
		return pieces
	var out := []
	for p in pieces:
		var c := String(p.get("cat", ""))
		if (cat.begins_with("!") and c != cat.substr(1)) or (not cat.begins_with("!") and c == cat):
			out.append(p)
	return out


## Races that can be built, in display order: [[race code, label]]
static func races(kits: Dictionary, keys: Array) -> Array:
	var seen := {}
	var out := []
	for k in keys:
		var r := race_of(k)
		if seen.has(r):
			continue
		seen[r] = true
		var nm: String = RACES.get(r, "")
		if r.begins_with("CHD_"):
			nm = "Child " + RACES.get(r.substr(4), r.substr(4).capitalize())
		if nm == "":
			nm = r.capitalize()
		out.append([r, nm])
	out.sort_custom(func(a, b) -> bool:
		var ca := String(a[0]).begins_with("CHD_")
		var cb := String(b[0]).begins_with("CHD_")
		if ca != cb:
			return cb
		return String(a[1]).naturalnocasecmp_to(b[1]) < 0)
	return out


static func race_of(key: String) -> String:
	var parts := key.split("_")
	return "_".join(parts.slice(0, parts.size() - 1))


static func sex_of(key: String) -> String:
	return key.split("_")[-1]



## The Blood of Dawnwalker (Characters/Humans, Heads, Kobold, Undead). Characters are made of
## pieces named SK_<group>_<who>_<part>_<variant> (SK_HMA_Coen_Torso_A): a full or split bare
## body (Bodies/Body, BodyTorso, BodyLegs, BodyHands, BodyFeet), a head, hair and garments. Every
## piece is exported in place on one shared skeleton, so any mix fits.
const DW_LAYOUT := [
	["Appearance", [["Full body", "Body", ""], ["Head", "Head", ""], ["Hair", "Hair", ""], ["Beard", "Beard", ""],
		["Moustache", "Facewear", ""], ["Eyebrows", "Eyebrows", ""]]],
	["Equipment", [["Headgear", "Headwear", ""], ["Torso", "Outfit", ""], ["Wristgear", "Gloves", ""], ["Legs", "Pants", ""],
		["Feet", "Footwear", ""]]],
	["Bare skin (worn under clothes)", [["Torso", "Arms", ""], ["Legs", "Waist", ""], ["Hands", "Hands", ""], ["Feet", "Back", ""]]],
]
const DW_FOLDERS := [["bodies/bodytorso/", "Arms"], ["bodies/bodylegs/", "Waist"], ["bodies/bodyhands/", "Hands"],
	["bodies/bodyfeet/", "Back"], ["bodies/body/", "Body"], ["garments/torso/", "Outfit"], ["garments/legs/", "Pants"],
	["garments/feet/", "Footwear"], ["garments/headgear/", "Headwear"], ["garments/wristgear/", "Gloves"],
	["hair/beards/", "Beard"], ["hair/moustache/", "Facewear"], ["hair/eyebrows/", "Eyebrows"], ["hair/", "Hair"]]
const DW_PART_WORDS := ["body", "bodytorso", "bodylegs", "bodyhands", "bodyfeet", "torso", "legs", "feet", "headgear",
	"wristgear", "hair", "haircuts", "beards", "beard", "eyebrows", "moustache", "head"]
## Bare-skin slots, and the clothing slot that covers each
const DW_SKIN := {"Arms": "Outfit", "Waist": "Pants", "Back": "Footwear", "Hands": ""}


static func _dw_pretty(w: String) -> String:
	return _re("(?<=[a-z])(?=[A-Z0-9])").sub(w, " ", true)


## One Dawnwalker character piece ({} = not a piece). "who" is the character / group it was made for.
static func dw_piece(path: String) -> Dictionary:
	var low := path.replace("\\", "/").to_lower()
	var ci := low.find("/characters/")
	if ci < 0 or not low.ends_with(".glb"):
		return {}
	var rel := low.substr(ci + 12)
	var top := rel.get_slice("/", 0)
	var race := ""
	match top:
		"humans", "heads":
			race = "DW"
		"kobold", "koboldmutant":
			race = "DWK"
		"undead":
			race = "DWU"
		_:
			return {}
	var base := path.get_file().get_basename()
	var lb := base.to_lower()
	for w in ["censored", "_old", "_render", "_posed", "lod0_mesh", "dismemberment", "rbf_"]:
		if lb.contains(w):
			return {}
	if not lb.begins_with("sk_"):
		return {}   # SM_ = static props (posed corpses), not wearable pieces
	var sub := rel.substr(top.length() + 1)
	var slot := ""
	if top == "heads" or (top == "undead" and lb.contains("_head_")):
		slot = "Head"
	else:
		for f in DW_FOLDERS:
			if sub.begins_with(String(f[0])) or rel.contains("/" + String(f[0])):
				slot = f[1]
				break
	if slot == "":
		return {}
	var t := Array(base.split("_", false)).slice(1)
	if t.is_empty():
		return {}
	var grp := String(t[0]).to_upper()
	var sex := "M"
	if grp.begins_with("HF") or grp in ["XAN", "UFA"]:
		sex = "F"
	elif grp.begins_with("HK"):
		sex = "CHD"
	var pi := -1
	for i in range(1, t.size()):
		if String(t[i]).to_lower() in DW_PART_WORDS:
			pi = i
			break
	var who := "Common"
	if pi > 1:
		who = String(t[1])
	elif pi < 0 and t.size() > 1:
		who = String(t[1])
	var variant := " ".join(PackedStringArray(t.slice(pi + 1))) if pi >= 0 else ""
	var label := (_dw_pretty(who) + " " + variant).strip_edges()
	var set_name := label if slot in ["Outfit", "Pants", "Footwear", "Gloves", "Headwear"] else ""
	return {"key": race + "_" + sex, "race": race, "sex": sex, "slot": slot, "label": label, "set": set_name,
		"path": path, "cat": "", "who": who, "variant": variant}


## Whole game characters for a kit: {name: {slot: path}} — the character's head, hair, own body and
## first outfit (variant A), with the shared bare-skin pieces under the parts the outfit leaves bare.
static func dw_characters(kits: Dictionary, key: String) -> Dictionary:
	if not kits.has(key):
		return {}
	var slots: Dictionary = kits[key].slots
	var by_who := {}
	for slot in slots:
		for p in slots[slot]:
			var who := String(p.get("who", ""))
			if who == "" or who == "Common" or who.to_lower() in ["villager", "commoner", "citizen", "children"]:
				continue
			if not by_who.has(who):
				by_who[who] = {}
			var cur = by_who[who].get(slot)
			# variant A (or no variant) first
			var rank := 0 if String(p.get("variant", "")) in ["A", ""] else 1
			if cur == null or rank < int(cur[0]):
				by_who[who][slot] = [rank, p.path]
	var out := {}
	for who in by_who:
		var d: Dictionary = by_who[who]
		if not (d.has("Head") or d.has("Body")):
			continue
		var build := {}
		for slot in d:
			build[slot] = d[slot][1]
		var dressed := build.has("Outfit") or build.has("Pants")
		if dressed:
			build.erase("Body")
			for sk in DW_SKIN:
				var cover: String = DW_SKIN[sk]
				if cover != "" and build.has(cover):
					build.erase(sk)   # covered by clothes: no skin under it to poke through
					continue
				if build.has(sk):
					continue
				for p in slots.get(sk, []):
					if String(p.get("who", "")) == "Common":
						build[sk] = p.path
						break
		elif not build.has("Body"):
			for sk in DW_SKIN:
				if not build.has(sk):
					for p in slots.get(sk, []):
						if String(p.get("who", "")) == "Common":
							build[sk] = p.path
							break
		out[_dw_pretty(who)] = build
	return out



## Crimson Desert (character/model/1_pc = player bodies, 3_npc = NPC outfits). Every piece of a body
## type is skinned to the same full skeleton and exported in place, so any mix fits. NPC outfits
## (3_npc/1_nhm) use the player body of the same type (1_pc/1_phm), so they share one kit.
const CD_LAYOUT := [
	["Appearance", [["Body", "Body", ""], ["Head", "Head", ""], ["Hair", "Hair", ""], ["Beard", "Beard", ""],
		["Eyebrows", "Eyebrows", ""], ["Face extras", "Facewear", ""]]],
	["Equipment", [["Helmet", "Headwear", ""], ["Shirt / vest", "Outfit", ""], ["Jacket", "Arms", ""],
		["Shoulders", "Shoulders", ""], ["Gloves", "Gloves", ""], ["Belt", "Belt", ""], ["Legs", "Pants", ""],
		["Boots", "Footwear", ""], ["Cloak", "Cape", ""]]],
	["Extra pieces", [["Accessories", "Accessories", ""]]],
]
const CD_ARMOR := {"9_upperbody": "Outfit", "10_lowerbody": "Pants", "11_hand": "Gloves", "12_foot": "Footwear",
	"13_hel": "Headwear", "14_sho": "Shoulders", "15_vest": "Outfit", "16_jacket": "Arms", "17_belt": "Belt",
	"18_acc": "Accessories", "19_cloak": "Cape"}
const CD_BODIES := {"hm": "M", "hw": "F"}


## One Crimson Desert character piece ({} = not a piece).
static func cd_piece(path: String) -> Dictionary:
	var low := path.replace("\\", "/").to_lower()
	var ci := low.find("/character/model/")
	if ci < 0 or not low.ends_with(".glb"):
		return {}
	var parts := low.substr(ci + 17).split("/")
	if parts.size() < 3 or not (parts[0] in ["1_pc", "3_npc"]):
		return {}
	var body := parts[1].get_slice("_", 1)   # "phm" / "nhm"
	if body.length() < 2:
		return {}
	var sex: String = CD_BODIES.get(body.substr(1), "")
	if sex == "":
		return {}   # other body types (not human) aren't in the creator yet
	var base := path.get_file().get_basename()
	var lb := base.to_lower()
	if lb.contains("_dm0") or lb.contains("_lod"):
		return {}   # damaged / LOD copies
	var slot := ""
	var region := ""
	var sub: String = parts[2]
	if sub == "nude":
		slot = "Body"
	elif sub == "head" and parts.size() > 3:
		match parts[3]:
			"head":
				slot = "Head"
			"hair":
				slot = "Hair"
			"beard":
				slot = "Beard"
			"head_sub":
				slot = "Eyebrows" if lb.contains("eyebrow") else "Facewear"
	elif sub.begins_with("armor") and parts.size() > 3:
		slot = CD_ARMOR.get(parts[3], "")
		if sub != "armor":
			region = sub.trim_prefix("armor_").capitalize() + " "
	if slot == "":
		return {}
	var label := lb.trim_prefix("cd_").replace("_", " ")
	for w in ["phm 00 ", "phw 00 ", "nhm 00 ", "nhw 00 ", "phm ", "phw ", "nhm ", "nhw "]:
		if label.begins_with(w):
			label = label.substr(w.length())
			break
	if parts[0] == "3_npc":
		label = "NPC " + region + label
	return {"key": "CDH_" + sex, "race": "CDH", "sex": sex, "slot": slot, "label": label.strip_edges(), "set": "",
		"path": path, "cat": ""}
