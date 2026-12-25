import sys
from PIL import Image

for path in sys.argv[1:]:
    img = Image.open(path).convert("RGBA")
    w, h = img.size
    data = list(img.getdata())
    content = sum(1 for p in data if p[3] >= 128)
    cov = content / len(data) * 100
    bbox = img.getbbox()
    print(f"{path}: {w}x{h} coverage={cov:.1f}% bbox={bbox}")
