# OrcinusKit

[Orcinus for iOS](https://github.com/ArtLoz/Orcinus-iOS), the open-source OrcaSlicer for iPhone, as a framework another app can show. All the slicing and all the screens are Orcinus's and [OrcaSlicer](https://github.com/OrcaSlicer/OrcaSlicer)'s; this repository only holds the changes.

- `prepare.py` changes a checkout of Orcinus (0.1.5, pinned in the workflows). It takes out Firebase and the network code for printers, print clouds and profile updates, and adds the entry point.
- `Kit/OrcinusKit.swift` is that entry point: open these models for this printer with these filaments, and hand back the sliced `.gcode.3mf` when Print is tapped. Its interface is Objective-C.
- `package.sh` builds `OrcinusKit.xcframework`. `try.sh` runs `Host` and `UITests`, a small app that tries it.
- The `engine` workflow builds OrcaSlicer's engine, and the `kit` workflow the framework.

The app that embeds it must give its main thread an 8 MB stack: `OTHER_LDFLAGS = -Wl,-stack_size,0x800000`.

Licence: AGPL-3.0, like Orcinus and OrcaSlicer (`LICENSE`).
