# Contributing

Issues and pull requests are welcome. This file is for people changing or releasing the tool; [README.md](README.md) covers installing and using it.

## How it works

- **Profiles are launchers, not copies.** `create` makes a small app, `Claude <name>.app`, with Claude's icon. It opens the real, unmodified `Claude.app` with its own data folder (`~/Library/Application Support/Claude-<name>`). Each profile keeps its own login, settings and cache, and every profile updates when Claude does.
- **Sign-ins land in the right place.** `login` checks that no other Claude window is open (or quits them and reopens them afterwards), tells you how to make the browser pick the right account, waits for the sign-in, and warns if two profiles ended up on the same account.
- **Broken setups get found.** `doctor` finds copies of Claude, a hijacked `claude://` handler and profiles that share an account. `doctor --fix` repairs them; anything it removes goes to the Bin.
- **One source of truth.** Everything lives in one bash script, [`bin/claude-profiles`](bin/claude-profiles), that uses only tools built into macOS. The Python and Node.js libraries run it with `--json`, so all of them behave identically.

## Project layout

```
bin/claude-profiles          the whole tool (bash; works with macOS's bash 3.2)
python/claude_profiles/      Python library (calls the script with --json)
js/                          Node.js library + TypeScript types (same)
Formula/claude-profiles.rb   Homebrew formula
tests/                       CLI tests, a fake Claude.app, version check
python/tests/, js/test/      library tests
```

Most changes only touch `bin/claude-profiles`. If you add a command or a JSON field, add it to both libraries and their types too.

Run the tests. They use a fake Claude.app in a temp folder with `CLAUDE_PROFILES_TEST_MODE=1`, so they never open, quit or change your real Claude, and they also run on CI machines without Claude:

```bash
/bin/bash tests/cli.sh                                # CLI on macOS's bash 3.2
python3 -m unittest discover -s python/tests          # Python library
npm test                                              # Node.js library
bash tests/check-versions.sh                          # versions match everywhere
```


## JSON output reference

Run the command with `--json` and parse stdout. Messages for people go to stderr.

```bash
claude-profiles --json list
```
```json
{"profiles":[{"name":"default","open":true,"pid":812,"account":"3f9a1c27-…","theme":"system","app":"/Applications/Claude.app","dataDir":"/Users/you/Library/Application Support/Claude"},
             {"name":"Work","open":false,"pid":null,"account":"b54e08d1-…","theme":"light","app":"/Applications/Claude Work.app","dataDir":"/Users/you/Library/Application Support/Claude-Work"}],
 "sharedAccounts":[]}
```

Go, for example:

```go
out, err := exec.Command("claude-profiles", "--json", "list").Output()
var res struct{ Profiles []struct{ Name, Theme string; Open bool; Account *string } }
json.Unmarshal(out, &res)
```

| Command | JSON on stdout |
|---|---|
| `create`, `theme` | `{"profile": Profile}` |
| `list` | `{"profiles": [Profile], "sharedAccounts": [[a, b]]}` |
| `login` | `{"profile", "signedIn", "account", "previousAccount", "sharedWith": [], "reopened": []}` |
| `remove` | `{"removed", "app", "dataDir", "dataRemoved"}` |
| `doctor` | `{"ok", "problems", "checks": [{"id", "ok", "fixed", "message", ...}]}` |
| `open` | `{"opened"}` |
| `--version` | `{"version"}` |

Exit codes: `0` ok, `1` error (message on stderr), `2` bad arguments, `3` `doctor` found problems (JSON is still printed).

## Releasing

Publishing a GitHub release runs [`.github/workflows/release.yml`](.github/workflows/release.yml), which tests everything and uploads the Python package to PyPI and the Node.js package to npm (both as `claude-desktop-profiles`).

**One-time setup.** Both registries use trusted publishing: they accept uploads from this repo's release workflow, so there are no tokens to create, store or renew. In a fork, use your own names.

1. **PyPI.** On pypi.org go to *Your account → Publishing → Add a new pending publisher* and enter: PyPI project `claude-desktop-profiles`, owner `shon10`, repository `claude-profiles`, workflow `release.yml`, environment `pypi`.
2. **npm.** npm only offers trusted publishing for a package that already exists, so a brand-new package (a fork with a new name) needs its first version published by hand: `npm publish --access public` from the repo folder. Then on npmjs.com open the package → *Settings → Trusted Publisher → GitHub Actions* and enter: user `shon10`, repository `claude-profiles`, workflow `release.yml` (leave the environment empty). Under *Publishing access*, choosing *Require two-factor authentication and disallow tokens* stops anyone publishing with a stolen token.

**Each release:**

1. Bump the version in the six places `bash tests/check-versions.sh` checks.
2. Commit, then create a release with tag `vX.Y.Z` (`gh release create vX.Y.Z`). The workflow refuses to publish if the tag and version don't match, and skips versions that are already published.
3. If npm's *Publishing access* requires two-factor authentication, the new version waits in *Staged Packages* on npmjs.com until you approve it there.
4. Update the Homebrew formula's `sha256` for the new tag: `curl -sL https://github.com/shon10/claude-profiles/archive/refs/tags/vX.Y.Z.tar.gz | shasum -a 256`.

To check the workflow without uploading anything, run it from the Actions tab with **Run workflow**; that's a dry run unless you untick it. Unticking it publishes the version on the branch you pick.
