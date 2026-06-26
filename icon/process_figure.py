import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SRC = "/Users/josh/Downloads/stock human model.jpg"
OUT = "/Users/josh/Claude Code Projects/FitQuest/FitQuest/Assets.xcassets/PlayerFigure.imageset/PlayerFigure.png"

BLUE = (26, 199, 255)
BODY = (4, 7, 13)        # near-black

img = Image.open(SRC).convert("RGB")
W, H = img.size

# Crop the LEFT figure, then tight-trim.
left = img.crop((0, 0, int(W * 0.48), H))
g = np.array(left.convert("L"))
ys, xs = np.where(g < 235)
pad = 12
fig = left.crop((max(xs.min()-pad,0), max(ys.min()-pad,0),
                 min(xs.max()+pad,left.width), min(ys.max()+pad,left.height)))

# Flood-fill exterior white -> background (internal lines stay).
filled = fig.convert("RGB").copy()
SENT = (255, 0, 255)
w, h = filled.size
fa = np.array(filled.convert("L"))
for sx, sy in [(0,0),(w-1,0),(0,h-1),(w-1,h-1),(w//2,0),(w//2,h-1),(0,h//2),(w-1,h//2)]:
    if fa[sy, sx] > 220:
        ImageDraw.floodfill(filled, (sx, sy), SENT, thresh=40)
farr = np.array(filled)
background = (farr[:,:,0]==255) & (farr[:,:,1]==0) & (farr[:,:,2]==255)

gray = np.array(fig.convert("L"))
figure = ~background
muscle = figure & (gray > 150)              # internal white muscle lines

# Silhouette outline = figure boundary (thin: 1px erosion).
mask = Image.fromarray((figure*255).astype(np.uint8))
eroded = np.array(mask.filter(ImageFilter.MinFilter(3))) > 127
outline = figure & ~eroded

# Thinner lines for definition — keep native muscle-line width, no dilation.
blue = (muscle | outline) & figure
body = figure & ~blue

rgba = np.zeros((gray.shape[0], gray.shape[1], 4), dtype=np.uint8)
rgba[body] = (BODY[0], BODY[1], BODY[2], 255)
rgba[blue] = (BLUE[0], BLUE[1], BLUE[2], 255)
out = Image.fromarray(rgba, "RGBA")

# Upscale for a crisp asset.
scale = 1240 / out.height
out = out.resize((int(out.width*scale), 1240), Image.LANCZOS)
out.save(OUT)
print("saved", out.size)
