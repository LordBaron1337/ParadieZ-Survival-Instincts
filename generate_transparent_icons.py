import sys
import os
import numpy as np
from PIL import Image, ImageDraw
import cv2

# Identify Python interpreter
python_path = sys.executable
print(f'\nUsing Python interpreter: {python_path}\n')

# Verify Pillow and OpenCV availability
try:
    from PIL import Image, ImageDraw
    print('Pillow is available')
except ImportError:
    print('Error: Pillow is not available')
    sys.exit(1)

try:
    import cv2
    print('OpenCV is available')
except ImportError:
    print('Warning: OpenCV not available - will use Pillow-based segmentation')

# Define paths
input_dir = r'Assets/Icons/Sources/CropDiagnostics/'
output_dir = r'Assets/Icons/ItemIcons/None/'

# Ensure output directory exists
os.makedirs(output_dir, exist_ok=True)

# List of files to process
files = [
    'wood_crop.png',
    'stone_crop.png',
    'metal_crop.png',
    'branches_crop.png',
    'wooden_axe_crop.png',
    'stone_pickaxe_crop.png',
    'torch_crop.png'
]

# Function to create contact sheet
def create_contact_sheet(input_files, output_file):
    images = [Image.open(f) for f in input_files]
    widths, heights = zip(*[img.size for img in images])
    max_width = max(widths)
    total_height = len(images) * max_width

    contact_sheet = Image.new('RGBA', (total_height, max_width))
    contact_sheet = contact_sheet.convert('RGBA')
    x, y = 0, 0

    for img in images:
        contact_sheet.paste(img, (x, y))
        x += max_width
        if x >= total_height:
            x = 0
            y += max_width

    contact_sheet.save(output_file, 'PNG')

# Process each file
for file in files:
    input_path = os.path.join(input_dir, file)
    output_file = os.path.join(output_dir, file.replace('_crop', ''))

    try:
        # Load image
        img = Image.open(input_path).convert('RGBA')
        width, height = img.size
        data = np.array(img)
        r, g, b, a = data.T

        # Analyze background around borders
        border_pixels = []
        for y in range(20, height-20):
            for x in range(20, width-20):
                if (r[x, y] < 40 and g[x, y] < 30 and b[x, y] < 20):
                    border_pixels.append((x, y))

        if not border_pixels:
            raise ValueError('No border pixels found - cannot determine background')

        # Create mask using GrabCut if OpenCV is available
        if cv2 is not None:
            mask = np.zeros(data.shape[:2], np.uint8)
            bgdModel = np.zeros((1,65), np.float64)
            fgdModel = np.zeros((1,65), np.float64)
            rect = (10, 10, width-20, height-20)
            cv2.grabCut(data, mask, rect, bgdModel, fgdModel, 5, cv2.GC_INIT_WITH_RECT)
            mask = np.where((mask == 2) | (mask == 0), 0, 1).astype('uint8')
        else:
            # Fallback to simple border-based masking
            mask = np.zeros(data.shape[:2], np.uint8)
            for (x, y) in border_pixels:
                mask[y, x] = 1
            mask = cv2.GaussianBlur(mask, (15, 15), 0)
            mask = np.where(mask > 0, 1, 0).astype('uint8')

        # Apply mask to image
        final_data = np.dstack((data, mask * 255))
        final_img = Image.fromarray(final_data).convert('RGBA')
        final_img.save(output_file, 'PNG')
        print(f'Processed {file} -> {output_file}')
    except Exception as e:
        print(f'\nError processing {file}: {str(e)}\n')
        # Preserve original file
        os.makedirs(os.path.dirname(input_path), exist_ok=True)
        img.save(input_path, 'PNG')
        continue

# Create contact sheet
contact_sheet_path = os.path.join(output_dir, 'contact_sheet.png')
create_contact_sheet([os.path.join(output_dir, f) for f in files], contact_sheet_path)

# Validate all outputs
for file in files:
    output_file = os.path.join(output_dir, file.replace('_crop', ''))
    if not os.path.exists(output_file):
        print(f'\nMissing output file: {file}\n')
        continue

    img = Image.open(output_file).convert('RGBA')
    if img.mode != 'RGBA':
        print(f'\nInvalid format: {file} - not RGBA\n')
    elif all(a == 255 for _, _, _, a in img.getdata()):
        print(f'\nInvalid transparency: {file} - fully opaque\n')
    elif all(a == 0 for _, _, _, a in img.getdata()):
        print(f'\nInvalid transparency: {file} - fully transparent\n')
    else:
        print(f'\nValid output: {file}\n')

print('\n\n\n')