# Subway Dash

A colorful 3D endless subway runner with the supplied Subway Surfers map and character models. The browser build lives in `subway/index.html` with its GLB assets; the Godot project remains available as well.

## Run the browser game

Serve the `subway` folder over HTTP, then open it in a browser. For example, from the project folder run `npx http-server subway` and open the local address it prints. Internet access is needed to load Three.js from its CDN. Avoid opening `index.html` directly as a `file://` URL because browsers block loading the local 3D assets that way.

## Run the Godot project

Open `project.godot` in Godot 4.7+ and press **F6** (current scene) or **F5** (project). The game opens in a portrait, phone-shaped test window; no APK export is needed. Press **START RUN** to begin and **RUN AGAIN** after a crash. When using a GitHub checkout, run `python scripts/assemble_runner_model.py` first to reconstruct the runner model from its checked-in chunks; the Android workflow does this automatically.

## Build an Android APK with GitHub Actions

The `Build Android APK` workflow exports a debug APK for 64-bit ARM Android devices. Run it manually from the repository’s **Actions** tab, or push a code change. When the run finishes, download the `street-runner` artifact from the run’s **Artifacts** section; it contains `street-runner.apk`. No signing secrets are required for this debug build.

## Controls

- **Phone touch:** swipe left/right to switch lanes, swipe up to jump, and swipe down to slide (Subway Surfers-style gestures).
- **Desktop swipe testing:** click and drag in the running game; mouse-to-touch emulation is enabled in the project.
- **Keyboard:** Left / Right arrows or A / D to switch lanes; Space / Up / W to jump; Down / S / Shift to slide.

Distance and collected coins are shown in the HUD. Speed gradually increases during each run.

## Project files

- `main.tscn`: game entry scene
- `scripts/runner_game.gd`: procedural 3D world, player movement, obstacles, pickups, and UI

## Sparky MCP

The Swallowtail addon exposes the running editor on loopback only using Streamable HTTP at `http://127.0.0.1:9100/mcp` (unless that port is occupied; it can auto-select 9100–9115). Keep this addon enabled while developing. It provides editor control and game inspection tools; disable it and exclude `addons/swallowtail/*` from export builds before shipping.
