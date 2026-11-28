#!/usr/bin/env node
// Verify the runtime hardening that cannot be inferred from the installer signature alone:
//   * Electron fuses: Node CLI/options escapes off, embedded ASAR integrity and onlyLoad on.
//   * The PE INTEGRITY/ELECTRONASAR resource exists and its SHA-256 matches app.asar's header.
//   * The backend integrity manifest is inside the protected asar.
// Run against a win-unpacked tree before NSIS packaging and again from the release gate.
const crypto = require('node:crypto');
const fs = require('node:fs');
const path = require('node:path');
const { createRequire } = require('node:module');

function parseArgs(argv) {
  const result = {};
  for (let i = 2; i < argv.length; i += 1) {
    if (argv[i] === '--app') result.app = argv[++i];
    else throw new Error(`unknown argument: ${argv[i]}`);
  }
  if (!result.app) throw new Error('usage: node verify-runtime-hardening.cjs --app <win-unpacked>');
  return result;
}

function builderRequire(desktop) {
  const pnpm = path.join(desktop, 'node_modules', '.pnpm');
  const directory = fs.readdirSync(pnpm).find((name) => name.startsWith('app-builder-lib@26.18.0'));
  if (!directory) throw new Error('app-builder-lib 26.18.0 is not installed');
  return createRequire(path.join(pnpm, directory, 'node_modules', 'app-builder-lib', 'package.json'));
}

function main() {
  const { app } = parseArgs(process.argv);
  const desktop = path.resolve(__dirname, '..', 'app', 'desktop');
  const exePath = path.join(app, 'CreatorOS.exe');
  const asarPath = path.join(app, 'resources', 'app.asar');
  for (const required of [exePath, asarPath]) {
    if (!fs.existsSync(required)) throw new Error(`missing artifact: ${required}`);
  }
  const requireFromBuilder = builderRequire(desktop);
  const { getCurrentFuseWire } = requireFromBuilder('@electron/fuses');
  const ResEdit = requireFromBuilder('resedit');
  const asar = requireFromBuilder('@electron/asar');

  const failures = [];
  const wire = getCurrentFuseWireSync(exePath);
  const expectedFuses = [
    [0, 48, 'RunAsNode must be disabled'],
    [1, 49, 'cookie encryption must be enabled'],
    [2, 48, 'NODE_OPTIONS must be ignored'],
    [3, 48, 'Node CLI inspect arguments must be ignored'],
    [4, 49, 'embedded ASAR integrity validation must be enabled'],
    [5, 49, 'the app must only load from app.asar'],
  ];
  for (const [index, expected, message] of expectedFuses) {
    if (wire[index] !== expected) failures.push(`${message} (fuse ${index}=${wire[index]})`);
  }

  // Signed release builds append an Authenticode certificate table; resedit must be told to keep
  // parsing the PE instead of refusing it. The signature is verified separately.
  const executable = ResEdit.NtExecutable.from(fs.readFileSync(exePath), { ignoreCert: true });
  const resources = ResEdit.NtExecutableResource.from(executable);
  const entry = resources.entries.find((item) => item.type === 'INTEGRITY' && item.id === 'ELECTRONASAR');
  if (!entry) {
    failures.push('INTEGRITY/ELECTRONASAR resource is missing');
  } else {
    let integrity;
    try { integrity = JSON.parse(Buffer.from(entry.bin).toString('utf8')); } catch (error) {
      failures.push(`ELECTRONASAR resource is not JSON: ${error.message}`);
    }
    const record = Array.isArray(integrity)
      ? integrity.find((item) => String(item.file).toLowerCase().endsWith('resources\\app.asar'))
      : undefined;
    if (!record || record.alg !== 'SHA256') {
      failures.push('ELECTRONASAR resource has no SHA256 record for resources\\app.asar');
    } else {
      try {
        const header = asar.getRawHeader(asarPath);
        const actual = crypto.createHash('sha256').update(Buffer.from(header.headerString, 'utf8')).digest('hex');
        if (actual !== String(record.value).toLowerCase()) {
          failures.push(`app.asar header hash ${actual} does not match the embedded ${record.value}`);
        }
      } catch (error) {
        failures.push(`app.asar header cannot be parsed: ${error.message}`);
      }
    }
  }

  let listed = [];
  try {
    listed = asar.listPackage(asarPath).map((item) => item.replace(/\\/g, '/'));
  } catch (error) {
    failures.push(`app.asar file list cannot be read: ${error.message}`);
  }
  if (!listed.includes('/electron/integrity-manifest.json')) {
    failures.push('electron/integrity-manifest.json is not inside app.asar');
  }

  if (failures.length) {
    console.error('runtime hardening verification FAILED:');
    for (const failure of failures) console.error(`  - ${failure}`);
    process.exit(1);
  }
  console.log('runtime hardening verified: fuses 0/2/3 off, 1/4/5 on; ASAR header hash matches the PE resource; backend manifest is packed');
}

function getCurrentFuseWireSync(exePath) {
  // @electron/fuses exposes an async reader; a tiny sync PE scan keeps this command dependency-free
  // of a second module load. The sentinel and wire layout are Electron's stable V1 format.
  const sentinel = Buffer.from('dL7pKGdnNz796PbbjQWNKmHXBZaB9tsX', 'ascii');
  const binary = fs.readFileSync(exePath);
  const position = binary.indexOf(sentinel);
  if (position < 0) throw new Error('fuse sentinel not found; not an Electron V1 binary');
  const start = position + sentinel.length;
  const version = binary[start];
  const length = binary[start + 1];
  if (version !== 1) throw new Error(`unsupported fuse wire version ${version}`);
  return Array.from(binary.subarray(start + 2, start + 2 + length));
}

try {
  main();
} catch (error) {
  console.error('runtime hardening verification FAILED:');
  console.error(`  - ${error.message}`);
  process.exit(1);
}
