// Runtime integrity check for the unpacked Python backend.
//
// app.asar is protected by Electron's embedded ASAR integrity fuse. The backend is an
// extraResource and therefore outside that boundary, so the build writes a hash manifest into
// the asar and this module checks every backend file before the backend is spawned.
const crypto = require('node:crypto');
const fs = require('node:fs');
const path = require('node:path');

const SCHEMA = 'creatoros.backend-integrity.v1';
const ALGORITHM = 'sha256';

function sha256File(filePath) {
  const digest = crypto.createHash('sha256');
  const data = fs.readFileSync(filePath);
  digest.update(data);
  return digest.digest('hex');
}

function walk(root) {
  const files = [];
  function visit(directory) {
    for (const entry of fs.readdirSync(directory, { withFileTypes: true })) {
      const full = path.join(directory, entry.name);
      if (entry.isDirectory()) {
        if (entry.name !== '__pycache__') visit(full);
      } else if (entry.isFile() && !entry.name.endsWith('.pyc')) {
        files.push(full);
      }
    }
  }
  visit(root);
  return files;
}

function treeDigest(entries) {
  const digest = crypto.createHash('sha256');
  for (const [relative, hash] of entries) {
    digest.update(relative);
    digest.update(Buffer.from([0]));
    digest.update(hash);
    digest.update(Buffer.from([10]));
  }
  return digest.digest('hex');
}

function verifyBackendIntegrity({ isPackaged, manifestPath, backendDir, readFile = fs.readFileSync, readdir = fs.readdirSync, exists = fs.existsSync } = {}) {
  if (!isPackaged) return { ok: true, skipped: true, reason: 'development build' };
  if (!manifestPath || !exists(manifestPath)) {
    return { ok: false, reason: 'backend integrity manifest is missing' };
  }
  if (!backendDir || !exists(backendDir)) {
    return { ok: false, reason: 'backend directory is missing' };
  }
  let manifest;
  try {
    manifest = JSON.parse(readFile(manifestPath, 'utf8'));
  } catch (error) {
    return { ok: false, reason: `backend integrity manifest is unreadable: ${error.message}` };
  }
  if (!manifest || manifest.schema !== SCHEMA || manifest.algorithm !== ALGORITHM) {
    return { ok: false, reason: 'backend integrity manifest has an unsupported schema' };
  }
  if (!manifest.files || typeof manifest.files !== 'object' || !manifest.file_count) {
    return { ok: false, reason: 'backend integrity manifest has no file list' };
  }
  const actual = new Map();
  let actualFiles;
  try {
    actualFiles = walk(backendDir);
  } catch (error) {
    return { ok: false, reason: `backend directory is unreadable: ${error.message}` };
  }
  try {
    for (const filePath of actualFiles) {
      const relative = path.relative(backendDir, filePath).split(path.sep).join('/');
      actual.set(relative, sha256File(filePath));
    }
  } catch (error) {
    return { ok: false, reason: `backend file is unreadable: ${error.message}` };
  }
  const expected = manifest.files;
  const missing = Object.keys(expected).filter((key) => !actual.has(key)).sort();
  const extra = [...actual.keys()].filter((key) => !(key in expected)).sort();
  const changed = Object.keys(expected).filter((key) => actual.has(key) && actual.get(key) !== expected[key]).sort();
  const actualTree = treeDigest([...actual.entries()].sort(([a], [b]) => (a < b ? -1 : a > b ? 1 : 0)));
  if (manifest.file_count !== actual.size || manifest.tree_sha256 !== actualTree || missing.length || extra.length || changed.length) {
    return {
      ok: false,
      reason: 'backend files do not match the signed-build manifest',
      missing: missing.slice(0, 20),
      extra: extra.slice(0, 20),
      changed: changed.slice(0, 20),
      expected_count: manifest.file_count,
      actual_count: actual.size,
    };
  }
  return { ok: true, checked: actual.size, tree_sha256: actualTree };
}

module.exports = { SCHEMA, ALGORITHM, treeDigest, verifyBackendIntegrity };
