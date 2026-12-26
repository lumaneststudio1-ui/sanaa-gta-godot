#!/usr/bin/env python3
"""Download the exact Wikimedia Commons photographs listed in assets/photos/credits.json.

This runs in CI before Godot's import pass, so the photographs are packaged into the
Android PCK without requiring network access while the game is running.
"""
from __future__ import annotations

import json
import sys
import time
from pathlib import Path
from urllib.parse import urlencode, urlparse
from urllib.request import Request, urlopen

ROOT = Path(__file__).resolve().parents[1]
PHOTO_DIR = ROOT / "assets" / "photos"
MANIFEST = PHOTO_DIR / "credits.json"
USER_AGENT = "SanaaGTA/1.3.0 (Android game asset build; Wikimedia Commons attribution in credits.json)"
MAX_IMAGE_BYTES = 8 * 1024 * 1024


def read_url(url: str, timeout: int = 45) -> tuple[bytes, str]:
    request = Request(url, headers={"User-Agent": USER_AGENT})
    with urlopen(request, timeout=timeout) as response:
        data = response.read(MAX_IMAGE_BYTES + 1)
        content_type = response.headers.get("Content-Type", "").split(";", 1)[0].lower()
    if len(data) > MAX_IMAGE_BYTES:
        raise RuntimeError(f"Download exceeds {MAX_IMAGE_BYTES} bytes: {url}")
    return data, content_type


def commons_thumbnail(title: str) -> tuple[bytes, str]:
    query = urlencode({
        "action": "query",
        "format": "json",
        "prop": "imageinfo",
        "iiprop": "url",
        "iiurlwidth": "1280",
        "titles": title,
    })
    api_url = "https://commons.wikimedia.org/w/api.php?" + query
    payload, _ = read_url(api_url)
    result = json.loads(payload.decode("utf-8"))
    pages = result.get("query", {}).get("pages", {})
    page = next(iter(pages.values()), {})
    info = (page.get("imageinfo") or [None])[0]
    if not info:
        raise RuntimeError(f"Wikimedia Commons returned no image for {title}")
    image_url = info.get("thumburl") or info.get("url")
    parsed_url = urlparse(image_url or "")
    allowed_hosts = {"upload.wikimedia.org", "thumb.wikimedia.org"}
    if parsed_url.scheme != "https" or parsed_url.hostname not in allowed_hosts:
        raise RuntimeError(f"Unexpected Wikimedia image URL for {title}: {image_url!r}")
    data, content_type = read_url(image_url)
    if not data.startswith(b"\xff\xd8\xff"):
        raise RuntimeError(f"Downloaded asset is not a JPEG: {title} ({content_type})")
    return data, content_type


def main() -> int:
    PHOTO_DIR.mkdir(parents=True, exist_ok=True)
    records = json.loads(MANIFEST.read_text(encoding="utf-8"))
    failures: list[str] = []
    for record in records:
        name = record["file"]
        title = record["commons_title"]
        destination = PHOTO_DIR / name
        try:
            data = b""
            for attempt in range(3):
                try:
                    data, _ = commons_thumbnail(title)
                    break
                except Exception:
                    if attempt == 2:
                        raise
                    time.sleep(2 * (attempt + 1))
            destination.write_bytes(data)
            print(f"Downloaded {name}: {len(data):,} bytes ({record['license']}; {record['author']})")
        except Exception as exc:
            failures.append(f"{name}: {exc}")
    if failures:
        print("Photo download failed:", file=sys.stderr)
        for failure in failures:
            print(f"  - {failure}", file=sys.stderr)
        return 1
    print(f"Prepared {len(records)} licensed Sana'a photographs.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
