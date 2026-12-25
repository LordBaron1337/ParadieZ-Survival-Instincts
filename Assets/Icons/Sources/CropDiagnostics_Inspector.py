from PIL import Image
import os

# Configuration
SOURCE_IMAGE = "Assets\\Icons\\Sources\\InventoryIcons_Concept.png"
OUTPUT_DIR = "Assets\\Icons\\Sources\\CropDiagnostics\\"

# Crop regions (x, y, width, height)
CROPS = [
    (0, 0, 440, 430, "wood_crop.png"),
    (400, 30, 320, 390, "stone_crop.png"),
    (680, 20, 480, 410, "metal_crop.png"),
    (1100, 0, 436, 430, "branches_crop.png"),
    (20, 430, 550, 594, "wooden_axe_crop.png"),
    (530, 440, 570, 584, "stone_pickaxe_crop.png"),
    (970, 410, 480, 614, "torch_crop.png")
]

try:
    # Create output directory
    os.makedirs(OUTPUT_DIR, exist_ok=True)
    print(f"Created directory: {OUTPUT_DIR}")

    # Open source image
    with Image.open(SOURCE_IMAGE) as img:
        width, height = img.size
        print(f"Image dimensions: {width}x{height} pixels")
        print(f"Color mode: {img.mode}")

        # Extract and save crops
        for x, y, w, h, filename in CROPS:
            if x < 0 or y < 0 or x + w > width or y + h > height:
                print(f"Invalid coordinates for {filename}: ({x},{y},{w},{h})")
                continue
            
            # Crop image
            cropped = img.crop((x, y, x + w, y + h))
            
            # Save crop
            cropped.save(os.path.join(OUTPUT_DIR, filename))
            print(f"Saved: {filename}")

        # Create contact sheet
        contact_sheet = Image.new('RGBA', (512 * 2, 512 * 2))
        contact_sheet_w, contact_sheet_h = contact_sheet.size
        
        # Paste crops onto contact sheet
        for i, (x, y, w, h, filename) in enumerate(CROPS):
            try:
                crop_path = os.path.join(OUTPUT_DIR, filename)
                crop = Image.open(crop_path)
                
                # Calculate position
                row = i // 4
                col = i % 4
                pos_x = col * 512
                pos_y = row * 512
                
                # Paste crop
                contact_sheet.paste(crop, (pos_x, pos_y))
            except Exception as e:
                print(f"Error adding {filename} to contact sheet: {str(e)}")

        # Save contact sheet
        contact_sheet.save(os.path.join(OUTPUT_DIR, "crop_contact_sheet.png"))
        print(f"Contact sheet saved to: {os.path.join(OUTPUT_DIR, "crop_contact_sheet.png")}")

except Exception as e:
    print(f"Error processing image: {str(e)}")