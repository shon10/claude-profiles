# claude-profiles

[![CI](https://github.com/shon10/claude-profiles/actions/workflows/ci.yml/badge.svg)](https://github.com/shon10/claude-profiles/actions/workflows/ci.yml)
[![PyPI](https://img.shields.io/pypi/v/claude-desktop-profiles)](https://pypi.org/project/claude-desktop-profiles/)
[![npm](https://img.shields.io/npm/v/claude-desktop-profiles)](https://www.npmjs.com/package/claude-desktop-profiles)

Run more than one Claude desktop account side by side on macOS, each in its own app with its own login.

> **Unofficial community tool.** Not made, endorsed or supported by Anthropic. It may stop working after a Claude update.

## Requirements

- macOS
- The [Claude desktop app](https://claude.ai/download) in `/Applications`

## Install

Pick one. Each gives you the `claude-profiles` command.

**Homebrew**
```bash
brew tap shon10/claude-profiles https://github.com/shon10/claude-profiles
brew install claude-profiles
```

**Python** (3.8+)
```bash
pip install claude-desktop-profiles
```

**Node.js** (18+)
```bash
npm install -g claude-desktop-profiles
```

**No package manager**
```bash
sudo curl -fsSL https://raw.githubusercontent.com/shon10/claude-profiles/main/bin/claude-profiles -o /usr/local/bin/claude-profiles
sudo chmod +x /usr/local/bin/claude-profiles
```

## Set up a second account

1. Check for problems left by earlier attempts (copies of Claude.app, for example), and fix them:
   ```bash
   claude-profiles doctor --fix
   ```
2. Create a profile. This adds **Claude Work** to Applications:
   ```bash
   claude-profiles create Work --theme light
   ```
3. Sign it in. This quits other Claude windows during sign-in and reopens them afterwards:
   ```bash
   claude-profiles login Work --quit-others
   ```
   Your browser decides which account signs in. Choose **Continue with email** and type the address you want, or pick the right Google account, or log out of claude.ai in the browser first.
4. From now on, open **Claude Work** from Applications or Spotlight, or run `claude-profiles open Work`.

`default` is your normal Claude app. The Dock shows "Claude" for every profile, so give each one a different theme to tell them apart.

## Commands

```bash
claude-profiles list                # profiles, whether open, account, theme
claude-profiles open Work
claude-profiles login Work          # sign in again (add --quit-others)
claude-profiles theme Work dark     # light, dark or system; while the profile is closed
claude-profiles remove Work         # add --data to also move its login and settings to the Bin
claude-profiles doctor              # check for problems; --fix repairs them
```

Add `--json` to any command for machine-readable output, or `--yes` to skip questions.

## Use it from code

**Python** (`pip install claude-desktop-profiles`)
```python
import claude_profiles as cp

cp.create("Work", theme="light")
cp.login("Work", quit_others=True)
for p in cp.list_profiles():
    print(p.name, p.account, p.open)
```

**Node.js / TypeScript** (`npm install claude-desktop-profiles`)
```ts
import { create, login, listProfiles } from 'claude-desktop-profiles';

await create('Work', { theme: 'light' });
await login('Work', { quitOthers: true });
for (const p of await listProfiles()) console.log(p.name, p.account, p.open);
```

**Any other language:** run `claude-profiles --json <command>` and parse stdout.

## License

[MIT](LICENSE)
