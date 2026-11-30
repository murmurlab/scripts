"""Isolated integration checks: python3 tests/backup_home_test.py."""

import os
from pathlib import Path
import shutil
import subprocess
import tarfile
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]
MODULE = ROOT / "modules/backup_home/main.bash"
BASH = shutil.which("bash")


class BackupMenuTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="backup menu ")
        self.addCleanup(self.temp.cleanup)
        self.work = Path(self.temp.name)
        self.home = self.work / "home"
        self.source = self.home / "source space"
        self.source.mkdir(parents=True)
        (self.source / "keep space.txt").write_text("keep me\n")
        (self.source / "skip.tmp").write_text("exclude me\n")
        (self.source / "empty directory").mkdir()
        (self.source / "broken link").symlink_to("missing target")

    def menu(self, lines, *, path=None, tail="printf '\\nPARENT_ALIVE\\n'"):
        env = dict(os.environ, HOME=str(self.home))
        if path is not None:
            env["PATH"] = str(path)
        result = subprocess.run(
            [BASH, "--noprofile", "--norc", "-c", 'source "$1"; ' + tail,
             "test", str(MODULE)],
            input="\n".join(lines) + "\n", text=True, capture_output=True,
            cwd=self.work, env=env, timeout=30,
        )
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("PARENT_ALIVE", result.stdout)
        return result.stdout + result.stderr

    def backup(self, extra=()):
        archive = self.work / "home backup.tar.gz"
        output = self.menu([
            "2", "~/source space", "3", str(archive), *extra, "r", "", "q",
        ])
        self.assertIn("Çıkış kodu: 0", output)
        archives = list(self.work.glob("home backup_*.tar.gz"))
        self.assertEqual(len(archives), 1, output)
        return archives[0], output

    def test_backup_verification_excludes_and_file_types(self):
        archive, _ = self.backup(["5", "e", "*.tmp", "q", "7"])
        with tarfile.open(archive) as handle:
            names = handle.getnames()
            self.assertTrue(any(name.endswith("keep space.txt") for name in names))
            self.assertFalse(any(name.endswith("skip.tmp") for name in names))
            self.assertTrue(any(name.endswith("empty directory") for name in names))
            self.assertTrue(any(member.issym() for member in handle.getmembers()))
        self.assertFalse((self.work / "home backup.tar.gz").exists())

    def test_dry_run_ignores_output_and_post_backup_verification(self):
        output = self.menu([
            "2", "~/source space", "3", str(self.work / "not created/out.tar.gz"),
            "7", "1", "2", "r", "", "q",
        ])
        self.assertIn("Çıkış kodu: 0", output)
        command = next(line for line in output.splitlines() if "Çalıştırılan komut:" in line)
        self.assertIn("--dry-run", command)
        self.assertNotIn("--verify", command)
        self.assertFalse((self.work / "not created").exists())

    def test_existing_archive_auto_detection(self):
        archive, _ = self.backup()
        output = self.menu(["1", "3", "4", str(archive), "r", "", "q"])
        self.assertIn("Çıkış kodu: 0", output)
        command = next(line for line in output.splitlines() if "Çalıştırılan komut:" in line)
        self.assertNotIn("--compression", command)

    def test_relative_source_and_uncompressed_backup(self):
        output = self.menu([
            "2", "home/source space", "3", "plain.tar", "6", "none", "7", "r", "", "q",
        ])
        self.assertIn("Çıkış kodu: 0", output)
        archives = list(self.work.glob("plain_*.tar"))
        self.assertEqual(len(archives), 1, output)
        with tarfile.open(archives[0], "r:") as handle:
            self.assertTrue(any(name.endswith("keep space.txt") for name in handle.getnames()))

    def test_main_menu_dispatch(self):
        # Exercise only the dispatch loop, without startup hooks that install/update files.
        loop = (ROOT / "bootstrap.bash").read_text().split(
            '\nwhile true; do\n  clear\n', 1
        )[1]
        program = (
            'clear() { :; }; top_banner() { :; }; linex() { :; }; '
            'stat() { :; }; runner() { printf "MODULE:%s\\n" "$1"; }; '
            'while true; do\n  clear\n' + loop
        )
        result = subprocess.run(
            [BASH, "--noprofile", "--norc", "-c", program], input="b\nq\n",
            capture_output=True, text=True, timeout=10,
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("MODULE:backup_home", result.stdout)

    def test_runner_opens_directory_module(self):
        result = subprocess.run(
            [BASH, "--noprofile", "--norc", "-c",
             'source "$1/core_init.bash"; rootmur="$1"; '
             'clear() { :; }; linex() { :; }; '
             'runner backup_home; printf "PARENT_ALIVE\\n"', "test", str(ROOT)],
            input="q\n", capture_output=True, text=True, cwd=self.work,
            env=dict(os.environ, HOME=str(self.home)), timeout=10,
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("=== backup_home ===", result.stdout)
        self.assertIn("PARENT_ALIVE", result.stdout)

    def test_runner_still_opens_file_module(self):
        modules = self.work / "modules"
        modules.mkdir()
        (modules / "sample.bash").write_text("printf 'FILE_MODULE_LOADED\\n'\n")
        result = subprocess.run(
            [BASH, "--noprofile", "--norc", "-c",
             'source "$1/core_init.bash"; rootmur="$2"; '
             'clear() { :; }; linex() { :; }; runner sample',
             "test", str(ROOT), str(self.work)],
            capture_output=True, text=True, timeout=10,
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("FILE_MODULE_LOADED", result.stdout)

    def test_exclusion_add_and_remove(self):
        archive, _ = self.backup(["5", "e", "*.txt", "e", "*.tmp", "s", "1", "q"])
        with tarfile.open(archive) as handle:
            names = handle.getnames()
            self.assertTrue(any(name.endswith("keep space.txt") for name in names))
            self.assertFalse(any(name.endswith("skip.tmp") for name in names))

    def test_existing_output_is_preserved(self):
        target = self.work / "existing.tar.gz"
        target.write_bytes(b"do not overwrite")
        output = self.menu(["2", str(self.source), "3", str(target), "r", "", "q"])
        self.assertIn("Çıktı yolu zaten mevcut", output)
        self.assertEqual(target.read_bytes(), b"do not overwrite")

    def test_archive_cannot_be_its_own_log(self):
        archive, _ = self.backup()
        link = self.work / "log link"
        link.symlink_to(archive)
        original = archive.read_bytes()
        output = self.menu(["1", "3", "4", str(archive), "9", str(link), "r", "", "q"])
        self.assertIn("aynı dosya olamaz", output)
        self.assertEqual(archive.read_bytes(), original)

    def test_missing_output_and_source_are_reported(self):
        output = self.menu(["r", "", "2", "/nonexistent/backup-menu-source", "r", "", "q"])
        self.assertIn("Çıktı arşiv yolunu belirtin", output)
        self.assertIn("kaynak dizin seçin", output)

    def test_corrupt_archive_failure_returns_to_menu(self):
        archive = self.work / "broken.tar.gz"
        archive.write_bytes(b"not an archive")
        output = self.menu(["1", "3", "4", str(archive), "r", "", "q"])
        self.assertIn("Çıkış kodu: 2", output)
        self.assertIn("İşlem hatayla tamamlandı", output)
        self.assertGreater(output.count("=== backup_home ==="), 3)

    def test_literal_shell_characters_and_log_path(self):
        literal = self.source / "$(touch INJECTED); *.txt"
        literal.write_text("literal filename")
        log = self.home / "logs/error log.txt"
        archive, output = self.backup(["9", "~/logs/error log.txt", "8"])
        with tarfile.open(archive) as handle:
            self.assertTrue(any(name.endswith(literal.name) for name in handle.getnames()))
        self.assertTrue(log.is_file())
        self.assertFalse((self.work / "INJECTED").exists())
        self.assertIn("--verbose", output)

    def test_missing_compressor_is_reported(self):
        tools = self.work / "tools"
        tools.mkdir()
        for name in ("bash", "tar", "dirname", "basename", "mkdir", "find", "date",
                     "mv", "sed", "sort", "comm"):
            (tools / name).symlink_to(shutil.which(name))
        output = self.menu(["6", "pigz", "1", "2", "2", str(self.source), "r", "", "q"], path=tools)
        self.assertIn("Gerekli araç bulunamadı: pigz", output)

    def test_non_gnu_tar_is_reported(self):
        tools = self.work / "tools"
        tools.mkdir()
        tar = tools / "tar"
        tar.write_text("#!/bin/bash\nprintf 'bsdtar test\\n'\n")
        tar.chmod(0o755)
        output = self.menu(["1", "2", "2", str(self.source), "r", "", "q"],
                           path=str(tools) + os.pathsep + os.environ["PATH"])
        self.assertIn("GNU tar gerektirir", output)

    def test_settings_are_isolated_and_reset(self):
        tail = ('source "$1"; printf "\\nPARENT_ALIVE\\n"; '
                '[[ "$source_dir" == parent && "$mode" == parent ]]')
        env = dict(os.environ, HOME=str(self.home))
        result = subprocess.run(
            [BASH, "--noprofile", "--norc", "-c",
             'source_dir=parent; mode=parent; source "$1"; ' + tail, "test", str(MODULE)],
            input="2\n/changed\n6\nnone\n8\nq\nq\n", capture_output=True,
            text=True, cwd=self.work, env=env, timeout=10,
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        last_menu = result.stdout.split("=== backup_home ===")[-1]
        self.assertIn(f"Kaynak dizin: {self.home}", last_menu)
        self.assertIn("Sıkıştırma: gzip", last_menu)
        self.assertIn("Ayrıntılı çıktı: false", last_menu)

    def test_help_and_eof_return_to_parent(self):
        output = self.menu(["h", "", "q"])
        self.assertIn("COMPRESSION METHODS:", output)
        self.menu([])


if __name__ == "__main__":
    unittest.main()
