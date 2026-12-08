'use strict';
/**
 * Run more than one Claude desktop account side by side on macOS.
 *
 * A thin wrapper around the `claude-profiles` command-line tool, which ships
 * in this package. Every function runs the tool with `--json`, so Node.js and
 * the CLI always behave the same.
 *
 *   const cp = require('claude-desktop-profiles');
 *   await cp.create('Work', { theme: 'light' });
 *   const result = await cp.login('Work', { quitOthers: true });
 *
 * Unofficial community project. Not made, endorsed or supported by Anthropic.
 */

const { spawn } = require('node:child_process');
const fs = require('node:fs');
const path = require('node:path');

const VERSION = '0.1.2';

class ClaudeProfilesError extends Error {
  /**
   * @param {string} message
   * @param {number} exitCode 1 for errors, 2 for bad arguments
   * @param {string} stderr the tool's full message output
   */
  constructor(message, exitCode, stderr = '') {
    super(message);
    this.name = 'ClaudeProfilesError';
    this.exitCode = exitCode;
    this.stderr = stderr;
  }
}

/** Path of the bundled `claude-profiles` script (override with CLAUDE_PROFILES_BIN). */
function scriptPath() {
  if (process.env.CLAUDE_PROFILES_BIN) return process.env.CLAUDE_PROFILES_BIN;
  const p = path.join(__dirname, '..', 'bin', 'claude-profiles');
  if (!fs.existsSync(p)) throw new ClaudeProfilesError('claude-profiles script not found; reinstall the package', 1);
  return p;
}

function run(args, { yes = false, okCodes = [0], echo = false } = {}) {
  return new Promise((resolve, reject) => {
    if (process.platform !== 'darwin' && !process.env.CLAUDE_PROFILES_BIN) {
      reject(new ClaudeProfilesError('claude-profiles only works on macOS', 1));
      return;
    }
    const argv = [scriptPath(), '--json', ...(yes ? ['--yes'] : []), ...args];
    const child = spawn('/bin/bash', argv, { stdio: ['ignore', 'pipe', 'pipe'] });
    let out = '';
    let err = '';
    child.stdout.setEncoding('utf8').on('data', (d) => { out += d; });
    child.stderr.setEncoding('utf8').on('data', (d) => {
      err += d;
      // Messages for people arrive on stderr; pass them on live when asked.
      if (echo) process.stderr.write(d);
    });
    child.on('error', (e) => reject(new ClaudeProfilesError(e.message, 1)));
    child.on('close', (code) => {
      if (!okCodes.includes(code)) {
        const msgs = err.split('\n').filter((l) => l.startsWith('claude-profiles: '));
        const msg = msgs.length ? msgs[msgs.length - 1].slice('claude-profiles: '.length) : (err.trim() || `exit code ${code}`);
        reject(new ClaudeProfilesError(msg.trim(), code, err));
        return;
      }
      try {
        resolve(out.trim() ? JSON.parse(out) : {});
      } catch (e) {
        reject(new ClaudeProfilesError(`unexpected output from claude-profiles: ${out.slice(0, 200)}`, code, err));
      }
    });
  });
}

/** Version of the claude-profiles script being used. */
async function version() {
  return (await run(['--version'])).version;
}

/** All profiles, `default` first. */
async function listProfiles() {
  return (await run(['list'])).profiles;
}

/** Pairs of profiles signed in to the same account. */
async function sharedAccounts() {
  return (await run(['list'])).sharedAccounts;
}

/** The profile called `name` (case-insensitive), or null. */
async function getProfile(name) {
  const all = await listProfiles();
  return all.find((p) => p.name.toLowerCase() === String(name).toLowerCase()) || null;
}

/** Create a profile: an app called "Claude <name>" with its own login. */
async function create(name, { theme, force = false } = {}) {
  const args = ['create', name];
  if (theme !== undefined) args.push('--theme', theme);
  if (force) args.push('--force');
  return (await run(args)).profile;
}

/** Give a closed profile its own theme: 'light', 'dark' or 'system'. */
async function setTheme(name, theme) {
  return (await run(['theme', name, theme])).profile;
}

/** Open a profile's Claude window. */
async function openProfile(name) {
  await run(['open', name]);
}

/**
 * Open a profile and wait for it to be signed in to an account. Other Claude
 * windows must be closed first; `quitOthers: true` quits and later reopens them.
 * Instructions for the person signing in go to stderr unless `echo: false`.
 */
async function login(name, { quitOthers = false, timeout = 600, echo = true } = {}) {
  const args = ['login', name, '--timeout', String(Math.trunc(timeout))];
  if (quitOthers) args.push('--quit-others');
  return run(args, { yes: quitOthers, echo });
}

/** Move a profile's app to the Bin; with `data: true` its login and settings too. */
async function remove(name, { data = false } = {}) {
  return run(['remove', name, ...(data ? ['--data'] : [])], { yes: data });
}

/** Check for setups that send sign-ins to the wrong app; `fix: true` repairs them. */
async function doctor({ fix = false } = {}) {
  return run(['doctor', ...(fix ? ['--fix'] : [])], { yes: fix, okCodes: [0, 3] });
}

module.exports = {
  VERSION,
  ClaudeProfilesError,
  scriptPath,
  version,
  listProfiles,
  sharedAccounts,
  getProfile,
  create,
  setTheme,
  openProfile,
  login,
  remove,
  doctor,
};
