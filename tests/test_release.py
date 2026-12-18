"""Offline release checks. No external credentials, uploads or remote repository."""
import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch, Mock

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import release
from releases import build, publish


class Selection(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.products = json.loads(json.dumps(build.PRODUCTS))
        for product in self.products.values():
            product.pop("baseline", None)
            for folder in product["folders"]:
                path = self.root / folder
                path.mkdir(exist_ok=True)
                (path / "Main.lua").write_text("-- initial")
            toc = self.root / product["toc"]
            toc.parent.mkdir(parents=True, exist_ok=True)
            toc.write_text("## Version: 1.0.0\n")
        self.git("init", "-q")
        self.git("add", ".")
        self.git("-c", "user.email=test@example.com", "-c", "user.name=Test", "commit", "-qm", "base")
        for key in self.products:
            self.git("tag", f"bff/{key}/v1.0.0")
        for mock in [patch.object(build, "ROOT", self.root), patch.object(build, "PRODUCTS", self.products),
                     patch.object(build, "git", self.git)]:
            mock.start()
            self.addCleanup(mock.stop)

    def git(self, *args):
        return subprocess.check_output(["git", *args], cwd=self.root, text=True).strip()

    def test_private_paths(self):
        path = self.root / "example.lua"
        for value in ["C:" + "\\" + "Users" + r"\Example\file", "/" + "home/example/file", "/" + "mnt/c/game",
                      "WTF" + "/Account/example", "123456" + "#1"]:
            path.write_text(value)
            with self.assertRaisesRegex(ValueError, "example.lua"):
                build.check_private_paths()
        path.write_text('os.getenv("BFF_AUDIT_BOOK")')
        build.check_private_paths()

    def test_routing(self):
        self.assertEqual(build.plan(), {})
        for folder, expected in {
            "BFF": {"mage", "enchanter"}, "BFF_Enchanting": {"mage", "enchanter"},
            "BFF_Mage": {"mage"}, "BFF_Professions": {"mage"}, "BFFShopper": {"shopper"},
            "editions/Enchanter": {"enchanter"}, "tests": set(), "site": set()
        }.items():
            file = self.root / folder / "New.lua"
            file.parent.mkdir(exist_ok=True)
            file.write_text("new")
            self.assertEqual(set(build.plan()), expected)
            file.unlink()
        (self.root / "BFF/Main.lua").unlink()
        self.assertEqual(set(build.plan()), {"mage", "enchanter"})

    def test_independent_tags(self):
        (self.root / "BFF/Main.lua").write_text("v2")
        self.git("-c", "user.email=test@example.com", "-c", "user.name=Test", "commit", "-qam", "shared change")
        self.git("tag", "bff/mage/v1.0.1")
        result = build.plan()
        self.assertEqual(list(result), ["enchanter"])
        self.assertEqual(result["enchanter"]["notes"], ["shared change"])
        self.assertEqual(result["enchanter"]["version"], "1.0.1")

    def test_duplicate_projects(self):
        for product in self.products.values():
            (self.root / product["toc"]).write_text("## Version: 1.0.0\n## X-Curse-Project-ID: 123\n")
        with self.assertRaises(ValueError):
            build.plan()

    def test_versions(self):
        self.assertEqual(build.next_version("0.9.9", "0.9.1"), "0.9.10")
        self.assertEqual(build.next_version("0.1.0-beta.1", "0.1.0-beta.1"), "0.1.0-beta.2")
        self.assertEqual(build.next_version("0.1.0-beta.3", "0.1.0"), "0.1.0")
        with self.assertRaises(ValueError):
            build.version_key("1.2.3/../oops")


class DownloadPicker(unittest.TestCase):
    def test_links_and_labels_follow_independent_release_versions(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            build.snapshot(root)
            versions = {"mage": "2.0.0", "enchanter": "1.1.0-beta.3", "shopper": "1.0.4"}
            build.website(root, versions)
            for lang in ("", "fr"):
                page = (root / "site" / lang / "index.html").read_text()
                picker = page.partition('class="download-picker"')[2].partition('</details>')[0]
                self.assertEqual(picker.count('class="download-version"'), 3)
                for key, version in versions.items():
                    slug = build.PRODUCTS[key]["slug"]
                    link = f"downloads/{slug}-{version}.zip"
                    self.assertEqual(picker.count(link), 2 if key == "mage" else 1)
                    for item in picker.split("</a>"):
                        if link in item:
                            self.assertIn(version, item.partition(link)[2])
                            self.assertIn(build.PRODUCTS[key]["name"], item)


class Delivery(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.info = dict(version="1.0.0", stores={"curseforge": "123"}, name="Example", channel="beta", archive="example.zip")
        self.file = self.root / "site/downloads/example.zip"
        self.file.parent.mkdir(parents=True)
        self.file.write_bytes(b"archive")
        (self.root / "example.md").write_text("Example")
        mock = patch.object(publish, "OUT", self.root)
        mock.start()
        self.addCleanup(mock.stop)

    @patch.dict("os.environ", {"BFF_WEBSITE_HOST": "example-site", "BFF_WEBSITE_ROOT": "/srv/example"})
    def test_local_target(self):
        self.assertEqual(publish.website_target(), ("example-site", "/srv/example"))
        for key, value in [("HOST", "-option"), ("ROOT", "/"), ("ROOT", "/srv/../test"), ("ROOT", "/srv/a b")]:
            with patch.dict("os.environ", {"BFF_WEBSITE_" + key: value}):
                with self.assertRaises(ValueError):
                    publish.website_target()

    @patch.object(publish, "upload", return_value="42")
    def test_retry(self, upload):
        publish.deliver("example", self.info, "curseforge", self.root)
        publish.deliver("example", self.info, "curseforge", self.root)
        upload.assert_called_once()
        self.file.write_bytes(b"changed")
        with self.assertRaises(RuntimeError):
            publish.deliver("example", self.info, "curseforge", self.root)

    @patch.object(publish, "upload", side_effect=TimeoutError)
    def test_uncertain_upload_requires_manual_check(self, upload):
        with self.assertRaises(TimeoutError):
            publish.deliver("example", self.info, "curseforge", self.root)
        with self.assertRaises(RuntimeError):
            publish.deliver("example", self.info, "curseforge", self.root)
        upload.assert_called_once()

    @patch.object(publish, "token", return_value="fake")
    @patch("http.client.HTTPSConnection")
    def test_store_responses(self, connection, _):
        for store, status, data, ok in [("curseforge", 200, b'{"id":123}', True), ("curseforge", 200, b"{}", False),
                                        ("curseforge", 401, b"", False), ("wago", 201, b"", True),
                                        ("wago", 302, b"", False), ("wago", 500, b"", False)]:
            client = connection.return_value
            client.getresponse.return_value = Mock(status=status, read=lambda: data)
            args = (store, "123", "Example", "1.0.0", "beta", "notes", self.file)
            if ok:
                self.assertTrue(publish.upload(*args))
            else:
                with self.assertRaises(RuntimeError):
                    publish.upload(*args)
            body = client.request.call_args.args[2]
            self.assertIn(b"archive", body)
            self.assertNotIn(b"fake", body)
            self.assertIn(b"17053" if store == "curseforge" else b"1.60.1", body)

    @patch.object(publish, "remote_hashes", return_value={})
    def test_site_checks(self, remote):
        page = self.root / "site/index.html"
        page.write_text("downloads/absent.zip")
        with self.assertRaises(RuntimeError):
            publish.website_check(self.root)
        page.write_text("downloads/example.zip")
        publish.website_check(self.root)
        remote.return_value = {"downloads/example.zip": "different"}
        with self.assertRaises(RuntimeError):
            publish.website_check(self.root)

    def test_changed_review(self):
        folder = self.root / "candidate"
        folder.mkdir()
        (folder / "test.md").write_text("original")
        publish.save(folder / "manifest.json", {"files": build.hashes(folder)})
        code = build.digest((folder / "manifest.json").read_bytes())[:16]
        folder.rename(self.root / code)
        with patch.object(release, "OUT", self.root):
            release.load(code)
            (self.root / code / "test.md").write_text("changed")
            with self.assertRaises(ValueError):
                release.load(code)


if __name__ == "__main__":
    unittest.main()
