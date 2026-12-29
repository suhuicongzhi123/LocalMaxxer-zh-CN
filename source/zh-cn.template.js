/* LocalMaxxer 简体中文补丁 · 运行时翻译器
 * 只翻译应用界面（DOM 文本节点与提示属性），不修改任何业务逻辑、模型输出、
 * 对话内容、代码块或文件名。可随时通过删除本文件与对应 <script> 引用卸载。
 */
(function (root) {
  'use strict';

  var EXACT = /*__EXACT__*/{};
  var RAW_RULES = /*__RULES__*/[];
  var RULES = [];
  for (var i = 0; i < RAW_RULES.length; i++) {
    try { RULES.push([new RegExp(RAW_RULES[i][0], 'u'), RAW_RULES[i][1]]); } catch (e) { /* ignore bad rule */ }
  }
  var DAY_CN = { Sun: '周日', Mon: '周一', Tue: '周二', Wed: '周三', Thu: '周四', Fri: '周五', Sat: '周六' };
  var VARIANT_CN = { 'Compact 2-bit': '紧凑型 2-bit', 'Standard 4-bit': '标准型 4-bit', 'High 5-bit': '高精度 5-bit', 'Near-lossless 8-bit': '近无损 8-bit' };
  var ATTRS = ['title', 'placeholder', 'aria-label', 'data-tip'];
  var TEXT_SKIP_TAGS = { SCRIPT: 1, STYLE: 1, NOSCRIPT: 1, CODE: 1, PRE: 1, TEXTAREA: 1, SVG: 1, CANVAS: 1 };
  var cache = new Map();
  var hasOwn = Object.prototype.hasOwnProperty;

  // Text nodes inside these class names are user/AI content and must stay untouched.
  var CLASS_SKIP = {
    bubble: 1, 'think-body': 1, 'term-text': 1, 'tool-pre': 1, 'tool-note': 1,
    'code-lines': 1, diff: 1, 'fchip-name': 1, 'code-lang': 1, 'iv-img': 1,
    'agent-browser': 1, 'webview': 1, 'mt-raw': 1, 'iv-prompt': 1, 'ask-q': 1
  };

  function translateLine(raw, depth) {
    depth = depth || 0;
    if (typeof raw !== 'string' || !raw) return raw;
    var key = raw.replace(/\s+/g, ' ').trim();
    if (!key || !/[A-Za-z]/.test(key)) return raw;
    if (hasOwn.call(EXACT, key)) return EXACT[key];
    if (cache.has(key)) {
      var hit = cache.get(key);
      return (hit === null || hit === false || hit === undefined) ? raw : hit;
    }
    var out = null;
    var m;
    if (depth < 2) {
      // 前缀型句子：其余部分继续翻译（如 "AI is Reading the page"、"Next in 5 min"）
      var vm = /^Your model is (.+?) \(([^)]+)\)\. It downloads once, stays on this (?:PC|Mac) and is checked for integrity before use\.$/.exec(key);
      if (vm) out = '你的模型是 ' + vm[1] + '（' + (VARIANT_CN[vm[2]] || vm[2]) + '）。只需下载一次，保存在本机，并在使用前校验完整性。';
      else if (key.slice(0, 6) === 'AI is ') out = 'AI 正在' + translateLine(key.slice(6), depth + 1);
      else if ((m = /^Next (.+)$/.exec(key))) out = '下次：' + translateLine(m[1], depth + 1);
      else if ((m = /^Finished · (.+)$/.exec(key))) out = '已完成 · ' + translateLine(m[1], depth + 1);
      else if ((m = /^Running · (.+)$/.exec(key))) out = '运行中 · ' + translateLine(m[1], depth + 1);
      else if ((m = /^Preparing (.+)$/.exec(key))) out = '正在准备' + translateLine(m[1], depth + 1);
      else if ((m = /^(.+) · (\d+) s$/.exec(key))) out = translateLine(m[1], depth + 1) + ' · ' + m[2] + ' 秒';
      else if (key.indexOf(', ') !== -1) {
        // 智能体分组摘要："Made a video, Searched your files, Used the browser"
        var segs = key.split(', ');
        if (segs.length > 1 && segs.length <= 4) {
          var mapped = [];
          var allOk = true;
          for (var si = 0; si < segs.length; si++) {
            var mv = translateLine(segs[si], depth + 1);
            mapped.push(mv);
            if (mv === segs[si]) allOk = false;
          }
          if (allOk) out = mapped.join('，');
        }
      }
    }
    // "Mon, Wed, Fri at 7:00" style weekday lists
    if (out === null) {
      var dayAt = /^((?:Sun|Mon|Tue|Wed|Thu|Fri|Sat)(?:, (?:Sun|Mon|Tue|Wed|Thu|Fri|Sat))*?) at (.+)$/.exec(key);
      if (dayAt) {
        out = dayAt[1].replace(/Sun|Mon|Tue|Wed|Thu|Fri|Sat/g, function (d) { return DAY_CN[d]; }).replace(/, /g, '、') + ' ' + dayAt[2];
      }
    }
    if (out === null) {
      for (var r = 0; r < RULES.length; r++) {
        if (RULES[r][0].test(key)) { out = key.replace(RULES[r][0], RULES[r][1]); break; }
      }
    }
    cache.set(key, out === null ? false : out);
    return out === null ? raw : out;
  }

  function translateString(raw) {
    if (typeof raw !== 'string' || !raw) return raw;
    if (raw.indexOf('\n') === -1) return translateLine(raw);
    var parts = raw.split(/(\r?\n)/);
    var changed = false;
    for (var i = 0; i < parts.length; i += 2) {
      var t = translateLine(parts[i]);
      if (t !== parts[i]) { parts[i] = t; changed = true; }
    }
    return changed ? parts.join('') : raw;
  }

  root.LMX_ZH = {
    t: translateString,
    count: Object.keys(EXACT).length + RULES.length
  };

  if (typeof document === 'undefined' || typeof MutationObserver === 'undefined') return;

  try { document.documentElement.setAttribute('lang', 'zh-CN'); } catch (e) {}

  function textAllowed(el) {
    if (!el) return false;
    var inCopy = false;
    var p = el;
    while (p && p.nodeType === 1) {
      var tag = p.tagName;
      if (TEXT_SKIP_TAGS[tag]) return false;
      if (p.isContentEditable) return false;
      if (p.hasAttribute && p.hasAttribute('data-zh-skip')) return false;
      var cl = p.classList;
      if (cl && cl.length) {
        if (cl.contains('copy-btn')) { inCopy = true; }
        if (cl.contains('md') && !inCopy) return false;
        if (cl.contains('md-table') && !inCopy) return false;
        for (var name in CLASS_SKIP) {
          if (cl.contains(name)) return false;
        }
      }
      p = p.parentElement;
    }
    return true;
  }

  function attrAllowed(el) {
    if (!el || el.nodeType !== 1) return false;
    var p = el;
    while (p && p.nodeType === 1) {
      if (p.hasAttribute && p.hasAttribute('data-zh-skip')) return false;
      var cl = p.classList;
      if (cl && cl.length) {
        if (cl.contains('bubble') || cl.contains('think-body') || cl.contains('term-text') || cl.contains('tool-pre') || cl.contains('tool-note')) return false;
        if (cl.contains('md') && !el.closest('.copy-btn')) return false;
      }
      p = p.parentElement;
    }
    return true;
  }

  function handleText(node) {
    if (!node || node.nodeType !== 3) return;
    var parent = node.parentElement;
    if (!textAllowed(parent)) return;
    var value = node.nodeValue;
    if (!value) return;
    var next = translateString(value);
    if (typeof next === 'string' && next !== value) node.nodeValue = next;
  }

  function handleAttrs(el) {
    if (!el || el.nodeType !== 1) return;
    if (!attrAllowed(el)) return;
    for (var i = 0; i < ATTRS.length; i++) {
      var a = ATTRS[i];
      if (el.hasAttribute(a)) {
        var v = el.getAttribute(a);
        if (!v) continue;
        var t = translateString(v);
        if (typeof t === 'string' && t !== v) el.setAttribute(a, t);
      }
    }
    if (el.tagName === 'INPUT') {
      var type = (el.getAttribute('type') || '').toLowerCase();
      if (type === 'button' || type === 'submit' || type === 'reset') {
        var val = el.value;
        if (val) {
          var tv = translateString(val);
          if (typeof tv === 'string' && tv !== val) el.setAttribute('value', tv);
        }
      } else if (type === 'text' && el.classList && el.classList.contains('jb-name')) {
        // 任务默认名称（可编辑输入框）
        if (el.value === 'New job') el.value = '新建任务';
        else if (el.value === 'Untitled job') el.value = '未命名任务';
      }
    }
  }

  function walk(root) {
    if (!root) return;
    if (root.nodeType === 3) { handleText(root); return; }
    if (root.nodeType === 1) {
      handleAttrs(root);
      if (TEXT_SKIP_TAGS[root.tagName]) return;
    } else if (root.nodeType !== 9 && root.nodeType !== 11) return;
    var walker = document.createTreeWalker(root, NodeFilter.SHOW_ELEMENT | NodeFilter.SHOW_TEXT, null);
    var n;
    while ((n = walker.nextNode())) {
      if (n.nodeType === 3) handleText(n);
      else handleAttrs(n);
    }
  }

  var observer = new MutationObserver(function (records) {
    for (var i = 0; i < records.length; i++) {
      var r = records[i];
      if (r.type === 'childList') {
        for (var j = 0; j < r.addedNodes.length; j++) walk(r.addedNodes[j]);
      } else if (r.type === 'characterData') {
        handleText(r.target);
      } else if (r.type === 'attributes') {
        handleAttrs(r.target);
      }
    }
  });

  function start() {
    walk(document.documentElement);
    observer.observe(document.documentElement, {
      childList: true, subtree: true, characterData: true,
      attributes: true, attributeFilter: ['title', 'placeholder', 'aria-label', 'data-tip', 'value']
    });
  }
  start();
})(typeof window !== 'undefined' ? window : globalThis);
