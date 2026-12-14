// Keep shared UI source, theme components, and the backend bundle identical.
import { readFile, writeFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import { dirname, resolve } from 'node:path';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const uiPath = resolve(root, 'ui/moroelite_allen.lua');
const backendPath = resolve(root, 'allen_scripts_backend.lua');
const start = '-- BEGIN ALLEN HELLUVA CHROME';
const end = '-- END ALLEN HELLUVA CHROME';
const read = async path => (await readFile(path, 'utf8')).replace(/\r\n/g, '\n');
const wrap = async (file, name) => `local ${name} = (function()\n${await read(resolve(root, 'ui', file))}\nend)()\n`;
let source = await read(uiPath);
const first = source.indexOf(start), last = source.indexOf(end, first);
if (first < 0 || last < 0) throw Error('Helluva component boundaries missing');
const chrome = [
  await wrap('helluva_assets.lua', 'HELLUVA_ASSETS'),
  await wrap('helluva_animations.lua', 'HELLUVA_ANIMATIONS'),
  'for _, clip in ipairs(HELLUVA_ANIMATIONS) do HELLUVA_ASSETS[clip.Key] = { File = clip.File, Url = clip.Url, Preload = true } end',
  await wrap('helluva_sprite_player.lua', 'buildHelluvaSpritePlayer'),
  await wrap('helluva_image_loader.lua', 'buildHelluvaImageLoader'),
  await wrap('helluva_chrome.lua', 'buildHelluvaChrome'),
  'local loadHelluvaImage = buildHelluvaImageLoader(Library, { FS = FS, httpGet = httpGet, isImage = isImage, preload = function(id) local provider = S("ContentProvider") provider:PreloadAsync({ id }) return provider:GetAssetFetchStatus(id) == Enum.AssetFetchStatus.Success end }, HELLUVA_ASSETS)',
].join('\n');
source = source.slice(0, first) + start + '\n' + chrome + '\n' + source.slice(last);
await writeFile(uiPath, source, 'utf8');
const backend = await read(backendPath);
const open = 'AllenInterface=[======[\n', close = ']======],';
const from = backend.indexOf(open), to = backend.indexOf(close, from);
if (from < 0 || to < 0 || source.includes(']======]')) throw Error('AllenInterface bundle boundaries invalid');
await writeFile(backendPath, backend.slice(0, from + open.length) + source + backend.slice(to), 'utf8');
console.log('Synced Helluva components and bundled AllenInterface');
