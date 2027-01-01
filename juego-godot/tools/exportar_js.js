// Saca los datos del juego de JavaScript (ya armado, con todos sus agregados) a JSON para Godot.
// Uso: node server.js (en la raíz) y luego: node juego-godot/tools/exportar_js.js
const { chromium } = require('playwright');
const fs = require('fs'), path = require('path');
(async () => {
  const b = await chromium.launch();
  const p = await b.newPage();
  await p.goto('http://localhost:8080/');
  await p.waitForFunction(() => typeof MAPS !== 'undefined' && Object.keys(MAPS).length > 10, null, { timeout: 60000 });
  await p.waitForTimeout(3000);
  const data = await p.evaluate(() => {
    const limpio = (o) => JSON.parse(JSON.stringify(o, (k, v) => (typeof v === 'function' ? undefined : v)));
    const g = (n) => { try { return limpio(eval(n)); } catch (e) { return null; } };
    const out = {};
    for (const n of ['MAPS', 'LOOKS', 'TYPES', 'CHART', 'MOVES', 'LS', 'SPECIES_LIST', 'ITEMS', 'TALENTS', 'SHOPS', 'BADGES', 'BOARDS',
      'NODE_INFO', 'CHIMERAS', 'FUSIONS', 'CATALYSTS', 'DNG_THEMES', 'RIFTS', 'RARITY', 'GEAR_SLOTS', 'GEAR_STATS', 'GEAR_UNIQUE',
      'GEAR_LORE', 'GEAR_FORMS', 'GEAR_MATS', 'GEAR_ADJ', 'FIELD_SKILLS', 'NODE_KINDS', 'NODES', 'RECIPES', 'QUESTS', 'FRIEND_GIFTS',
      'REGION', 'LESSONS', 'CLASS_PAY', 'RIVAL_PICK', 'DAY_NAMES', 'CRIT_TEXT', 'CHARM_NAMES', 'TILEDEF', 'SPHERE_PHYS', 'SPHERE_ORDER', 'KIND_LABEL'])
      out[n] = g(n);
    return out;
  });
  const dir = path.join(__dirname, '..', 'godot', 'datos', 'js');
  fs.mkdirSync(dir, { recursive: true });
  for (const [k, v] of Object.entries(data)) fs.writeFileSync(path.join(dir, k.toLowerCase() + '.json'), JSON.stringify(v));
  console.log(Object.entries(data).map(([k, v]) => k + ':' + (v ? Object.keys(v).length : 'null')).join(' '));
  await b.close();
})();
