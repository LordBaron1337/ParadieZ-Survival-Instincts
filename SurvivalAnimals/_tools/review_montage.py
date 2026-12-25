"""Build labeled contact sheets of the front views (for quick visual review)."""
import glob
import json
import os

from PIL import Image, ImageDraw, ImageFont

ROOT = "SurvivalAnimals"
OUT = "_tmp_animals"
BIOMES = ["Forest", "Meadow", "Mountains", "Snow", "Red_Canyon", "Swamp", "Water"]
PER_SHEET = 9


def font(size):
    try:
        return ImageFont.load_default(size=size)
    except TypeError:
        return ImageFont.load_default()


def main():
    items = []
    for biome in BIOMES:
        for p in sorted(glob.glob(os.path.join(ROOT, biome, "Data", "*.json"))):
            kind = os.path.splitext(os.path.basename(p))[0]
            with open(p, encoding="utf-8") as f:
                name = json.load(f).get("name", kind)
            shot = os.path.join(ROOT, "Previews", "%s_view_front.jpg" % kind)
            if os.path.exists(shot):
                items.append((name, shot))
    cell_w, cell_h = 480, 300
    head = 36
    n = 0
    for start in range(0, len(items), PER_SHEET):
        batch = items[start:start + PER_SHEET]
        cols = 3
        rows = (len(batch) + cols - 1) // cols
        sheet = Image.new("RGB", (cell_w * cols, head + (cell_h + 26) * rows), (26, 24, 22))
        d = ImageDraw.Draw(sheet)
        d.text((12, 6), "front views %d-%d" % (start + 1, start + len(batch)), fill=(238, 226, 206), font=font(22))
        for i, (name, path) in enumerate(batch):
            im = Image.open(path).convert("RGB").resize((cell_w, cell_h), Image.LANCZOS)
            x = (i % cols) * cell_w
            y = head + (i // cols) * (cell_h + 26)
            sheet.paste(im, (x, y))
            d.text((x + 6, y + cell_h + 2), name, fill=(232, 168, 96), font=font(18))
        n += 1
        sheet.save(os.path.join(OUT, "montage_front_%d.jpg" % n), quality=86)
    print("montage sheets:", n)


if __name__ == "__main__":
    main()
