"""Tests for the scripts behind Settings: bin/hc-update, bin/hc-loginpad, hypr/settings.lua. Run: python test/test_settings.py"""
import json
import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent


class Base(unittest.TestCase):
    def setUp(self):
        self.root = Path(tempfile.mkdtemp())
        self.log = self.root / "log"
        self.log.write_text("")
        (self.root / "bin").mkdir()
        self.env = dict(os.environ, HOME=str(self.root), XDG_CONFIG_HOME=str(self.root / ".config"), PATH=f"{self.root / 'bin'}:{os.environ['PATH']}",
                        GIT_CONFIG_GLOBAL="/dev/null", GIT_AUTHOR_NAME="t", GIT_AUTHOR_EMAIL="t@t", GIT_COMMITTER_NAME="t", GIT_COMMITTER_EMAIL="t@t")

    def tearDown(self):
        shutil.rmtree(self.root)

    def fake(self, name, body=""):
        f = self.root / "bin" / name
        f.write_text(f'#!/bin/bash\necho "{name} $*" >> "{self.log}"\n{body}\n')
        f.chmod(0o755)

    def run_(self, *cmd, code=0, **kw):
        r = subprocess.run([str(c) for c in cmd], env=self.env, capture_output=True, text=True, **kw)
        self.assertEqual(r.returncode, code, r.stderr)
        return r.stdout.strip()


class Update(Base):
    def setUp(self):
        super().setUp()
        self.fake("kitty")
        self.fake("systemctl", 'case "$*" in *is-enabled*) exit 1 ;; esac')
        self.up = self.root / "up"
        self.up.mkdir()
        self.git(self.up, "init", "-qb", "main")
        for d in ("bin", "quickshell"):
            (self.up / d).mkdir()
        shutil.copy(REPO / "bin/hc-update", self.up / "bin/hc-update")
        (self.up / "quickshell/shell.qml").write_text("1\n")
        self.commit("first")
        self.repo = self.root / "dotfiles"
        self.git(self.root, "clone", "-q", self.up, self.repo)
        self.link = self.root / ".config/quickshell/hyprland-config"
        self.link.parent.mkdir(parents=True)
        self.link.symlink_to(self.repo / "quickshell")

    def git(self, at, *a):
        self.run_("git", "-C", at, *a)

    def commit(self, name):
        (self.up / "file").write_text(name)
        self.git(self.up, "add", "-A")
        self.git(self.up, "commit", "-qm", name)

    def check(self):
        return json.loads(self.run_(self.repo / "bin/hc-update", "check"))

    def test_up_to_date_then_new(self):
        self.assertEqual(self.check(), {"count": 0, "changes": [], "can": True, "why": ""})
        self.commit('a "quoted" change')
        self.commit("another")
        got = self.check()
        self.assertEqual((got["count"], got["changes"], got["can"]), (2, ["another", 'a "quoted" change'], True))

    def test_not_installable(self):
        self.commit("new")
        (self.repo / "file").write_text("mine")
        self.assertIn("changed by hand", self.check()["why"])
        self.git(self.repo, "checkout", "-q", "--", "file")
        self.git(self.repo, "checkout", "-qb", "other")
        self.assertIn("this is other", self.check()["why"])
        self.link.unlink()
        self.assertIn("separate copy", self.check()["why"])
        self.run_(self.repo / "bin/hc-update", "install", code=1)
        self.run_(self.repo / "bin/hc-update", "auto", "on", code=1)
        self.assertNotIn("kitty", self.log.read_text())
        self.assertNotIn("enable --now", self.log.read_text())

    def test_server_gone(self):
        shutil.rmtree(self.up)
        self.assertIn("could not be reached", self.check()["why"])

    def test_auto(self):
        self.assertEqual(self.run_(self.repo / "bin/hc-update", "auto"), "off")
        self.run_(self.repo / "bin/hc-update", "auto", "on")
        units = self.root / ".config/systemd/user"
        self.assertIn(f'ExecStart="{self.repo}/bin/hc-autoupdate"', (units / "dotfiles-autoupdate.service").read_text())
        self.assertIn("enable --now dotfiles-autoupdate.timer", self.log.read_text())
        (units / "dotfiles-autoupdate.service").write_text("own")        # one that is there already stays as it is
        self.run_(self.repo / "bin/hc-update", "auto", "on")
        self.assertEqual((units / "dotfiles-autoupdate.service").read_text(), "own")
        self.run_(self.repo / "bin/hc-update", "auto", "off")
        self.assertIn("disable --now", self.log.read_text())


class Loginpad(Base):
    def setUp(self):
        super().setUp()
        self.etc, self.mine = self.root / "etc.conf", self.root / "own/kmscon.conf"
        self.env.update(HC_KMSCON_ETC=str(self.etc), HC_KMSCON_MINE=str(self.mine))
        self.fake("pkexec", '"$@"')

    def pad(self, what, code=0):
        return self.run_(REPO / "bin/hc-loginpad", what, code=code)

    def test_on_off(self):
        self.assertEqual(self.pad("status"), "none")
        self.pad("on", code=1)
        self.etc.write_text("no-mouse\n")
        self.assertEqual(self.pad("status"), "off")
        self.pad("on")
        self.assertEqual(self.pad("status"), "on")
        self.assertEqual(self.mine.read_text(), "xkb-options=numpad:mac\n")
        self.assertTrue(self.etc.read_text().startswith((REPO / "ly/kmscon.conf").read_text()))
        self.pad("on")
        self.assertEqual(self.mine.read_text().count("numpad:mac"), 1)
        self.pad("off")
        self.assertEqual((self.pad("status"), self.mine.read_text()), ("off", ""))

    def test_keeps_the_rest(self):
        self.etc.write_text("x\n")
        self.mine.parent.mkdir()
        for before, on in (("xkb-layout=de\nxkb-options=caps:none\n", "xkb-options=caps:none,numpad:mac"), ("xkb-options=a:b,c:d\nfont-size=20\n", "xkb-options=a:b,c:d,numpad:mac")):
            self.mine.write_text(before)
            self.pad("on")
            self.assertIn(on + "\n", self.mine.read_text())
            self.pad("off")
            self.assertEqual(self.mine.read_text(), before)

    def test_refused(self):
        self.etc.write_text("no-mouse\n")
        self.fake("pkexec", "exit 126")
        self.pad("on", code=1)
        self.assertEqual((self.etc.read_text(), self.mine.exists()), ("no-mouse\n", False))


class Hyprland(Base):
    """hypr/settings.lua against a Hyprland that only writes down what it is told"""
    def lua(self, settings, call):
        f = self.root / "settings.json"
        if settings is not None:
            f.write_text(json.dumps(settings))
        self.env["HC_SETTINGS"] = str(f)
        stub = """
        local function show(v) if type(v) ~= "table" then return tostring(v) end local k = {} for n in pairs(v) do k[#k+1] = n end table.sort(k)
            local o = {} for _, n in ipairs(k) do o[#o+1] = n .. "=" .. show(v[n]) end return "{" .. table.concat(o, " ") .. "}" end
        hl = { config = function(t) print("config " .. show(t)) end, monitor = function(t) print("monitor " .. show(t)) end, exec_cmd = function(c) print("run " .. c) end, on = function(e, f) print("on " .. e) f() end }
        """
        return self.run_("lua", "-e", stub + f'local m = dofile("{REPO}/hypr/settings.lua"); {call}')

    def test_nothing_set(self):
        self.assertEqual(self.lua(None, "m.apply() m.start()"), "")
        self.assertEqual(self.lua({}, 'm.apply() m.start() m.apply("input") m.apply("displays")'), "")

    def test_input(self):
        out = self.lua({"input": {"layout": "cz", "accel": False, "natural": False, "numlock": False}}, 'm.apply("input")')
        self.assertEqual(out, "config {input={accel_profile=flat kb_layout=cz kb_variant= natural_scroll=false numlock_by_default=false}}")

    def test_displays(self):
        out = self.lua({"displays": {"DP-1": {"size": "2560x1440", "hz": "143.97", "x": -1680, "y": 0, "scale": 1.25, "turn": 1}}}, 'm.apply("displays")')
        self.assertEqual(out, "monitor {mode=2560x1440@143.97 output=DP-1 position=-1680x0 scale=1.25 transform=1}")

    def test_start(self):
        out = self.lua({"startup": {"apps": ["firefox", "it's"]}}, "m.start()")
        self.assertEqual(out.splitlines(), ["on hyprland.start", "run gtk-launch 'firefox'", "run gtk-launch 'it'\\''s'"])


if __name__ == "__main__":
    unittest.main()
