# -*- coding: utf-8 -*-

import numpy as np
import cv2
import os
from PIL import Image
import math

# Configuration
src_path = r"C:\Users\Admin\Documents\ParadieZ-Survival-Instincts\Assets\Icons\Sources\CropDiagnostics\wood_crop.png"
dst_path = r"C:\Users\Admin\Documents\ParadieZ-Survival-Instincts\Assets\Icons\ItemIcons\Transparent\wood_test.png"
preview_path = r"C:\Users\Admin\Documents\ParadieZ-Survival-Instincts\Assets\Icons\ItemIcons\Transparent\wood_test_preview.png"

# 1. Verify source file
if not os.path.isfile(src_path):
    print(f"X Error: Source file {src_path} not found")
    exit(1)

# 2. Load and validate source image
try:
    src = Image.open(src_path)
    src = src.convert("RGB")
    img = np.array(src)
    height, width = img.shape[:2]
    print(f"OK Source file {src_path} - {width}x{height}px (RGB)")
except Exception as e:
    print(f"X Failed to load source file: {str(e)}")
    exit(1)

# 3. Proper GrabCut initialization
# Convert to BGR for OpenCV processing
bgr_img = cv2.cvtColor(img, cv2.COLOR_RGB2BGR)

# Color-based segmentation for mask initialization
# Identify wood color range (adjust based on actual image)
lower_wood = np.array([50, 50, 50])  # Example: dark wood
upper_wood = np.array([200, 200, 200])  # Example: light wood

# Create initial mask with meaningful regions
mask = np.zeros((height, width), np.uint8)

# Define background and foreground regions
bgd_model = np.zeros((1, 65), np.float64)
fgd_model = np.zeros((1, 65), np.float64)

# Create initial mask with probabilistic regions
# Assume dark background (0-50) and wood (50-200)
mask[(img[:, :, 0] < 50) & (img[:, :, 1] < 50) & (img[:, :, 2] < 50)] = cv2.GC_BGD
mask[(img[:, :, 0] > 50) & (img[:, :, 1] > 50) & (img[:, :, 2] > 50)] = cv2.GC_FGD

# Perform GrabCut segmentation
cv2.grabCut(bgr_img, mask, None, bgd_model, fgd_model, 5, cv2.GC_INIT_WITH_MASK)

# 4. Generate alpha channel
alpha = np.where((mask == 1) | (mask == 3), 255, 0).astype("uint8")

# 5. Combine with original image
rgba = np.dstack((img, alpha))

# 6. Save as RGBA PNG
try:
    Image.fromarray(rgba).save(dst_path, "PNG")
    print(f"OK Saved: {dst_path}")
except Exception as e:
    print(f"X Failed to save output: {str(e)}")
    exit(1)

# 7. Create diagnostic preview
try:
    # Create checkerboard pattern
    checkerboard = Image.new("RGBA", (width, height), (255, 255, 255, 255))
    for i in range(0, height, 20):
        for j in range(0, width, 20):
            if (i // 20 + j // 20) % 2 == 0:
                checkerboard.putpixel((j, i), (200, 200, 200, 255))
    
    # Composite transparent image over checkerboard
    preview = Image.new("RGBA", (width, height), (255, 255, 255, 255))
    preview.paste(Image.fromarray(rgba), (0, 0))
    preview.save(preview_path, "PNG")
    print(f"OK Saved preview: {preview_path}")
except Exception as e:
    print(f"X Failed to create preview: {str(e)}")
    exit(1)

# 8. Validate output
try:
    # Verify PNG files
    img_result = Image.open(dst_path)
    img_result.verify()
    img_result = img_result.convert("RGBA")

    # Check dimensions
    if img_result.size != (width, height):
        print(f"X Dimension mismatch: Expected {width}x{height}, got {img_result.size}")

    # Extract alpha channel
    alpha_data = np.array(img_result)[:, :, 3]

    # Calculate alpha statistics
    transparent = np.sum(alpha_data == 0)
    semi_transparent = np.sum((alpha_data > 0) & (alpha_data < 255))
    opaque = np.sum(alpha_data == 255)
    total_pixels = width * height
    alpha_coverage = (transparent + semi_transparent + opaque) / total_pixels * 100

    # Validate alpha channel
    if transparent == 0 or opaque == 0:
        print("X Invalid alpha channel: No transparent or opaque pixels")
        exit(1)

    # Check wood object integrity
    wood_mask = np.where((alpha_data > 0) & (alpha_data < 255), 255, 0).astype("uint8")
    wood_area = np.sum(wood_mask)
    if wood_area < 0.1 * total_pixels:
        print("X Wood object appears incomplete in the mask")
        exit(1)

    # Final validation
    print(f"OK Alpha statistics: {transparent} transparent, {semi_transparent} semi-transparent, {opaque} opaque pixels")
    print(f"OK Alpha coverage: {alpha_coverage:.2f}%")
    print("OK Wood object appears intact in the mask")
    print("OK Background removal successful")

except Exception as e:
    print(f"X Validation failed: {str(e)}")
    exit(1)