"""Baut dist/: eine einzige index.html (Leaflet eingebettet), Manifest und Icons."""
import json, pathlib, sys
from PIL import Image, ImageDraw

root = pathlib.Path(__file__).parent
leaflet = pathlib.Path(sys.argv[1])  # Ordner leaflet/dist
dist = root.parent / "docs"; dist.mkdir(exist_ok=True)

html = (root / "src/app.html").read_text()
css = (leaflet / "leaflet.css").read_text()
js = (leaflet / "leaflet.js").read_text()
html = html.replace("/*LEAFLET_CSS*/", css).replace("/*LEAFLET_JS*/", js)
(dist / "index.html").write_text(html)

(dist / "manifest.webmanifest").write_text(json.dumps({
    "name": "SpritCheck", "short_name": "SpritCheck",
    "description": "Spritpreise in der Umgebung – ohne Werbung und Tracking",
    "start_url": "./", "scope": "./", "display": "standalone",
    "background_color": "#0b6e4f", "theme_color": "#0b6e4f", "lang": "de",
    "icons": [{"src": "icon-512.png", "sizes": "512x512", "type": "image/png", "purpose": "any maskable"}],
}, ensure_ascii=False, indent=2))

def icon(size):
    s = size / 512
    img = Image.new("RGB", (size, size), "#0b6e4f")
    d = ImageDraw.Draw(img)
    R = lambda x0, y0, x1, y1: [v * s for v in (x0, y0, x1, y1)]
    d.rounded_rectangle(R(140, 110, 330, 420), radius=28 * s, fill="white")      # Säule
    d.rounded_rectangle(R(175, 150, 295, 230), radius=12 * s, fill="#0b6e4f")    # Display
    d.rectangle(R(115, 400, 355, 430), fill="white")                              # Sockel
    d.line([(330 * s, 180 * s), (380 * s, 230 * s), (380 * s, 330 * s)], fill="white", width=int(22 * s))  # Schlauch
    d.ellipse(R(362, 320, 398, 356), fill="white")
    d.rounded_rectangle(R(365, 150, 400, 240), radius=10 * s, fill="white")      # Zapfpistole
    return img

icon(512).save(dist / "icon-512.png")
icon(180).save(dist / "icon-180.png")
print("ok", (dist / "index.html").stat().st_size, "bytes")
