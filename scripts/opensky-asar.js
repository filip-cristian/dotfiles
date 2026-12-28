#!/usr/bin/env node
// Extract an Electron .asar archive to a folder. No dependencies.
// Used by opensky-prepare to make a private patched copy of the installed app.
const fs = require("fs");
const path = require("path");

const [, , archive, out] = process.argv;
if (!archive || !out) {
  console.error("usage: opensky-asar.js <app.asar> <folder>");
  process.exit(2);
}

const fd = fs.openSync(archive, "r");
const head = Buffer.alloc(16);
fs.readSync(fd, head, 0, 16, 0);
// Layout: UInt32 4, UInt32 header size, UInt32 header size - 4, UInt32 JSON
// length, then the JSON header. File data starts at 8 + header size.
const headerSize = head.readUInt32LE(4);
const jsonSize = head.readUInt32LE(12);
const json = Buffer.alloc(jsonSize);
fs.readSync(fd, json, 0, jsonSize, 16);
const tree = JSON.parse(json.toString("utf8"));
const base = 8 + headerSize;

function readAt(buf, position) {
  let done = 0;
  while (done < buf.length) {
    const n = fs.readSync(fd, buf, done, buf.length - done, position + done);
    if (n <= 0) throw new Error("unexpected end of asar file");
    done += n;
  }
}

function walk(node, rel) {
  if (node.files) {
    fs.mkdirSync(path.join(out, rel), { recursive: true });
    for (const [name, child] of Object.entries(node.files))
      walk(child, path.join(rel, name));
    return;
  }
  // Unpacked files live in app.asar.unpacked and are copied separately.
  if (node.unpacked) return;
  const dest = path.join(out, rel);
  fs.mkdirSync(path.dirname(dest), { recursive: true });
  const data = Buffer.alloc(Number(node.size));
  readAt(data, base + Number(node.offset));
  fs.writeFileSync(dest, data);
  if (node.executable) fs.chmodSync(dest, 0o755);
}

walk(tree, "");
fs.closeSync(fd);
