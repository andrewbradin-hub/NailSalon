// Copies the game HTML from game/ into www/index.html and adds the
// native ads script. Run by `npm run build`.
import { readdirSync, readFileSync, writeFileSync, mkdirSync } from 'node:fs';
import { join } from 'node:path';

const gameDir = 'game';
const files = readdirSync(gameDir).filter((f) => f.toLowerCase().endsWith('.html'));
// Exactly one game file, so the build never guesses which version to ship.
if (files.length !== 1) {
  throw new Error(`The game/ folder must hold exactly one .html file (found ${files.length}: ${files.join(', ') || 'none'}). ` +
    'Delete the old version and keep only the one to ship.');
}
const chosen = files[0];

let html = readFileSync(join(gameDir, chosen), 'utf8');

// The game's code sits inside a { } block, so outside scripts cannot replace
// its functions. Add one hook to the *copy* (the file in game/ is untouched):
// openRewardAd first asks window.__nativeRewardAd (set by native-ads.js)
// whether a real AdMob video will handle it.
const open = /function openRewardAd\(([^)]*)\)\{/;
const m = html.match(open);
if (!m) {
  throw new Error('Could not find "function openRewardAd(" in ' + chosen +
    '. The game changed how its ad button works; update scripts/prepare-web.mjs.');
}
const args = m[1];
html = html.replace(open,
  `function openRewardAd(${args}){` +
  `if(window.__nativeRewardAd&&window.__nativeRewardAd(${args},__gameRewardAd))return;` +
  `return __gameRewardAd(${args})}\n` +
  `function __gameRewardAd(${args}){`);
const tag = '<script src="native-ads.js"></script>';
if (!html.includes('</body>')) throw new Error(chosen + ' has no </body> tag');
html = html.replace(/<\/body>(?![\s\S]*<\/body>)/i, tag + '\n</body>');

mkdirSync('www', { recursive: true });
writeFileSync('www/index.html', html);
console.log(`www/index.html built from game/${chosen}`);
