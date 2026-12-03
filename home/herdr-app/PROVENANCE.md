# Native Herdr source snapshots

`mods/dotfiles-spaces/` and `layouts/dotfiles-main.json` are owned snapshots
of the native Herdr app 0.1.19 resources (`mods/sheet-side/` spaces view and
`layouts/main.json`), not cloned through the live app. The source app reported
`herdr-app 0.1.19`.

The original SHA-256 hashes are:

| Shipped file | SHA-256 |
| --- | --- |
| `layouts/main.json` | `08cdd5c44005cc9ab5c12ced4b085ecd10c9e3bf55b3db2873c03cd3c8e25036` |
| `mods/sheet-side/main.js` | `26d8a6b07904366c9c413fa11a9f8baf4a3c1effc31307c4923a837ed944ad06` |
| `mods/sheet-side/spaces.js` | `091f9f0a0aa4248fa9b60e745a772422fa1d1ff67f7b764a486996cf5d92ed9a` |
| `mods/sheet-side/menus.js` | `9af45b03ea5c8481a7cb912a7f433217c48ca9b4069c98f03aff655c8fa2ee36` |
| `mods/sheet-side/mod.json` | `e8e0a91d23a0addf19f9f4dab48f597f252a1d44e5063e4d6ae884a88cbf735d` |

`mods/dotfiles-tabs/` is an owned snapshot of the shipped `mods/sheet-tabs/`
from herdr-app 0.1.19 (`main.js`, `mod.json`, `sidebar.js`, `foot-left.svg`,
`foot-right.svg`, plus the four `win-*.svg` icons from `mods/tabs/`):

| Shipped file | SHA-256 |
| --- | --- |
| `mods/sheet-tabs/main.js` | `8c3b49d3904d98d3008a16d4ddce8bde10ff2ff06d7f9f4ee69682731d2def8a` |
| `mods/sheet-tabs/mod.json` | `ef07988dcd229c7f9197330896b048d35c73e6227fe41ed4996852f6db832d67` |
| `mods/sheet-tabs/sidebar.js` | `a5d7ad9dd3fc0dcbcd0b4179c35e24bdb6853379d74ee7f4f69ca58f60a96833` |
| `mods/sheet-tabs/foot-left.svg` | `c3adaea9799d41328ecc71017ded49e8b466c4e6caad8e36eb04595e5fda4982` |
| `mods/sheet-tabs/foot-right.svg` | `81bba828496ef1a04633d7734075aca10d66384d569c98f03aff655c8fa2ee36` |
| `mods/tabs/win-close.svg` | `bc46f314ea68818459856618e10f694e53cccd947b3069286f1988927e8a1fac` |
| `mods/tabs/win-max.svg` | `d8f2df2b1c3b3416ab765be0ad0b6f453f4c89e0c01ac01e4e10bd12e01b109a` |
| `mods/tabs/win-min.svg` | `c2f8d7d1e117f99b73970816877a926becb3da102cd706fd0f0ce1780259cd52` |
| `mods/tabs/win-restore.svg` | `69ccde33c78d83ce39972ef129e158dd09fb19d3002bd709047801802fbad51d` |

Its only changes are the header comment, its own `foot-*.svg` and `win-*.svg`
asset paths, the `nvim` command (`Ctrl+Shift+D`), the always-offered `prs` and
`outputs` panels (including their widths in responsive layout math), and their
buttons beside Files and Changes.

The agents block uses the shipped `sheet-side` (`part: "agents"`) mod directly;
`alt-1`..`alt-9` bind to the built-in `agent.select:1`..`agent.select:9`
commands introduced in herdr-app 0.1.18.

`mods/dotfiles-changes/` is an owned snapshot of the shipped `mods/changes/`
from herdr-app 0.1.17 (`main.js` and `mod.json`):

| Shipped file | SHA-256 |
| --- | --- |
| `mods/changes/main.js` | `4862e73feea587aa767de33de0ccfd3b82900eaf9f7f95304c858871db34eacb` |
| `mods/changes/mod.json` | `e8e0a91d23a0addf19f9f4dab48f597f252a1d44e5063e4d6ae884a88cbf735d` |

Its local changes add `diff.js` for numbered rows, syntax spans, and the diff
palette, and render those spans and change markers in the virtualized rows.
The layout keeps the `changes` child ID, and the tab bar uses the shipped icon.

`mods/dotfiles-prs/` is original code modeled on the shipped `changes` mod,
not a clone of it. `mods/dotfiles-outputs/` is original code; its preview
reader mirrors the shipped `files` mod's.

The layout points to the owned spaces, tabs, and Changes mods, keeps the
shipped `sheet-side` (top, agents, footer) and `sheet-pane` mods, and adds
`prs` and `outputs` children (all with `bare: true`) to the `panel-body` stack. The grouped sidebar
retains shipped Git refresh, machine state, worktree nesting, rows,
menus, dragging, compact numbering, and shared colors. Its additions are
`grouping.js`, row location fields, and collapsible owner section rendering.
Owner folds persist as machine-owner pairs under `owners.folded`, separate
from `machines.folded`. Invalid saved owner-fold JSON or root types default
to open sections, and invalid array entries are ignored. Owner headings use
the shipped chevrons and retain clickable P, W, and O labels in compact mode.
The mod also handles malformed saved machine-fold state and uses an explicit
if/else in the machine fold callback. Generated types and editor configuration
are not vendored. Shared icons and overlays still come from shipped mods.

## Design selection

Two read-only architect candidates explored a vendored clone and an
installer-generated clone. An independent read-only cross-judge preferred
the vendored clone. The implementation follows that choice.

A vendored clone installs before the app's first launch and makes the final
runtime code directly reviewable. A generator would need pinned installed
source hashes, transformation anchors, and compatibility fixtures. It
would still need maintenance whenever the shipped source changes. The
vendored clone accepts manual upstream reconciliation instead of adding a
source-rewriting installer.

The useful part retained from the generator proposal is explicit source
provenance. Hashes document the baseline; they do not gate installation.
The installer owns an explicit list of resource files and backs up changed
copies. It does not mirror directories or own app state.

## Refresh the snapshot

Compare the installed shipped resources with these hashes after app
updates. Review changes to the shipped spaces, agents, tabs, and Changes mods
and the main layout. Port relevant upstream fixes to the owned snapshots.
Update the hashes and clone version after reviewing a new baseline.

The adapter tests execute owner and machine fold callbacks, check independent
visibility and original indices, and restore saved folds through the actual
mod initializer. They also cover malformed owner-fold storage.

Run the Python installer and JavaScript tests listed in
[Native Herdr app preferences](../../docs/HERDR-APP.md). Install into a
temporary app home and run `herdr-app check` there. A passing check does
not verify painting or later interactions. Review the actual sidebar after
explicit activation before calling a new baseline visually verified.
