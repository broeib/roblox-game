# Keeping GitHub and the live game in sync

Two kinds of content, each with one source of truth:

| What | Source of truth | How it gets to the other side |
|---|---|---|
| **Code**: `ReplicatedStorage.Shared`, all of `ServerScriptService`, all of `StarterPlayer.StarterPlayerScripts` | `roblox-sim-project/src/` in git | **Rojo** writes it into Studio live |
| **Map**: everything else (Workspace, Lighting, ServerStorage, Remotes, Assets, terrain, ...) | Studio | **`lune run pull`** snapshots it to `roblox-sim-project/place/Map.rbxl` |

The **drift check** workflow fails whenever the game saved on Roblox doesn't match `main`.

## One-time setup

1. **Tools**: install [Rokit](https://github.com/rojo-rbx/rokit), then run `rokit install` in the repo. That installs the Rojo and Lune versions pinned in `rokit.toml`.
2. **Studio plugin**: `rojo plugin install`, then restart Studio.
3. **Open Cloud API key**: on create.roblox.com → Open Cloud → API Keys, create a key **under your user account** (not a group) with these permissions:
   - `legacy-asset:manage`: lets `pull` and `check` download the place.
   - `universe:publish` on Mochi Frogs: only needed for `lune run publish`.

   Restrict it to GitHub's IPs, or use `0.0.0.0/0` while you test.
4. **GitHub**: add the key as the repo secret `ROBLOX_API_KEY`. Create an Environment named `production`, with yourself as a required reviewer, so the publish workflow asks before it runs.
5. **Locally**: `export ROBLOX_API_KEY=...` (for example in `~/.zshrc`, never in the repo).

## Daily workflow

**Code changes**
1. In a terminal, `cd roblox-sim-project && rojo serve`.
2. In Studio, open the Rojo plugin and click **Connect**. Studio's scripts now mirror your checkout. Switching branches switches the game's code.
3. Edit code in the repo only. Never edit those scripts in Studio, because Rojo overwrites them.
4. Commit, then merge to `main`.

**Map changes**
1. Edit the world in Studio, then **Save** (Ctrl/Cmd+S).
2. `cd roblox-sim-project && lune run pull`, then commit `place/Map.rbxl` along with any code that depends on it.

**Publishing**
- **Normal path (from Studio):** make sure Rojo is connected to an up-to-date `main` checkout, then use File → Publish to Roblox. Afterwards run `lune run check`, which must print `In sync`.
- **From GitHub:** Actions → *Publish to Roblox* (manual). It refuses if Studio has map edits you haven't pulled yet. It also refuses by default because the place has SurfaceAppearances (on the area gates and the promo board), which Roblox's publish API doesn't update. Only tick the override if none of those changed.

## Commands (run from `roblox-sim-project/`)

| Command | What it does |
|---|---|
| `lune run check` | Exit 1 if the latest saved place differs from `src/` or `place/Map.rbxl` |
| `lune run pull` | Snapshot the map into `place/Map.rbxl`, and report any code drift |
| `lune run pull -- --code` | Also copy Studio's scripts into `src/`, for when someone edited code in Studio |
| `lune run build` | Build `build/MochiFrogs.rbxl` (map + `src/`) to open or test locally |
| `lune run publish -- --confirm` | Build and publish through Open Cloud, with the safety checks above |

Any of these can read a local file instead of downloading: add `-- --file path/to/place.rbxl`, or `--version N` for a specific saved version.

## CI runner

GitHub-hosted runners are blocked by an account billing issue, so every workflow runs on a **self-hosted runner on the dev Mac** (`~/actions-runner`, name and label `mochi-mac`, installed as a launchd service so it starts at login). Jobs only run while that Mac is awake and online; queued jobs wait until it is.

- Status: `gh api repos/broeib/roblox-game/actions/runners`
- Stop/start: `cd ~/actions-runner && ./svc.sh stop` / `./svc.sh start`
- To go back to hosted runners once billing is fixed, change `runs-on: [self-hosted, mochi-mac]` to `runs-on: ubuntu-latest` in `.github/workflows/*.yml`.

## Gotchas

- **The check compares against the latest *saved* version**, not the published one. Studio's Team Create autosaves, so the check sees work in progress. That's intended: Studio should never hold code that isn't in git.
- **Collaborative Editing** (Team Create script drafts) can block Rojo's writes. If scripts don't update, turn it off under Game Settings → Security.
- **`ServerStorage.Backups`** holds old copies of scripts. They're map content, not running code, and are safe to delete.
- **Non-script instances inside the code folders** (for example a RemoteEvent placed in `ServerScriptService`) would be deleted by Rojo. Keep them in `ReplicatedStorage.Remotes` or another map folder. `check` flags these.
