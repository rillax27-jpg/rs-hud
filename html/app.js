const $ = (id) => document.getElementById(id);
const $$ = (sel, root = document) => [...root.querySelectorAll(sel)];

const STATS = ['voice', 'health', 'armor', 'hunger', 'thirst', 'stress', 'stamina', 'oxygen'];
const INFO = ['players', 'id', 'server', 'time', 'job', 'cash', 'bank', 'weapon', 'street'];
const COLORS = ['#ff5a5f', '#ff9f43', '#ffd93d', '#4fe3a1', '#38c6f4', '#4da3ff', '#a67cff', '#ff6fb5', '#ffffff'];
const LOW = 20; // below 20% the icon starts to pulse

// Latest data from client.lua
const state = { main: {}, stats: {}, car: {}, info: {}, weapon: {} };
// Shown in the settings menu when the player is not in a vehicle
const CAR_SAMPLE = { speed: 124, rpm: 62, gear: '4', fuel: 71, engine: 100, lights: true, locked: false, seatbelt: true, cruise: false, hasBelt: true, altitude: false };

let defaults = null;
let settings = null;
let locale = {};
let tab = 'general';
let openPalette = null;
let saveTimer = null;
let hasLogo = false;

const t = (key) => locale[key] ?? key;

// Any CSS color (hex, hsl...) to rgba with the given opacity
function alpha(color, a) {
    const probe = document.createElement('i');
    probe.style.color = color;
    document.body.append(probe);
    const rgb = getComputedStyle(probe).color.match(/[\d.]+/g) || [255, 255, 255];
    probe.remove();
    return `rgba(${rgb[0]}, ${rgb[1]}, ${rgb[2]}, ${a})`;
}

// ===== Calls to client.lua =====
async function post(name, data = {}) {
    const res = await fetch(`https://${window.GetParentResourceName()}/${name}`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(data)
    });
    return res.json();
}

// ===== Render =====
const menuOpen = () => !$('settings').hidden || !$('mover').hidden;
const money = (n) => (n < 0 ? '-$' : '$') + Math.abs(Math.floor(n)).toLocaleString('en-US');

function text(id, value) {
    const el = $(id);
    if (el.textContent !== String(value)) el.textContent = value;
}

function renderMain() {
    const { visible, inCar, map, mapLeft, mapBottom } = state.main;
    $('hud').hidden = !visible;
    $('hud').classList.toggle('with-map', !!map);
    if (mapBottom) {
        document.body.style.setProperty('--map-left', mapLeft);
        document.body.style.setProperty('--map-bottom', mapBottom);
    }
    $('car').hidden = !inCar && !(menuOpen() && (tab === 'car' || !$('mover').hidden));
    renderCar();
}

function statNeeded(name, v) {
    if (!settings.autoHide || menuOpen()) return true;
    if (name === 'armor' || name === 'stress') return v > 0;
    if (name === 'stamina' || name === 'oxygen') return v < 100;
    return true;
}

function renderStats() {
    for (const name of STATS) {
        const el = $(`s-${name}`);
        const v = state.stats[name] ?? 0;
        el.hidden = !settings.stats[name].on || !statNeeded(name, v);
        el.style.setProperty('--v', v);
        el.classList.toggle('low', ['health', 'hunger', 'thirst', 'oxygen'].includes(name) ? v < LOW : name === 'stress' && v > 80);
    }
    $('s-voice').classList.toggle('talking', !!state.stats.talking);
}

function renderCar() {
    if ($('car').hidden) return;
    const c = state.main.inCar ? state.car : CAR_SAMPLE;
    text('v-speed', c.speed);
    text('v-gear', c.gear);
    text('v-unit', settings.unit === 'mph' ? 'MPH' : 'KM/H');
    text('v-altitude', c.altitude === false ? '' : `ALT ${c.altitude} m`);
    text('v-fuel', `${c.fuel}%`);
    $('c-rpm').style.strokeDasharray = `${c.rpm * 0.75} 100`;
    $('c-rpm').classList.toggle('red', c.rpm > 90);
    $('c-fuel').style.strokeDasharray = `${c.fuel * 0.75} 100`;
    $('m-rpm').style.width = `${c.rpm}%`;
    $('m-fuel').style.width = `${c.fuel}%`;

    $('l-fuel').classList.toggle('bad', c.fuel < LOW);
    $('l-belt').hidden = !c.hasBelt;
    $('l-belt').className = c.seatbelt ? 'on' : 'bad';
    $('l-engine').className = c.engine < 40 ? 'bad' : 'on';
    $('l-lights').className = c.lights ? 'on' : '';
    $('l-locked').className = c.locked ? 'on' : '';
    $('l-cruise').hidden = !c.cruise;
    $('l-cruise').className = 'on';
}

function renderInfo() {
    const d = state.info;
    text('v-players', d.maxPlayers ? `${d.players}/${d.maxPlayers}` : d.players ?? '');
    text('v-id', d.id ?? '');
    text('v-server', d.server ?? '');
    text('v-time', d.time ?? '');
    text('v-job', d.job ?? '');
    text('v-grade', d.grade ?? '');
    text('v-cash', money(d.cash ?? 0));
    text('v-bank', money(d.bank ?? 0));
    text('v-direction', d.direction ?? '');
    text('v-street', d.street ?? '');
    text('v-zone', d.zone ?? '');
}

// Only shown while holding a weapon. clip === false: melee weapon, no ammo
function renderWeapon() {
    const { name, clip, reserve, max } = state.weapon;
    const isGun = typeof clip === 'number';
    $('weapon').hidden = !settings.info.weapon || !name;
    $('weapon').classList.toggle('low', isGun && clip <= max * 0.25);
    text('v-weapon', name || '');
    text('v-clip', isGun ? clip : '');
    text('v-reserve', isGun ? `/ ${reserve}` : '');
}

function popMoney({ type, amount, minus }) {
    if (!amount) return;
    const pop = document.createElement('i');
    pop.className = minus ? 'minus' : '';
    pop.textContent = (minus ? '-' : '+') + money(Math.abs(amount));
    pop.onanimationend = () => pop.remove();
    const box = $(`p-${type}`);
    const row = box.parentElement;
    row.classList.remove('bump');
    void row.offsetWidth; // restart the animation
    row.classList.add('bump');
    box.append(pop);
    while (box.children.length > 3) box.firstChild.remove();
}

const RENDER = { main: renderMain, stats: renderStats, car: renderCar, info: renderInfo, weapon: renderWeapon };

// ===== Reading and writing settings =====
const isObject = (v) => v && typeof v === 'object' && !Array.isArray(v);

function merge(base, extra) {
    const out = { ...base };
    for (const k in extra || {}) out[k] = isObject(base[k]) && isObject(extra[k]) ? merge(base[k], extra[k]) : extra[k];
    return out;
}

const read = (path) => path.split('.').reduce((o, k) => o[k], settings);

function write(path, value) {
    const keys = path.split('.');
    const last = keys.pop();
    keys.reduce((o, k) => o[k], settings)[last] = value;
    apply();
    save();
}

function save() {
    clearTimeout(saveTimer);
    saveTimer = setTimeout(saveNow, 250);
}

function saveNow() {
    clearTimeout(saveTimer);
    return post('save', settings);
}

// Changes are saved as they are made. The button confirms it and leaves the menu.
async function saveAndClose() {
    const button = $('save');
    button.disabled = true;
    try {
        await saveNow();
        button.textContent = t('saved');
        await new Promise((r) => setTimeout(r, 600));
        if (menuOpen()) closeMenu();
    } finally {
        button.disabled = false;
        button.textContent = t('save');
    }
}

// Reset needs a second click, so nobody loses their settings by mistake
let resetTimer = null;
function askReset(sure) {
    clearTimeout(resetTimer);
    $('reset').classList.toggle('sure', sure);
    $('reset').textContent = t(sure ? 'reset_sure' : 'reset');
    if (sure) resetTimer = setTimeout(() => askReset(false), 3000);
}

function reset() {
    if (!$('reset').classList.contains('sure')) return askReset(true);
    askReset(false);
    settings = clone(defaults);
    apply();
    saveNow();
    buildRows();
}

function apply() {
    const s = document.body.style;
    s.setProperty('--accent', settings.color);
    s.setProperty('--accent-soft', alpha(settings.color, 0.18));
    s.setProperty('--car', settings.carColor);
    s.setProperty('--stat-size', settings.statSize / 100);
    s.setProperty('--car-size', settings.carSize / 100);
    s.setProperty('--info-size', settings.infoSize / 100);
    s.setProperty('--logo-size', settings.logoSize / 100);
    $('logo').hidden = !hasLogo || !settings.logo;
    $('logo').classList.toggle('pulse', !!settings.logoPulse);
    document.body.classList.toggle('cinematic', settings.cinematic);
    $('stats').dataset.shape = settings.shape;
    $('car').dataset.style = settings.car;
    $('info').classList.toggle('modern', settings.infoStyle === 'modern');
    $('info').classList.toggle('bg', settings.infoStyle !== 'modern' && settings.infoBackground);

    for (const name of STATS) $(`s-${name}`).style.setProperty('--c', settings.stats[name].color);
    for (const el of $$('[data-info]')) el.hidden = !settings.info[el.dataset.info];
    $('r-top').hidden = !settings.info.players && !settings.info.id;
    $('r-server').hidden = !settings.info.server && !settings.info.time;

    for (const el of $$('.block')) {
        const pos = (settings.positions || {})[el.dataset.block] || { x: 0, y: 0 };
        el.style.setProperty('--x', pos.x);
        el.style.setProperty('--y', pos.y);
    }
    Object.values(RENDER).forEach((fn) => fn());
}

// ===== Menu =====
// title / desc / option labels are keys in locales/*.lua
const TABS = {
    general: [
        { key: 'color', type: 'color', title: 'color', desc: 'color_desc' },
        { key: 'mapOnFoot', type: 'switch', title: 'map_on_foot', desc: 'map_on_foot_desc' },
        { key: 'cinematic', type: 'switch', title: 'cinematic', desc: 'cinematic_desc' },
        { key: 'logo', type: 'switch', title: 'logo', desc: 'logo_desc' },
        { key: 'logoSize', type: 'range', title: 'logo_size' },
        { key: 'logoPulse', type: 'switch', title: 'logo_pulse', desc: 'logo_pulse_desc' },
        { key: 'performance', type: 'switch', title: 'performance', desc: 'performance_desc' }
    ],
    status: [
        { key: 'shape', type: 'seg', title: 'shape', options: ['circle', 'square', 'diamond', 'fill', 'bar'] },
        { key: 'statSize', type: 'range', title: 'size' },
        { key: 'autoHide', type: 'switch', title: 'auto_hide', desc: 'auto_hide_desc' },
        ...STATS.map((k) => ({ key: `stats.${k}.on`, color: `stats.${k}.color`, type: 'switch', title: k }))
    ],
    car: [
        { key: 'car', type: 'seg', title: 'style', options: ['ring', 'ticks', 'digital'] },
        { key: 'carColor', type: 'color', title: 'color' },
        { key: 'carSize', type: 'range', title: 'size' },
        { key: 'unit', type: 'seg', title: 'speed_unit', options: ['kmh', 'mph'] }
    ],
    info: [
        { key: 'infoStyle', type: 'seg', title: 'style', options: ['modern', 'simple'] },
        { key: 'infoBackground', type: 'switch', title: 'background' },
        { key: 'infoSize', type: 'range', title: 'size' },
        ...INFO.map((k) => ({ key: `info.${k}`, type: 'switch', title: k }))
    ]
};

function make(tag, props = {}, ...children) {
    const el = Object.assign(document.createElement(tag), props);
    el.append(...children);
    return el;
}

function swatch(path, title) {
    const b = make('button', { className: 'swatch', onclick: () => { openPalette = openPalette === path ? null : path; buildRows(); } });
    b.style.background = read(path);
    b.setAttribute('aria-label', `${t('color')}: ${t(title)}`);
    return b;
}

function palette(path, button) {
    const pick = (color) => { button.style.background = color; write(path, color); };
    const dots = COLORS.map((c) => {
        const b = make('button', { onclick: () => pick(c) });
        b.style.background = c;
        b.setAttribute('aria-label', c);
        return b;
    });
    const hue = make('input', { type: 'range', min: 0, max: 360, value: 180, oninput: (e) => pick(`hsl(${e.target.value}, 90%, 65%)`) });
    hue.setAttribute('aria-label', t('color'));
    return make('div', { className: 'palette' }, ...dots, hue);
}

function control(row) {
    if (row.type === 'switch') {
        const b = make('button', { className: 'switch', onclick: () => { write(row.key, !read(row.key)); sync(); } });
        const sync = () => { b.classList.toggle('on', read(row.key)); b.setAttribute('aria-checked', read(row.key)); };
        b.setAttribute('role', 'switch');
        b.setAttribute('aria-label', t(row.title));
        sync();
        return b;
    }
    if (row.type === 'range') {
        const out = make('output', { textContent: `${read(row.key)}%` });
        const input = make('input', { type: 'range', min: 70, max: 150, step: 5, value: read(row.key), oninput: (e) => {
            out.textContent = `${e.target.value}%`;
            write(row.key, Number(e.target.value));
        } });
        input.setAttribute('aria-label', t(row.title));
        return make('div', { className: 'ctl' }, input, out);
    }
    const seg = make('div', { className: 'seg' });
    for (const value of row.options) {
        seg.append(make('button', { textContent: t(value), className: read(row.key) === value ? 'on' : '', onclick: (e) => {
            write(row.key, value);
            for (const b of seg.children) b.classList.toggle('on', b === e.target);
        } }));
    }
    return seg;
}

function buildRows() {
    const scroll = $('rows').scrollTop;
    $('rows').replaceChildren(...TABS[tab].map((row) => {
        const colorPath = row.type === 'color' ? row.key : row.color;
        const ctl = make('div', { className: 'ctl' });
        const button = colorPath && swatch(colorPath, row.title);
        if (button) ctl.append(button);
        if (row.type !== 'color') ctl.append(control(row));

        const label = make('div', {}, make('h2', { textContent: t(row.title) }));
        if (row.desc) label.append(make('p', { textContent: t(row.desc) }));

        const el = make('div', { className: 'opt' }, label, ctl);
        if (colorPath && openPalette === colorPath) el.append(palette(colorPath, button));
        return el;
    }));
    $('rows').scrollTop = scroll;
    for (const b of $('tabs').children) b.classList.toggle('on', b.dataset.tab === tab);
}

function showMenu(open) {
    $('settings').hidden = !open;
    if (open) buildRows();
    apply();
}

function closeMenu() {
    saveNow();
    askReset(false);
    $('mover').hidden = true;
    document.body.classList.remove('moving');
    showMenu(false);
    post('close');
}

// ===== Move mode =====
function setMoving(on) {
    $('mover').hidden = !on;
    document.body.classList.toggle('moving', on);
    showMenu(!on);
}

function enableDrag(el) {
    let start = null;
    el.addEventListener('pointerdown', (e) => {
        if ($('mover').hidden) return;
        const pos = (settings.positions || {})[el.dataset.block] || { x: 0, y: 0 };
        start = { mx: e.clientX, my: e.clientY, ...pos, rect: el.getBoundingClientRect() };
        el.setPointerCapture(e.pointerId);
    });
    el.addEventListener('pointermove', (e) => {
        if (!start) return;
        // Keep the block on screen
        const r = start.rect;
        const dx = Math.max(-r.left, Math.min(innerWidth - r.right, e.clientX - start.mx));
        const dy = Math.max(-r.top, Math.min(innerHeight - r.bottom, e.clientY - start.my));
        const vh = innerHeight / 100;
        settings.positions = { ...settings.positions, [el.dataset.block]: { x: start.x + dx / vh, y: start.y + dy / vh } };
        apply();
    });
    el.addEventListener('pointerup', () => { if (start) { start = null; save(); } });
}

// ===== Start =====
function build() {
    const logo = $('logo-img');
    logo.onload = () => { hasLogo = true; apply(); };
    if (logo.complete && logo.naturalWidth) hasLogo = true;

    for (const el of $$('[data-t]')) el.textContent = t(el.dataset.t);
    $('v-cash').dataset.name = t('cash');
    $('v-bank').dataset.name = t('bank');
    for (const el of $$('[data-label]')) el.setAttribute('aria-label', t(el.dataset.label));

    const NS = 'http://www.w3.org/2000/svg';
    const ring = `<svg class="shape" viewBox="0 0 36 36">
        <circle class="base" cx="18" cy="18" r="16"/><circle class="track" cx="18" cy="18" r="16"/>
        <circle class="value" cx="18" cy="18" r="16" pathLength="100" transform="rotate(-90 18 18)"/>
        <rect class="base" x="2" y="2" width="32" height="32" rx="7"/><rect class="track" x="2" y="2" width="32" height="32" rx="7"/>
        <rect class="value" x="2" y="2" width="32" height="32" rx="7" pathLength="100"/></svg>`;
    for (const name of STATS) {
        const el = make('div', { className: 'stat', id: `s-${name}` });
        el.innerHTML = `${ring}<i class="level"></i><svg class="icon" xmlns="${NS}"><use href="#i-${name}"/></svg>`;
        $('stats').append(el);
    }
    for (const id in TABS) {
        const b = make('button', { textContent: t(`tab_${id}`), onclick: () => { tab = id; openPalette = null; buildRows(); apply(); } });
        b.dataset.tab = id;
        $('tabs').append(b);
    }
    $$('.block').forEach(enableDrag);

    $('close').onclick = closeMenu;
    $('reset').onclick = reset;
    $('save').onclick = saveAndClose;
    $('move').onclick = () => setMoving(true);
    $('move-done').onclick = () => setMoving(false);
    $('move-reset').onclick = () => { settings.positions = {}; apply(); save(); };
}

// Deep copy, so changing a setting never changes the defaults
const clone = (o) => JSON.parse(JSON.stringify(o));

function onMessage(data) {
    if (!data || !settings) return;
    if (data.action === 'set' && state[data.section]) {
        Object.assign(state[data.section], data.data);
        RENDER[data.section]();
    } else if (data.action === 'money') {
        popMoney(data);
    } else if (data.action === 'openSettings') {
        showMenu(true);
    }
}

window.addEventListener('message', (e) => onMessage(e.data));
window.addEventListener('keydown', (e) => { if (e.key === 'Escape' && menuOpen()) closeMenu(); });

async function start() {
    let data = null;
    while (!data) {
        // client.lua may not be loaded yet, so try again
        try { data = await post('ready'); } catch { await new Promise((r) => setTimeout(r, 500)); }
    }
    defaults = data.defaults;
    locale = data.locale;
    $('version').textContent = data.version ? `v${data.version}` : '';
    settings = clone(merge(defaults, data.saved));
    build();
    apply();
}


start();
