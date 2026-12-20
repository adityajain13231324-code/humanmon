"""Turn Godot's exported index.html into the HUMANMON playtest page.

Adds the link-preview tags, touch controls, full screen button and credits link
that the playtest page has had since December 2026.
Usage: python3 web/patch_index.py web/dist/index.html [site address]
"""
import sys

path = sys.argv[1]
site = (sys.argv[2] if len(sys.argv) > 2 else "https://humanmon.vercel.app").rstrip("/")
html = open(path, encoding="utf-8").read()

META = """<title>HUMANMON</title>
		<meta property="og:type" content="website">
		<meta property="og:title" content="HUMANMON: a hero in every stone">
		<meta property="og:description" content="A free, fan-made pixel RPG you can play in your browser. Catch heroes, battle a rival and climb the Pagoda. Unofficial and non-commercial.">
		<meta property="og:image" content="SITE/og.jpg">
		<meta property="og:image:width" content="1200">
		<meta property="og:image:height" content="630">
		<meta property="og:url" content="SITE/">
		<meta name="twitter:card" content="summary_large_image">
		<meta name="description" content="HUMANMON: a free, unofficial fan-made game. Not for sale and not affiliated with the owners of its characters. Credits and licenses at /credits.html.">"""

RESIZE = ('"canvasResizePolicy":((new URLSearchParams(location.search).get("touch") === "1" || '
          '(matchMedia("(pointer: coarse)").matches && new URLSearchParams(location.search).get("touch") !== "0")) ? 0 : 2)')

META = META.replace("SITE", site)

steps = [
    ("initial-scale=1.0\">", "initial-scale=1.0, viewport-fit=cover\">"),
    ("<title>HUMANMON</title>", META),
    ("</head>", '\t<link rel="stylesheet" href="touch.css" data-hm-touch>\n<link rel="stylesheet" href="fullscreen.css">\n</head>'),
    ('"canvasResizePolicy":2', RESIZE),
    ('"experimentalVK":false', '"experimentalVK":true'),
    ("</body>", '\t<script src="touch.js" data-hm-touch></script>\n<script src="fullscreen.js"></script>\n</body>'),
]
for old, new in steps:
    if html.count(old) != 1:
        sys.exit(f"patch_index.py: expected exactly one {old!r} in {path}")
    html = html.replace(old, new)

open(path, "w", encoding="utf-8").write(html)
print("patched", path)
