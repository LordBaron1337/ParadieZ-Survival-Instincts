"""Build SurvivalAnimals resource items: 512x512 transparent icons and ItemResource .tres files.

Input:  SurvivalAnimals/_tools/raw_icons/<id>.jpg  (painted icon on a flat magenta background)
Output: SurvivalAnimals/Resources/Icons/<id>.png   (512x512 RGBA, background removed)
        SurvivalAnimals/Resources/<id>.tres         (ItemResource, same script as Resources/ItemData.gd)
        SurvivalAnimals/Previews/test_batch_resources.jpg

Run from the project root:  python SurvivalAnimals/_tools/make_resources.py
"""
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = "SurvivalAnimals"
RAW = os.path.join(ROOT, "_tools", "raw_icons")
ICON_DIR = os.path.join(ROOT, "Resources", "Icons")
TRES_DIR = os.path.join(ROOT, "Resources")
PREV_DIR = os.path.join(ROOT, "Previews")
SIZE = 512
FILL = 452

# id, display name, max stack, weight, description, subject for the prompt list
ITEMS = [
    ("raw_meat", "Raw Meat", 20, 0.5, "Fresh red meat from a deer. Cook it before eating.", "two fresh raw venison cutlets, deep red meat with pale fat marbling"),
    ("poultry_meat", "Poultry Meat", 20, 0.4, "Lean meat from a hawk. Cook it before eating.", "one raw poultry breast fillet, pale pink meat with a cream skin edge"),
    ("hide", "Hide", 32, 0.4, "Tanned deer hide. Used for leather and light armour.", "a folded tanned brown deer hide with short fur and a pale inner side"),
    ("thick_hide", "Thick Hide", 32, 0.8, "Heavy boar hide. Used for tough leather parts.", "a thick dark grey-brown piece of boar hide with coarse bristles"),
    ("feathers", "Feathers", 64, 0.05, "Soft hawk feathers. Used for arrows, fletching and bedding.", "three hawk feathers fanned out, warm rufous brown with dark bands and pale bases"),
    ("bone", "Bone", 64, 0.2, "Animal bone. Used for tools, needles and handles.", "one clean pale ivory animal bone, slightly curved"),
    ("antler", "Antler", 32, 0.5, "Shed deer antler. Used for handles, tips and decoration.", "one branched shed deer antler, pale bone tan colour with a rough base"),
    ("tusk", "Tusk", 32, 0.2, "Curved boar tusk. Used for blades, buttons and charms.", "one curved ivory boar tusk with a small dark root end"),
    ("talon", "Talon", 64, 0.03, "Sharp hawk talon. Used for hooks, needles and arrow tips.", "one curved hawk talon, golden yellow with a dark sharp tip"),
    ("beak", "Beak", 32, 0.05, "Hooked hawk beak. Used for small blades and charms.", "one hooked hawk beak, warm yellow-orange with a dark hooked tip"),
    ("fat", "Fat", 32, 0.3, "Animal fat. Used for cooking, torches and waterproofing.", "a soft lump of pale cream-yellow animal fat"),
    ("fish_fillet", "Fish Fillet", 20, 0.4, "Fresh fish fillet. Cook it before eating.", "two raw fish fillets, pale pink flesh with a silver skin edge"),
    ("crab_meat", "Crab Meat", 20, 0.3, "Sweet crab meat. Cook it before eating.", "a small pile of orange-red crab meat chunks"),
    ("fur_pelt", "Fur Pelt", 32, 0.5, "Soft predator fur. Used for warm clothing and bedrolls.", "a folded rust-orange fur pelt with soft bushy fur"),
    ("wool_tuft", "Wool Tuft", 64, 0.05, "Raw sheep wool. Used for cloth, rope and bedding.", "a soft bundle of cream wool tufts, fluffy raw fleece"),
    ("fish_scale", "Fish Scale", 64, 0.02, "Shiny fish scales. Used for arrow fletching and decoration.", "a small pile of round silver fish scales"),
    ("reptile_scale", "Reptile Scale", 64, 0.04, "Tough reptile scales. Used for light armour and waterskins.", "a small pile of overlapping olive green reptile scales"),
    ("shell", "Shell", 32, 0.2, "Hard shell plate. Used for cups, buttons and armour plates.", "an empty spiral conch shell in cream and tan"),
    ("chitin_plate", "Chitin Plate", 32, 0.15, "Hard crab chitin. Used for arrow heads and small tools.", "one hard dark red-brown crab chitin plate fragment"),
    ("fang", "Fang", 64, 0.03, "Sharp predator fang. Used for needles, hooks and charms.", "one curved ivory wolf fang with a dark root"),
    ("claw", "Claw", 64, 0.03, "Curved predator claw. Used for hooks and arrow tips.", "one curved dark animal claw with a sharp glossy tip"),
    ("horn", "Horn", 32, 0.5, "Ridged goat horn. Used for handles, cups and glue.", "one curved grey-brown goat horn with a pointed tip"),
    ("venom_gland", "Venom Gland", 16, 0.05, "Snake venom sac. Used for poisoned arrows and medicine.", "one small green venom gland sac with a pale yellow drip"),
    ("roe", "Roe", 32, 0.05, "Fish roe. Rich food and good bait.", "a cluster of small amber-orange fish roe eggs"),
]


def key_out(src, dst):
    """Remove the magenta background, despill the fringe and centre the object on 512x512 RGBA."""
    im = Image.open(src).convert("RGB")
    a = np.asarray(im).astype(np.int16)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    # magenta-ness: both red and blue clearly above green
    score = np.minimum(r, b) - g
    cand = ((score > 36) * 255).astype(np.uint8)
    cand_img = Image.fromarray(cand, "L")
    w, h = im.size
    for seed in [(0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1), (w // 2, 0), (0, h // 2), (w - 1, h // 2), (w // 2, h - 1)]:
        if cand_img.getpixel(seed) == 255:
            ImageDraw.floodfill(cand_img, seed, 128, thresh=0)
    flood = np.asarray(cand_img)
    bg = (flood == 128) | (score > 72)
    fg = ~bg
    # despill the fringe: dilate bg by 3 px and pull magenta out of those fg pixels
    bg_dil = np.asarray(Image.fromarray((bg * 255).astype(np.uint8), "L").filter(ImageFilter.MaxFilter(7))) > 0
    fringe = fg & bg_dil
    r = np.where(fringe & (b > g + 20) & (r > g + 30), np.minimum(r, g + 60), r)
    b = np.where(fringe & (b > g + 20) & (r > g + 30), np.minimum(b, g + 8), b)
    g = np.where(fringe & (b > g + 20) & (r > g + 30), np.minimum(g + 10, 255), g)
    rgb = np.dstack([r, g, b]).astype(np.uint8)
    alpha = Image.fromarray((fg * 255).astype(np.uint8), "L").filter(ImageFilter.GaussianBlur(0.7))
    rgba = np.dstack([rgb, np.asarray(alpha)])
    full = Image.fromarray(rgba, "RGBA")
    bbox = full.getbbox()
    if bbox:
        full = full.crop(bbox)
    s = max(full.size)
    scale = min(FILL / full.size[0], FILL / full.size[1])
    nw, nh = max(1, int(full.size[0] * scale)), max(1, int(full.size[1] * scale))
    full = full.resize((nw, nh), Image.LANCZOS)
    out = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    out.paste(full, ((SIZE - nw) // 2, (SIZE - nh) // 2), full)
    out.save(dst)


def write_tres(item_id, name, stack, weight, desc):
    icon = "res://SurvivalAnimals/Resources/Icons/%s.png" % item_id
    lines = [
        '[gd_resource type="Resource" script_class="ItemResource" load_steps=3 format=3]',
        "",
        '[ext_resource type="Script" path="res://Resources/ItemData.gd" id="1_script"]',
        '[ext_resource type="Texture2D" path="%s" id="2_icon"]' % icon,
        "",
        "[resource]",
        'script = ExtResource("1_script")',
        'item_id = "%s"' % item_id,
        'name = "%s"' % name,
        'description = "%s"' % desc,
        'icon = ExtResource("2_icon")',
        "max_stack = %d" % stack,
        "weight = %s" % weight,
        'category = "Resource"',
        "",
    ]
    with open(os.path.join(TRES_DIR, item_id + ".tres"), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines))


def font(size):
    try:
        return ImageFont.load_default(size=size)
    except TypeError:
        return ImageFont.load_default()


def preview(done):
    cols = 6
    rows = (len(done) + cols - 1) // cols
    cell = 200
    head = 40
    sheet = Image.new("RGB", (cols * cell, rows * (cell + 26) + head), (34, 30, 27))
    d = ImageDraw.Draw(sheet)
    d.text((12, 6), "SurvivalAnimals resource icons 512x512 RGBA", fill=(238, 226, 206), font=font(24))
    f = font(16)
    for i, (iid, name) in enumerate(done):
        x = (i % cols) * cell
        y = head + (i // cols) * (cell + 26)
        card = Image.new("RGB", (cell, cell), (64, 60, 54))
        cd = ImageDraw.Draw(card)
        for yy in range(0, cell, 20):
            for xx in range(0, cell, 20):
                if (xx // 20 + yy // 20) % 2 == 0:
                    cd.rectangle((xx, yy, xx + 19, yy + 19), fill=(78, 73, 66))
        ic = Image.open(os.path.join(ICON_DIR, iid + ".png")).convert("RGBA").resize((cell, cell), Image.LANCZOS)
        card.paste(ic, (0, 0), ic)
        sheet.paste(card, (x, y))
        d.text((x + 6, y + cell + 3), name, fill=(238, 226, 206), font=f)
    sheet.save(os.path.join(PREV_DIR, "resources.jpg"), quality=88)
    rw = 1200
    sheet.resize((rw, int(sheet.height * rw / sheet.width)), Image.LANCZOS).save(
        "_tmp_animals/review_resources.jpg", quality=85)


def main():
    os.makedirs(ICON_DIR, exist_ok=True)
    os.makedirs(PREV_DIR, exist_ok=True)
    done = []
    missing = []
    for item_id, name, stack, weight, desc, _subject in ITEMS:
        src = os.path.join(RAW, item_id + ".jpg")
        if not os.path.exists(src):
            missing.append(item_id)
            continue
        key_out(src, os.path.join(ICON_DIR, item_id + ".png"))
        write_tres(item_id, name, stack, weight, desc)
        done.append((item_id, name))
        print("ok", item_id)
    if done:
        preview(done)
    print("done:", len(done), "missing:", missing)


if __name__ == "__main__":
    main()
