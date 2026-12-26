import json
import math
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


class SanaWorldDataTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.data = json.loads((ROOT / "assets/data/sanaa_map.json").read_text(encoding="utf-8"))

    def test_required_city_layers_are_present(self):
        self.assertGreaterEqual(len(self.data.get("roads", [])), 300)
        self.assertGreaterEqual(len(self.data.get("buildings", [])), 900)
        self.assertGreaterEqual(len(self.data.get("landmarks", [])), 10)
        self.assertGreaterEqual(len(self.data.get("trafficPaths", [])), 20)

    def test_road_geometry_is_finite_and_usable(self):
        roads = self.data["roads"]
        for road in roads:
            points = road.get("p", [])
            self.assertGreaterEqual(len(points), 2)
            self.assertGreater(float(road.get("w", 0)), 0)
            for point in points:
                self.assertEqual(len(point), 2)
                self.assertTrue(math.isfinite(float(point[0])))
                self.assertTrue(math.isfinite(float(point[1])))

    def test_buildings_have_positive_dimensions(self):
        for building in self.data["buildings"]:
            for key in ("x", "z", "w", "d", "h", "a"):
                self.assertTrue(math.isfinite(float(building[key])))
            self.assertGreater(float(building["w"]), 0)
            self.assertGreater(float(building["d"]), 0)
            self.assertGreater(float(building["h"]), 0)

    def test_named_city_landmarks_exist(self):
        names = {str(item.get("n", "")) for item in self.data.get("landmarks", [])}
        self.assertTrue(any("باب اليمن" in name for name in names))
        self.assertTrue(any("التحرير" in name for name in names))
        self.assertTrue(any("الزبيري" in name for name in names))

    def test_spawn_is_inside_playable_bounds(self):
        meta = self.data["meta"]
        spawn = meta["spawn"]
        self.assertLessEqual(abs(float(spawn["x"])), float(meta["boundX"]))
        self.assertLessEqual(abs(float(spawn["z"])), float(meta["boundZ"]))

    def test_traffic_routes_are_available_inside_playable_world(self):
        meta = self.data["meta"]
        bound_x = float(meta["boundX"])
        bound_z = float(meta["boundZ"])
        valid = [
            path for path in self.data["trafficPaths"]
            if len(path) >= 3 and all(
                abs(float(point[0])) <= bound_x and abs(float(point[1])) <= bound_z
                for point in path
            )
        ]
        self.assertGreaterEqual(len(valid), 15)


class PhotoAttributionTests(unittest.TestCase):
    def test_each_photo_has_reuse_license_and_source(self):
        photos = json.loads((ROOT / "assets/photos/credits.json").read_text(encoding="utf-8"))
        self.assertGreaterEqual(len(photos), 3)
        for photo in photos:
            self.assertTrue(photo["file"].endswith(".jpg"))
            self.assertIn("CC BY-SA", photo["license"])
            self.assertTrue(photo["author"])
            self.assertTrue(photo["source_page"].startswith("https://commons.wikimedia.org/"))
            self.assertTrue(photo["license_url"].startswith("https://creativecommons.org/"))


    def test_downloaded_photographs_are_real_jpegs(self):
        records = json.loads((ROOT / "assets/photos/credits.json").read_text(encoding="utf-8"))
        for record in records:
            image_path = ROOT / "assets/photos" / record["file"]
            self.assertTrue(image_path.is_file(), f"Missing photograph: {image_path.name}")
            self.assertTrue(image_path.read_bytes().startswith(b"\xff\xd8\xff"), f"Invalid JPEG: {image_path.name}")

    def test_downloaded_vehicle_models_are_real_glb_scenes(self):
        records = json.loads((ROOT / "assets/models/credits.json").read_text(encoding="utf-8"))
        hashes = set()
        expected_wheels = {"Wheel_FL", "Wheel_FR", "Wheel_RL", "Wheel_RR"}
        self.assertGreaterEqual(len(records), 8)
        for record in records:
            model_path = ROOT / "assets/models" / record["file"]
            self.assertTrue(model_path.is_file(), f"Missing vehicle model: {model_path.name}")
            data = model_path.read_bytes()
            self.assertGreater(len(data), 1000)
            self.assertTrue(data.startswith(b"glTF"), f"Invalid GLB: {model_path.name}")
            self.assertEqual(int.from_bytes(data[4:8], "little"), 2)
            self.assertEqual(int.from_bytes(data[8:12], "little"), len(data))
            chunk_length = int.from_bytes(data[12:16], "little")
            chunk_type = int.from_bytes(data[16:20], "little")
            self.assertEqual(chunk_type, 0x4E4F534A)
            gltf = json.loads(data[20:20 + chunk_length].decode("utf-8").rstrip(" \\t\\r\\n\\0"))
            names = {str(node.get("name", "")) for node in gltf.get("nodes", [])}
            self.assertTrue(gltf.get("meshes"), f"No mesh geometry in {model_path.name}")
            self.assertIn("Body", names, f"No Body node in {model_path.name}")
            self.assertTrue(expected_wheels.issubset(names), f"Missing separate wheels in {model_path.name}")
            self.assertFalse(any("bulk downloads are not allowed" in name.lower() for name in names))
            digest = __import__("hashlib").sha256(data).hexdigest()
            self.assertNotIn(digest, hashes, f"Duplicate vehicle geometry in {model_path.name}")
            hashes.add(digest)

    def test_cc0_vehicle_models_have_source_records(self):
        models = json.loads((ROOT / "assets/models/credits.json").read_text(encoding="utf-8"))
        self.assertGreaterEqual(len(models), 8)
        for model in models:
            self.assertTrue(model["file"].endswith(".glb"))
            self.assertEqual(model["license"], "CC0 1.0")
            self.assertTrue(model["source"].startswith("https://toolbenchdev.com/gamedev/"))
            self.assertTrue(model["source_page"].startswith("https://toolbenchdev.com/gamedev/"))
            self.assertEqual(model["triangles"] > 0, True)


if __name__ == "__main__":
    unittest.main()
