#!/usr/bin/env python3
"""
Generate app icons from SVG template for all required iOS sizes.
Uses cairosvg to render SVG to PNG at different scales.
"""

import os
import sys
from pathlib import Path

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

def main():
    # Check for cairosvg
    try:
        from cairosvg import svg2png
    except ImportError:
        print("❌ cairosvg not found. Install with:")
        print("   uv add cairosvg")
        sys.exit(1)

    project_root = Path(__file__).parent.parent
    svg_path = project_root / "docs" / "app_icon.svg"
    output_dir = project_root / "docs" / "icons"

    if not svg_path.exists():
        print(f"❌ Icon SVG not found: {svg_path}")
        sys.exit(1)

    output_dir.mkdir(parents=True, exist_ok=True)

    print("🎨 Generating app icons...")
    print(f"   Source: {svg_path}")
    print(f"   Output: {output_dir}/")
    print()

    failed = []
    generated = []

    for size, description in sorted(ICON_SIZES.items(), reverse=True):
        output_path = output_dir / f"icon-{size}.png"
        try:
            print(f"   {size}×{size} ({description})... ", end="", flush=True)

            svg2png(
                url=str(svg_path),
                write_to=str(output_path),
                output_width=size,
                output_height=size,
                dpi=(96, 96),
            )

            print("✅")
            generated.append(output_path)

        except Exception as e:
            print(f"❌ ({e})")
            failed.append((output_path, str(e)))

    print()

    if generated:
        print(f"✅ Generated {len(generated)} icons:")
        for path in generated:
            file_size_kb = path.stat().st_size / 1024
            print(f"   ✓ {path.name} ({file_size_kb:.1f} KB)")

    if failed:
        print(f"\n❌ Failed to generate {len(failed)} icons:")
        for path, error in failed:
            print(f"   ✗ {path.name}: {error}")
        sys.exit(1)

    # Generate Contents.json for Xcode asset catalog
    generate_contents_json(output_dir)

    print("\n✅ All icons generated successfully!")
    print("\nNext steps:")
    print("1. Create TranslationApp/Assets.xcassets/AppIcon.appiconset/")
    print(f"2. Copy icons from {output_dir}/ to AppIcon.appiconset/")
    print("3. Copy Contents.json to AppIcon.appiconset/")
    print("4. In Xcode: Select target → General → App Icons → Verify all sizes")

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

    import json
    json_path = output_dir / "Contents.json"
    with open(json_path, "w") as f:
        json.dump(contents, f, indent=2)
    print(f"\n   Generated: Contents.json for Xcode")

if __name__ == "__main__":
    main()
