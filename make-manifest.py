"""Rebuild manifest.json from the banner files. Run before each commit.

Each site folder (uk, euro) holds exactly main.jpg (620x200), Ad2.jpg and Ad3.jpg (180x300).
The server only accepts these names and sizes.
"""
import hashlib, json, pathlib, struct, sys

ROOT = pathlib.Path(__file__).parent
SIZES = {"main": (620, 200), "Ad2": (180, 300), "Ad3": (180, 300)}


def jpeg_size(data):
    if data[:2] != b"\xff\xd8":
        raise ValueError("not a JPEG")
    i = 2
    while i < len(data):
        if data[i] != 0xFF:
            i += 1
            continue
        marker = data[i + 1]
        if marker in (0xC0, 0xC1, 0xC2):
            h, w = struct.unpack(">HH", data[i + 5:i + 9])
            return w, h
        length = struct.unpack(">H", data[i + 2:i + 4])[0]
        i += 2 + length
    raise ValueError("no size found")


banners = []
for site in ("uk", "euro"):
    for slot, size in SIZES.items():
        p = ROOT / site / f"{slot}.jpg"
        data = p.read_bytes()
        if jpeg_size(data) != size:
            sys.exit(f"{p}: is {jpeg_size(data)}, must be {size}")
        banners.append({"site": site, "slot": slot, "path": f"{site}/{slot}.jpg",
                        "sha256": hashlib.sha256(data).hexdigest()})

(ROOT / "manifest.json").write_text(json.dumps({"banners": banners}, indent=2) + "\n")
print("manifest.json OK:", len(banners), "banners")
