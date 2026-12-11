'use strict';

const QUADRANTS = [
  { id: 'plan', title: '安排计划', subtitle: '重要 · 不紧急', tint: '#4575cf', icon: '📅' },
  { id: 'doNow', title: '立即行动', subtitle: '重要 · 紧急', tint: '#d45c59', icon: '⚡' },
  { id: 'eliminate', title: '少做一点', subtitle: '不重要 · 不紧急', tint: '#6e7d8a', icon: '🍃' },
  { id: 'delegate', title: '尽快处理', subtitle: '不重要 · 紧急', tint: '#b07d38', icon: '⏰' },
];
const KEY = 'quadrant-todo.tasks.v1';
const HIDE_KEY = 'quadrant-todo.hideDone';
const TIP_KEY = 'quadrant-todo.iosTipDismissed';
const IDS = new Set(QUADRANTS.map(q => q.id));
const TOUCH = matchMedia('(pointer: coarse)').matches;

const $ = id => document.getElementById(id);
const board = $('board');
const countEl = $('count');
const hideDone = $('hideDone');
const errorEl = $('error');
const tipEl = $('tip');
const sections = {};

let tasks = [];
let rawSaved = null;
let loadFailed = false;
let dragId = null;

function el(tag, className, text) {
  const node = document.createElement(tag);
  if (className) node.className = className;
  if (text !== undefined) node.textContent = text;
  return node;
}

function option(value, text) {
  const node = el('option', null, text);
  node.value = value;
  return node;
}

function showError(message) {
  errorEl.textContent = message + '（点击关闭）';
  errorEl.hidden = false;
}
errorEl.addEventListener('click', () => { errorEl.hidden = true; });

function newId() {
  if (crypto.randomUUID) return crypto.randomUUID();
  const b = crypto.getRandomValues(new Uint8Array(16));
  b[6] = (b[6] & 15) | 64;
  b[8] = (b[8] & 63) | 128;
  const h = [...b].map(x => x.toString(16).padStart(2, '0')).join('');
  return `${h.slice(0, 8)}-${h.slice(8, 12)}-${h.slice(12, 16)}-${h.slice(16, 20)}-${h.slice(20)}`;
}

// Same shape as the Mac app's tasks.json, so backups move between all versions.
function validate(list) {
  if (!Array.isArray(list)) throw new Error('文件内容不是任务列表');
  return list.map(t => {
    if (!t || typeof t.title !== 'string' || !t.title.trim() || !IDS.has(t.quadrant)) {
      throw new Error('包含无法识别的任务');
    }
    return {
      id: typeof t.id === 'string' && t.id ? t.id : newId(),
      title: t.title.trim(),
      quadrant: t.quadrant,
      completed: t.completed === true,
    };
  });
}

function load() {
  try {
    rawSaved = localStorage.getItem(KEY);
    hideDone.checked = localStorage.getItem(HIDE_KEY) === '1';
  } catch (e) {
    loadFailed = true;
    showError('浏览器禁止了本地存储，任务无法保存：' + e.message);
    return;
  }
  if (rawSaved === null) return;
  try {
    tasks = validate(JSON.parse(rawSaved));
  } catch (e) {
    loadFailed = true;
    showError('无法读取已保存的待办，原数据已保留，暂停保存以免覆盖。可以先点「导出」备份原数据。\n' + e.message);
  }
}

function commit(next) {
  if (loadFailed) {
    showError('原数据未能读取，为避免覆盖，暂时不能保存。');
    return false;
  }
  try {
    localStorage.setItem(KEY, JSON.stringify(next));
  } catch (e) {
    showError('保存失败，本次操作未生效：' + e.message);
    return false;
  }
  tasks = next;
  render();
  return true;
}

function add(title, quadrant) {
  const clean = title.trim();
  if (!clean) return false;
  return commit(tasks.concat({ id: newId(), title: clean, quadrant, completed: false }));
}

function update(id, change) {
  if (!tasks.some(t => t.id === id)) return false;
  return commit(tasks.map(t => (t.id === id ? { ...t, ...change } : t)));
}

function remove(id) {
  return commit(tasks.filter(t => t.id !== id));
}

function startEdit(li, task) {
  li.draggable = false;
  const input = el('input', 'edit');
  input.value = task.title;
  input.setAttribute('aria-label', '编辑待办');
  li.querySelector('.title').replaceWith(input);
  input.focus();
  input.select();
  let finished = false;
  const finish = save => {
    if (finished) return;
    finished = true;
    const value = input.value.trim();
    if (save && value && value !== task.title) update(task.id, { title: value });
    render();
  };
  input.addEventListener('keydown', e => {
    if (e.isComposing || e.keyCode === 229) return;
    if (e.key === 'Enter') finish(true);
    if (e.key === 'Escape') finish(false);
  });
  input.addEventListener('blur', () => finish(true));
}

function actionMenu(li, task) {
  const wrap = el('label', 'more');
  wrap.title = '更多操作';
  const select = el('select');
  select.setAttribute('aria-label', '任务操作：' + task.title);
  const placeholder = option('', '操作');
  placeholder.disabled = true;
  const group = el('optgroup');
  group.label = '移到象限';
  QUADRANTS.filter(q => q.id !== task.quadrant)
    .forEach(q => group.append(option('move:' + q.id, `${q.title}（${q.subtitle}）`)));
  select.append(placeholder, option('edit', '编辑'), group, option('delete', '删除'));
  select.selectedIndex = 0;
  select.addEventListener('change', () => {
    const action = select.value;
    select.selectedIndex = 0;
    if (action === 'edit') startEdit(li, task);
    else if (action === 'delete') { if (confirm(`删除“${task.title}”？`)) remove(task.id); }
    else if (action.startsWith('move:')) update(task.id, { quadrant: action.slice(5) });
  });
  wrap.append(el('span', null, '⋯'), select);
  return wrap;
}

function taskItem(task) {
  const li = el('li', 'task' + (task.completed ? ' done' : ''));
  li.draggable = !TOUCH;
  li.dataset.id = task.id;

  const box = el('input');
  box.type = 'checkbox';
  box.checked = task.completed;
  box.setAttribute('aria-label', (task.completed ? '标记为未完成：' : '标记为完成：') + task.title);
  box.addEventListener('change', () => {
    if (!update(task.id, { completed: box.checked })) box.checked = task.completed;
  });

  const title = el('span', 'title', task.title);
  title.title = TOUCH ? '点一下编辑' : '双击编辑';
  title.addEventListener(TOUCH ? 'click' : 'dblclick', () => startEdit(li, task));

  li.addEventListener('dragstart', e => {
    dragId = task.id;
    e.dataTransfer.setData('text/plain', task.id);
    e.dataTransfer.effectAllowed = 'move';
    li.classList.add('dragging');
  });
  li.addEventListener('dragend', () => {
    dragId = null;
    li.classList.remove('dragging');
    Object.values(sections).forEach(s => s.root.classList.remove('drop'));
  });

  li.append(box, title, actionMenu(li, task));
  return li;
}

function buildBoard() {
  for (const q of QUADRANTS) {
    const root = el('div', 'quadrant');
    root.style.setProperty('--tint', q.tint);
    root.dataset.quadrant = q.id;

    const head = el('div', 'q-head');
    const text = el('div');
    text.append(el('div', 'q-title', q.title), el('div', 'q-sub', q.subtitle));
    const count = el('span', 'q-count', '0');
    head.append(el('div', 'q-icon', q.icon), text, count);

    const list = el('ul', 'list');
    const empty = el('div', 'empty');

    const form = el('div', 'add');
    const input = el('input');
    input.placeholder = '添加待办，回车确认';
    input.maxLength = 500;
    input.enterKeyHint = 'done';
    input.setAttribute('aria-label', '添加待办：' + q.subtitle);
    const button = el('button', null, '+');
    button.type = 'button';
    button.setAttribute('aria-label', '新增：' + q.subtitle);
    const submit = () => {
      if (add(input.value, q.id)) input.value = '';
      input.focus();
    };
    input.addEventListener('keydown', e => {
      if (e.key === 'Enter' && !e.isComposing && e.keyCode !== 229) submit();
    });
    button.addEventListener('click', submit);
    form.append(input, button);

    root.addEventListener('dragover', e => {
      if (!dragId) return;
      e.preventDefault();
      e.dataTransfer.dropEffect = 'move';
      root.classList.add('drop');
    });
    root.addEventListener('dragleave', e => {
      if (!root.contains(e.relatedTarget)) root.classList.remove('drop');
    });
    root.addEventListener('drop', e => {
      e.preventDefault();
      root.classList.remove('drop');
      const id = dragId;
      dragId = null;
      const task = tasks.find(t => t.id === id);
      if (task && task.quadrant !== q.id) update(id, { quadrant: q.id });
    });

    root.append(head, list, empty, form);
    board.append(root);
    sections[q.id] = { root, list, empty, count };
  }
}

function render() {
  const hide = hideDone.checked;
  for (const q of QUADRANTS) {
    const s = sections[q.id];
    const all = tasks.filter(t => t.quadrant === q.id);
    const visible = hide ? all.filter(t => !t.completed) : all;
    s.count.textContent = all.filter(t => !t.completed).length;
    s.list.replaceChildren(...visible.map(taskItem));
    s.list.hidden = visible.length === 0;
    s.empty.hidden = visible.length > 0;
    s.empty.textContent = all.length && hide ? '这里的事都完成了' : '留一点空间，给接下来的事';
  }
  countEl.textContent = `${tasks.filter(t => !t.completed).length} 项待办`;
}

hideDone.addEventListener('change', () => {
  try { localStorage.setItem(HIDE_KEY, hideDone.checked ? '1' : '0'); } catch { /* display-only preference */ }
  render();
});

$('exportBtn').addEventListener('click', async () => {
  const data = loadFailed ? (rawSaved ?? '[]') : JSON.stringify(tasks, null, 2);
  const name = `四象限待办备份-${new Date().toISOString().slice(0, 10)}.json`;
  const file = new File([data], name, { type: 'application/json' });
  // iOS can't save blob downloads from a home-screen app; the share sheet offers "存储到文件".
  if (TOUCH && navigator.canShare && navigator.canShare({ files: [file] })) {
    try {
      await navigator.share({ files: [file], title: '四象限待办备份' });
      return;
    } catch (e) {
      if (e.name === 'AbortError') return;
    }
  }
  const a = el('a');
  a.href = URL.createObjectURL(file);
  a.download = name;
  document.body.append(a);
  a.click();
  a.remove();
  setTimeout(() => URL.revokeObjectURL(a.href), 1000);
});

const importFile = $('importFile');
$('importBtn').addEventListener('click', () => importFile.click());
importFile.addEventListener('change', async () => {
  const file = importFile.files[0];
  importFile.value = '';
  if (!file) return;
  let fresh;
  try {
    const known = new Set(tasks.map(t => t.id));
    fresh = validate(JSON.parse(await file.text())).filter(t => !known.has(t.id) && known.add(t.id));
  } catch (e) {
    showError('导入失败，现有任务没有改动：' + e.message);
    return;
  }
  if (!fresh.length) {
    alert('没有新任务需要导入（可能已经导入过了）。');
    return;
  }
  if (confirm(`导入 ${fresh.length} 项任务，并与现有任务合并？`) && commit(tasks.concat(fresh))) {
    alert(`已导入 ${fresh.length} 项任务。`);
  }
});

window.addEventListener('storage', e => {
  if (e.key !== KEY || loadFailed) return;
  try {
    tasks = validate(JSON.parse(e.newValue ?? '[]'));
    render();
  } catch { /* keep current view; the other window reports its own errors */ }
});

let installEvent = null;
const installBtn = $('installBtn');
window.addEventListener('beforeinstallprompt', e => {
  e.preventDefault();
  installEvent = e;
  installBtn.hidden = false;
});
installBtn.addEventListener('click', async () => {
  if (!installEvent) return;
  installEvent.prompt();
  await installEvent.userChoice;
  installEvent = null;
  installBtn.hidden = true;
});

function showIosTip() {
  const ios = /iPhone|iPad|iPod/.test(navigator.userAgent) || (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);
  const standalone = navigator.standalone || matchMedia('(display-mode: standalone)').matches;
  let dismissed = false;
  try { dismissed = localStorage.getItem(TIP_KEY) === '1'; } catch { /* show the tip anyway */ }
  if (!ios || standalone || dismissed || !location.protocol.startsWith('http')) return;
  tipEl.textContent = '装到主屏幕：在 Safari 点底部「分享」按钮 →「添加到主屏幕」。（点击关闭）';
  tipEl.hidden = false;
  tipEl.addEventListener('click', () => {
    tipEl.hidden = true;
    try { localStorage.setItem(TIP_KEY, '1'); } catch { /* tip just reappears next time */ }
  });
}

if (TOUCH) $('hint').textContent = '点文字编辑 · 点 ⋯ 换象限或删除';

if ('serviceWorker' in navigator && location.protocol.startsWith('http')) {
  navigator.serviceWorker.register('sw.js').catch(() => {});
}

buildBoard();
load();
render();
showIosTip();
