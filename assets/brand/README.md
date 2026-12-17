# Sunshine icon

The monitor represents the host PC. A pointer crossing the lower-right
corner represents remote input from a Moonlight client. The charcoal mark
spans about 69% of the light gray tile, matching the proportions of HomeNet.

The window and tray marks use a transparent background and thinner strokes
to keep the pointer distinct at menu bar and title bar sizes.

- `sunshine.svg` is the vector master for the application and installer icon.
- `sunshine.png`, `sunshine.ico` and `sunshine.icns` are generated from that master.
- `ui/qt/assets/sunshine-mark.svg` is the light gray mark for dark windows.
- `sunshine-mark-light.svg` uses dark gray for light windows.
- `sunshine-tray.svg` is the monochrome macOS template, tinted by the system.

The Qt executable embeds ICO on Windows and ICNS in the macOS bundle. Runtime
icons are rendered at multiple resolutions rather than scaling one 64 px image.
The existing host/installer packaging also consumes the shared brand assets.

Regenerate the native files with the same Qt 6.12 renderer used by the panel:

```sh
cmake -S tools/brand-icons -B build/brand-icons
cmake --build build/brand-icons
build/brand-icons/brand-icons assets/brand/sunshine.svg assets/brand
```

PNG and ICO are generated on all supported build hosts. ICNS generation runs
on macOS using `iconutil`. The generated icons are committed so release builds
do not require an extra image-conversion tool.
