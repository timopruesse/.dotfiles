#!/usr/bin/env python3
"""Link Claude Code settings and hook scripts into ~/.claude; preserves all other state.

The `dotfiles` symlink task skips `.claude` (it holds machine-local state), so the
hook scripts that settings.json references have to be linked file by file here.
"""
import os
from pathlib import Path


def install(home=None, source=None):
    home = Path(home) if home is not None else Path.home()
    source = Path(source) if source is not None else Path(__file__).resolve().parent
    resources = source / '.claude'
    target = home / '.claude'
    links = [(resources / 'settings.json', target / 'settings.json')]
    links.extend((p, target / 'hooks' / p.name)
                 for p in sorted((resources / 'hooks').iterdir()) if p.is_file())

    # Preflight every destination before changing anything. Never replace personal files.
    for src, dest in links:
        if not src.exists():
            raise RuntimeError(f'missing Claude resource: {src}')
        if (dest.exists() or dest.is_symlink()) and dest.resolve() != src.resolve():
            raise RuntimeError(f'Claude resource collision: {dest}; move or merge it first')

    for src, dest in links:
        dest.parent.mkdir(parents=True, exist_ok=True)
        if not (dest.exists() or dest.is_symlink()):
            dest.symlink_to(os.path.relpath(src, dest.parent))
    print(f'Claude settings and hooks linked in {target}')


if __name__ == '__main__':
    install()
