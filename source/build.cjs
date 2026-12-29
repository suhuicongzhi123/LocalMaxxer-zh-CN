// 重新生成 files/zh-cn.js：node source/build.cjs
const fs = require('fs');
const path = require('path');
const root = path.resolve(__dirname, '..');
const dict = require('./dict.cjs');
const tpl = fs.readFileSync(path.join(__dirname, 'zh-cn.template.js'), 'utf8');
const out = tpl
  .replace('/*__EXACT__*/{}', () => JSON.stringify(dict.exact))
  .replace('/*__RULES__*/[]', () => JSON.stringify(dict.rules.map(([re, to]) => [re.source, to])));
fs.writeFileSync(path.join(root, 'files', 'zh-cn.js'), out);
console.log('built files/zh-cn.js  exact=' + Object.keys(dict.exact).length + ' rules=' + dict.rules.length);
