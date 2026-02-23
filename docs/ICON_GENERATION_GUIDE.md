# App Icon Generation Guide

## Overview
The app icon has been designed as an SVG file (`app_icon.svg`) that can be converted to all required iOS sizes.

## Design
- **Primary color:** #007AFF (Apple Blue)
- **Concept:** Speech bubble + globe (representing voice translation)
- **Style:** Minimalist, modern, with subtle glow effects
- **Accessibility:** High contrast, recognizable at small sizes

## Required Icon Sizes

### App Store
- **1024×1024** - App Store listing

### iPhone
- **180×180** - iPhone @3x
- **120×120** - iPhone @2x

### iPad
- **167×167** - iPad Pro @2x
- **152×152** - iPad @2x

## Generation Methods

### Method 1: Using Figma (Easiest for non-technical)
1. Open [Figma](https://figma.com)
2. Create a new file
3. Import the SVG (`app_icon.svg`)
4. Export each size:
   - Select shape → Export → Set dimensions
   - Format: PNG
   - Scale: 1x (PNG at native size)
5. Save each exported PNG with the naming convention below

### Method 2: Using ImageMagick (Command Line)
```bash
# Install ImageMagick if needed
brew install imagemagick

# Convert SVG to PNG at required sizes
convert -density 300 docs/app_icon.svg -resize 1024x1024 docs/AppIcon_1024.png
convert -density 300 docs/app_icon.svg -resize 180x180 docs/AppIcon_180.png
convert -density 300 docs/app_icon.svg -resize 120x120 docs/AppIcon_120.png
convert -density 300 docs/app_icon.svg -resize 167x167 docs/AppIcon_167.png
convert -density 300 docs/app_icon.svg -resize 152x152 docs/AppIcon_152.png
```

### Method 3: Using Python + Cairosvg
```bash
# Install dependencies
uv add cairosvg pillow

# Run conversion script (create script below)
uv run python scripts/generate_icons.py
```

**Script (`scripts/generate_icons.py`):**
```python
#!/usr/bin/env python3
import os
from cairosvg import svg2png
from PIL import Image

SIZES = {
    "1024": "App Store",
    "180": "iPhone @3x",
    "120": "iPhone @2x",
    "167": "iPad Pro @2x",
    "152": "iPad @2x",
}

SVG_PATH = "docs/app_icon.svg"
OUTPUT_DIR = "docs/icons"

os.makedirs(OUTPUT_DIR, exist_ok=True)

for size, label in SIZES.items():
    output_path = f"{OUTPUT_DIR}/AppIcon_{size}.png"
    print(f"Generating {size}×{size} ({label})...")

    # Convert SVG to PNG
    svg2png(
        url=SVG_PATH,
        write_to=output_path,
        output_width=int(size),
        output_height=int(size),
    )

    print(f"  ✅ {output_path}")

print("\n✅ All icons generated successfully!")
print(f"Icons are in: {OUTPUT_DIR}/")
```

### Method 4: Using Sketch or Adobe XD
1. Open the app (Sketch/XD)
2. Import SVG
3. Export each artboard at required sizes
4. Use "Export for iOS" if available

## iOS Integration (After Icons Are Generated)

### Step 1: Create Asset Catalog Structure
```
TranslationApp/
└── Assets.xcassets/
    └── AppIcon.appiconset/
        ├── Contents.json
        ├── AppIcon_1024.png
        ├── AppIcon_180.png
        ├── AppIcon_120.png
        ├── AppIcon_167.png
        └── AppIcon_152.png
```

### Step 2: Create Contents.json
```json
{
  "images" : [
    {
      "filename" : "AppIcon_152.png",
      "idiom" : "ipad",
      "scale" : "2x",
      "size" : "76x76"
    },
    {
      "filename" : "AppIcon_167.png",
      "idiom" : "ipad",
      "scale" : "2x",
      "size" : "83.5x83.5"
    },
    {
      "filename" : "AppIcon_120.png",
      "idiom" : "iphone",
      "scale" : "2x",
      "size" : "60x60"
    },
    {
      "filename" : "AppIcon_180.png",
      "idiom" : "iphone",
      "scale" : "3x",
      "size" : "60x60"
    },
    {
      "filename" : "AppIcon_1024.png",
      "idiom" : "ios-marketing",
      "scale" : "1x",
      "size" : "1024x1024"
    }
  ],
  "info" : {
    "author" : "xcode",
    "version" : 1
  }
}
```

### Step 3: In Xcode
1. Select target → General → App Icons and Launch Screen
2. Select "AppIcon" from the dropdown
3. Xcode will validate all required sizes are present

## Design Notes

### Why This Design?
- **Speech bubble** represents the voice-first interaction (user speaks)
- **Globe** represents translation across languages
- **Blue color** is Apple's accent blue, familiar to users
- **Minimalist style** remains recognizable at 60×60 size (smallest display)
- **Glow effect** suggests intelligence/technology without clutter

### Customization
If you want to modify the icon design:
1. Edit `app_icon.svg` directly
2. Regenerate all sizes
3. Test on real devices to ensure readability

### Testing
- **At 180×180:** Check that the design is still clear
- **At 120×120:** Verify speech bubble and globe shapes distinguish
- **At 60×60:** (iPhone home screen) Ensure icon is recognizable at small size

## Quick Start
```bash
# If you have imagemagick:
brew install imagemagick
convert -density 300 docs/app_icon.svg -resize 1024x1024 docs/AppIcon_1024.png
# ... repeat for other sizes

# Or use Python:
uv add cairosvg pillow
uv run python scripts/generate_icons.py
```

## References
- [Apple App Icon Guidelines](https://developer.apple.com/design/human-interface-guidelines/foundations/app-icons)
- [iOS App Icon Specs](https://developer.apple.com/ios/human-interface-guidelines/graphics/app-icon-specifications/)
