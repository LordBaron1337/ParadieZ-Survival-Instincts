from PIL import Image, ImageDraw, ImageFont
import os

# Configuration
IMAGE_PATH = "Assets/Icons/Sources/InventoryIcons_Concept.png"
DIAGNOSTIC_PATH = "Assets/Icons/Sources/InventoryIcons_Concept_grid.png"

try:
    # Open source image
    with Image.open(IMAGE_PATH) as img:
        width, height = img.size
        mode = img.mode
        print(f"Image dimensions: {width}x{height} pixels")
        print(f"Color mode: {mode}")

        # Create a copy to modify
        diagnostic_img = img.copy()
        draw = ImageDraw.Draw(diagnostic_img)

        # Draw grid lines every 50 pixels
        spacing = 50
        for x in range(0, width, spacing):
            draw.line((x, 0, x, height), fill="lightgray", width=1)
        for y in range(0, height, spacing):
            draw.line((0, y, width, y), fill="lightgray", width=1)

        # Add coordinate labels
        font = ImageFont.load_default()
        for x in range(0, width, spacing * 5):
            draw.text((x, 10), f"{x}px", fill="black", font=font)
        for y in range(0, height, spacing * 5):
            draw.text((10, y), f"{y}px", fill="black", font=font)

        # Save diagnostic image
        diagnostic_img.save(DIAGNOSTIC_PATH)
        print(f"Diagnostic image saved to: {DIAGNOSTIC_PATH}")

        # Verify file exists and can be reopened
        if os.path.exists(DIAGNOSTIC_PATH):
            try:
                with open(DIAGNOSTIC_PATH, "rb") as f:
                    f.read()
                print("Diagnostic file verification successful")
                print(f"Final verification: {DIAGNOSTIC_PATH} is readable")
            except Exception as e:
                print(f"Error verifying diagnostic file: {str(e)}")
        else:
            print("Diagnostic file not found")

except Exception as e:
    print(f"Error processing image: {str(e)}")