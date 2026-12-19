// Writes one add-on's entry in addons.json (the list rustyfiles reads) from the zips of its
// release: usage: node scripts/manifest.mjs <id> <version> <folder with the zips> <repo>
// A platform this release has no zip for is left out: it has no build of this version.
import { createHash } from 'node:crypto';
import { existsSync, readFileSync, readdirSync, statSync, writeFileSync } from 'node:fs';

const [id, version, folder, repo] = process.argv.slice(2);
const about = JSON.parse(readFileSync(`${id}/addon.json`, 'utf8'));
const list = JSON.parse(readFileSync('addons.json', 'utf8'));
const files = {};
const prefix = `${id}-${version}-`;
for (const name of readdirSync(folder)) {
  if (!name.startsWith(prefix) || !name.endsWith('.zip')) continue;
  const data = readFileSync(`${folder}/${name}`);
  const platform = name.slice(prefix.length, -'.zip'.length);
  // the base this zip sits on, if it has one (scripts/release.sh leaves a note of it)
  const note = `${folder}/${prefix}${platform}.base.json`;
  files[platform] = {
    url: `https://github.com/${repo}/releases/download/${id}-${version}/${name}`,
    sha256: createHash('sha256').update(data).digest('hex'),
    size: statSync(`${folder}/${name}`).size,
    ...(existsSync(note) ? { base: JSON.parse(readFileSync(note, 'utf8')) } : {}),
  };
}
const entry = { ...about, version, files };
list.addons = [...list.addons.filter(addon => addon.id !== id), entry].sort((a, b) => a.id.localeCompare(b.id));
writeFileSync('addons.json', `${JSON.stringify(list, null, 2)}\n`);
