# صنعاء GTA 3D

An Android open-world 3D gameplay prototype built with Godot 4.3 around an OpenStreetMap-derived model of central Sana'a.

## Playable systems

- Third-person pedestrian character with collision, gravity, walking, sprinting and jumping.
- Mobile on-foot D-pad, sprint/jump buttons, and right-side drag camera control.
- Proximity-based enter/exit interaction with the player's vehicle.
- Switchable pedestrian and driving control layouts.
- Drivable 4x4 pickup, SUV, taxi and route minibus.
- VehicleBody3D chassis with four VehicleWheel3D suspension/traction wheels.
- Mobile steering wheel or arrow steering, accelerator, brake/reverse, handbrake, horn and boost.
- Follow, hood, panorama and overhead vehicle camera modes.
- Day, sunset and night lighting presets.
- In-city AI traffic using bounded road paths.
- City landmarks, teleport points and waypoint guidance.
- Satellite-backed mini-map and full map.
- Sana'a archive photo gallery with photographer, date and license attribution.

## Build

The GitHub Actions workflow builds an Android ARM64 APK with Godot 4.3 and Android Build Tools 34 (package `com.alisalah.sanaagta`, version 1.4.0 / versionCode 7).

The workflow downloads and verifies the photo and eight CC0 GLB vehicle assets, runs Python validation, imports the project, runs a headless scene smoke test, exports the APK and checks Android package/version metadata.

Run data tests locally with:

```bash
python3 -m unittest discover -s tests -v
python3 -m py_compile scripts/*.py tests/*.py
```

## City-data attribution

Map geometry is derived from © OpenStreetMap contributors and distributed under the Open Database License (ODbL) 1.0. See [OpenStreetMap copyright](https://www.openstreetmap.org/copyright).

## Third-party media

See [ASSET_CREDITS.md](ASSET_CREDITS.md) for photo and vehicle-model sources, authors, and licenses.

## Current development limits

This is the first open-world gameplay slice, not a finished GTA-scale game and not feature-equivalent to QTA 5. The pedestrian character currently uses a procedural placeholder model. Story missions, combat/weapons, civilian pedestrian NPCs, shops/interiors, police/wanted system, save progression and a full visual rebuild of city buildings are not implemented yet.

Traffic uses curated road paths rather than a full traffic simulation with signals, lane rules and collision-aware intersections. Vehicle handling is tuned for playable mobile driving, not validated real-world vehicle dynamics. The archival Sana'a photographs are reference images at their stated capture dates, not live street imagery. Imported vehicle models are generic and unbranded, not manufacturer-authenticated Toyota scans.
