// Scratch: one line per built file (path, size, hash), to compare two builds.
const fs = require("fs");
const path = require("path");
const crypto = require("crypto");
const lines = [];
const walk = (dir) => {
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) walk(full);
    else {
      const data = fs.readFileSync(full);
      const hash = crypto.createHash("sha1").update(data).digest("hex").slice(0, 12);
      lines.push(`${path.relative("public", full).split(path.sep).join("/")} ${data.length} ${hash}`);
    }
  }
};
walk("public");
lines.sort();
fs.writeFileSync("public-files.txt", lines.join("\n") + "\n");
const html = lines.filter((l) => /\.html /.test(l)).length;
console.log(`${lines.length} files, ${html} html pages`);
