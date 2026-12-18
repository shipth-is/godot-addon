#!/usr/bin/env node
'use strict';

// Minimal local upload server for manual testing.
// No dependencies: POST a multipart/form-data file, or PUT a raw body, to
// /upload and it is written into ./uploads next to this script.

const http = require('http');
const fs = require('fs');
const path = require('path');

const UPLOAD_DIR = path.join(__dirname, 'uploads');
const PORT = Number(process.env.PORT) || 8080;
const MAX_BYTES = 100 * 1024 * 1024; // 100 MiB guard against runaway requests
const UPLOAD_KBPS = Number(process.env.UPLOAD_KBPS) || 0; // 0 = no throttle

const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

fs.mkdirSync(UPLOAD_DIR, { recursive: true });

function sendJson(res, status, body) {
  const payload = JSON.stringify(body);
  res.writeHead(status, {
    'Content-Type': 'application/json; charset=utf-8',
    'Content-Length': Buffer.byteLength(payload),
  });
  res.end(payload);
}

function getBoundary(contentType) {
  const match = /boundary=(?:"([^"]+)"|([^;]+))/i.exec(contentType || '');
  return match ? (match[1] || match[2]).trim().replace(/^"|"$/g, '') : null;
}

// indexOf that only accepts a real delimiter (followed by CRLF or "--"),
// so boundary-like bytes inside the zip don't break parsing.
function findDelimiter(buf, delim, from) {
  let i = buf.indexOf(delim, from);
  while (i !== -1) {
    const tail = buf.slice(i + delim.length, i + delim.length + 2).toString();
    if (tail === '\r\n' || tail === '--') return i;
    i = buf.indexOf(delim, i + delim.length);
  }
  return -1;
}

function parseMultipart(buf, boundary) {
  const delim = Buffer.from('--' + boundary);
  let pos = findDelimiter(buf, delim, 0);

  while (pos !== -1) {
    let partStart = pos + delim.length;
    if (buf.slice(partStart, partStart + 2).toString() === '--') break; // end marker
    if (buf.slice(partStart, partStart + 2).toString() === '\r\n') partStart += 2;

    const next = findDelimiter(buf, delim, partStart);
    if (next === -1) break;

    let partEnd = next;
    if (buf.slice(partEnd - 2, partEnd).toString() === '\r\n') partEnd -= 2;

    const part = buf.slice(partStart, partEnd);
    const sep = part.indexOf('\r\n\r\n');
    if (sep !== -1) {
      const headers = part.slice(0, sep).toString('utf8');
      const quoted = /content-disposition:[^\r\n]*\bfilename="([^"]*)"/i.exec(headers);
      const plain = /content-disposition:[^\r\n]*\bfilename=([^;\r\n]+)/i.exec(headers);
      const filename = quoted ? quoted[1] : plain ? plain[1].trim() : null;
      if (filename) return { filename, data: part.slice(sep + 4) };
    }

    pos = next;
  }
  return null;
}

// Strip any path (Unix or Windows) so a client cannot write outside UPLOAD_DIR.
function safeFilename(filename) {
  const base = path.basename(filename.replace(/\\/g, '/')).replace(/\0/g, '');
  return base && base !== '.' && base !== '..' ? base : null;
}

// The addon's upload step streams a raw PUT body (application/octet-stream),
// which is not multipart. Save the body as-is under a fixed name.
async function handleRawUpload(req, res) {
  const chunks = [];
  let size = 0;
  for await (const chunk of req) {
    size += chunk.length;
    if (size > MAX_BYTES) {
      req.destroy();
      return sendJson(res, 413, { ok: false, error: 'File too large' });
    }
    chunks.push(chunk);
    if (UPLOAD_KBPS > 0) {
      await sleep((chunk.length * 1000) / (UPLOAD_KBPS * 1024));
    }
  }

  const target = path.join(UPLOAD_DIR, 'upload.bin');
  await fs.promises.writeFile(target, Buffer.concat(chunks));

  console.log(`Saved raw upload (${size} bytes) -> ${target}`);
  sendJson(res, 200, { ok: true, filename: 'upload.bin', bytes: size });
}

async function handleUpload(req, res) {
  const boundary = getBoundary(req.headers['content-type']);
  if (!boundary || !/multipart\/form-data/i.test(req.headers['content-type'] || '')) {
    return sendJson(res, 400, { ok: false, error: 'Expected multipart/form-data with a boundary' });
  }

  const chunks = [];
  let size = 0;
  for await (const chunk of req) {
    size += chunk.length;
    if (size > MAX_BYTES) {
      req.destroy();
      return sendJson(res, 413, { ok: false, error: 'File too large' });
    }
    chunks.push(chunk);

    // Pausing between chunks applies backpressure, so the client's transfer
    // actually takes longer instead of just delaying the response.
    if (UPLOAD_KBPS > 0) {
      await sleep((chunk.length * 1000) / (UPLOAD_KBPS * 1024));
    }
  }

  const file = parseMultipart(Buffer.concat(chunks), boundary);
  if (!file) return sendJson(res, 400, { ok: false, error: 'No file part found' });

  const filename = safeFilename(file.filename);
  if (!filename) return sendJson(res, 400, { ok: false, error: 'Invalid filename' });

  const target = path.join(UPLOAD_DIR, filename);
  await fs.promises.writeFile(target, file.data);

  console.log(`Saved ${filename} (${file.data.length} bytes) -> ${target}`);
  sendJson(res, 200, { ok: true, filename, bytes: file.data.length });
}

const server = http.createServer(async (req, res) => {
  try {
    const pathname = new URL(req.url, 'http://localhost').pathname;

    if (pathname === '/' && req.method === 'GET') {
      res.writeHead(200, { 'Content-Type': 'text/plain; charset=utf-8' });
      return res.end('Upload server. POST multipart/form-data to /upload\n');
    }

    if (pathname === '/upload') {
      if (req.method === 'PUT') {
        console.log('receiving raw upload');
        return await handleRawUpload(req, res);
      }
      if (req.method === 'POST') {
        console.log('receiving upload')
        return await handleUpload(req, res);
      }
      res.setHeader('Allow', 'POST, PUT');
      return sendJson(res, 405, { ok: false, error: 'Method not allowed' });
    }

    sendJson(res, 404, { ok: false, error: 'Not found' });
  } catch (err) {
    console.error(err);
    if (!res.headersSent) sendJson(res, 500, { ok: false, error: 'Internal server error' });
  }
});

server.listen(PORT, () => {
  console.log(`Upload server listening on http://localhost:${PORT}`);
  console.log(`POST /upload -> ${UPLOAD_DIR}`);
  console.log(`Rate limit: ${UPLOAD_KBPS > 0 ? UPLOAD_KBPS + ' KiB/s' : 'none'}`);
});
