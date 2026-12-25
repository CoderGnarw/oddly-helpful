"""Repository checks that run anywhere Python does (no Godot needed).

These guard the promises in the brief that are cheap to prove:
- every tunable JSON file parses and holds sane starter values
- every player-facing string key used by code exists in en.strings (D5)
- no em dashes anywhere in shipped text (Section 9)
- every audio file the code references exists on disk (A6)
- the installer/workflow version contract is spelled consistently
- the Godot project pins 4.4 and the Compatibility renderer
"""
import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GAME = ROOT / "game"
TEXT_SUFFIXES = {".md", ".gd", ".json", ".strings", ".yml", ".iss", ".py", ".cfg", ".godot", ".txt", ".tscn"}


def load_strings():
    strings = {}
    for line in (GAME / "strings" / "en.strings").read_text(encoding="utf-8").splitlines():
        stripped = line.strip()
        if not stripped or stripped.startswith("#") or "=" not in stripped:
            continue
        key, value = stripped.split("=", 1)
        strings[key.strip()] = value.strip()
    return strings


def load_json(name):
    return json.loads((GAME / "data" / name).read_text(encoding="utf-8"))


def json_key_values(node):
    """Collect values of *_key / *_keys entries anywhere in parsed JSON."""
    found = []
    if isinstance(node, dict):
        for key, value in node.items():
            if key.endswith("_key") and isinstance(value, str):
                found.append(value)
            elif key.endswith("_keys") and isinstance(value, list):
                found.extend(v for v in value if isinstance(v, str))
            else:
                found.extend(json_key_values(value))
    elif isinstance(node, list):
        for item in node:
            found.extend(json_key_values(item))
    return found


class TestDataFiles(unittest.TestCase):
    def test_all_json_parses(self):
        for name in ("feel.json", "economy.json", "jobs.json", "tools.json"):
            self.assertIsInstance(load_json(name), dict, name)

    def test_feel_values_sane(self):
        feel = load_json("feel.json")
        self.assertTrue(6 <= feel["backpack_capacity"] <= 8)
        self.assertGreater(feel["hop_velocity"], 0)
        self.assertLess(feel["hop_velocity"], 4.5, "hop stays modest (H10)")
        self.assertGreater(feel["walk_speed"], 2.0)

    def test_three_jobs_with_fees(self):
        jobs = load_json("jobs.json")["jobs"]
        self.assertEqual([j["id"] for j in jobs], ["job1_system", "job2_persuasion", "job3_display"])
        for job in jobs:
            self.assertGreater(job["base_fee"], 0)

    def test_tools_include_odd_trio(self):
        ids = {t["id"] for t in load_json("tools.json")["tools"]}
        self.assertTrue({"mallet", "duct_tape", "mystery_wrench"} <= ids)

    def test_reputation_levels_rise(self):
        levels = load_json("economy.json")["reputation_levels"]
        thresholds = [level["xp"] for level in levels]
        self.assertEqual(thresholds, sorted(thresholds))
        self.assertGreaterEqual(len(levels), 3)

    def test_sorting_objects_have_zones(self):
        allowed = {"love", "memory", "heavy", "odd"}
        for obj in load_json("jobs.json")["sorting_objects"]:
            self.assertIn(obj["desired_zone"], allowed, obj["id"])


class TestStrings(unittest.TestCase):
    def test_every_code_key_exists(self):
        strings = load_strings()
        used = set()
        pattern = re.compile(r'\.t\(\s*"([^"]+)"')
        for script in (GAME / "scripts").glob("*.gd"):
            # Keys ending in "_" are dynamic prefixes (opt_rebind_ + action);
            # their expansions are listed explicitly below.
            used.update(k for k in pattern.findall(script.read_text(encoding="utf-8")) if not k.endswith("_"))
        # Keys built indirectly from data files must exist too.
        for name in ("feel.json", "economy.json", "jobs.json", "tools.json"):
            used.update(json_key_values(load_json(name)))
        # Dynamic keys main.gd builds from dictionaries and ids.
        used.update({
            "herbert_done_job1", "herbert_done_job2", "herbert_done_job3",
            "herbert_secret_job1", "herbert_secret_job2", "herbert_secret_job3",
            "herbert_active_job1", "herbert_active_job2", "herbert_active_job3",
            "herbert_hint_job1_1", "herbert_hint_job1_2", "herbert_hint_job1_3",
            "herbert_hint_job2_1", "herbert_hint_job2_2",
            "herbert_hint_job3_1", "herbert_hint_job3_2",
            "shelf_stage_1", "shelf_stage_2", "shelf_stage_3", "stool_stage_1",
            "wanda_name", "pip_name", "herbert_name",
            "opt_rebind_interact", "opt_rebind_notebook", "opt_rebind_backpack",
            "outcome_correct", "outcome_crooked", "outcome_temporary",
            "outcome_funny", "outcome_new_problem", "outcome_secret",
        })
        missing = sorted(used - set(strings))
        self.assertEqual(missing, [], f"missing string keys: {missing}")

    def test_no_string_key_is_empty(self):
        for key, value in load_strings().items():
            self.assertTrue(value, key)


class TestRepoRules(unittest.TestCase):
    def test_no_em_dashes_anywhere(self):
        offenders = []
        for path in ROOT.rglob("*"):
            if ".git" in path.parts or not path.is_file():
                continue
            if path.suffix.lower() not in TEXT_SUFFIXES:
                continue
            text = path.read_text(encoding="utf-8", errors="ignore")
            if "\u2014" in text:
                offenders.append(str(path.relative_to(ROOT)))
        self.assertEqual(offenders, [])

    def test_no_tabs_in_workflows(self):
        for workflow in (ROOT / ".github" / "workflows").glob("*.yml"):
            self.assertNotIn("\t", workflow.read_text(encoding="utf-8"), workflow.name)

    def test_required_docs_exist(self):
        for name in ("README.md", "ROADMAP.md", "ARCHITECTURE.md", "TECH_STACK.md",
                     "ART_GUIDE.md", "MODDING.md", "ASSETS.md", "CREDITS.md",
                     "CHANGELOG.md", "LICENSE", "DECISIONS.md", "KNOWN_ISSUES.md"):
            self.assertTrue((ROOT / name).is_file(), name)
        for name in ("install-guide.md", "dev-setup.md", "testing-checklist.md"):
            self.assertTrue((ROOT / "docs" / name).is_file(), name)


class TestAudioAndAssets(unittest.TestCase):
    def test_referenced_audio_exists(self):
        audio_dir = GAME / "assets" / "audio"
        referenced = set()
        source = (GAME / "scripts" / "audio_fx.gd").read_text(encoding="utf-8")
        for name in re.findall(r'"([a-z_]+)"', source.split("SFX_NAMES")[1].split("]")[0]):
            referenced.add(name + ".wav")
        referenced.add("music_loop.wav")
        for script in (GAME / "scripts").glob("*.gd"):
            for ref in re.findall(r'res://assets/audio/([A-Za-z0-9_]+\.wav)', script.read_text(encoding="utf-8")):
                referenced.add(ref)
        # Material foley follows the material_kind naming rule.
        for material in ("wood", "metal", "fabric", "plush"):
            referenced.add(f"{material}_pickup.wav")
            referenced.add(f"{material}_putdown.wav")
        missing = sorted(r for r in referenced if not (audio_dir / r).is_file())
        self.assertEqual(missing, [])
        # The music loop is a real loop, not a 0.5s click.
        self.assertGreater((audio_dir / "music_loop.wav").stat().st_size, 50_000)

    def test_icon_files_exist(self):
        self.assertTrue((ROOT / "installer" / "oddly-helpful.ico").is_file())
        self.assertTrue((GAME / "icon.png").is_file())
        self.assertTrue((GAME / "icon.svg").is_file())


class TestGodotProject(unittest.TestCase):
    def test_project_pins(self):
        project = (GAME / "project.godot").read_text(encoding="utf-8")
        self.assertIn('config/features=PackedStringArray("4.4", "GL Compatibility")', project)
        self.assertIn('renderer/rendering_method="gl_compatibility"', project)
        self.assertIn('run/main_scene="res://main.tscn"', project)
        for autoload in ("Strings", "GameConfig", "GameState", "AudioFx"):
            self.assertIn(autoload + "=", project)

    def test_main_scene_minimal(self):
        scene = (GAME / "main.tscn").read_text(encoding="utf-8")
        self.assertIn('path="res://scripts/main.gd"', scene)
        self.assertIn('type="Node3D"', scene)

    def test_export_preset_windows(self):
        preset = (GAME / "export_presets.cfg").read_text(encoding="utf-8")
        self.assertIn('name="Windows Desktop"', preset)
        self.assertIn('platform="Windows Desktop"', preset)
        self.assertIn("data/*.json", preset)

    def test_godot_version_consistent(self):
        tech = (ROOT / "TECH_STACK.md").read_text(encoding="utf-8")
        self.assertIn("4.4-stable", tech)
        for workflow in ("build.yml", "release.yml"):
            text = (ROOT / ".github" / "workflows" / workflow).read_text(encoding="utf-8")
            self.assertIn("4.4-stable", text, workflow)
            self.assertIn("windows-latest", text, workflow)


class TestInstallerContract(unittest.TestCase):
    def test_inno_script_defines(self):
        script = (ROOT / "installer" / "oddly-helpful.iss").read_text(encoding="utf-8")
        self.assertIn("#ifndef AppVersion", script)
        self.assertIn("#ifndef AppSource", script)
        self.assertIn("OutputBaseFilename=OddlyHelpful-Setup-v{#AppVersion}", script)
        self.assertIn("DefaultDirName={autopf}\\OddlyHelpful", script)
        self.assertIn("PrivilegesRequired=admin", script)

    def test_release_workflow_passes_defines(self):
        workflow = (ROOT / ".github" / "workflows" / "release.yml").read_text(encoding="utf-8")
        self.assertIn("/DAppVersion=", workflow)
        self.assertIn("/DAppVersionNumeric=", workflow)
        self.assertIn("/DAppSource=", workflow)
        self.assertIn("checksums.txt", workflow)
        self.assertIn("softprops/action-gh-release@v2", workflow)

    def test_changelog_has_release_sections(self):
        changelog = (ROOT / "CHANGELOG.md").read_text(encoding="utf-8")
        self.assertIn("## [0.1.0-pre.1]", changelog)


if __name__ == "__main__":
    unittest.main()
