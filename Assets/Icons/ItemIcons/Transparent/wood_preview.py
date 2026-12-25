import os
from PIL import Image, ImageDraw

# Define size
size = (265, 265)

# Create checkerboard
checkerboard = Image.new('RGBA', size)
draw = ImageDraw.Draw(checkerboard)
square_size = 66
for x in range(0, size[0], square_size):
    for y in range(0, size[1], square_size):
        if (x // square_size + y // square_size) % 2 == 0:
            color = (211, 211, 211, 255)  # Light gray
        else:
            color = (169, 169, 169, 255)  # Medium gray
        draw.rectangle([x, y, x + square_size, y + square_size], fill=color)

# Open wood.png
wood_path = 'Assets/Icons/ItemIcons/Transparent/wood.png'
wood = Image.open(wood_path).convert('RGBA')

# Composite
result = Image.alpha_composite(checkerboard, wood)

# Save preview
preview_path = 'Assets/Icons/ItemIcons/Transparent/wood_preview.png'
result.save(preview_path)

# Verify existence
if os.path.exists(preview_path):
    print(f"Preview saved to {preview_path}")
else:
    print("Failed to save preview")