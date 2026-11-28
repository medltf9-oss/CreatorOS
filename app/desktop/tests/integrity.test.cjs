const test = require('node:test');
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { verifyBackendIntegrity } = require('../electron/integrity.cjs');

function makePayload() {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'creatoros-integrity-'));
  const backend = path.join(root, 'backend');
  fs.mkdirSync(path.join(backend, 'Lib', 'site-packages'), { recursive: true });
  fs.writeFileSync(path.join(backend, 'python.exe'), 'python');
  fs.writeFileSync(path.join(backend, 'Lib', 'site-packages', 'module.py'), 'print(1)\n');
  const files = {};
  const digest = crypto.createHash('sha256');
  for (const relative of ['Lib/site-packages/module.py', 'python.exe']) {
    const hash = crypto.createHash('sha256').update(fs.readFileSync(path.join(backend, relative))).digest('hex');
    files[relative] = hash;
    digest.update(relative);
    digest.update(Buffer.from([0]));
    digest.update(hash);
    digest.update(Buffer.from([10]));
  }
  const manifest = { schema: 'creatoros.backend-integrity.v1', algorithm: 'sha256', file_count: 2, tree_sha256: digest.digest('hex'), files };
  const manifestPath = path.join(root, 'integrity-manifest.json');
  fs.writeFileSync(manifestPath, JSON.stringify(manifest));
  return { root, backend, manifestPath };
}

test('dev builds skip integrity verification', () => {
  const result = verifyBackendIntegrity({ isPackaged: false });
  assert.equal(result.ok, true);
  assert.equal(result.skipped, true);
});

test('matching payload verifies and ignores runtime bytecode', () => {
  const fixture = makePayload();
  fs.mkdirSync(path.join(fixture.backend, 'Lib', 'site-packages', '__pycache__'));
  fs.writeFileSync(path.join(fixture.backend, 'Lib', 'site-packages', '__pycache__', 'module.pyc'), 'cache');
  const result = verifyBackendIntegrity({ isPackaged: true, manifestPath: fixture.manifestPath, backendDir: fixture.backend });
  assert.equal(result.ok, true);
  assert.equal(result.checked, 2);
});

test('changed, missing and extra backend files fail closed', () => {
  const fixture = makePayload();
  fs.writeFileSync(path.join(fixture.backend, 'python.exe'), 'tampered');
  let result = verifyBackendIntegrity({ isPackaged: true, manifestPath: fixture.manifestPath, backendDir: fixture.backend });
  assert.equal(result.ok, false);
  assert.deepEqual(result.changed, ['python.exe']);
  fs.unlinkSync(path.join(fixture.backend, 'Lib', 'site-packages', 'module.py'));
  result = verifyBackendIntegrity({ isPackaged: true, manifestPath: fixture.manifestPath, backendDir: fixture.backend });
  assert.equal(result.ok, false);
  assert.deepEqual(result.missing, ['Lib/site-packages/module.py']);
  fs.writeFileSync(path.join(fixture.backend, 'extra.exe'), 'extra');
  result = verifyBackendIntegrity({ isPackaged: true, manifestPath: fixture.manifestPath, backendDir: fixture.backend });
  assert.equal(result.ok, false);
  assert.deepEqual(result.extra, ['extra.exe']);
});

test('missing manifest fails closed', () => {
  const fixture = makePayload();
  const result = verifyBackendIntegrity({ isPackaged: true, manifestPath: path.join(fixture.root, 'nope.json'), backendDir: fixture.backend });
  assert.equal(result.ok, false);
  assert.match(result.reason, /manifest is missing/);
});
