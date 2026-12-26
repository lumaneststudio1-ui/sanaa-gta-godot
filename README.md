# صنعاء GTA 3D

A Godot 4.3 Android driving game built around an OpenStreetMap-derived model of central Sana'a.

## Current game systems

- Drivable 4x4 pickup, SUV, sedan taxi and route minibus/bus.
- VehicleBody3D chassis and four VehicleWheel3D suspension/traction wheels.
- Touch steering wheel, optional arrow steering, accelerator, brake, handbrake, horn and boost.
- Follow, hood, panorama and overhead camera modes.
- Day, sunset and night lighting presets.
- In-city AI traffic using bounded road paths.
- Searchable city landmarks, teleport points and waypoint guidance.
- Satellite-backed mini-map and full map.
- Archive photo gallery with photographer, date and reuse-license information.

## Build

The repository workflow builds an Android ARM64 APK with Godot 4.3 and Android Build Tools 34.

The workflow downloads the reproducible photo and optional GLB assets, runs Python validation, imports the project, runs a headless scene smoke test, exports the APK and checks its Android package/version metadata.

Run the data tests locally with:

```bash
python3 -m unittest discover -s tests -v
python3 -m py_compile scripts/*.py tests/*.py
```

The Sana'a photo downloader and all four GLB vehicle downloads are required in CI. The workflow verifies JPEG/GLB signatures before import so the Android package cannot silently fall back to placeholder vehicles. Procedural meshes remain only as a development fallback when opening the project without running the asset-preparation scripts.

## City-data attribution

Map geometry is derived from © OpenStreetMap contributors and distributed under the Open Database License (ODbL) 1.0. See [OpenStreetMap copyright](https://www.openstreetmap.org/copyright).

## Third-party media

See [ASSET_CREDITS.md](ASSET_CREDITS.md) for photo and vehicle-model sources, authors, and licenses.

## Important limitations

This project is a driving-game prototype with a real city-data foundation. Godot's built-in VehicleBody3D has documented handling limitations; vehicle parameters are tuned for playable mobile driving, not a validated real-world vehicle dynamics simulation. City traffic follows curated road polylines and is not yet a full traffic simulation with lights, lane rules, or collision-aware intersections.

The archive photographs are references of Sana'a at their stated capture dates, not live imagery and not a claim that every pictured street is current. Imported CC0 models are generic unbranded vehicles selected to match local traffic categories; they are not manufacturer-authenticated Toyota or bus assets.
