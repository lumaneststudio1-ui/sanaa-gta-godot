#!/usr/bin/env python3
"""Fetch CC0 glTF vehicles from Innerscene's public download endpoints.

The Android build requires these source-controlled credits to resolve to real GLB files.
The downloader accepts only GLB binaries (glTF magic) and fails closed if any model is unavailable.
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
USER_AGENT = "SanaaGTA/1.3.0 (CC0 vehicle model pack downloader)"
MAX_BYTES = 10 * 1024 * 1024


def download_model(slug: str) -> bytes:
    url = f"https://www.innerscene.com/api/library/{slug}/download"
    request = Request(url, headers={"User-Agent": USER_AGENT, "Accept": "model/gltf-binary, application/octet-stream, */*"})
    with urlopen(request, timeout=60) as response:
        data = response.read(MAX_BYTES + 1)
        final_url = response.geturl()
    if len(data) > MAX_BYTES:
        raise RuntimeError(f"Model is larger than {MAX_BYTES} bytes: {slug}")
    if not final_url.startswith("https://"):
        raise RuntimeError(f"Non-HTTPS download target: {final_url}")
    if len(data) < 20 or not data.startswith(b"glTF"):
        raise RuntimeError(f"Download did not return a complete GLB binary: {slug}")
    version, declared_length = struct.unpack_from("<II", data, 4)
    if version != 2 or declared_length != len(data):
        raise RuntimeError(
            f"Invalid GLB header for {slug}: version={version}, "
            f"declared={declared_length}, actual={len(data)}"
        )
    first_chunk_length, first_chunk_type = struct.unpack_from("<II", data, 12)
    if first_chunk_type != 0x4E4F534A or first_chunk_length < 2 or 20 + first_chunk_length > len(data):
        raise RuntimeError(f"GLB has no valid JSON chunk: {slug}")
    return data


def main() -> int:
    MODEL_DIR.mkdir(parents=True, exist_ok=True)
    records = json.loads(MANIFEST.read_text(encoding="utf-8"))
    downloaded = 0
    hashes: set[str] = set()
    for record in records:
        destination = MODEL_DIR / record["file"]
        error = None
        for attempt in range(3):
            try:
                data = download_model(record["slug"])
                digest = sha256(data).hexdigest()
                if digest in hashes:
                    raise RuntimeError("Duplicate GLB payload; refusing to package repeated vehicle geometry.")
                hashes.add(digest)
                destination.write_bytes(data)
                print(f"Downloaded {record['file']}: {len(data):,} bytes, SHA256 {digest} ({record['license']})")
                downloaded += 1
                error = None
                break
            except Exception as exc:
                error = exc
                if attempt < 2:
                    time.sleep(2 * (attempt + 1))
        if error is not None:
            print(f"::error::Required 3D vehicle asset unavailable: {record['file']}: {error}", file=sys.stderr)
            return 1
    print(f"Prepared all {downloaded}/{len(records)} CC0 vehicle models.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
