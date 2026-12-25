import os
import numpy as np
from PIL import Image

files = [
    r"Assets/Icons/Sources/CropDiagnostics/wood_crop.png",
    r"Assets/Icons/ItemIcons/Transparent/wood_test.png",
    r"Assets/Icons/ItemIcons/Transparent/wood_test_preview.png"
]

for path in files:
    print("\nFILE:", path)

    if not os.path.isfile(path):
        print("MISSING")
        continue

    with Image.open(path) as im:
        print("Dimensions:", im.size)
        print("Mode:", im.mode)
        print("Format:", im.format)
        print("File size:", os.path.getsize(path), "bytes")

        if "A" in im.getbands():
            alpha = np.array(im.convert("RGBA"))[:, :, 3]
            print("Transparent:", np.sum(alpha == 0))
            print("Semi-transparent:", np.sum((alpha > 0) & (alpha < 255)))
            print("Opaque:", np.sum(alpha == 255))
            print("Alpha min:", alpha.min())
            print("Alpha max:", alpha.max())
            print("Unique alpha values:", len(np.unique(alpha)))
        else:
            print("No alpha channel")
