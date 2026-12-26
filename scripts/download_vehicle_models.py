#!/usr/bin/env python3
"""Download individually published CC0 GLB vehicles from Toolbench's free kit.

The source page publishes each asset separately, including real-world dimensions,
separate centred Wheel_FL/FR/RL/RR objects and a recolourable Body/Paint material.
Every GLB is checked at the binary and glTF scene-graph levels. This explicitly
rejects the anti-bulk-download placeholder files returned by the previous source.
"""
from __future__ import annotations

import json
import struct
import sys
import time
from hashlib import sha256
from pathlib import Path
from urllib.request import Request, urlopen

ROOT = Path(__file__).resolve().parents[1]
MODEL_DIR = ROOT / "assets" / "models"
MANIFEST = MODEL_DIR / "credits.json"
USER_AGENT = "SanaaGTA/1.3.0 (Godot Android build; CC0 Toolbench low-poly vehicles)"
MAX_BYTES = 2 * 1024 * 1024
REQUIRED_WHEELS = {"Wheel_FL", "Wheel_FR", "Wheel_RL", "Wheel_RR"}


def download_model(url: str, title: str) -> tuple[bytes, dict]:
    request = Request(url, headers={
        "User-Agent": USER_AGENT,
        "Accept": "model/gltf-binary, application/octet-stream, */*",
    })
    with urlopen(request, timeout=60) as response:
        data = response.read(MAX_BYTES + 1)
        final_url = response.geturl()

    if len(data) > MAX_BYTES:
        raise RuntimeError(f"{title}: GLB exceeds {MAX_BYTES} bytes")
    if not final_url.startswith("https://toolbenchdev.com/"):
        raise RuntimeError(f"{title}: unexpected download host {final_url}")
    if len(data) < 20 or not data.startswith(b"glTF"):
        preview = data[:120].decode("utf-8", errors="replace")
        raise RuntimeError(f"{title}: response is not a GLB binary: {preview!r}")

    version, declared_length = struct.unpack_from("<II", data, 4)
    if version != 2 or declared_length != len(data):
        raise RuntimeError(
            f"{title}: invalid GLB header version={version}, "
            f"declared={declared_length}, actual={len(data)}"
        )

    chunk_length, chunk_type = struct.unpack_from("<II", data, 12)
    if chunk_type != 0x4E4F534A or chunk_length < 2 or 20 + chunk_length > len(data):
        raise RuntimeError(f"{title}: no valid glTF JSON chunk")

    gltf = json.loads(data[20:20 + chunk_length].decode("utf-8").rstrip(" \\t\\r\\n\\0"))
    nodes = gltf.get("nodes", [])
    meshes = gltf.get("meshes", [])
    names = {str(node.get("name", "")) for node in nodes}

    if not meshes or not nodes:
        raise RuntimeError(f"{title}: GLB has no actual scene geometry")
    if any("bulk downloads are not allowed" in name.lower() for name in names):
        raise RuntimeError(f"{title}: source returned an anti-bulk-download placeholder")
    missing_wheels = REQUIRED_WHEELS - names
    if missing_wheels:
        raise RuntimeError(f"{title}: missing separate wheel nodes: {sorted(missing_wheels)}")
    if not any(name.lower() == "body" for name in names):
        raise RuntimeError(f"{title}: missing expected Body node")

    return data, gltf


def main() -> int:
    MODEL_DIR.mkdir(parents=True, exist_ok=True)
    records = json.loads(MANIFEST.read_text(encoding="utf-8"))
    hashes: set[str] = set()

    for record in records:
        destination = MODEL_DIR / record["file"]
        last_error = None
        for attempt in range(3):
            try:
                data, gltf = download_model(record["source"], record["title"])
                digest = sha256(data).hexdigest()
                if digest in hashes:
                    raise RuntimeError("Duplicate GLB payload; refusing to package repeated geometry.")
                hashes.add(digest)
                destination.write_bytes(data)
                wheels = sorted(
                    name for name in (node.get("name", "") for node in gltf.get("nodes", []))
                    if str(name).startswith("Wheel_")
                )
                print(
                    f"Downloaded {record['file']}: {len(data):,} bytes, "
                    f"{len(gltf.get('meshes', []))} meshes, wheels={','.join(wheels)}, "
                    f"SHA256={digest}, {record['license']}"
                )
                last_error = None
                break
            except Exception as exc:
                last_error = exc
                if attempt < 2:
                    time.sleep(2 * (attempt + 1))
        if last_error is not None:
            print(f"::error::Required vehicle asset failed: {record['file']}: {last_error}", file=sys.stderr)
            return 1

    print(f"Prepared all {len(records)}/{len(records)} real CC0 vehicle GLB models.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
