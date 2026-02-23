#!/usr/bin/env python3
"""
Generate simple app icons using Pillow (PIL).
Creates a blue gradient with white speech/globe symbols.
No external dependencies beyond PIL.
"""

import json
from pathlib import Path
from PIL import Image, ImageDraw

# Required icon sizes for iOS
ICON_SIZES = {
    1024: "App Store",
    180: "iPhone @3x (60pt)",
    120: "iPhone @2x (60pt)",
    167: "iPad Pro @2x (83.5pt)",
    152: "iPad @2x (76pt)",
    87: "iPhone Spotlight @3x (29pt)",
    80: "iPhone Spotlight @2x (40pt)",
    76: "iPad @1x",
    58: "iPhone Settings @2x",
    40: "iPhone Notification @2x",
    29: "iPhone Settings @1x",
    20: "iPhone Notification @1x",
}

def create_icon(size: int) -> Image.Image:
    """Create a single app icon at the given size."""
    # Create gradient background: blue to cyan
    img = Image.new("RGBA", (size, size), (255, 255, 255, 0))
    draw = ImageDraw.Draw(img)

    # Draw gradient background
    for y in range(size):
        # Blue (0, 122, 255) to Cyan (0, 200, 255)
        r = int(0 + (0 - 0) * (y / size))
        g = int(122 + (200 - 122) * (y / size))
        b = int(255 + (255 - 255) * (y / size))
        draw.line([(0, y), (size, y)], fill=(r, g, b, 255))

    # For very small sizes, just use solid color
    if size < 40:
        img = Image.new("RGBA", (size, size), (0, 122, 255, 255))
        draw = ImageDraw.Draw(img)

    # Draw white circle (speech bubble base)
    margin = int(size * 0.15)
    circle_bbox = [margin, margin, size - margin, size - margin]
    draw.ellipse(circle_bbox, fill=(255, 255, 255, 240))

    # Draw small decorative circles (speech waves or points)
    if size >= 100:
        point_size = int(size * 0.08)
        points = [
            (size * 0.3, size * 0.5),
            (size * 0.5, size * 0.35),
            (size * 0.7, size * 0.5),
        ]
        for px, py in points:
            r = int(point_size / 2)
            draw.ellipse(
                [(px - r, py - r), (px + r, py + r)],
                fill=(0, 122, 255, 200)
            )

    return img

def main():
    project_root = Path(__file__).parent.parent
    output_dir = project_root / "docs" / "icons"
    output_dir.mkdir(parents=True, exist_ok=True)

    print("🎨 Generating app icons...")
    print(f"   Output: {output_dir}/")
    print()

    generated = []

    for size in sorted(ICON_SIZES.keys(), reverse=True):
        output_path = output_dir / f"icon-{size}.png"
        description = ICON_SIZES[size]

        try:
            print(f"   {size}×{size} ({description})... ", end="", flush=True)

            img = create_icon(size)
            img.save(output_path, "PNG")

            print("✅")
            generated.append(output_path)

        except Exception as e:
            print(f"❌ ({e})")
            return False

    print()

    if generated:
        print(f"✅ Generated {len(generated)} icons:")
        for path in generated:
            file_size_kb = path.stat().st_size / 1024
            print(f"   ✓ {path.name} ({file_size_kb:.1f} KB)")

    # Generate Contents.json
    generate_contents_json(output_dir)

    print("\n✅ All icons generated successfully!")
    print("\nNext steps for iOS integration:")
    print("1. Create: TranslationApp/Assets.xcassets/AppIcon.appiconset/")
    print(f"2. Copy all PNG files from {output_dir}/ → AppIcon.appiconset/")
    print("3. Copy Contents.json from docs/icons/ → AppIcon.appiconset/")
    print("4. In Xcode: Verify icon appears in project navigator")

    return True

def generate_contents_json(output_dir):
    """Generate Contents.json for Xcode asset catalog."""
    contents = {
        "images": [
            {
                "filename": "icon-1024.png",
                "idiom": "ios-marketing",
                "platform": "ios",
                "size": "1024x1024"
            },
            {
                "filename": "icon-180.png",
                "idiom": "iphone",
                "scale": "3x",
                "size": "60x60"
            },
            {
                "filename": "icon-120.png",
                "idiom": "iphone",
                "scale": "2x",
                "size": "60x60"
            },
            {
                "filename": "icon-87.png",
                "idiom": "iphone",
                "scale": "3x",
                "size": "29x29"
            },
            {
                "filename": "icon-58.png",
                "idiom": "iphone",
                "scale": "2x",
                "size": "29x29"
            },
            {
                "filename": "icon-40.png",
                "idiom": "iphone",
                "scale": "2x",
                "size": "20x20"
            },
            {
                "filename": "icon-20.png",
                "idiom": "iphone",
                "scale": "1x",
                "size": "20x20"
            },
            {
                "filename": "icon-167.png",
                "idiom": "ipad",
                "scale": "2x",
                "size": "83.5x83.5"
            },
            {
                "filename": "icon-152.png",
                "idiom": "ipad",
                "scale": "2x",
                "size": "76x76"
            },
            {
                "filename": "icon-76.png",
                "idiom": "ipad",
                "scale": "1x",
                "size": "76x76"
            }
        ],
        "info": {
            "author": "xcode",
            "version": 1
        }
    }

    json_path = output_dir / "Contents.json"
    with open(json_path, "w") as f:
        json.dump(contents, f, indent=2)
    print(f"   Generated: Contents.json for Xcode")

if __name__ == "__main__":
    success = main()
    exit(0 if success else 1)
