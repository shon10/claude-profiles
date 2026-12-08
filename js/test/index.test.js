'use strict';
// Tests for the Node.js library. Uses a fake Claude.app in a temp folder with
// test mode on, so nothing real is opened, quit or changed.
//   node --test js/test/index.test.js

const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { execFileSync } = require('node:child_process');

const cp = require('..');
const ROOT = path.join(__dirname, '..', '..');
const pkg = require('../../package.json');

function setup() {
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'claude-profiles-'));
  const claude = path.join(tmp, 'Claude.app');
  execFileSync('bash', [path.join(ROOT, 'tests', 'fake-claude.sh'), claude]);
  fs.mkdirSync(path.join(tmp, 'Applications'));
  fs.mkdirSync(path.join(tmp, 'Support'));
  const ps = path.join(tmp, 'ps.txt');
  const openLog = path.join(tmp, 'open.log');
  fs.writeFileSync(ps, '');
  Object.assign(process.env, {
    CLAUDE_PROFILES_TEST_MODE: '1',
    CLAUDE_PROFILES_CLAUDE_APP: claude,
    CLAUDE_PROFILES_APPS_DIR: path.join(tmp, 'Applications'),
    CLAUDE_PROFILES_SUPPORT_DIR: path.join(tmp, 'Support'),
    CLAUDE_PROFILES_TRASH_DIR: path.join(tmp, 'Trash'),
    CLAUDE_PROFILES_SCAN_DIRS: path.join(tmp, 'Applications'),
    CLAUDE_PROFILES_BUNDLE_ID: 'test.claude-profiles.fake-claude',
    CLAUDE_PROFILES_TEST_LINK_HANDLER: claude,
    CLAUDE_PROFILES_TEST_PS: ps,
    CLAUDE_PROFILES_TEST_OPEN_LOG: openLog,
  });
  const config = (dir, values) => {
    fs.mkdirSync(path.join(tmp, 'Support', dir), { recursive: true });
    fs.writeFileSync(path.join(tmp, 'Support', dir, 'config.json'), JSON.stringify(values));
  };
  return { tmp, claude, ps, openLog, config, done: () => fs.rmSync(tmp, { recursive: true, force: true }) };
}

test('versions match', async () => {
  const t = setup();
  try {
    assert.equal(await cp.version(), cp.VERSION);
    assert.equal(cp.VERSION, pkg.version);
  } finally { t.done(); }
});

test('create, list and theme', async () => {
  const t = setup();
  try {
    const p = await cp.create('Work', { theme: 'light' });
    assert.deepEqual([p.name, p.theme, p.open, p.account], ['Work', 'light', false, null]);
    assert.ok(fs.statSync(p.app).isDirectory());
    assert.deepEqual((await cp.listProfiles()).map((x) => x.name), ['default', 'Work']);
    assert.equal((await cp.setTheme('work', 'dark')).theme, 'dark');
    assert.equal((await cp.getProfile('WORK')).theme, 'dark');
    assert.equal(await cp.getProfile('nope'), null);
  } finally { t.done(); }
});

test('errors carry message and exit code', async () => {
  const t = setup();
  try {
    await assert.rejects(cp.create('bad name'), (e) => e instanceof cp.ClaudeProfilesError && e.exitCode === 2 && /letters, digits/.test(e.message));
    await cp.create('Work');
    await assert.rejects(cp.create('Work'), (e) => e.exitCode === 1 && /already exists/.test(e.message));
  } finally { t.done(); }
});

test('open state and shared accounts', async () => {
  const t = setup();
  try {
    const p = await cp.create('Work');
    fs.writeFileSync(t.ps, ` 222 ${t.claude}/Contents/MacOS/Claude --user-data-dir=${p.dataDir}\n`);
    assert.equal((await cp.getProfile('Work')).pid, 222);
    t.config('Claude', { lastKnownAccountUuid: 'same' });
    t.config('Claude-Work', { lastKnownAccountUuid: 'same' });
    assert.deepEqual(await cp.sharedAccounts(), [['default', 'Work']]);
  } finally { t.done(); }
});

test('doctor finds and fixes copies', async () => {
  const t = setup();
  try {
    assert.equal((await cp.doctor()).ok, true);
    const copy = path.join(t.tmp, 'Applications', 'Claude 2.app');
    execFileSync('bash', [path.join(ROOT, 'tests', 'fake-claude.sh'), copy]);
    const report = await cp.doctor();
    assert.equal(report.ok, false);
    const failed = report.checks.filter((c) => !c.ok);
    assert.deepEqual(failed.map((c) => c.id), ['stray-copies']);
    assert.deepEqual(failed[0].paths, [copy]);
    assert.equal((await cp.doctor({ fix: true })).ok, true);
    assert.equal(fs.existsSync(copy), false);
  } finally { t.done(); }
});

test('login quits others and reports', async () => {
  const t = setup();
  try {
    await cp.create('Work');
    t.config('Claude-Work', { lastKnownAccountUuid: 'old' });
    fs.writeFileSync(t.ps, ` 111 ${t.claude}/Contents/MacOS/Claude\n`);
    await assert.rejects(cp.login('Work', { timeout: 0, echo: false }), /quit them first/);
    const r = await cp.login('Work', { quitOthers: true, timeout: 0, echo: false });
    assert.deepEqual([r.signedIn, r.account, r.reopened], [false, 'old', ['default']]);
    assert.deepEqual(fs.readFileSync(t.openLog, 'utf8').trim().split('\n'), ['Work', 'default']);
  } finally { t.done(); }
});

test('remove', async () => {
  const t = setup();
  try {
    await cp.create('Work');
    const r = await cp.remove('Work', { data: true });
    assert.equal(r.dataRemoved, true);
    assert.deepEqual((await cp.listProfiles()).map((x) => x.name), ['default']);
  } finally { t.done(); }
});

test('ES module entry exports the same API', async () => {
  const esm = await import('../index.mjs');
  assert.equal(esm.create, cp.create);
  assert.equal(esm.default, cp);
});
