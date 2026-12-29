# Real 3D Models Directory (Drop-in Pipeline)

`ModelLibrary` automatically detects and instances real `.glb`, `.gltf`, `.obj`, or `.tscn` models placed in these folders—with zero code changes needed. Any slot without a custom file falls back cleanly to Highvale's sculpted procedural mesh.

## Exact Folder & Filename Conventions
- **`trees/`** — `tree_01.glb` … `tree_50.glb` (matches `id` entries in `res://data/registries.json`)
- **`stones/`** — `stone_01.glb` … `stone_50.glb`
- **`details/`** — `detail_01.glb` … `detail_50.glb`
- **`grass/`** — `grass_01.glb` (Meadow), `grass_02.glb` (Golden Prairie), `grass_03.glb` (Forest Fringe), `grass_04.glb` (Alpine Tundra)
- **`character/`** — `explorer.glb` (rigged human female with optional `AnimationPlayer` clips named `Idle`, `Walk`, `Run`, `Jump`, `Crouch`, `Swim`)

## Recommended Free CC0 Sources
- **Poly Haven** (`polyhaven.com/models`) — realistic rocks, trees, ferns, grass clumps
- **Quaternius** (`quaternius.com`) — stylized/realistic nature packs & animated female explorer rigs
- **Kenney Nature Kit** (`kenney.nl/assets/nature-kit`) — lightweight mobile-ready `.glb` trees, stones, details

Once you place `.glb` files here and push to GitHub, `.github/workflows/godot-build.yml` automatically imports and packs them into both `Highvale.exe` and `Highvale.apk`.
