# claude-profiles

[![CI](https://github.com/shon10/claude-profiles/actions/workflows/ci.yml/badge.svg)](https://github.com/shon10/claude-profiles/actions/workflows/ci.yml)
[![PyPI](https://img.shields.io/pypi/v/claude-desktop-profiles)](https://pypi.org/project/claude-desktop-profiles/)
[![npm](https://img.shields.io/npm/v/claude-desktop-profiles)](https://www.npmjs.com/package/claude-desktop-profiles)

Run more than one Claude desktop account side by side on macOS: work and personal, two clients, a Pro and a Max plan. Use it as a command, or as a library from Python, Node.js/TypeScript or any language that can run a command.

```
$ claude-profiles create Work --theme light
$ claude-profiles login Work
$ claude-profiles list
PROFILE        OPEN     ACCOUNT    THEME   APP
default        yes      3f9a1c27   system  /Applications/Claude.app
Work           yes      b54e08d1   light   /Applications/Claude Work.app
```

> **Unofficial community tool.** Not made, endorsed or supported by Anthropic. It may stop working after a Claude update.

## The problem

The Claude desktop app signs in one account at a time. Switching means logging out and back in, and on the Mac that can also clear the Code tab's sidebar. The usual workarounds break in ways that are hard to see:

| What people try | What goes wrong |
|---|---|
| Duplicate `Claude.app` (`Claude 2.app`) | Same data folder, so same account. Worse, macOS may start sending the `claude://` sign-in links to the copy, so sign-ins in the real app stop working. |
| Duplicate it and edit its `Info.plist` (new name or bundle ID) | Breaks Anthropic's code signature. Keychain access and updates can fail, and it still uses the same data folder. |
| `open -n -a Claude --args --user-data-dir=…` | This part is right. But if another Claude is open while you sign in, the browser hands the sign-in to *that* one. And the browser silently reuses whichever claude.ai or Google account it's already signed in to. |

## How it works

- **Profiles are launchers, not copies.** `create` makes a small app, `Claude <name>.app`, with Claude's icon. It opens the real, unmodified `Claude.app` with its own data folder (`~/Library/Application Support/Claude-<name>`). Each profile keeps its own login, settings and cache, and every profile updates when Claude does.
- **Sign-ins land in the right place.** `login` checks that no other Claude window is open (or quits them and reopens them afterwards), tells you how to make the browser pick the right account, waits for the sign-in, and warns if two profiles ended up on the same account.
- **Broken setups get found.** `doctor` finds copies of Claude, a hijacked `claude://` handler and profiles that share an account. `doctor --fix` repairs them; anything it removes goes to the Bin.
- **One source of truth.** Everything lives in one bash script, [`bin/claude-profiles`](bin/claude-profiles), that uses only tools built into macOS. The Python and Node.js libraries run it with `--json`, so all of them behave identically.

## Install

Pick whichever you already use. All of them give you the `claude-profiles` command.

**Homebrew**
```bash
brew tap shon10/claude-profiles https://github.com/shon10/claude-profiles
brew install claude-profiles
```

**Python** (3.8+, also installs the library)
```bash
pip install claude-desktop-profiles
```
For just the command, `pipx install claude-desktop-profiles` keeps it in its own environment.

**Node.js** (18+)
```bash
npm install -g claude-desktop-profiles   # the command
npm install claude-desktop-profiles      # the library, in your project
```

**No package manager**
```bash
sudo curl -fsSL https://raw.githubusercontent.com/shon10/claude-profiles/main/bin/claude-profiles -o /usr/local/bin/claude-profiles
sudo chmod +x /usr/local/bin/claude-profiles
```

Needs macOS and the [Claude desktop app](https://claude.ai/download) in `/Applications`.

To try unreleased changes, install from GitHub instead: `pip install git+https://github.com/shon10/claude-profiles` or `npm install github:shon10/claude-profiles`.

## Use it

```bash
claude-profiles doctor              # check for broken setups first
claude-profiles create Work --theme light
claude-profiles login Work          # quit other Claude windows first, or add --quit-others
claude-profiles open Work           # or open "Claude Work" from Applications / Spotlight
claude-profiles list
claude-profiles theme Work dark     # while that profile is closed
claude-profiles remove Work         # add --data to also bin its login and settings
```

`default` is your normal Claude app and its usual data folder. Every command takes `--json` (one JSON object on stdout) and `--yes` (don't ask).

### Signing in to the right account

Claude signs you in through your web browser, and the browser decides the account. To get the one you want:

- choose **Continue with email** and type that address (most reliable), or
- with Google, pick the right Google account (**Use another account**), or
- log out of claude.ai in the browser first, or use a private window.

If Claude ever asks a profile to sign in again, run `claude-profiles login <name>` again so the sign-in can't go to another window.

## Use it as a library

### Python

`pip install claude-desktop-profiles`, then:

```python
import claude_profiles as cp

cp.create("Work", theme="light")
result = cp.login("Work", quit_others=True)      # prints sign-in steps, waits
if result.shared_with:
    print("Oops, same account as", result.shared_with)

for p in cp.list_profiles():
    print(p.name, p.account, "open" if p.open else "closed")

report = cp.doctor()
for check in report.failed():
    print(check.id, check.message)
```

Functions: `list_profiles`, `get_profile`, `shared_accounts`, `create`, `login`, `open_profile`, `set_theme`, `remove`, `doctor`, `version`. They return typed dataclasses (`Profile`, `LoginResult`, `DoctorReport`, `Check`, `RemoveResult`) and raise `ClaudeProfilesError` (with `.exit_code` and `.stderr`) on errors. No dependencies.

### Node.js / TypeScript

`npm install claude-desktop-profiles`, then:

```ts
import { create, login, listProfiles, doctor } from 'claude-desktop-profiles';
// or: const cp = require('claude-desktop-profiles');

await create('Work', { theme: 'light' });
const result = await login('Work', { quitOthers: true });

for (const p of await listProfiles()) console.log(p.name, p.account, p.open);

const report = await doctor();
console.log(report.ok ? 'all good' : report.checks.filter((c) => !c.ok));
```

Functions: `listProfiles`, `getProfile`, `sharedAccounts`, `create`, `login`, `openProfile`, `setTheme`, `remove`, `doctor`, `version`. All return promises. Types are included, and it works as both CommonJS and an ES module. Errors are `ClaudeProfilesError` with `.exitCode` and `.stderr`. No dependencies.

### Any other language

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

## Limits

- The Dock and menu bar show "Claude" for every profile. Changing that means editing Claude.app, which breaks its signature; use a different theme per profile instead.
- `account` is Claude's internal account ID, not your email. The email isn't stored anywhere this tool can read without touching login secrets, which it never does.
- The Claude Code CLI is separate. For it, use `CLAUDE_CONFIG_DIR=~/.claude-work claude`.

## Fork it, change it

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

Issues and pull requests are welcome.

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

## License

[MIT](LICENSE)
