"""Claude setup tests: every hook settings.json runs is portable and gets linked."""
import importlib.util
import json
import re
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / 'home'
spec = importlib.util.spec_from_file_location('setup_claude', SOURCE / 'setup_claude.py')
assert spec is not None and spec.loader is not None
setup_claude = importlib.util.module_from_spec(spec)
spec.loader.exec_module(setup_claude)


def hook_commands():
    settings = json.loads((SOURCE / '.claude/settings.json').read_text())
    return [hook['command'] for groups in settings['hooks'].values()
            for group in groups for hook in group['hooks']]


class ClaudeSetupTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.home = Path(temp.name).resolve()

    def test_hook_script_commands_are_home_relative_and_exist(self):
        scripts = [c for c in hook_commands() if '.claude/hooks/' in c]
        self.assertTrue(scripts)
        for command in scripts:
            match = re.search(r'"\$HOME/\.claude/hooks/([^"/]+)"', command)
            self.assertIsNotNone(match, f'hook path must be "$HOME/.claude/hooks/<file>": {command}')
            self.assertTrue((SOURCE / '.claude/hooks' / match.group(1)).is_file(), command)

    def test_links_settings_and_every_hook_and_is_idempotent(self):
        setup_claude.install(self.home, SOURCE)
        setup_claude.install(self.home, SOURCE)
        claude = self.home / '.claude'
        self.assertEqual((claude / 'settings.json').resolve(), (SOURCE / '.claude/settings.json').resolve())
        for src in (SOURCE / '.claude/hooks').iterdir():
            self.assertEqual((claude / 'hooks' / src.name).resolve(), src.resolve())

    def test_preserves_unrelated_state(self):
        other = self.home / '.claude/hooks/mine.sh'
        other.parent.mkdir(parents=True)
        other.write_text('personal')
        setup_claude.install(self.home, SOURCE)
        self.assertEqual(other.read_text(), 'personal')

    def test_collision_fails_before_linking_anything(self):
        clash = self.home / '.claude/hooks/pane-context-aws.sh'
        clash.parent.mkdir(parents=True)
        clash.write_text('personal')
        with self.assertRaisesRegex(RuntimeError, 'collision'):
            setup_claude.install(self.home, SOURCE)
        self.assertEqual(clash.read_text(), 'personal')
        self.assertFalse((self.home / '.claude/settings.json').exists())

    def test_dotfiles_task_runs_setup(self):
        text = (ROOT / 'machine_setup.yaml').read_text()
        self.assertEqual(text.count('- python3 $HOME/setup_claude.py'), 2)


if __name__ == '__main__':
    unittest.main()
