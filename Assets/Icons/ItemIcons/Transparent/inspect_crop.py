from PIL import Image

try:
    img = Image.open('Assets/Icons/Sources/CropDiagnostics/wood_crop.png')
    print(f"Size: {img.size}, Mode: {img.mode}")
except Exception as e:
    print(f"Error: {e}")