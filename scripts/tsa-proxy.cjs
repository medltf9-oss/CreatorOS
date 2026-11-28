#!/usr/bin/env node
// Loopback-only RFC 3161 relay.
//
// The Windows SDK 10.0.26100 signtool rejects https:// timestamp URLs even though RFC 3161
// timestamping over TLS is the correct transport. This process listens on 127.0.0.1 and forwards
// each POST to the configured HTTPS TSA with normal certificate validation. signtool talks cleartext
// only across the loopback interface; the token it receives is still signed by the TSA and is
// verified separately with `signtool /tw`.
//
// The relay never disables TLS verification and never accepts a cleartext upstream URL.
const http = require('node:http');
const https = require('node:https');
const { URL } = require('node:url');

function parseArgs(argv) {
  const result = { port: 0, target: '' };
  for (let i = 2; i < argv.length; i += 1) {
    if (argv[i] === '--port') result.port = Number(argv[++i]);
    else if (argv[i] === '--target') result.target = argv[++i];
    else throw new Error(`unknown argument: ${argv[i]}`);
  }
  if (!Number.isInteger(result.port) || result.port <= 0) throw new Error('--port is required');
  if (!result.target) throw new Error('--target is required');
  const target = new URL(result.target);
  if (target.protocol !== 'https:') throw new Error('the timestamp target must be https://');
  return { ...result, target };
}

function main() {
  const { port, target } = parseArgs(process.argv);
  const server = http.createServer((request, response) => {
    if (request.method !== 'POST') {
      response.writeHead(405, { 'content-type': 'text/plain' });
      response.end('RFC 3161 timestamp requests must be POST');
      return;
    }
    const chunks = [];
    let received = 0;
    request.on('data', (chunk) => {
      received += chunk.length;
      if (received > 1024 * 1024) {
        request.destroy();
        response.writeHead(413, { 'content-type': 'text/plain' });
        response.end('timestamp query is too large');
        return;
      }
      chunks.push(chunk);
    });
    request.on('end', () => {
      if (response.writableEnded) return;
      const body = Buffer.concat(chunks);
      const upstream = https.request({
        protocol: 'https:',
        hostname: target.hostname,
        port: target.port || 443,
        path: target.pathname + target.search,
        method: 'POST',
        headers: {
          'content-type': request.headers['content-type'] || 'application/timestamp-query',
          'content-length': body.length,
          'user-agent': 'CreatorOS release signing RFC3161 relay',
        },
        rejectUnauthorized: true,
      }, (upstreamResponse) => {
        const headers = { 'content-type': upstreamResponse.headers['content-type'] || 'application/timestamp-reply' };
        if (upstreamResponse.headers['content-length']) {
          headers['content-length'] = upstreamResponse.headers['content-length'];
        }
        response.writeHead(upstreamResponse.statusCode || 502, headers);
        upstreamResponse.pipe(response);
      });
      upstream.setTimeout(15000, () => upstream.destroy(new Error('upstream TLS/Timestamp timeout')));
      upstream.on('error', (error) => {
        if (response.headersSent) { response.destroy(); return; }
        response.writeHead(502, { 'content-type': 'text/plain' });
        response.end(`timestamp relay upstream error: ${error.message}`);
      });
      upstream.end(body);
    });
  });
  server.on('error', (error) => { console.error(error.message); process.exit(1); });
  server.listen(port, '127.0.0.1', () => {
    // Printed for the PowerShell wrapper, which waits for this line before invoking signtool.
    console.log(`READY http://127.0.0.1:${server.address().port}/`);
  });
}

main();
