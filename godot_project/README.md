# Highvale — Native Godot 4.4 Game (Windows EXE & Android APK)

This folder is a complete, runnable **Godot 4.4.1** open-world alpine game built with **GDScript** and custom shaders, wired to `/.github/workflows/godot-build.yml` at the repository root.

## How to Build Native `.exe` and `.apk` via GitHub Actions
1. Push this repository to GitHub (the workflow lives at `.github/workflows/godot-build.yml`).
2. Open the **Actions** tab on GitHub and watch **Build Highvale (Windows EXE & Android APK)** run automatically.
3. Once green, download the compiled binaries from the workflow run's **Artifacts**:
   - **Highvale-Windows-x86_64** → `Highvale.exe` (standalone x86_64 executable with embedded `.pck`)
   - **Highvale-Android-APK** → `Highvale-debug.apk` (installable right away on Android ARM64 devices)
4. **Signed release APKs (optional)**: Add repository secrets `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_USER`, and `ANDROID_KEYSTORE_PASSWORD` under **Settings → Secrets and variables → Actions**.
5. **Automated GitHub Releases**: Run `git tag v0.1.0 && git push --tags` to automatically publish zipped Windows + Android builds under GitHub **Releases**.

## Included Gameplay Features
- **Human-scaled (1.8 m) articulated explorer** with walking/running animation and `36°` max slope climbing realism
- **Unlocked 360° camera look** (`-75°` to `+75°` pitch) with mouse drag and mobile touch drag so you can freely look straight up at the sky, sun, stars, and soaring peaks
- **RDR-scale sculpted snow peaks**, eroded winding river canyon, alpine lake, cascading waterfall with mist, and cliff cavern archway
- **Dynamic weather** (`Clear`, `Cloudy`, `Rain`, `Storm`, `Snow`, `Fog`) and **24-hour day-night solar cycle**
- **Procedural `MultiMeshInstance3D` instancing** powered by `data/registries.json` (120 flora species, 112 stone archetypes, 108 minor environmental details)
- **Live procedural Minimap HUD** (`scripts/minimap_hud.gd`) plotting baked terrain + exact `MultiMeshInstance3D` scatter positions + rotating player heading cone
- **Cross-platform controls**: `WASD` / Arrow keys, `Shift` Sprint, `Space` Jump, Mouse drag look, and Android virtual touch thumbstick + Sprint/Jump buttons
