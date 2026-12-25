"""Generate placeholder SurvivalCharacter assets.

Creates, for every SurvivalCharacter item:
  - item data (.tres) in SurvivalCharacter/ItemData/
  - placeholder 3D scene (.tscn) in Clothing / Gear / Tools
  - crafting recipe (.tres) in SurvivalCharacter/ItemData/Recipes/
  - placeholder icon (512x512 PNG, transparent) in SurvivalCharacter/Icons/
  - prop material resources in SurvivalCharacter/Materials/
Also writes SurvivalCharacter/ASSET_PROMPTS.md with generator prompts.

Run from the project root:  python SurvivalCharacter/_tools/generate_placeholder_assets.py
Nothing outside SurvivalCharacter/ is written.
"""
import os
from PIL import Image, ImageDraw, ImageFilter

ROOT = "SurvivalCharacter"
SS = 2  # supersampling factor for icons
SIZE = 512

# ---------------------------------------------------------------- item table
# id, name, category, equip_slot, warmth, protection, weight, durability, storage, recipe ingredients
CLOTHING = [
    ("beanie", "Beanie", "head", 8, 0, 0.15, 80, 0, {"cloth": 4}),
    ("helmet", "Helmet", "head", 2, 18, 0.9, 200, 0, {"metal": 4, "leather": 2}),
    ("hood", "Hood", "head", 5, 1, 0.3, 70, 0, {"cloth": 3, "leather": 1}),
    ("headlamp", "Headlamp", "head", 0, 0, 0.25, 60, 0, {"metal": 1, "cloth": 1}),
    ("tshirt", "T-Shirt", "torso", 2, 0, 0.2, 50, 0, {"cloth": 3}),
    ("fur_coat", "Fur Coat", "torso", 25, 4, 1.8, 150, 0, {"cloth": 4, "leather": 6}),
    ("rain_jacket", "Rain Jacket", "torso", 6, 2, 0.6, 120, 0, {"cloth": 5, "leather": 2}),
    ("armor_vest", "Armor Vest", "torso", 3, 22, 2.2, 250, 0, {"metal": 6, "leather": 4, "cloth": 2}),
    ("shoulder_armor", "Shoulder Armor", "shoulders", 0, 12, 1.0, 180, 0, {"metal": 3, "leather": 2}),
    ("gloves", "Gloves", "hands", 6, 1, 0.2, 80, 0, {"cloth": 2, "leather": 1}),
    ("forearm_guards", "Forearm Guards", "forearms", 0, 8, 0.6, 150, 0, {"metal": 2, "leather": 2}),
    ("leg_armor", "Leg Armor", "leg_armor", 0, 16, 1.8, 220, 0, {"metal": 5, "leather": 3}),
    ("knee_pads", "Knee Pads", "knees", 0, 8, 0.5, 160, 0, {"metal": 2, "leather": 2}),
    ("cargo_pants", "Cargo Pants", "legs", 6, 1, 0.6, 110, 4, {"cloth": 6, "leather": 2}),
    ("leather_pants", "Leather Pants", "legs", 10, 4, 1.1, 140, 0, {"leather": 6, "cloth": 1}),
    ("hiking_boots", "Hiking Boots", "feet", 7, 2, 0.9, 130, 0, {"leather": 4, "cloth": 1}),
    ("winter_boots", "Winter Boots", "feet", 16, 3, 1.4, 150, 0, {"leather": 6, "cloth": 3}),
]

GEAR = [
    ("small_backpack", "Small Backpack", "back", 2, 0, 1.2, 100, 32, {"cloth": 6, "leather": 2}),
    ("medium_backpack", "Medium Backpack", "back", 2, 0, 1.8, 120, 48, {"cloth": 8, "leather": 4}),
    ("large_backpack", "Large Backpack", "back", 2, 0, 2.6, 140, 64, {"cloth": 10, "leather": 6, "wood": 2}),
    ("sleeping_bag", "Sleeping Bag", "bedroll", 20, 0, 2.0, 100, 0, {"cloth": 8, "leather": 2}),
    ("belt", "Belt", "waist", 0, 0, 0.3, 90, 0, {"leather": 3}),
    ("knife_sheath", "Knife Sheath", "sheath", 0, 0, 0.2, 80, 0, {"leather": 2}),
    ("water_bottle", "Water Bottle", "bottle", 0, 0, 0.4, 100, 0, {"leather": 2, "metal": 1}),
    ("tool_pouch", "Tool Pouch", "pouch", 0, 0, 0.5, 100, 4, {"leather": 4, "cloth": 2}),
]

TOOLS = [
    ("axe", "Axe", "Tool", "right_hand", 0, 0, 2.2, 250, 0, {"wood": 3, "metal": 2, "leather": 1}),
    ("pickaxe", "Pickaxe", "Tool", "right_hand", 0, 0, 2.8, 220, 0, {"wood": 3, "metal": 3, "leather": 1}),
    ("knife", "Knife", "Weapon", "right_hand", 0, 0, 0.4, 120, 0, {"metal": 2, "wood": 1, "leather": 1}),
    ("hammer", "Hammer", "Tool", "right_hand", 0, 0, 1.4, 200, 0, {"wood": 2, "metal": 2}),
    ("saw", "Saw", "Tool", "right_hand", 0, 0, 1.0, 180, 0, {"metal": 3, "wood": 1, "leather": 1}),
    ("fishing_rod", "Fishing Rod", "Tool", "right_hand", 0, 0, 0.8, 80, 0, {"wood": 2, "cloth": 1, "metal": 1}),
    ("bow", "Bow", "Weapon", "right_hand", 0, 0, 1.2, 100, 0, {"wood": 3, "cloth": 2, "leather": 1}),
    ("spear", "Spear", "Weapon", "right_hand", 0, 0, 1.6, 110, 0, {"wood": 2, "metal": 1, "leather": 1}),
    ("torch", "Torch", "Tool", "right_hand", 0, 0, 1.0, 60, 0, {"wood": 1, "cloth": 1}),
]

MATERIALS = [
    ("wood", "Wood", 32, 1.2, "Timber from fallen branches. Used for shafts, handles and frames."),
    ("stone", "Stone", 32, 1.0, "Rough stone. Used for heads, weights and sharpened edges."),
    ("cloth", "Cloth", 64, 0.1, "Woven fabric. Used for clothing, packs and bindings."),
    ("leather", "Leather", 32, 0.3, "Cured hide. Used for straps, soles, sheaths and armour."),
    ("metal", "Metal", 32, 0.8, "Scrap metal. Used for blades, heads and fittings."),
]

# Placeholder mesh per item: (primitive, mesh_params, material, offset, rotation_deg, scale)
def _capsule(r, h):
    return ("CapsuleMesh", {"radius": r, "height": h})


def _box(x, y, z):
    return ("BoxMesh", {"size": (x, y, z)})


def _cyl(rt, rb, h):
    return ("CylinderMesh", {"top_radius": rt, "bottom_radius": rb, "height": h})


def _sphere(r):
    return ("SphereMesh", {"radius": r, "height": r * 2})


SHAPE = {
    # clothing
    "beanie": (_capsule(0.115, 0.2), "prop_cloth", (0, 0.0, 0), (0, 0, 0)),
    "helmet": (_sphere(0.15), "prop_metal", (0, 0.02, 0), (0, 0, 0)),
    "hood": (_sphere(0.14), "prop_cloth_dark", (0, -0.01, 0.02), (0, 0, 0)),
    "headlamp": (_box(0.07, 0.05, 0.04), "prop_glow", (0, 0.0, -0.02), (0, 0, 0)),
    "tshirt": (_capsule(0.2, 0.52), "prop_cloth", (0, 0.03, 0), (0, 0, 0)),
    "fur_coat": (_capsule(0.21, 0.62), "prop_fur", (0, -0.02, 0.01), (0, 0, 0)),
    "rain_jacket": (_capsule(0.21, 0.6), "prop_cloth_dark", (0, 0.0, 0.01), (0, 0, 0)),
    "armor_vest": (_box(0.34, 0.38, 0.2), "prop_metal", (0, 0.02, -0.01), (0, 0, 0)),
    "gloves": (_box(0.09, 0.16, 0.12), "prop_leather", (0, -0.04, 0), (0, 0, 0)),
    "cargo_pants": [
        (_cyl(0.095, 0.09, 0.72), "prop_cloth_dark", (-0.1, -0.34, 0), (0, 0, 0)),
        (_cyl(0.095, 0.09, 0.72), "prop_cloth_dark", (0.1, -0.34, 0), (0, 0, 0)),
    ],
    "leather_pants": [
        (_cyl(0.095, 0.09, 0.72), "prop_leather", (-0.1, -0.34, 0), (0, 0, 0)),
        (_cyl(0.095, 0.09, 0.72), "prop_leather", (0.1, -0.34, 0), (0, 0, 0)),
    ],
    "hiking_boots": (_box(0.11, 0.14, 0.26), "prop_leather", (0, -0.03, -0.02), (0, 0, 0)),
    "winter_boots": (_box(0.12, 0.19, 0.27), "prop_fur", (0, -0.01, -0.02), (0, 0, 0)),
    # gear
    "small_backpack": (_box(0.26, 0.3, 0.12), "prop_cloth", (0, 0, 0), (0, 0, 0)),
    "medium_backpack": (_box(0.3, 0.34, 0.15), "prop_cloth_dark", (0, 0, 0), (0, 0, 0)),
    "large_backpack": (_box(0.34, 0.4, 0.18), "prop_cloth", (0, 0, 0), (0, 0, 0)),
    "sleeping_bag": (_cyl(0.09, 0.09, 0.5), "prop_cloth_dark", (0, 0.02, 0), (0, 0, 90)),
    "belt": (_cyl(0.24, 0.24, 0.05), "prop_leather", (0, 0.0, 0), (0, 0, 0)),
    "knife_sheath": (_box(0.05, 0.26, 0.05), "prop_leather", (0, 0, 0), (0, 0, 0)),
    "water_bottle": (_cyl(0.045, 0.05, 0.26), "prop_metal", (0, 0, 0), (0, 0, 0)),
    "tool_pouch": (_box(0.16, 0.14, 0.09), "prop_leather", (0, 0, 0), (0, 0, 0)),
    # tools
    "axe": (_box(0.28, 0.1, 0.03), "prop_metal", (0, 0.34, -0.02), (0, 0, 0)),
    "pickaxe": (_box(0.34, 0.06, 0.04), "prop_metal", (0, 0.34, -0.02), (0, 0, 0)),
    "knife": (_box(0.05, 0.24, 0.02), "prop_metal", (0, 0.16, -0.02), (0, 0, 0)),
    "hammer": (_box(0.16, 0.09, 0.09), "prop_metal", (0, 0.34, -0.02), (0, 0, 0)),
    "saw": (_box(0.05, 0.4, 0.02), "prop_metal", (0, 0.22, -0.02), (0, 0, 0)),
    "fishing_rod": (_cyl(0.012, 0.018, 0.9), "prop_wood", (0, 0.25, -0.02), (0, 0, 0)),
    "bow": (_cyl(0.02, 0.02, 0.9), "prop_wood", (0, 0.25, -0.02), (0, 0, 0)),
    "spear": (_cyl(0.018, 0.02, 1.1), "prop_wood", (0, 0.35, -0.02), (0, 0, 0)),
    "torch": (_cyl(0.022, 0.028, 0.5), "prop_wood", (0, 0.2, -0.02), (0, 0, 0)),
}

# Items whose scene is written by generate_armor_pieces.py (fitted OBJ armor shells).
ARMOR_SCENE_ITEMS = {
    "helmet", "armor_vest", "shoulder_armor", "forearm_guards", "gloves",
    "leg_armor", "knee_pads", "hiking_boots", "winter_boots",
}

# Clothing with primitive parts mounted on their own bones:
# id -> [(bone, offset from bone origin in character space, (primitive, material)), ...]
PART_SHAPES = {
    "cargo_pants": [
        ("LeftUpLeg", (0.0247, -0.198, 0.0427), (_cyl(0.112, 0.112, 0.42), "prop_cloth_dark")),
        ("RightUpLeg", (-0.0223, -0.1988, 0.0427), (_cyl(0.112, 0.112, 0.42), "prop_cloth_dark")),
    ],
    "leather_pants": [
        ("LeftUpLeg", (0.0247, -0.198, 0.0427), (_cyl(0.112, 0.112, 0.42), "prop_leather")),
        ("RightUpLeg", (-0.0223, -0.1988, 0.0427), (_cyl(0.112, 0.112, 0.42), "prop_leather")),
    ],
}

# Attach data: item -> (bones, offset metres in character space, rotation deg)
# Character space: +X = character left, +Y = up, +Z = front.
ATTACH = {
    "beanie": ("Head", (0, 0.13, 0.0), (0, 0, 0)),
    "helmet": ("Head", (0, 0.12, 0.0), (0, 0, 0)),
    "hood": ("Head", (0, 0.1, 0.03), (0, 0, 0)),
    "headlamp": ("Head", (0, 0.11, -0.09), (0, 0, 0)),
    "tshirt": ("Spine01", (0, 0.02, 0.0), (0, 0, 0)),
    "fur_coat": ("Spine01", (0, 0.0, 0.01), (0, 0, 0)),
    "rain_jacket": ("Spine01", (0, 0.0, 0.01), (0, 0, 0)),
    "armor_vest": ("Spine01", (0, 0.02, -0.02), (0, 0, 0)),
    "gloves": ("LeftHand,RightHand", (0, -0.05, 0.0), (0, 0, 0)),
    "cargo_pants": ("Hips", (0, -0.05, 0.0), (0, 0, 0)),
    "leather_pants": ("Hips", (0, -0.05, 0.0), (0, 0, 0)),
    "hiking_boots": ("LeftFoot,RightFoot", (0, -0.02, -0.02), (0, 0, 0)),
    "winter_boots": ("LeftFoot,RightFoot", (0, -0.02, -0.02), (0, 0, 0)),
    "small_backpack": ("Spine", (0, -0.02, 0.2), (0, 0, 0)),
    "medium_backpack": ("Spine", (0, -0.02, 0.22), (0, 0, 0)),
    "large_backpack": ("Spine", (0, -0.1, 0.21), (0, 0, 0)),
    "sleeping_bag": ("Spine", (0, -0.06, 0.26), (0, 0, 0)),
    "belt": ("Hips", (0, 0.05, 0.0), (0, 0, 0)),
    "knife_sheath": ("Hips", (0.17, -0.06, 0.03), (0, 0, 0)),
    "water_bottle": ("Hips", (-0.19, -0.02, 0.03), (0, 0, 0)),
    "tool_pouch": ("Hips", (0.19, -0.06, -0.02), (0, 0, 0)),
    "axe": ("RightHand", (0, -0.06, -0.02), (0, 0, 0)),
    "pickaxe": ("RightHand", (0, -0.06, -0.02), (0, 0, 0)),
    "knife": ("RightHand", (0, -0.06, -0.02), (0, 0, 0)),
    "hammer": ("RightHand", (0, -0.06, -0.02), (0, 0, 0)),
    "saw": ("RightHand", (0, -0.06, -0.02), (0, 0, 0)),
    "fishing_rod": ("RightHand", (0, -0.06, -0.02), (0, 0, 0)),
    "bow": ("RightHand", (0, -0.06, -0.02), (0, 0, 0)),
    "spear": ("RightHand", (0, -0.06, -0.02), (0, 0, 0)),
    "torch": ("RightHand", (0, -0.06, -0.02), (0, 0, 0)),
}
# Offsets above are authored in the old player space (+X right, +Z back).
# Convert them to character space so the inventory preview and the world agree.
for _item_id, (_bones, _off, _rot) in list(ATTACH.items()):
    ATTACH[_item_id] = (_bones, (-_off[0], _off[1], -_off[2]), (_rot[0], -_rot[2], -_rot[1]))
ATTACH.update({
    "shoulder_armor": ("LeftArm,RightArm", (0, 0, 0), (0, 0, 0)),
    "forearm_guards": ("LeftForeArm,RightForeArm", (0, 0, 0), (0, 0, 0)),
    "leg_armor": ("LeftUpLeg,RightUpLeg,LeftLeg,RightLeg", (0, 0, 0), (0, 0, 0)),
    "knee_pads": ("LeftLeg,RightLeg", (0, 0, 0), (0, 0, 0)),
})

FOLDER = {}
for row in CLOTHING:
    FOLDER[row[0]] = "Clothing"
for row in GEAR:
    FOLDER[row[0]] = "Gear"
for row in TOOLS:
    FOLDER[row[0]] = "Tools"


def ensure_dirs():
    for sub in ["Character", "Clothing", "Gear", "Tools", "Materials", "Textures", "Icons",
                "ItemData", "ItemData/Recipes"]:
        os.makedirs(os.path.join(ROOT, sub), exist_ok=True)


# ---------------------------------------------------------------- materials
PROP_MATERIALS = {
    "prop_cloth": ((0.27, 0.38, 0.24), 0.0, 0.85),
    "prop_cloth_dark": ((0.18, 0.26, 0.17), 0.0, 0.9),
    "prop_leather": ((0.42, 0.27, 0.16), 0.0, 0.7),
    "prop_fur": ((0.74, 0.62, 0.45), 0.0, 0.95),
    "prop_metal": ((0.55, 0.58, 0.62), 0.85, 0.35),
    "prop_wood": ((0.48, 0.33, 0.2), 0.0, 0.8),
    "prop_glow": ((1.0, 0.78, 0.35), 0.0, 0.4),
}


def write_prop_materials():
    for name, (col, metallic, rough) in PROP_MATERIALS.items():
        path = os.path.join(ROOT, "Materials", name + ".tres")
        emission = ""
        if name == "prop_glow":
            emission = "emission_enabled = true\nemission = Color(%f, %f, %f, 1)\nemission_energy_multiplier = 2.0\n" % col
        text = (
            '[gd_resource type="StandardMaterial3D" format=3]\n\n'
            "[resource]\n"
            'resource_name = "%s"\n'
            "albedo_color = Color(%f, %f, %f, 1)\n"
            "metallic = %f\n"
            "roughness = %f\n"
            "%s"
        ) % (name, col[0], col[1], col[2], metallic, rough, emission)
        open(path, "w", encoding="utf-8", newline="\n").write(text)


# ---------------------------------------------------------------- item data
def item_description(iid):
    desc = {
        "beanie": "A knitted wool cap. Keeps the head warm in cold wind.",
        "helmet": "A hard shell helmet. Protects the head from blows and falls.",
        "hood": "A cloth hood. Light cover against rain and wind.",
        "headlamp": "A strap-mounted lamp. Lights the way in the dark.",
        "tshirt": "A plain cotton shirt. Light and breathable.",
        "fur_coat": "A thick coat lined with fur. Very warm.",
        "rain_jacket": "A waxed shell jacket. Sheds rain and blocks wind.",
        "armor_vest": "A reinforced plate vest. Heavy protection for the torso.",
        "shoulder_armor": "Fitted steel shoulder plates. Guard the shoulders and upper arms.",
        "gloves": "Leather work gloves. Protect the hands and keep them warm.",
        "forearm_guards": "Steel forearm guards on leather straps. Block cuts and blows.",
        "leg_armor": "Fitted thigh and shin plates. Protect the legs on the trail.",
        "knee_pads": "Steel knee pads on leather straps. Protect the knees when kneeling.",
        "cargo_pants": "Sturdy pants with side pockets. Adds a little storage.",
        "leather_pants": "Tough leather pants. Resist thorns and scrapes.",
        "hiking_boots": "Firm ankle boots. Good grip on rough trails.",
        "winter_boots": "Insulated boots with a fur cuff. Warm and dry in snow.",
        "small_backpack": "A small pack. Adds 32 inventory slots when equipped.",
        "medium_backpack": "A medium pack. Adds 48 inventory slots when equipped.",
        "large_backpack": "A large expedition pack. Adds 64 inventory slots when equipped.",
        "sleeping_bag": "A rolled sleeping bag. Keeps the body warm at night.",
        "belt": "A leather belt. Carries small tools and pouches.",
        "knife_sheath": "A leather sheath. Holds a knife at the hip.",
        "water_bottle": "A metal canteen. Holds water for long trips.",
        "tool_pouch": "A leather pouch for small tools. Adds a little storage.",
        "axe": "A felling axe. Chops timber and clears branches.",
        "pickaxe": "A mining pick. Breaks rock and ore.",
        "knife": "A short steel knife. Cuts, carves and cuts hides.",
        "hammer": "A claw hammer. Drives nails and breaks stone.",
        "saw": "A hand saw. Cuts planks and logs.",
        "fishing_rod": "A simple rod with line and hook. Catches fish.",
        "bow": "A wooden hunting bow. Fires arrows from range.",
        "spear": "A wooden spear with a steel tip. For hunting and defence.",
        "torch": "A cloth-wrapped torch. Burns as a light source.",
    }
    return desc.get(iid, "SurvivalCharacter item.")


def all_items():
    out = []
    for iid, name, slot, warmth, prot, weight, dur, storage, recipe in CLOTHING:
        out.append(dict(id=iid, name=name, cat="Clothing", slot=slot, warmth=float(warmth),
                        prot=float(prot), weight=float(weight), dur=int(dur), storage=int(storage),
                        stack=1, recipe=recipe, folder="Clothing"))
    for iid, name, slot, warmth, prot, weight, dur, storage, recipe in GEAR:
        out.append(dict(id=iid, name=name, cat="Gear", slot=slot, warmth=float(warmth),
                        prot=float(prot), weight=float(weight), dur=int(dur), storage=int(storage),
                        stack=1, recipe=recipe, folder="Gear"))
    for iid, name, cat, slot, warmth, prot, weight, dur, storage, recipe in TOOLS:
        out.append(dict(id=iid, name=name, cat=cat, slot=slot, warmth=float(warmth),
                        prot=float(prot), weight=float(weight), dur=int(dur), storage=int(storage),
                        stack=1, recipe=recipe, folder="Tools"))
    for iid, name, stack, weight, desc in MATERIALS:
        out.append(dict(id=iid, name=name, cat="Resource", slot="", warmth=0.0, prot=0.0,
                        weight=float(weight), dur=0, storage=0, stack=int(stack), recipe=None,
                        folder="", desc=desc))
    return out


def item_path(iid):
    return "res://SurvivalCharacter/ItemData/%s.tres" % iid


def write_item(item):
    iid = item["id"]
    icon = "res://SurvivalCharacter/Icons/icon_%s.png" % iid
    model = ""
    if item["folder"]:
        model = "res://SurvivalCharacter/%s/%s.tscn" % (item["folder"], iid)
    desc = item.get("desc") or item_description(iid)
    lines = [
        '[gd_resource type="Resource" script_class="SurvivalItemResource" load_steps=4 format=3]',
        "",
        '[ext_resource type="Script" path="res://SurvivalCharacter/ItemData/survival_item.gd" id="1_script"]',
        '[ext_resource type="Texture2D" path="%s" id="2_icon"]' % icon,
        "",
        "[resource]",
        'script = ExtResource("1_script")',
        'item_id = "%s"' % iid,
        'name = "%s"' % item["name"],
        'description = "%s"' % desc,
        'icon = ExtResource("2_icon")',
        "max_stack = %d" % item["stack"],
        "weight = %s" % item["weight"],
        'category = "%s"' % item["cat"],
        'equip_slot = "%s"' % item["slot"],
        "warmth = %s" % item["warmth"],
        "protection = %s" % item["prot"],
        "durability = %d" % item["dur"],
        "storage_space = %d" % item["storage"],
        'model_scene = "%s"' % model,
        "",
    ]
    open(os.path.join(ROOT, "ItemData", iid + ".tres"), "w", encoding="utf-8", newline="\n").write("\n".join(lines))


# ---------------------------------------------------------------- placeholder 3D scenes
def _part_scene_prompt(item, bones):
    return ("3D model: %s for a third-person survival character. Worn on bones %s. "
            "Modular armor, PBR, game-ready, matches the SurvivalCharacter style. "
            "Replace SurvivalCharacter/%s/%s.tscn." % (item["name"], bones, item["folder"], iid_safe(item))).replace('"', "'")


def iid_safe(item):
    return item["id"]


def write_part_scene(item):
    """Clothing with primitive parts, each mounted on its own bone."""
    iid = item["id"]
    parts = PART_SHAPES[iid]
    bones = ",".join(p[0] for p in parts)
    prompt = _part_scene_prompt(item, bones)

    def fmt_vec(v):
        return "(%s, %s, %s)" % v

    lines = ['[gd_scene load_steps=%d format=3]' % (1 + len(parts) * 2), ""]
    for n, (_bone, _off, (_prim, mat)) in enumerate(parts):
        lines.append('[ext_resource type="Material" path="res://SurvivalCharacter/Materials/%s.tres" id="mat_%d"]' % (mat, n))
    lines.append("")
    for n, (_bone, _off, (prim, _mat)) in enumerate(parts):
        mesh_type, params = prim
        lines.append('[sub_resource type="%s" id="mesh_%d"]' % (mesh_type, n))
        for k, v in params.items():
            if isinstance(v, tuple):
                lines.append("%s = Vector3(%s, %s, %s)" % (k, v[0], v[1], v[2]))
            else:
                lines.append("%s = %s" % (k, v))
        lines.append("")
    lines += [
        '[node name="PLACEHOLDER_%s" type="Node3D"]' % item["name"].replace(" ", ""),
        "metadata/placeholder = true",
        'metadata/item_id = "%s"' % iid,
        'metadata/attach_bones = "%s"' % bones,
        "metadata/attach_offset = Vector3(0, 0, 0)",
        "metadata/attach_rotation_deg = Vector3(0, 0, 0)",
        'metadata/generator_prompt = "%s"' % prompt,
        "",
    ]
    for n, (bone, off, (_prim, _mat)) in enumerate(parts):
        lines += [
            '[node name="Part_%s" type="MeshInstance3D" parent="."]' % bone,
            'mesh = SubResource("mesh_%d")' % n,
            'material_override = ExtResource("mat_%d")' % n,
            'metadata/attach_bone = "%s"' % bone,
            "metadata/attach_offset = Vector3%s" % fmt_vec(off),
            "metadata/attach_rotation_deg = Vector3(0, 0, 0)",
            "",
        ]
    open(os.path.join(ROOT, item["folder"], iid + ".tscn"), "w", encoding="utf-8", newline="\n").write("\n".join(lines))


def write_scene(item):
    iid = item["id"]
    if iid in ARMOR_SCENE_ITEMS:
        # Fitted OBJ armor shells: written by generate_armor_pieces.py.
        return
    if iid in PART_SHAPES:
        write_part_scene(item)
        return
    shape = SHAPE[iid]
    parts = shape if isinstance(shape, list) else [shape]
    bones, attach_off, attach_rot = ATTACH[iid]
    prompt = "3D model: %s for a third-person survival character. Worn/held on bone %s. Stylised semi-realistic low-poly, PBR, game-ready, matches the SurvivalCharacter style. Replace SurvivalCharacter/%s/%s.tscn." % (
        item["name"], bones, item["folder"], iid)
    prompt = prompt.replace('"', "'")

    def fmt_vec(v):
        return "(%s, %s, %s)" % v

    lines = [
        '[gd_scene load_steps=%d format=3]' % (1 + len(parts) * 2),
        "",
    ]
    for n, (_prim, mat, _offset, _rot) in enumerate(parts):
        lines.append('[ext_resource type="Material" path="res://SurvivalCharacter/Materials/%s.tres" id="mat_%d"]' % (mat, n))
    lines.append("")
    for n, (prim, _mat, _offset, _rot) in enumerate(parts):
        mesh_type, params = prim
        lines.append('[sub_resource type="%s" id="mesh_%d"]' % (mesh_type, n))
        for k, v in params.items():
            if isinstance(v, tuple):
                lines.append("%s = Vector3(%s, %s, %s)" % (k, v[0], v[1], v[2]))
            else:
                lines.append("%s = %s" % (k, v))
        lines.append("")
    lines += [
        '[node name="PLACEHOLDER_%s" type="Node3D"]' % item["name"].replace(" ", ""),
        "metadata/placeholder = true",
        'metadata/item_id = "%s"' % iid,
        'metadata/attach_bones = "%s"' % bones,
        "metadata/attach_offset = Vector3%s" % fmt_vec(attach_off),
        "metadata/attach_rotation_deg = Vector3%s" % fmt_vec(attach_rot),
        'metadata/generator_prompt = "%s"' % prompt,
        "",
    ]
    for n, (_prim, _mat, offset, _rot) in enumerate(parts):
        node_name = "PlaceholderMesh" if len(parts) == 1 else "PlaceholderMesh_%d" % n
        lines += [
            '[node name="%s" type="MeshInstance3D" parent="."]' % node_name,
            "transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, %s, %s, %s)" % offset,
            'mesh = SubResource("mesh_%d")' % n,
            'material_override = ExtResource("mat_%d")' % n,
            "",
        ]
    open(os.path.join(ROOT, item["folder"], iid + ".tscn"), "w", encoding="utf-8", newline="\n").write("\n".join(lines))


# ---------------------------------------------------------------- recipes
def write_recipe(item):
    iid = item["id"]
    recipe = item["recipe"]
    if not recipe:
        return
    ingredients = sorted(recipe.items())
    lines = [
        '[gd_resource type="Resource" script_class="RecipeResource" load_steps=%d format=3]' % (2 + 1 + len(ingredients)),
        "",
        '[ext_resource type="Script" path="res://Resources/Recipes/RecipeResource.gd" id="1_script"]',
        '[ext_resource type="Resource" path="%s" id="2_result"]' % item_path(iid),
    ]
    for n, (mat_id, _qty) in enumerate(ingredients):
        lines.append('[ext_resource type="Resource" path="%s" id="3_ing%d"]' % (item_path(mat_id), n + 1))
    lines += [
        "",
        "[resource]",
        'script = ExtResource("1_script")',
        'recipe_id = "%s"' % iid,
        'display_name = "%s"' % item["name"],
        'description = "Craft a %s."' % item["name"],
        'result_item = ExtResource("2_result")',
        "result_quantity = 1",
        "ingredients = {",
    ]
    for n, (mat_id, qty) in enumerate(ingredients):
        comma = "," if n < len(ingredients) - 1 else ""
        lines.append('"res://SurvivalCharacter/ItemData/%s.tres": %d%s' % (mat_id, qty, comma))
    lines += [
        "}",
        'crafting_category = "%s"' % item["cat"],
        "crafting_time = 2",
        "",
    ]
    open(os.path.join(ROOT, "ItemData", "Recipes", iid + ".tres"), "w", encoding="utf-8", newline="\n").write("\n".join(lines))


# ---------------------------------------------------------------- icons
OUT = (27, 31, 36, 255)
CLOTH = (86, 116, 74, 255)
CLOTH_D = (56, 80, 50, 255)
LEATHER = (150, 100, 62, 255)
LEATHER_D = (104, 68, 42, 255)
METAL = (158, 166, 174, 255)
METAL_D = (98, 106, 114, 255)
STEEL = (206, 212, 218, 255)
WOOD = (158, 112, 68, 255)
WOOD_D = (110, 76, 46, 255)
FUR = (198, 172, 132, 255)
ORANGE = (214, 122, 62, 255)
GLOW = (255, 198, 92, 255)
STONE = (124, 126, 130, 255)
STONE_L = (164, 166, 170, 255)
RED = (168, 72, 58, 255)
PLASTIC = (62, 70, 80, 255)

LW = 10 * SS  # outline width in supersampled pixels


def canvas():
    img = Image.new("RGBA", (SIZE * SS, SIZE * SS), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img)


def S(*vals):
    return [v * SS for v in vals]


def rr(d, box, radius, fill, outline=OUT, width=LW):
    x0, y0, x1, y1 = box
    d.rounded_rectangle(S(x0, y0, x1, y1), radius=radius * SS, fill=fill, outline=outline, width=width)


def ell(d, box, fill, outline=OUT, width=LW):
    x0, y0, x1, y1 = box
    d.ellipse(S(x0, y0, x1, y1), fill=fill, outline=outline, width=width)


def poly(d, pts, fill, outline=OUT, width=LW):
    p = []
    for x, y in pts:
        p.append((x * SS, y * SS))
    d.polygon(p, fill=fill)
    if width:
        d.line(p + [p[0]], fill=outline, width=width, joint="curve")


def line(d, pts, fill, width):
    p = [(x * SS, y * SS) for x, y in pts]
    d.line(p, fill=fill, width=int(width * SS), joint="curve")


def arc(d, box, start, end, fill, width):
    x0, y0, x1, y1 = box
    d.arc(S(x0, y0, x1, y1), start=start, end=end, fill=fill, width=int(width * SS))


def icon_beanie(d):
    d.pieslice(S(146, 108, 366, 328), 180, 360, fill=CLOTH, outline=OUT, width=LW)
    rr(d, (136, 250, 376, 316), 22, CLOTH_D)
    for x in range(160, 360, 28):
        line(d, [(x, 262), (x, 304)], CLOTH, 5)
    ell(d, (232, 70, 280, 118), FUR)


def icon_helmet(d):
    d.pieslice(S(130, 116, 382, 368), 180, 360, fill=METAL, outline=OUT, width=LW)
    rr(d, (130, 240, 382, 282), 14, METAL_D)
    rr(d, (196, 170, 316, 204), 10, OUT, width=0)
    line(d, [(176, 282), (214, 372), (300, 392)], LEATHER_D, 16)
    rr(d, (122, 204, 160, 300), 10, STEEL)


def icon_hood(d):
    poly(d, [(256, 84), (368, 150), (404, 268), (362, 356), (300, 384), (212, 384), (150, 356), (108, 268), (144, 150)], CLOTH)
    ell(d, (186, 170, 326, 346), CLOTH_D, width=LW)
    ell(d, (204, 190, 308, 328), (34, 38, 42, 255), width=0)
    line(d, [(256, 84), (256, 150)], OUT, 8)


def icon_headlamp(d):
    rr(d, (92, 210, 420, 286), 34, PLASTIC)
    rr(d, (196, 172, 316, 300), 18, METAL_D)
    ell(d, (216, 196, 296, 276), GLOW, width=LW)
    ell(d, (238, 218, 274, 254), (255, 244, 200, 255), width=0)
    line(d, [(112, 248), (196, 248)], (98, 106, 118, 255), 6)
    line(d, [(316, 248), (400, 248)], (98, 106, 118, 255), 6)


def icon_tshirt(d):
    poly(d, [(186, 112), (256, 140), (326, 112), (408, 172), (370, 228), (334, 206), (334, 408), (178, 408), (178, 206), (142, 228), (104, 172)], CLOTH)
    poly(d, [(222, 112), (256, 150), (290, 112)], (255, 255, 255, 0), width=0)
    arc(d, (216, 100, 296, 164), 20, 160, OUT, 9)
    line(d, [(214, 214), (214, 392)], CLOTH_D, 7)


def icon_fur_coat(d):
    poly(d, [(196, 112), (316, 112), (386, 162), (366, 246), (340, 232), (352, 414), (160, 414), (172, 232), (146, 246), (126, 162)], FUR)
    rr(d, (176, 268, 336, 408), 16, LEATHER)
    for x in range(198, 330, 26):
        line(d, [(x, 276), (x, 400)], LEATHER_D, 5)
    poly(d, [(184, 96), (256, 150), (328, 96), (318, 172), (256, 204), (194, 172)], (226, 210, 176, 255))
    for x in (220, 256, 292):
        ell(d, (x - 7, 236, x + 7, 250), OUT, width=0)


def icon_rain_jacket(d):
    poly(d, [(198, 108), (256, 140), (314, 108), (396, 164), (368, 238), (346, 226), (350, 412), (162, 412), (166, 226), (144, 238), (116, 164)], CLOTH_D)
    line(d, [(256, 140), (256, 404)], (196, 206, 180, 255), 10)
    rr(d, (140, 336, 372, 366), 6, (46, 60, 42, 255), width=0)
    ell(d, (246, 166, 266, 186), GLOW, width=6)
    ell(d, (246, 196, 266, 216), GLOW, width=6)
    ell(d, (246, 226, 266, 246), GLOW, width=6)


def icon_armor_vest(d):
    poly(d, [(176, 112), (222, 96), (256, 150), (290, 96), (336, 112), (392, 190), (352, 250), (360, 408), (152, 408), (160, 250), (120, 190)], METAL_D)
    poly(d, [(196, 148), (256, 196), (316, 148), (336, 400), (176, 400)], METAL)
    line(d, [(256, 196), (256, 398)], METAL_D, 8)
    line(d, [(196, 262), (316, 262)], METAL_D, 8)
    line(d, [(190, 330), (322, 330)], METAL_D, 8)
    ell(d, (200, 282, 218, 300), OUT, width=0)
    ell(d, (294, 282, 312, 300), OUT, width=0)


def _glove(d, x0, y0, col, outline=OUT):
    rr(d, (x0 + 24, y0 + 110, x0 + 164, y0 + 236), 34, col)
    for i in range(4):
        gx = x0 + 26 + i * 34
        h = 90 + (i % 2) * 14
        rr(d, (gx, y0 + 24, gx + 30, y0 + 130), 15, col)
    rr(d, (x0 - 6, y0 + 128, x0 + 50, y0 + 212), 20, col)
    rr(d, (x0 + 20, y0 + 190, x0 + 168, y0 + 238), 20, LEATHER_D)


def icon_gloves(d):
    _glove(d, 170, 124, LEATHER)
    rr(d, (146, 326, 146 + 168, 368), 16, LEATHER_D)


def _pants(d, col, pocket=None):
    poly(d, [(156, 92), (356, 92), (392, 410), (300, 410), (270, 226), (242, 410), (120, 410)], col)
    rr(d, (162, 100, 350, 150), 10, col)
    line(d, [(256, 150), (270, 226)], OUT, 8)
    if pocket:
        rr(d, (296, 190, 352, 262), 8, pocket)
        rr(d, (160, 190, 216, 262), 8, pocket)


def icon_cargo_pants(d):
    _pants(d, CLOTH_D, CLOTH)
    line(d, [(176, 330), (232, 330)], CLOTH, 8)
    line(d, [(292, 330), (360, 330)], CLOTH, 8)


def icon_leather_pants(d):
    _pants(d, LEATHER)
    line(d, [(152, 340), (232, 340)], LEATHER_D, 8)
    line(d, [(286, 340), (366, 340)], LEATHER_D, 8)
    rr(d, (170, 102, 342, 138), 8, LEATHER_D)


def _boot(d, cuff, body, height):
    poly(d, [(150, 420 - height), (286, 420 - height), (300, 300), (420, 356), (420, 420), (150, 420)], body)
    rr(d, (136, 400, 436, 442), 16, (52, 48, 46, 255))
    rr(d, (146, 420 - height - 24, 294, 420 - height + 26), 14, cuff)
    for y in range(420 - height + 40, 380, 34):
        line(d, [(196, y), (236, y + 10)], OUT, 7)


def icon_hiking_boots(d):
    _boot(d, LEATHER, LEATHER_D, 150)


def icon_winter_boots(d):
    _boot(d, FUR, LEATHER_D, 120)
    for x in range(160, 290, 22):
        line(d, [(x, 420 - 120 - 20), (x, 420 - 120 + 18)], (226, 208, 172, 255), 5)


def _backpack(d, w, h, col, col_d):
    cx, cy = 256, 250
    x0, x1 = cx - w // 2, cx + w // 2
    y0, y1 = cy - h // 2, cy + h // 2
    rr(d, (x0 + 22, y0 - 44, x0 + 62, y0 + 70), 14, col_d)
    rr(d, (x1 - 62, y0 - 44, x1 - 22, y0 + 70), 14, col_d)
    rr(d, (x0 - 26, y0 + 64, x0 + 6, y1 - 10), 12, col_d)
    rr(d, (x1 - 6, y0 + 64, x1 + 26, y1 - 10), 12, col_d)
    rr(d, (x0, y0, x1, y1), 30, col)
    rr(d, (x0 + 8, y0 - 18, x1 - 8, y0 + 106), 24, col_d)
    rr(d, (x0 + 30, y1 - 96, x1 - 30, y1 - 20), 16, col)
    line(d, [(cx, y0 - 10), (cx, y1 - 104)], OUT, 8)
    rr(d, (cx - 18, y0 + 70, cx + 18, y0 + 98), 6, LEATHER)


def icon_small_backpack(d):
    _backpack(d, 200, 230, CLOTH, CLOTH_D)


def icon_medium_backpack(d):
    _backpack(d, 250, 280, CLOTH_D, CLOTH)


def icon_large_backpack(d):
    _backpack(d, 300, 340, CLOTH, CLOTH_D)
    rr(d, (96, 398, 416, 446), 16, LEATHER_D)


def icon_sleeping_bag(d):
    rr(d, (116, 152, 396, 356), 60, CLOTH_D)
    ell(d, (304, 164, 386, 344), CLOTH)
    ell(d, (328, 196, 362, 312), CLOTH_D, width=8)
    for x in (172, 244):
        rr(d, (x, 140, x + 30, 368), 8, LEATHER)
        rr(d, (x + 8, 196, x + 22, 232), 4, METAL_D)
    rr(d, (102, 180, 136, 230), 12, FUR)


def icon_belt(d):
    rr(d, (64, 218, 448, 286), 20, LEATHER)
    for x in range(100, 200, 26):
        ell(d, (x, 246, x + 10, 256), LEATHER_D, width=0)
    rr(d, (196, 198, 308, 306), 16, METAL)
    rr(d, (222, 224, 282, 280), 8, LEATHER_D)
    line(d, [(252, 230), (252, 274)], METAL, 10)
    rr(d, (350, 226, 398, 278), 8, LEATHER_D)


def icon_knife_sheath(d):
    poly(d, [(208, 96), (304, 96), (330, 380), (256, 444), (182, 380)], LEATHER)
    rr(d, (188, 140, 324, 190), 14, LEATHER_D)
    line(d, [(216, 200), (214, 370)], LEATHER_D, 6)
    line(d, [(298, 200), (300, 370)], LEATHER_D, 6)
    ell(d, (242, 246, 270, 274), METAL)
    rr(d, (232, 60, 280, 92), 8, LEATHER_D)


def icon_water_bottle(d):
    rr(d, (182, 150, 330, 414), 44, METAL)
    rr(d, (216, 96, 296, 160), 12, METAL_D)
    rr(d, (206, 62, 306, 104), 12, STEEL)
    rr(d, (196, 220, 316, 348), 10, METAL_D, width=0)
    line(d, [(206, 240), (206, 330)], STEEL, 8)
    rr(d, (196, 260, 316, 300), 6, LEATHER)


def icon_tool_pouch(d):
    rr(d, (134, 156, 378, 400), 34, LEATHER)
    rr(d, (122, 140, 390, 240), 26, LEATHER_D)
    rr(d, (232, 214, 280, 272), 10, METAL)
    rr(d, (242, 226, 270, 260), 5, LEATHER_D)
    rr(d, (156, 300, 236, 372), 12, LEATHER_D)
    line(d, [(176, 306), (176, 364)], LEATHER, 7)
    line(d, [(214, 306), (214, 364)], LEATHER, 7)


def _axe(d, blade=False):
    poly(d, [(232, 56), (284, 56), (296, 420), (222, 420)], WOOD)
    line(d, [(246, 80), (246, 400)], WOOD_D, 8)
    if blade:
        poly(d, [(240, 96), (386, 60), (430, 156), (386, 244), (240, 204)], STEEL)
        poly(d, [(360, 76), (424, 156), (360, 228)], METAL)
    else:
        poly(d, [(236, 100), (300, 92), (300, 168), (236, 168)], METAL_D)
        rr(d, (224, 84, 300, 116), 8, LEATHER_D)


def icon_axe(d):
    _axe(d, blade=False)
    poly(d, [(236, 104), (372, 88), (414, 150), (376, 208), (236, 176)], STEEL)
    poly(d, [(366, 100), (402, 150), (366, 196)], METAL)
    rr(d, (220, 88, 250, 196), 8, METAL_D)


def icon_pickaxe(d):
    poly(d, [(232, 62), (282, 62), (292, 420), (222, 420)], WOOD)
    line(d, [(246, 84), (246, 400)], WOOD_D, 8)
    poly(d, [(112, 164), (160, 92), (256, 66), (352, 92), (400, 164), (352, 136), (256, 116), (160, 136)], METAL)
    rr(d, (214, 74, 300, 122), 8, METAL_D)


def icon_knife(d):
    poly(d, [(228, 72), (296, 76), (320, 236), (262, 300), (204, 236)], STEEL)
    line(d, [(262, 96), (262, 270)], METAL, 8)
    rr(d, (206, 296, 318, 332), 10, METAL_D)
    poly(d, [(212, 330), (312, 330), (288, 436), (236, 436)], LEATHER_D)
    line(d, [(236, 352), (262, 412)], LEATHER, 8)


def icon_hammer(d):
    poly(d, [(230, 120), (282, 120), (294, 436), (220, 436)], WOOD)
    line(d, [(246, 150), (246, 420)], WOOD_D, 8)
    rr(d, (128, 56, 384, 156), 18, METAL)
    rr(d, (128, 56, 180, 156), 14, METAL_D)
    poly(d, [(352, 150), (392, 150), (372, 206), (352, 204)], METAL)


def icon_saw(d):
    poly(d, [(220, 76), (268, 76), (300, 430), (232, 430)], WOOD)
    line(d, [(240, 100), (240, 410)], WOOD_D, 8)
    poly(d, [(264, 92), (420, 120), (420, 290), (292, 300)], STEEL)
    for y in range(150, 300, 26):
        poly(d, [(416, y), (394, y + 13), (416, y + 24)], STEEL, outline=OUT, width=6)
    rr(d, (214, 86, 276, 140), 10, OUT, width=0)


def icon_fishing_rod(d):
    line(d, [(170, 432), (386, 84)], WOOD, 16)
    line(d, [(170, 432), (386, 84)], OUT, 4)
    ell(d, (180, 360, 240, 420), METAL_D)
    ell(d, (196, 376, 224, 404), METAL)
    arc(d, (300, 70, 430, 200), 200, 80, (220, 228, 236, 255), 6)
    line(d, [(410, 92), (410, 360)], (220, 228, 236, 255), 5)
    arc(d, (376, 344, 424, 404), 300, 120, METAL, 12)
    ell(d, (404, 300, 424, 320), RED)


def icon_bow(d):
    arc(d, (110, 56, 470, 456), 110, 250, WOOD, 30)
    arc(d, (110, 56, 470, 456), 110, 250, OUT, 8)
    line(d, [(292, 96), (292, 416)], (224, 230, 236, 255), 6)
    line(d, [(150, 256), (430, 256)], WOOD_D, 12)
    poly(d, [(424, 256), (386, 228), (386, 284)], STEEL)
    poly(d, [(150, 256), (116, 222), (112, 290)], ORANGE)


def icon_spear(d):
    line(d, [(180, 440), (356, 128)], WOOD, 22)
    line(d, [(180, 440), (356, 128)], WOOD_D, 8)
    poly(d, [(336, 156), (412, 60), (392, 178), (360, 196)], STEEL)
    rr(d, (346, 120, 384, 156), 8, LEATHER_D)
    rr(d, (334, 152, 376, 184), 8, LEATHER_D)


def icon_torch(d):
    poly(d, [(224, 200), (288, 200), (304, 440), (208, 440)], WOOD)
    line(d, [(246, 230), (246, 420)], WOOD_D, 8)
    rr(d, (212, 176, 300, 236), 14, CLOTH_D)
    poly(d, [(256, 36), (322, 104), (306, 166), (256, 196), (206, 166), (190, 104)], ORANGE)
    poly(d, [(256, 88), (288, 128), (278, 166), (256, 182), (234, 166), (224, 128)], GLOW, outline=None, width=0)


def icon_wood(d):
    rr(d, (96, 196, 388, 286), 16, WOOD)
    rr(d, (130, 286, 420, 372), 16, WOOD_D)
    ell(d, (350, 204, 420, 278), (196, 150, 96, 255))
    ell(d, (368, 224, 402, 258), WOOD_D, width=6)
    ell(d, (384, 294, 450, 364), (196, 150, 96, 255))
    ell(d, (402, 314, 434, 346), WOOD_D, width=6)
    line(d, [(110, 240), (330, 240)], WOOD_D, 6)
    line(d, [(146, 330), (360, 330)], WOOD, 6)


def icon_stone(d):
    poly(d, [(108, 356), (140, 196), (236, 116), (358, 140), (412, 262), (386, 372), (232, 404)], STONE)
    poly(d, [(140, 196), (236, 116), (358, 140), (286, 232), (186, 244)], STONE_L)
    line(d, [(286, 232), (386, 372)], OUT, 8)
    line(d, [(286, 232), (186, 244)], OUT, 8)


def icon_cloth(d):
    rr(d, (104, 140, 408, 376), 26, CLOTH)
    poly(d, [(104, 250), (256, 184), (408, 250), (408, 376), (104, 376)], CLOTH_D)
    line(d, [(104, 250), (256, 184), (408, 250)], OUT, 9)
    for x in range(140, 400, 36):
        line(d, [(x, 288), (x, 356)], CLOTH, 6)
    line(d, [(256, 190), (256, 240)], OUT, 7)


def icon_leather(d):
    poly(d, [(180, 100), (256, 132), (332, 100), (422, 190), (372, 252), (352, 384), (256, 428), (160, 384), (140, 252), (90, 190)], LEATHER)
    line(d, [(180, 100), (160, 200), (256, 232), (352, 200), (332, 100)], LEATHER_D, 8)
    ell(d, (206, 276, 306, 356), LEATHER_D, width=8)
    ell(d, (232, 294, 280, 338), LEATHER, width=6)


def icon_metal(d):
    poly(d, [(92, 340), (156, 184), (356, 184), (420, 340), (388, 396), (124, 396)], METAL)
    poly(d, [(156, 184), (356, 184), (388, 260), (124, 260)], STEEL)
    line(d, [(256, 260), (256, 396)], METAL_D, 9)
    ell(d, (214, 288, 244, 318), METAL_D)
    ell(d, (272, 288, 302, 318), METAL_D)
    line(d, [(104, 356), (164, 356)], METAL_D, 7)
    line(d, [(348, 356), (408, 356)], METAL_D, 7)


ICON_DRAW = {
    "beanie": icon_beanie, "helmet": icon_helmet, "hood": icon_hood, "headlamp": icon_headlamp,
    "tshirt": icon_tshirt, "fur_coat": icon_fur_coat, "rain_jacket": icon_rain_jacket,
    "armor_vest": icon_armor_vest, "gloves": icon_gloves, "cargo_pants": icon_cargo_pants,
    "leather_pants": icon_leather_pants, "hiking_boots": icon_hiking_boots,
    "winter_boots": icon_winter_boots, "small_backpack": icon_small_backpack,
    "medium_backpack": icon_medium_backpack, "large_backpack": icon_large_backpack,
    "sleeping_bag": icon_sleeping_bag, "belt": icon_belt, "knife_sheath": icon_knife_sheath,
    "water_bottle": icon_water_bottle, "tool_pouch": icon_tool_pouch, "axe": icon_axe,
    "pickaxe": icon_pickaxe, "knife": icon_knife, "hammer": icon_hammer, "saw": icon_saw,
    "fishing_rod": icon_fishing_rod, "bow": icon_bow, "spear": icon_spear, "torch": icon_torch,
    "wood": icon_wood, "stone": icon_stone, "cloth": icon_cloth, "leather": icon_leather,
    "metal": icon_metal,
}


def write_icon(iid):
    if iid not in ICON_DRAW:
        # Icons of the new armor items are written by generate_armor_pieces.py.
        return
    img, d = canvas()
    ICON_DRAW[iid](d)
    img = img.resize((SIZE, SIZE), Image.LANCZOS)
    img.save(os.path.join(ROOT, "Icons", "icon_%s.png" % iid))


# ---------------------------------------------------------------- prompts doc + readmes
ICON_PROMPT = ("Game item icon of {name} ({kind}). Single object, centered, three-quarter view, "
               "soft top-left studio light, stylised semi-realistic painted game art, muted survival "
               "palette, clean silhouette, no text, no background (transparent), 512x512 PNG.")


def write_prompts(items):
    lines = [
        "# SurvivalCharacter - generator prompts for missing assets",
        "",
        "All assets below are placeholders. Replace the named file with the final asset.",
        "Keep the same file name and, for 3D scenes, the same attach metadata so the equip system still works.",
        "",
        "## Character model",
        "",
        "- File: `SurvivalCharacter/Character/survival_character.tscn` (placeholder mesh: inherited hiker mesh, new material)",
        "- Prompt: 3D game character, Mara, female wilderness survivor, age 32, athletic build, short dark brown hair, "
        "weathered face, patched green canvas jacket, brown leather belt and trousers, hiking boots, small backpack. "
        "Stylised semi-realistic low-poly, PBR textures, A-pose, same skeleton and bone names as the placeholder rig, "
        "about 1.75 m tall, faces -Z, origin at the feet.",
        "- Must keep bone names, rest pose, roll and scale (cm under Armature) of the current rig.",
        "",
        "## Item 3D models (placeholders)",
        "",
    ]
    for it in items:
        if not it["folder"]:
            continue
        if it["id"] in ARMOR_SCENE_ITEMS:
            lines.append("- **%s** - `SurvivalCharacter/%s/%s.tscn` (fitted OBJ armor shells in `SurvivalCharacter/Meshes/`) - prompt: "
                         "3D game asset, %s, fitted armor shell on bones %s, realistic worn steel and leather with PBR textures, "
                         "follows the body, no gaps or floating parts, no text." % (
                             it["name"], it["folder"], it["id"], it["name"].lower(), ATTACH[it["id"]][0]))
            continue
        shp = SHAPE[it["id"]]
        lines.append("- **%s** - `SurvivalCharacter/%s/%s.tscn` (placeholder %s) - prompt: 3D game asset, %s, worn/held on bone %s, "
                     "stylised semi-realistic low-poly with PBR material, clear silhouette, no text." % (
                         it["name"], it["folder"], it["id"], shp[0][0], it["name"].lower(),
                         ATTACH[it["id"]][0]))
    lines += ["", "## Item icons (placeholder PNGs, 512x512, transparent)", ""]
    for it in items:
        kind = it["cat"]
        lines.append("- **%s** - `SurvivalCharacter/Icons/icon_%s.png` - prompt: %s" % (
            it["name"], it["id"], ICON_PROMPT.format(name=it["name"], kind=kind)))
    lines += [
        "",
        "## Textures",
        "",
        "- Character PBR textures: `SurvivalCharacter/Textures/survival_character_albedo.png`, `_normal.png`, `_orm.png`, `_sss.png`. "
        "The current character material reuses the hiker PBR textures until these exist.",
        "- Item textures: baked into the item materials (`SurvivalCharacter/Materials/`).",
        "",
    ]
    open(os.path.join(ROOT, "ASSET_PROMPTS.md"), "w", encoding="utf-8", newline="\n").write("\n".join(lines))


def main():
    ensure_dirs()
    write_prop_materials()
    items = all_items()
    for it in items:
        write_item(it)
        if it["folder"]:
            write_scene(it)
        write_recipe(it)
        write_icon(it["id"])
    write_prompts(items)
    print("items:", len(items))


if __name__ == "__main__":
    main()
