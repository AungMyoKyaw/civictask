import fs from 'node:fs';
import path from 'node:path';

const cmds = [];
let nextId = 2; // Page 1 is id=1

function renamePage(name) {
  cmds.push({ command: 'page.rename', params: { name } });
}
function setPageBg(color) {
  cmds.push({ command: 'page.setBackground', params: { color } });
}
function addPage(name, bg = '#FAF9F6') {
  const id = nextId++;
  cmds.push({ command: 'page.add', params: { name } });
  cmds.push({ command: 'page.setBackground', params: { color: bg } });
  return id;
}
function frame(name, x, y, w, h, props = {}, parent = undefined) {
  const id = nextId++;
  const params = { type: 'frame', name, x, y, width: w, height: h, props: { clip: true, ...props } };
  if (parent !== undefined) params.parent = parent;
  cmds.push({ command: 'node.create', params });
  return id;
}
function rect(parent, name, x, y, w, h, props = {}) {
  const id = nextId++;
  cmds.push({ command: 'node.create', params: { type: 'rectangle', name, parent, x, y, width: w, height: h, props } });
  return id;
}
function ellipse(parent, name, x, y, w, h, props = {}) {
  const id = nextId++;
  cmds.push({ command: 'node.create', params: { type: 'ellipse', name, parent, x, y, width: w, height: h, props } });
  return id;
}
function line(parent, name, x, y, w, color, weight = 1) {
  const id = nextId++;
  cmds.push({ command: 'node.create', params: { type: 'rectangle', name, parent, x, y, width: w, height: weight, props: { fill: color } } });
  return id;
}
function vec(parent, name, x, y, w, h, svgPath, props = {}) {
  const id = nextId++;
  cmds.push({ command: 'node.create', params: { type: 'vector', name, parent, x, y, width: w, height: h, path: svgPath, props } });
  return id;
}
function text(parent, name, str, x, y, w, h, props = {}) {
  const id = nextId++;
  const defaults = {
    fontFamily: 'Helvetica Neue',
    fontSize: 13,
    lineHeight: '135%',
    textAutoResize: 'none',
    fill: '#1C1B18',
    textAlign: 'left',
  };
  cmds.push({
    command: 'node.create',
    params: { type: 'text', name, parent, x, y, width: w, height: h, text: str, props: { ...defaults, ...props } },
  });
  return id;
}

const THEME = {
  light: {
    canvas: '#FAF9F6',
    surface: '#FFFFFF',
    elevated: '#FFFFFF',
    subtle: '#F1EFEA',
    glass: '#F1EFEA',
    glassStroke: '#DFDCD4',
    border: '#E2DFD7',
    hairline: '#EAE7DF',
    ink: '#1C1B18',
    ink2: '#59554E',
    ink3: '#757067',
    cobalt: '#1D5B9B',
    cobaltSoft: '#E8F0F8',
    crimson: '#B83227',
    crimsonSoft: '#FBECEB',
    emerald: '#1F7A4C',
    emeraldSoft: '#E8F5EE',
    amber: '#9A6300',
    amberSoft: '#FBF3E4',
  },
  dark: {
    canvas: '#111214',
    surface: '#181A1F',
    elevated: '#20232A',
    subtle: '#252932',
    glass: '#1A1C22',
    glassStroke: '#303542',
    border: '#2A2F3B',
    hairline: '#222630',
    ink: '#F4F3EF',
    ink2: '#A3A19B',
    ink3: '#74726C',
    cobalt: '#4D94FF',
    cobaltSoft: '#16263D',
    crimson: '#FF5A4E',
    crimsonSoft: '#331817',
    emerald: '#34C759',
    emeraldSoft: '#142B1D',
    amber: '#FFCC00',
    amberSoft: '#2E2610',
  },
  watch: {
    canvas: '#000000',
    surface: '#15171D',
    elevated: '#1E212A',
    subtle: '#1D2028',
    glass: '#15171D',
    glassStroke: '#2A2F3C',
    border: '#2A2F3C',
    hairline: '#222630',
    ink: '#F5F5F7',
    ink2: '#A1A6B3',
    ink3: '#6E7382',
    cobalt: '#4D94FF',
    cobaltSoft: '#15253B',
    crimson: '#FF5A4E',
    crimsonSoft: '#331716',
    emerald: '#34C759',
    emeraldSoft: '#13291B',
    amber: '#FFCC00',
    amberSoft: '#2D250F',
  },
};

const ICONS = {
  inbox: 'M22 12h-6l-2 3h-4l-2-3H2M5.45 5.11 2 12v6a2 2 0 0 0 2 2h16a2 2 0 0 0 2-2v-6l-3.45-6.89A2 2 0 0 0 16.76 4H7.24a2 2 0 0 0-1.79 1.11Z',
  star: 'M12 2l3.09 6.26L22 9.27l-5 4.87 1.18 6.88L12 17.77l-6.18 3.25L7 14.14 2 9.27l6.91-1.01L12 2Z',
  calendar: 'M8 2v4M16 2v4M3 10h18M5 4h14a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2Z',
  checkCircle: 'M22 11.08V12a10 10 0 1 1-5.93-9.14M22 4 12 14.01l-3-3',
  check: 'M20 6 9 17l-5-5',
  moon: 'M21 12.79A9 9 0 1 1 11.21 3 7 7 0 0 0 21 12.79Z',
  bell: 'M6 8a6 6 0 0 1 12 0c0 7 3 9 3 9H3s3-2 3-9M10.3 21a1.94 1.94 0 0 0 3.4 0',
  clock: 'M12 6v6l4 2M12 2a10 10 0 1 0 0 20 10 10 0 0 0 0-20Z',
  folder: 'M20 20a2 2 0 0 0 2-2V8a2 2 0 0 0-2-2h-7.9l-2-2H4a2 2 0 0 0-2 2v12a2 2 0 0 0 2 2h16Z',
  plus: 'M12 5v14M5 12h14',
  search: 'M11 19a8 8 0 1 0 0-16 8 8 0 0 0 0 16ZM21 21l-4.35-4.35',
  kanban: 'M4 4h4v16H4zM10 4h4v11h-4zM16 4h4v14h-4z',
  list: 'M8 6h13M8 12h13M8 18h13M3 6h.01M3 12h.01M3 18h.01',
  cloud: 'M17.5 19H9a7 7 0 1 1 6.71-9h1.79a4.5 4.5 0 1 1 0 9Z',
  mic: 'M12 2a3 3 0 0 0-3 3v7a3 3 0 0 0 6 0V5a3 3 0 0 0-3-3ZM19 10v2a7 7 0 0 1-14 0v-2M12 19v3',
  users: 'M16 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2M9 7a4 4 0 1 0 0 8 4 4 0 0 0 0-8ZM22 21v-2a4 4 0 0 0-3-3.87M16 3.13a4 4 0 0 1 0 7.75',
  flag: 'M4 15s1-1 4-1 5 2 8 2 4-1 4-1V3s-1 1-4 1-5-2-8-2-4 1-4 1v19',
  repeat: 'M17 2l4 4-4 4M3 11V9a4 4 0 0 1 4-4h14M7 22l-4-4 4-4M21 13v2a4 4 0 0 1-4 4H3',
  tag: 'M12 2H2v10l9.29 9.29a1 1 0 0 0 1.42 0l6.58-6.58a1 1 0 0 0 0-1.42L12 2ZM7 7h.01',
  sparkles: 'M12 3l1.9 5.1L19 10l-5.1 1.9L12 17l-1.9-5.1L5 10l5.1-1.9L12 3Z',
  play: 'M6 4l14 8-14 8V4Z',
  pause: 'M6 4h4v16H6zM14 4h4v16h-4z',
  sidebar: 'M3 5a2 2 0 0 1 2-2h14a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V5ZM9 3v18',
};

function drawIcon(parent, name, key, x, y, size, color, strokeWeight = 1.75) {
  vec(parent, name, x, y, size, size, ICONS[key], {
    fill: 'none',
    stroke: color,
    strokeWeight,
    strokeCap: 'round',
    strokeJoin: 'round',
  });
}

function pill(parent, label, x, y, w, h, bg, fg, fontSize = 11, stroke = null, mono = false) {
  const props = { fill: bg, cornerRadius: Math.round(h / 2) };
  if (stroke) {
    props.stroke = stroke;
    props.strokeWeight = 1;
  }
  rect(parent, 'Pill ' + label, x, y, w, h, props);
  text(parent, 'PillTxt ' + label, label, x + 6, y + Math.floor((h - fontSize * 1.35) / 2), w - 12, h, {
    fontFamily: mono ? 'Menlo' : 'Helvetica Neue',
    fontSize,
    fontStyle: 'Medium',
    fill: fg,
    textAlign: 'center',
  });
}

function checkbox(parent, name, x, y, size, done, t, priorityColor = null) {
  if (done) {
    ellipse(parent, name + ' Done', x, y, size, size, { fill: t.emerald });
    drawIcon(parent, name + ' Check', 'check', x + 3, y + 3, size - 6, '#FFFFFF', 2.2);
  } else {
    ellipse(parent, name + ' Ring', x, y, size, size, {
      fill: 'none',
      stroke: priorityColor || t.ink3,
      strokeWeight: priorityColor ? 1.9 : 1.5,
    });
  }
}

function trafficLights(parent, x, y) {
  ellipse(parent, 'TL Red', x, y, 12, 12, { fill: '#FF5F57' });
  ellipse(parent, 'TL Yellow', x + 20, y, 12, 12, { fill: '#FEBC2E' });
  ellipse(parent, 'TL Green', x + 40, y, 12, 12, { fill: '#28C840' });
}

// =========================================================================
// PAGE 1: 01 Design System (Soft Alabaster Light Primary + Surgical Restraint)
// =========================================================================
renamePage('01 Design System');
setPageBg('#FAF9F6');

const ds = frame('Design System — Soft Alabaster Ledger', 0, 0, 1440, 960, {
  fill: '#FAF9F6',
  cornerRadius: 24,
  stroke: '#E2DFD7',
  strokeWeight: 1.5,
});

const tl = THEME.light;
text(ds, 'DS Kicker', 'CIVICTASK · SOFT ALABASTER EDITORIAL + LIQUID GLASS (LONG-READING SPEC)', 48, 34, 820, 20, {
  fontFamily: 'Menlo', fontSize: 11, fontStyle: 'Bold', fill: tl.cobalt,
});
text(ds, 'DS Title', 'Calm Paper Reading Surface with Surgical Accent Restraint', 48, 58, 960, 36, {
  fontSize: 26, fontStyle: 'Bold', fill: tl.ink,
});
pill(ds, 'Free · Personal & Public Good', 1140, 56, 252, 32, tl.emeraldSoft, tl.emerald, 11.5, tl.emerald, true);

line(ds, 'DS Div1', 48, 108, 1344, tl.border);

// Light Primary Palette Swatches
text(ds, 'DS Sec Colors', 'LIGHT PRIMARY PALETTE (WCAG AA/AAA VERIFIED FOR LONG READING)', 48, 128, 640, 18, {
  fontFamily: 'Menlo', fontSize: 11, fontStyle: 'Bold', fill: tl.ink2,
});

const lightSwatches = [
  ['Canvas', '#FAF9F6', '#1C1B18'],
  ['Card/Elev', '#FFFFFF', '#1C1B18'],
  ['Sidebar/Sub', '#F1EFEA', '#1C1B18'],
  ['Ink 1', '#1C1B18', '#FAF9F6'],
  ['Ink 2', '#59554E', '#FAF9F6'],
  ['Cobalt', '#1D5B9B', '#FFFFFF'],
  ['Crimson', '#B83227', '#FFFFFF'],
  ['Emerald', '#1F7A4C', '#FFFFFF'],
  ['Amber', '#9A6300', '#FFFFFF'],
];
lightSwatches.forEach(([name, hex, fg], i) => {
  const x = 48 + i * 116;
  rect(ds, 'SW L ' + name, x, 156, 104, 72, { fill: hex, cornerRadius: 12, stroke: '#D5D1C7', strokeWeight: 1 });
  text(ds, 'SW LN ' + name, name, x + 10, 168, 84, 18, { fontSize: 11.5, fontStyle: 'Bold', fill: fg });
  text(ds, 'SW LH ' + name, hex, x + 10, 198, 84, 16, { fontFamily: 'Menlo', fontSize: 10.5, fill: fg });
});

// Typography & Ledger Rules Card (Right Top)
rect(ds, 'DS Type Card', 1112, 128, 280, 212, { fill: tl.surface, cornerRadius: 14, stroke: tl.border, strokeWeight: 1 });
text(ds, 'DS Type H', 'SF PRO + SF MONO LEDGER', 1130, 146, 240, 18, { fontFamily: 'Menlo', fontSize: 11, fontStyle: 'Bold', fill: tl.ink2 });
text(ds, 'DS T1', 'Today · Dec 8', 1130, 172, 240, 30, { fontSize: 22, fontStyle: 'Bold', fill: tl.ink });
text(ds, 'DS T2', 'Flat hairline rows · 1.45× lh', 1130, 206, 240, 22, { fontSize: 14, fontStyle: 'Medium', fill: tl.ink });
text(ds, 'DS T3', '#CivicGrant  @funding  17:00', 1130, 236, 240, 20, { fontFamily: 'Menlo', fontSize: 11.5, fill: tl.ink2 });
text(ds, 'DS T4', '21:40 · Start Today · Due Dec 10', 1130, 266, 240, 20, { fontFamily: 'Menlo', fontSize: 11, fill: tl.ink3 });
text(ds, 'DS T5', 'Dark mode + OLED Watch paired', 1130, 298, 240, 20, { fontSize: 12, fill: tl.emerald });

// Flat Paper Ledger Row Anatomy (Left Bottom)
text(ds, 'DS Sec Rows', 'FLAT PAPER LEDGER ROWS (HAIRLINE DIVIDERS + SURGICAL COLOR)', 48, 252, 640, 18, {
  fontFamily: 'Menlo', fontSize: 11, fontStyle: 'Bold', fill: tl.ink2,
});

rect(ds, 'DS Rows Box', 48, 280, 1040, 632, { fill: tl.canvas, cornerRadius: 16, stroke: tl.border, strokeWeight: 1.2 });

// Selected row (Cobalt accent)
rect(ds, 'DS R1', 68, 302, 1000, 82, { fill: tl.surface, cornerRadius: 12, stroke: tl.cobalt, strokeWeight: 1.4 });
checkbox(ds, 'DS R1 CB', 88, 326, 20, false, tl, tl.crimson);
text(ds, 'DS R1 T', 'Submit neighborhood flood-sensor grant application', 122, 316, 600, 22, { fontSize: 14.5, fontStyle: 'Medium', fill: tl.ink });
text(ds, 'DS R1 Sub', '#CivicGrant  ·  @funding  ·  3/5 subtasks  ·  Shared (CKShare)', 122, 344, 540, 18, {
  fontFamily: 'Menlo', fontSize: 11, fill: tl.ink2,
});
pill(ds, 'Start: Today', 666, 336, 98, 24, tl.subtle, tl.ink2, 10.5, tl.border, true);
pill(ds, 'Due: Dec 10', 772, 336, 96, 24, tl.crimsonSoft, tl.crimson, 10.5, tl.crimson, true);
pill(ds, 'Alarm 17:00', 876, 336, 174, 24, tl.crimsonSoft, tl.crimson, 10.5, tl.crimson, true);

line(ds, 'DS L1', 88, 398, 960, tl.hairline);

// Flat neutral row with Amber active focus
checkbox(ds, 'DS R2 CB', 88, 422, 20, false, tl, tl.cobalt);
text(ds, 'DS R2 T', 'Draft SwiftData CloudKit migration unit tests & verify schema', 122, 412, 620, 22, { fontSize: 14.5, fontStyle: 'Medium', fill: tl.ink });
text(ds, 'DS R2 Sub', '#CivicTask-v1  ·  2/4 subtasks  ·  Apple Calendar 14:00–15:30', 122, 440, 560, 18, {
  fontFamily: 'Menlo', fontSize: 11, fill: tl.ink2,
});
pill(ds, 'Focusing · 21:40', 892, 420, 158, 26, tl.amberSoft, tl.amber, 11, tl.amber, true);

line(ds, 'DS L2', 88, 488, 960, tl.hairline);

// Flat neutral row (quiet metadata)
checkbox(ds, 'DS R3 CB', 88, 512, 20, false, tl, tl.ink3);
text(ds, 'DS R3 T', 'Confirm Saturday volunteer intake shift leads for community clinic', 122, 502, 620, 22, { fontSize: 14.5, fontStyle: 'Medium', fill: tl.ink });
text(ds, 'DS R3 Sub', '#CommunityClinic  ·  @volunteers  ·  Repeats weekly', 122, 530, 540, 18, {
  fontFamily: 'Menlo', fontSize: 11, fill: tl.ink2,
});
pill(ds, 'Public Good', 950, 510, 100, 24, tl.emeraldSoft, tl.emerald, 10.5, null, true);

line(ds, 'DS L3', 88, 578, 960, tl.hairline);

// Flat neutral row (Evening)
checkbox(ds, 'DS R4 CB', 88, 602, 20, false, tl, tl.ink3);
text(ds, 'DS R4 T', 'Rotate community server TLS certificates & verify encrypted backup', 122, 592, 620, 22, { fontSize: 14.5, fontStyle: 'Medium', fill: tl.ink });
text(ds, 'DS R4 Sub', '#OpenInfra  ·  Repeats 30d after completion', 122, 620, 520, 18, {
  fontFamily: 'Menlo', fontSize: 11, fill: tl.ink2,
});
pill(ds, 'This Evening', 944, 600, 106, 24, tl.subtle, tl.ink2, 10.5, tl.border, true);

line(ds, 'DS L4', 88, 668, 960, tl.hairline);

// Completed row
checkbox(ds, 'DS R5 CB', 88, 692, 20, true, tl);
text(ds, 'DS R5 T', 'Export monthly budget tasks to Markdown for public transparency log', 122, 682, 620, 22, { fontSize: 14, fill: tl.ink3 });
text(ds, 'DS R5 Sub', 'Completed 09:14  ·  JSON & Markdown exported', 122, 710, 520, 18, {
  fontFamily: 'Menlo', fontSize: 11, fill: tl.emerald,
});

// Long-Reading Notes & Portability Callout inside Ledger Box
rect(ds, 'DS Note Sample', 88, 750, 960, 138, { fill: tl.surface, cornerRadius: 12, stroke: tl.border, strokeWeight: 1 });
text(ds, 'DS Note H', 'INSPECTOR MARKDOWN NOTE SPEC · 65CH MEASURE · 1.5× LINE HEIGHT', 108, 766, 700, 16, {
  fontFamily: 'Menlo', fontSize: 10.5, fontStyle: 'Bold', fill: tl.ink2,
});
text(ds, 'DS Note Body', 'Keep task notes calm and readable for long study, grant, and release sessions. Every list, project, and note exports losslessly to plain Markdown (- [ ]) and versioned JSON with zero proprietary lock-in.', 108, 792, 620, 78, {
  fontSize: 14, fill: tl.ink,
});
pill(ds, 'Export JSON', 768, 796, 118, 30, tl.subtle, tl.ink, 11.5, tl.border, true);
pill(ds, 'Export Markdown', 894, 796, 134, 30, tl.cobaltSoft, tl.cobalt, 11.5, tl.cobalt, true);

// SF Symbol Icons Grid (Right Bottom)
rect(ds, 'DS Icons Card', 1112, 360, 280, 552, { fill: tl.surface, cornerRadius: 14, stroke: tl.border, strokeWeight: 1 });
text(ds, 'DS Icons H', 'SF SYMBOLS (NO EMOJI)', 1130, 378, 240, 18, { fontFamily: 'Menlo', fontSize: 11, fontStyle: 'Bold', fill: tl.ink2 });

const iconGrid = [
  ['inbox', 'Inbox', tl.cobalt],
  ['star', 'Today', tl.cobalt],
  ['calendar', 'Upcoming', tl.ink2],
  ['checkCircle', 'Logbook', tl.emerald],
  ['folder', 'Projects', tl.ink2],
  ['moon', 'Evening', tl.ink2],
  ['bell', 'AlarmKit', tl.crimson],
  ['clock', 'Focus', tl.amber],
  ['kanban', 'Kanban', tl.ink2],
  ['repeat', 'Repeat', tl.ink2],
  ['cloud', 'iCloud', tl.emerald],
  ['users', 'CKShare', tl.cobalt],
];
iconGrid.forEach(([key, lbl, col], i) => {
  const c = i % 3;
  const r = Math.floor(i / 3);
  const x = 1130 + c * 84;
  const y = 410 + r * 86;
  rect(ds, 'IG ' + key, x, y, 74, 72, { fill: tl.canvas, cornerRadius: 10, stroke: tl.hairline, strokeWeight: 1 });
  drawIcon(ds, 'IGV ' + key, key, x + 27, y + 14, 20, col, 1.8);
  text(ds, 'IGT ' + key, lbl, x + 4, y + 44, 66, 16, { fontFamily: 'Menlo', fontSize: 10, textAlign: 'center', fill: tl.ink2 });
});

text(ds, 'DS FootNote', 'Zero tracking · 100% free personal & public good', 1130, 776, 244, 48, {
  fontSize: 12.5, fill: tl.ink2,
});

// =========================================================================
// PAGE 2: 02 macOS (Soft Alabaster Light Flagship + Dark HIG Parity + Kanban + HUD)
// =========================================================================
addPage('02 macOS', '#FAF9F6');

function buildMacLedger(name, ox, oy, mode) {
  const t = THEME[mode];
  const win = frame(name, ox, oy, 1280, 800, {
    fill: t.canvas,
    cornerRadius: 20,
    stroke: t.border,
    strokeWeight: 1.5,
  });

  // Floating Liquid Glass Sidebar
  rect(win, 'Sidebar Glass', 12, 12, 244, 776, {
    fill: t.glass,
    cornerRadius: 16,
    stroke: t.glassStroke,
    strokeWeight: 1,
  });
  trafficLights(win, 28, 28);
  drawIcon(win, 'SB Toggle', 'sidebar', 222, 25, 18, t.ink2, 1.7);

  rect(win, 'SB Search', 24, 58, 220, 34, { fill: t.surface, cornerRadius: 10, stroke: t.border, strokeWeight: 1 });
  drawIcon(win, 'SB SIcon', 'search', 34, 67, 15, t.ink3, 1.8);
  text(win, 'SB SText', 'Quick search...', 56, 66, 120, 18, { fontSize: 12.5, fill: t.ink3 });
  pill(win, '⌘K', 202, 64, 34, 22, t.subtle, t.ink2, 10, t.border, true);

  const navs = [
    ['inbox', 'Inbox', '4', false],
    ['star', 'Today', '6', true],
    ['calendar', 'Upcoming', '14', false],
    ['checkCircle', 'Logbook', '', false],
  ];
  navs.forEach(([ic, lbl, cnt, act], i) => {
    const y = 108 + i * 38;
    if (act) {
      rect(win, 'Nav Active', 22, y, 224, 34, { fill: t.cobaltSoft, cornerRadius: 10 });
    }
    drawIcon(win, 'Nav IC ' + lbl, ic, 34, y + 8, 17, act ? t.cobalt : t.ink2, 1.8);
    text(win, 'Nav Txt ' + lbl, lbl, 60, y + 8, 124, 18, {
      fontSize: 13.5, fontStyle: act ? 'Bold' : 'Medium', fill: act ? t.cobalt : t.ink,
    });
    if (cnt) {
      text(win, 'Nav Cnt ' + lbl, cnt, 196, y + 8, 38, 18, {
        fontFamily: 'Menlo', fontSize: 11.5, fontStyle: 'Bold', textAlign: 'right', fill: act ? t.cobalt : t.ink3,
      });
    }
  });

  line(win, 'SB Div1', 26, 272, 216, t.border);
  text(win, 'SB Proj H', 'PROJECTS & PUBLIC GOOD', 32, 286, 200, 16, { fontFamily: 'Menlo', fontSize: 10, fontStyle: 'Bold', fill: t.ink3 });

  const projs = [
    ['CivicGrant Q1', '3/5', t.emerald, true],
    ['Community Clinic', '5/8', t.cobalt, true],
    ['OpenSource v1.2', '4/6', t.ink2, false],
    ['Reading & Notes', '2/4', t.ink2, false],
  ];
  projs.forEach(([lbl, prog, col, shared], i) => {
    const y = 314 + i * 38;
    ellipse(win, 'PR Dot ' + i, 36, y + 11, 9, 9, { fill: col });
    text(win, 'PR Txt ' + i, lbl, 58, y + 7, 134, 18, { fontSize: 13, fontStyle: 'Medium', fill: t.ink });
    if (shared) {
      drawIcon(win, 'PR Sh ' + i, 'users', 186, y + 9, 13, t.emerald, 1.8);
    }
    text(win, 'PR Cnt ' + i, prog, 202, y + 8, 34, 16, { fontFamily: 'Menlo', fontSize: 10.5, textAlign: 'right', fill: t.ink3 });
  });

  line(win, 'SB Div2', 26, 476, 216, t.border);
  text(win, 'SB Tpl H', 'PUBLIC-GOOD TEMPLATES', 32, 490, 200, 16, { fontFamily: 'Menlo', fontSize: 10, fontStyle: 'Bold', fill: t.ink3 });
  ['OSS Release Checklist', 'Volunteer Shift Roster', 'Grant Submission Kit'].forEach((lbl, i) => {
    const y = 516 + i * 32;
    drawIcon(win, 'TP IC ' + i, 'folder', 34, y + 6, 15, t.ink3, 1.6);
    text(win, 'TP Txt ' + i, lbl, 58, y + 5, 180, 18, { fontSize: 12.5, fill: t.ink2 });
  });

  rect(win, 'SB Status', 22, 720, 224, 54, { fill: t.surface, cornerRadius: 12, stroke: t.border, strokeWeight: 1 });
  drawIcon(win, 'SB Cloud', 'cloud', 34, 730, 16, t.emerald, 1.8);
  text(win, 'SB Sync', 'iCloud Private + CKShare', 58, 728, 174, 16, { fontSize: 11.5, fontStyle: 'Bold', fill: t.ink });
  text(win, 'SB Sub', 'Free Personal & Public Good', 58, 747, 174, 15, { fontSize: 10.5, fill: t.emerald });

  // Main Reading Sheet (x: 276..932)
  drawIcon(win, 'Main Star', 'star', 288, 32, 22, t.cobalt, 2);
  text(win, 'Main Title', 'Today', 320, 26, 100, 32, { fontSize: 25, fontStyle: 'Bold', fill: t.ink });
  text(win, 'Main Date', 'Tuesday, December 8 · Soft Alabaster Ledger', 404, 35, 310, 20, { fontSize: 13.5, fill: t.ink2 });

  rect(win, 'View Seg', 730, 28, 84, 32, { fill: t.surface, cornerRadius: 10, stroke: t.border, strokeWeight: 1 });
  rect(win, 'View Seg Act', 733, 31, 39, 26, { fill: t.cobaltSoft, cornerRadius: 7 });
  drawIcon(win, 'V List', 'list', 745, 36, 15, t.cobalt, 1.9);
  drawIcon(win, 'V Kan', 'kanban', 784, 36, 15, t.ink2, 1.8);

  rect(win, 'New Task Btn', 824, 28, 108, 32, { fill: t.cobalt, cornerRadius: 10 });
  drawIcon(win, 'NT Plus', 'plus', 836, 36, 15, '#FFFFFF', 2.2);
  text(win, 'NT Txt', 'New Task', 856, 35, 68, 18, { fontSize: 12.5, fontStyle: 'Bold', fill: '#FFFFFF' });

  // EventKit Schedule Bar
  rect(win, 'Cal Strip', 288, 76, 644, 52, { fill: t.surface, cornerRadius: 12, stroke: t.border, strokeWeight: 1 });
  drawIcon(win, 'Cal IC', 'calendar', 304, 93, 17, t.cobalt, 1.8);
  text(win, 'Cal Ev', '10:30 Community Clinic Sync  ·  14:00 Deep Focus (90m)  ·  17:00 Grant Cutoff', 330, 92, 588, 20, {
    fontFamily: 'Menlo', fontSize: 11.5, fill: t.ink2,
  });

  text(win, 'Sec Today', 'TODAY · 4 REMAINING', 292, 146, 220, 16, { fontFamily: 'Menlo', fontSize: 10.5, fontStyle: 'Bold', fill: t.ink3 });

  const rows = [
    {
      title: 'Submit neighborhood flood-sensor grant application',
      meta: '#CivicGrant  ·  @funding  ·  3/5 subtasks  ·  Shared',
      selected: true,
      prio: t.crimson,
      start: 'Start: Today',
      due: 'Due: Dec 10',
      badge: ['Alarm 17:00', t.crimsonSoft, t.crimson],
    },
    {
      title: 'Draft SwiftData CloudKit migration unit tests',
      meta: '#CivicTask-v1  ·  2/4 subtasks  ·  14:00 Focus block',
      selected: false,
      prio: t.cobalt,
      start: 'Start: Today',
      due: null,
      badge: ['Focusing 21:40', t.amberSoft, t.amber],
    },
    {
      title: 'Confirm Saturday volunteer intake shift leads',
      meta: '#CommunityClinic  ·  @volunteers  ·  4 organizers',
      selected: false,
      prio: t.ink3,
      start: 'Start: Today',
      due: null,
      badge: ['Public Good', t.emeraldSoft, t.emerald],
    },
    {
      title: 'Export monthly budget tasks to Markdown for log',
      meta: '#OpenSource  ·  Repeats monthly',
      selected: false,
      prio: t.ink3,
      start: 'Start: Today',
      due: null,
      badge: null,
    },
  ];

  rows.forEach((r, i) => {
    const y = 172 + i * 74;
    if (r.selected) {
      rect(win, 'Sel Row', 288, y, 644, 66, { fill: t.surface, cornerRadius: 12, stroke: t.cobalt, strokeWeight: 1.4 });
    }
    checkbox(win, 'TR CB ' + i, 306, y + 23, 20, false, t, r.prio);
    text(win, 'TR Title ' + i, r.title, 338, y + 12, 424, 22, { fontSize: 14, fontStyle: 'Medium', fill: t.ink });
    text(win, 'TR Meta ' + i, r.meta, 338, y + 38, 334, 16, { fontFamily: 'Menlo', fontSize: 10, fill: t.ink2 });
    pill(win, r.start, 682, y + 12, 100, 22, t.subtle, t.ink2, 9.5, t.border, true);
    if (r.due) {
      pill(win, r.due, 682, y + 38, 100, 20, t.crimsonSoft, t.crimson, 9.5, null, true);
    }
    if (r.badge) {
      pill(win, r.badge[0], 790, y + 21, 130, 24, r.badge[1], r.badge[2], 10.5, r.badge[2], true);
    }
    if (!r.selected && i < 3) {
      line(win, 'TR Line ' + i, 304, y + 70, 616, t.hairline);
    }
  });

  // This Evening Section (Hairline Ledger)
  drawIcon(win, 'Eve Moon', 'moon', 292, 486, 16, t.amber, 1.8);
  text(win, 'Sec Eve', 'THIS EVENING · 2 TASKS', 316, 486, 220, 16, { fontFamily: 'Menlo', fontSize: 10.5, fontStyle: 'Bold', fill: t.ink2 });

  const evRows = [
    ['Rotate community server TLS certificates & verify backups', '#OpenInfra · Repeats 30d after completion'],
    ['Buy AA batteries & dry snacks for weekend clinic kit', '#PersonalErrands · @supplies'],
  ];
  evRows.forEach(([ttl, meta], i) => {
    const y = 512 + i * 68;
    checkbox(win, 'ER CB ' + i, 306, y + 18, 20, false, t, t.ink3);
    text(win, 'ER Title ' + i, ttl, 338, y + 10, 570, 20, { fontSize: 13.5, fontStyle: 'Medium', fill: t.ink });
    text(win, 'ER Meta ' + i, meta, 338, y + 34, 560, 16, { fontFamily: 'Menlo', fontSize: 10.5, fill: t.ink2 });
    if (i === 0) line(win, 'ER Line ' + i, 304, y + 62, 616, t.hairline);
  });

  rect(win, 'Kbd Bar', 288, 740, 644, 38, { fill: t.surface, cornerRadius: 12, stroke: t.border, strokeWeight: 1 });
  text(win, 'Kbd Hints', '⌃⌥Space Quick-Add  ·  ⌘N New  ·  Space Complete  ·  ⌘S Start  ·  ⌘⇧D Deadline  ·  ⌘⇧B Kanban', 304, 750, 614, 18, {
    fontFamily: 'Menlo', fontSize: 10.5, fill: t.ink2,
  });

  // Right Task Inspector
  rect(win, 'Inspector', 948, 12, 320, 776, {
    fill: t.surface,
    cornerRadius: 16,
    stroke: t.border,
    strokeWeight: 1,
  });
  text(win, 'Ins Kicker', 'TASK INSPECTOR', 970, 30, 180, 16, { fontFamily: 'Menlo', fontSize: 10, fontStyle: 'Bold', fill: t.ink3 });
  pill(win, 'Public Good', 1164, 26, 86, 22, t.emeraldSoft, t.emerald, 10, null, true);

  text(win, 'Ins Title', 'Submit neighborhood flood-sensor grant application', 970, 58, 276, 48, {
    fontSize: 17, fontStyle: 'Bold', fill: t.ink,
  });

  rect(win, 'Ins Start', 970, 118, 134, 62, { fill: t.subtle, cornerRadius: 12, stroke: t.border, strokeWeight: 1 });
  text(win, 'Ins SL', 'START DATE', 982, 128, 110, 14, { fontFamily: 'Menlo', fontSize: 9.5, fontStyle: 'Bold', fill: t.ink2 });
  text(win, 'Ins SV', 'Today · Dec 8', 982, 148, 114, 20, { fontSize: 13, fontStyle: 'Bold', fill: t.ink });

  rect(win, 'Ins Due', 1112, 118, 134, 62, { fill: t.crimsonSoft, cornerRadius: 12, stroke: t.crimson, strokeWeight: 1 });
  text(win, 'Ins DL', 'HARD DEADLINE', 1124, 128, 112, 14, { fontFamily: 'Menlo', fontSize: 9.5, fontStyle: 'Bold', fill: t.crimson });
  text(win, 'Ins DV', 'Thu · Dec 10', 1124, 148, 112, 20, { fontSize: 13, fontStyle: 'Bold', fill: t.crimson });

  rect(win, 'Ins Alarm', 970, 194, 276, 52, { fill: t.canvas, cornerRadius: 12, stroke: t.border, strokeWeight: 1 });
  drawIcon(win, 'Ins Bell', 'bell', 984, 211, 18, t.crimson, 1.8);
  text(win, 'Ins AT', 'Urgent Alarm (AlarmKit)', 1010, 203, 174, 18, { fontSize: 12.5, fontStyle: 'Bold', fill: t.ink });
  text(win, 'Ins AS', 'Breaks Silent & Focus · 17:00', 1010, 222, 180, 16, { fontFamily: 'Menlo', fontSize: 10, fill: t.crimson });
  rect(win, 'Toggle ON', 1200, 209, 36, 22, { fill: t.crimson, cornerRadius: 11 });
  ellipse(win, 'Toggle Knob', 1217, 212, 16, 16, { fill: '#FFFFFF' });

  text(win, 'Ins Notes H', 'NOTES (LONG-FORM READING)', 970, 266, 240, 16, { fontFamily: 'Menlo', fontSize: 10, fontStyle: 'Bold', fill: t.ink3 });
  rect(win, 'Ins Notes Box', 970, 288, 276, 92, { fill: t.canvas, cornerRadius: 12, stroke: t.border, strokeWeight: 1 });
  text(win, 'Ins Notes', 'Attach sensor BOM CSV and signed community endorsement letter before portal closes at 17:00 UTC+7.', 984, 300, 248, 72, {
    fontSize: 13, fill: t.ink,
  });

  text(win, 'Ins Sub H', 'SUBTASKS · 3 OF 5 DONE', 970, 396, 220, 16, { fontFamily: 'Menlo', fontSize: 10, fontStyle: 'Bold', fill: t.ink3 });
  const subs = [
    [true, 'Finalize ESP32 hardware BOM'],
    [true, 'Collect 2 neighborhood letters'],
    [true, 'Review budget spreadsheet'],
    [false, 'Export PDF narrative summary'],
    [false, 'Upload & verify receipt hash'],
  ];
  subs.forEach(([done, lbl], i) => {
    const y = 420 + i * 34;
    checkbox(win, 'Sub CB ' + i, 974, y + 4, 16, done, t);
    text(win, 'Sub Txt ' + i, lbl, 998, y + 3, 246, 18, {
      fontSize: 12.5,
      fill: done ? t.ink3 : t.ink,
    });
  });

  line(win, 'Ins Div', 970, 602, 276, t.border);
  text(win, 'Ins Tags H', 'PROJECT & TAGS', 970, 616, 180, 16, { fontFamily: 'Menlo', fontSize: 10, fontStyle: 'Bold', fill: t.ink3 });
  pill(win, '#CivicGrant', 970, 640, 96, 24, t.subtle, t.ink2, 10.5, t.border, true);
  pill(win, '@funding', 1074, 640, 80, 24, t.subtle, t.ink2, 10.5, t.border, true);
  pill(win, '!High', 1162, 640, 58, 24, t.crimsonSoft, t.crimson, 10.5, null, true);

  rect(win, 'Ins Focus Btn', 970, 686, 276, 40, { fill: t.amberSoft, cornerRadius: 12, stroke: t.amber, strokeWeight: 1 });
  drawIcon(win, 'Ins Play', 'play', 1034, 698, 15, t.amber, 2);
  text(win, 'Ins Focus Txt', 'Start 25m Focus Session', 1056, 697, 170, 20, { fontSize: 13, fontStyle: 'Bold', fill: t.amber });

  text(win, 'Ins Sync', 'Synced via CloudKit · Export MD / JSON', 970, 742, 276, 18, {
    fontFamily: 'Menlo', fontSize: 10.5, textAlign: 'center', fill: t.ink3,
  });
}

buildMacLedger('macOS — Today & Inspector (Soft Alabaster Light)', 0, 0, 'light');
buildMacLedger('macOS — Today & Inspector (Warm Dark Parity)', 1340, 0, 'dark');

// macOS Kanban Board (Soft Alabaster Light)
const kWin = frame('macOS — Project Kanban Board (Light)', 0, 860, 1280, 760, {
  fill: tl.canvas,
  cornerRadius: 20,
  stroke: tl.border,
  strokeWeight: 1.5,
});
trafficLights(kWin, 28, 28);
text(kWin, 'K Title', 'Open-Source Release v1.2', 104, 22, 340, 30, { fontSize: 22, fontStyle: 'Bold', fill: tl.ink });
pill(kWin, 'Shared via CKShare · 3 maintainers', 410, 24, 224, 26, tl.emeraldSoft, tl.emerald, 10.5, tl.emerald, true);
pill(kWin, 'Kanban View', 1048, 24, 102, 26, tl.cobaltSoft, tl.cobalt, 10.5, tl.cobalt, true);
pill(kWin, 'Export MD', 1160, 24, 92, 26, tl.surface, tl.ink, 10.5, tl.border, true);

const cols = [
  {
    name: 'BACKLOG / PREP',
    color: tl.ink2,
    cards: [
      ['Audit third-party SwiftPM licenses', '2/2 subtasks', tl.ink2],
      ['Draft migration guide for v1.1 users', 'Start Dec 11', tl.cobalt],
      ['Prepare localized Burmese & English strings', '@i18n', tl.ink2],
    ],
  },
  {
    name: 'IN PROGRESS',
    color: tl.cobalt,
    cards: [
      ['Implement completion-based recurrence engine', '3/5 subtasks · Focusing', tl.amber],
      ['Standalone watchOS CloudKit delta batching', 'Due Dec 12', tl.crimson],
      ['Add JSON schema v1 round-trip tests', '@testing', tl.cobalt],
    ],
  },
  {
    name: 'VERIFICATION',
    color: tl.amber,
    cards: [
      ['Zero-warning Xcode CI matrix check', 'macOS + iOS + watchOS', tl.emerald],
      ['VoiceOver & Dynamic Type XXL audit', 'Accessibility gate', tl.amber],
    ],
  },
  {
    name: 'SHIPPED',
    color: tl.emerald,
    cards: [
      ['App Group shared SwiftData container', 'Verified Dec 6', tl.emerald],
      ['Lossless Markdown & YAML frontmatter export', 'Verified Dec 7', tl.emerald],
    ],
  },
];

cols.forEach((col, ci) => {
  const x = 28 + ci * 310;
  rect(kWin, 'KCol ' + ci, x, 76, 294, 656, { fill: tl.subtle, cornerRadius: 16, stroke: tl.border, strokeWeight: 1 });
  ellipse(kWin, 'KDot ' + ci, x + 16, 95, 8, 8, { fill: col.color });
  text(kWin, 'KHead ' + ci, col.name, x + 32, 91, 200, 18, { fontFamily: 'Menlo', fontSize: 11, fontStyle: 'Bold', fill: col.color });
  text(kWin, 'KCnt ' + ci, String(col.cards.length), x + 244, 91, 34, 18, { fontFamily: 'Menlo', fontSize: 11, fontStyle: 'Bold', textAlign: 'right', fill: tl.ink3 });

  col.cards.forEach(([title, sub, accent], ri) => {
    const cy = 124 + ri * 134;
    rect(kWin, 'KCard ' + ci + '_' + ri, x + 14, cy, 266, 118, {
      fill: tl.surface, cornerRadius: 12, stroke: tl.border, strokeWeight: 1,
    });
    checkbox(kWin, 'KCB ' + ci + '_' + ri, x + 28, cy + 18, 16, ci === 3, tl, ci === 3 ? null : accent);
    text(kWin, 'KCT ' + ci + '_' + ri, title, x + 52, cy + 14, 214, 56, {
      fontSize: 13, fontStyle: 'Medium', fill: ci === 3 ? tl.ink3 : tl.ink,
    });
    pill(kWin, sub, x + 28, cy + 82, 192, 22, tl.canvas, accent, 10, tl.border, true);
  });
});

// macOS Quick-Add HUD & Menu Bar Popover (Soft Alabaster Light)
const hudFrame = frame('macOS — Global Quick-Add HUD & Menu Bar (Light)', 1340, 860, 960, 620, {
  fill: tl.canvas,
  cornerRadius: 20,
  stroke: tl.border,
  strokeWeight: 1.5,
});
text(hudFrame, 'HUD Lbl', 'GLOBAL QUICK-ADD HUD (⌃⌥SPACE) · LIVE NLP PARSER', 36, 28, 480, 18, { fontFamily: 'Menlo', fontSize: 10.5, fontStyle: 'Bold', fill: tl.cobalt });

rect(hudFrame, 'HUD Box', 36, 56, 540, 248, { fill: tl.surface, cornerRadius: 18, stroke: tl.cobalt, strokeWeight: 1.5 });
drawIcon(hudFrame, 'HUD Plus', 'plus', 56, 80, 20, tl.cobalt, 2.2);
text(hudFrame, 'HUD Input', 'Submit grant draft tomorrow 5pm #CivicGrant @funding !1', 88, 76, 468, 48, {
  fontSize: 15.5, fontStyle: 'Medium', fill: tl.ink,
});
line(hudFrame, 'HUD Div', 56, 136, 500, tl.hairline);
text(hudFrame, 'HUD Parsed H', 'PARSED TOKENS (CLICK OR BACKSPACE TO REVERT)', 56, 150, 360, 16, { fontFamily: 'Menlo', fontSize: 10, fontStyle: 'Bold', fill: tl.ink3 });
pill(hudFrame, 'Tomorrow 17:00', 52, 174, 118, 26, tl.cobaltSoft, tl.cobalt, 10, tl.cobalt, true);
pill(hudFrame, '#CivicGrant', 176, 174, 96, 26, tl.subtle, tl.ink2, 10, tl.border, true);
pill(hudFrame, '@funding', 278, 174, 82, 26, tl.subtle, tl.ink2, 10, tl.border, true);
pill(hudFrame, 'P1 · Urgent', 366, 174, 102, 26, tl.crimsonSoft, tl.crimson, 10, tl.crimson, true);
pill(hudFrame, '1-Shot', 474, 174, 84, 26, tl.subtle, tl.ink2, 10, tl.border, true);

line(hudFrame, 'HUD Foot Div', 56, 236, 500, tl.hairline);
text(hudFrame, 'HUD Hint', 'Return Save  ·  ⌘Return Open  ·  Esc Cancel', 56, 261, 360, 18, { fontFamily: 'Menlo', fontSize: 10.5, fill: tl.ink2 });
pill(hudFrame, 'Add Task ↵', 462, 256, 94, 28, tl.cobalt, '#FFFFFF', 11, null, true);

text(hudFrame, 'MB Lbl', 'MENU BAR POPOVER (TODAY & FOCUS)', 612, 28, 300, 18, { fontFamily: 'Menlo', fontSize: 10.5, fontStyle: 'Bold', fill: tl.amber });
rect(hudFrame, 'MB Bar', 612, 56, 312, 30, { fill: tl.surface, cornerRadius: 8, stroke: tl.border, strokeWeight: 1 });
drawIcon(hudFrame, 'MB Icon', 'checkCircle', 626, 63, 15, tl.emerald, 2);
text(hudFrame, 'MB Stat', 'CivicTask · 4 left · 21:40', 648, 63, 220, 16, { fontFamily: 'Menlo', fontSize: 11, fontStyle: 'Bold', fill: tl.ink });

rect(hudFrame, 'MB Pop', 612, 98, 312, 484, { fill: tl.surface, cornerRadius: 16, stroke: tl.border, strokeWeight: 1.2 });
rect(hudFrame, 'MB Focus', 628, 114, 280, 68, { fill: tl.amberSoft, cornerRadius: 12, stroke: tl.amber, strokeWeight: 1 });
text(hudFrame, 'MB FT', 'FOCUS SESSION · 21:40', 642, 124, 190, 16, { fontFamily: 'Menlo', fontSize: 10, fontStyle: 'Bold', fill: tl.amber });
text(hudFrame, 'MB FN', 'SwiftData CloudKit tests', 642, 148, 220, 18, { fontSize: 12.5, fontStyle: 'Medium', fill: tl.ink });
drawIcon(hudFrame, 'MB Pause', 'pause', 874, 138, 18, tl.amber, 2);

const mbTasks = [
  ['Submit flood-sensor grant', '17:00 Urgent', tl.crimson],
  ['Confirm volunteer shift leads', 'Community Clinic', tl.emerald],
  ['Export monthly budget MD', 'OpenSource v1.2', tl.ink2],
  ['Rotate community TLS certs', 'This Evening', tl.ink2],
];
mbTasks.forEach(([ttl, sub, col], i) => {
  const y = 200 + i * 66;
  rect(hudFrame, 'MB R ' + i, 628, y, 280, 56, { fill: tl.canvas, cornerRadius: 10, stroke: tl.border, strokeWeight: 1 });
  checkbox(hudFrame, 'MB CB ' + i, 640, y + 19, 18, false, tl, col);
  text(hudFrame, 'MB T ' + i, ttl, 668, y + 10, 226, 18, { fontSize: 12.5, fontStyle: 'Medium', fill: tl.ink });
  text(hudFrame, 'MB S ' + i, sub, 668, y + 32, 220, 16, { fontFamily: 'Menlo', fontSize: 10, fill: col });
});

rect(hudFrame, 'MB Add', 628, 524, 280, 40, { fill: tl.subtle, cornerRadius: 10, stroke: tl.border, strokeWeight: 1 });
drawIcon(hudFrame, 'MB Plus', 'plus', 642, 536, 15, tl.cobalt, 2);
text(hudFrame, 'MB AddT', 'Quick add to Today...', 666, 535, 220, 18, { fontSize: 12.5, fill: tl.ink3 });

// =========================================================================
// PAGE 3: 03 iOS (Soft Alabaster Light Flagship + Dark HIG Parity + NLP Sheet + AlarmKit/Widgets)
// =========================================================================
addPage('03 iOS', '#FAF9F6');

function buildIOSLedger(name, ox, oy, mode) {
  const t = THEME[mode];
  const ph = frame(name, ox, oy, 393, 852, {
    fill: t.canvas,
    cornerRadius: 48,
    stroke: t.border,
    strokeWeight: 2,
  });

  text(ph, 'SB Time', '9:41', 28, 18, 60, 18, { fontSize: 14, fontStyle: 'Bold', fill: t.ink });
  rect(ph, 'Dynamic Island', 112, 12, 169, 32, { fill: '#000000', cornerRadius: 16 });
  drawIcon(ph, 'DI Clock', 'clock', 124, 20, 15, '#FFCC00', 2);
  text(ph, 'DI Timer', '21:40', 220, 19, 48, 18, { fontFamily: 'Menlo', fontSize: 12, fontStyle: 'Bold', textAlign: 'right', fill: '#FFCC00' });
  text(ph, 'SB Sig', '5G  98%', 296, 18, 68, 18, { fontFamily: 'Menlo', fontSize: 11.5, fontStyle: 'Bold', textAlign: 'right', fill: t.ink });

  text(ph, 'iOS Title', 'Today', 20, 64, 140, 34, { fontSize: 28, fontStyle: 'Bold', fill: t.ink });
  text(ph, 'iOS Date', 'Tue, Dec 8 · iCloud Synced', 20, 100, 240, 18, { fontFamily: 'Menlo', fontSize: 11, fill: t.ink2 });
  pill(ph, 'Public Good', 286, 68, 87, 24, t.emeraldSoft, t.emerald, 10, null, true);

  rect(ph, 'iOS Cal', 16, 130, 361, 56, { fill: t.surface, cornerRadius: 14, stroke: t.border, strokeWeight: 1 });
  rect(ph, 'iOS Cal Bar', 26, 142, 4, 32, { fill: t.cobalt, cornerRadius: 2 });
  text(ph, 'iOS Cal T', '14:00 – 15:30  Deep Focus Block', 40, 140, 270, 18, { fontSize: 13, fontStyle: 'Bold', fill: t.ink });
  text(ph, 'iOS Cal S', 'Apple Calendar · 2 more events today', 40, 160, 270, 16, { fontFamily: 'Menlo', fontSize: 10.5, fill: t.ink2 });

  const rows = [
    ['Flood-sensor grant draft', '#CivicGrant · 3/5 subtasks', t.crimson, 'Alarm 17:00', t.crimsonSoft, t.crimson],
    ['SwiftData migration tests', '#CivicTask-v1 · Focus active', t.amber, '21:40', t.amberSoft, t.amber],
    ['Volunteer shift leads', '#CommunityClinic · Shared', t.ink3, 'Public Good', t.emeraldSoft, t.emerald],
    ['Monthly transparency log', '#OpenSource · Markdown', t.ink3, 'Start Today', t.subtle, t.ink2],
  ];
  rows.forEach(([ttl, sub, prio, bTxt, bBg, bFg], i) => {
    const y = 202 + i * 80;
    rect(ph, 'iRow ' + i, 16, y, 361, 70, { fill: t.surface, cornerRadius: 14, stroke: t.border, strokeWeight: 1 });
    checkbox(ph, 'iCB ' + i, 32, y + 24, 22, false, t, prio);
    text(ph, 'iT ' + i, ttl, 66, y + 14, 208, 20, { fontSize: 13.5, fontStyle: 'Medium', fill: t.ink });
    text(ph, 'iS ' + i, sub, 66, y + 38, 208, 16, { fontFamily: 'Menlo', fontSize: 10.5, fill: t.ink2 });
    pill(ph, bTxt, 282, y + 23, 84, 24, bBg, bFg, 9.5, bFg === t.ink2 ? t.border : bFg, true);
  });

  drawIcon(ph, 'iEve Ic', 'moon', 20, 536, 16, t.ink2, 1.8);
  text(ph, 'iEve H', 'THIS EVENING', 44, 536, 160, 16, { fontFamily: 'Menlo', fontSize: 10.5, fontStyle: 'Bold', fill: t.ink2 });

  rect(ph, 'iEve 1', 16, 562, 361, 64, { fill: t.surface, cornerRadius: 14, stroke: t.border, strokeWeight: 1 });
  checkbox(ph, 'iECB1', 32, 583, 22, false, t, t.ink3);
  text(ph, 'iET1', 'Rotate community TLS certificates', 66, 574, 290, 20, { fontSize: 14, fontStyle: 'Medium', fill: t.ink });
  text(ph, 'iES1', '#OpenInfra · Repeats 30d after done', 66, 597, 290, 16, { fontFamily: 'Menlo', fontSize: 10.5, fill: t.ink2 });

  ellipse(ph, 'FAB', 320, 686, 54, 54, { fill: t.cobalt });
  drawIcon(ph, 'FAB Plus', 'plus', 336, 702, 22, '#FFFFFF', 2.4);

  rect(ph, 'Tab Glass', 20, 760, 353, 62, { fill: t.glass, cornerRadius: 31, stroke: t.glassStroke, strokeWeight: 1.2 });
  const tabs = [
    ['star', 'Today', true],
    ['calendar', 'Upcoming', false],
    ['folder', 'Projects', false],
    ['search', 'Search', false],
  ];
  tabs.forEach(([ic, lbl, act], i) => {
    const x = 32 + i * 84;
    if (act) {
      rect(ph, 'Tab Act', x, 766, 78, 50, { fill: t.cobaltSoft, cornerRadius: 25 });
    }
    drawIcon(ph, 'Tab IC ' + i, ic, x + 30, 773, 18, act ? t.cobalt : t.ink2, 1.8);
    text(ph, 'Tab T ' + i, lbl, x + 4, 795, 70, 14, {
      fontSize: 10, fontStyle: act ? 'Bold' : 'Medium', textAlign: 'center', fill: act ? t.cobalt : t.ink2,
    });
  });

  rect(ph, 'Home Ind', 130, 836, 134, 5, { fill: t.ink3, cornerRadius: 3 });
}

buildIOSLedger('iOS — Today View (Soft Alabaster Light)', 0, 0, 'light');
buildIOSLedger('iOS — Today View (Warm Dark Parity)', 440, 0, 'dark');

// iOS Quick Add & NLP Composer Sheet (Light)
const qa = frame('iOS — Quick Add & NLP Composer (Light)', 880, 0, 393, 852, {
  fill: tl.canvas,
  cornerRadius: 48,
  stroke: tl.border,
  strokeWeight: 2,
});
text(qa, 'QA BG', 'Today (behind sheet)', 20, 68, 260, 24, { fontSize: 18, fontStyle: 'Bold', fill: tl.ink3 });
rect(qa, 'QA Sheet', 0, 240, 393, 612, { fill: tl.surface, cornerRadius: 32, stroke: tl.glassStroke, strokeWeight: 1.2 });
rect(qa, 'QA Grab', 176, 252, 42, 5, { fill: tl.ink3, cornerRadius: 3 });
text(qa, 'QA H', 'New Task', 24, 272, 140, 24, { fontSize: 17, fontStyle: 'Bold', fill: tl.ink });
pill(qa, 'Save', 310, 268, 60, 28, tl.cobalt, '#FFFFFF', 11.5, null, true);

rect(qa, 'QA Field', 20, 312, 353, 94, { fill: tl.canvas, cornerRadius: 16, stroke: tl.cobalt, strokeWeight: 1.4 });
text(qa, 'QA Txt', 'Submit grant draft tomorrow 5pm #CivicGrant @funding !1', 34, 326, 324, 54, {
  fontSize: 16, fontStyle: 'Medium', fill: tl.ink,
});

text(qa, 'QA P Lbl', 'LIVE PARSED TOKENS (TAP TO REVERT)', 24, 422, 280, 16, { fontFamily: 'Menlo', fontSize: 10, fontStyle: 'Bold', fill: tl.ink3 });
pill(qa, 'Tomorrow · 17:00', 20, 446, 128, 28, tl.cobaltSoft, tl.cobalt, 10.5, tl.cobalt, true);
pill(qa, '#CivicGrant', 156, 446, 100, 28, tl.subtle, tl.ink2, 10.5, tl.border, true);
pill(qa, '@funding', 264, 446, 86, 28, tl.subtle, tl.ink2, 10.5, tl.border, true);
pill(qa, 'AlarmKit Urgent', 20, 484, 136, 28, tl.crimsonSoft, tl.crimson, 10.5, tl.crimson, true);
pill(qa, 'No Repeat', 164, 484, 92, 28, tl.subtle, tl.ink2, 10.5, tl.border, true);

text(qa, 'QA Q Lbl', 'QUICK SCHEDULE', 24, 530, 220, 16, { fontFamily: 'Menlo', fontSize: 10, fontStyle: 'Bold', fill: tl.ink3 });
['Today', 'Tonight', 'Tomorrow', '+1 Week'].forEach((lbl, i) => {
  pill(qa, lbl, 20 + i * 90, 554, 82, 32, i === 2 ? tl.cobaltSoft : tl.canvas, i === 2 ? tl.cobalt : tl.ink, 11, tl.border, true);
});

rect(qa, 'QA Kbd', 0, 616, 393, 236, { fill: tl.subtle, stroke: tl.border, strokeWeight: 1 });
text(qa, 'QA Kbd T', 'iOS System Keyboard · Dictation & Accessory Bar', 20, 718, 353, 24, {
  fontSize: 12.5, textAlign: 'center', fill: tl.ink3,
});

// iOS AlarmKit, Live Activities & Widgets (Light + Dark OLED preview)
const iosExtra = frame('iOS — AlarmKit, Live Activities & Widgets', 1320, 0, 860, 852, {
  fill: tl.canvas,
  cornerRadius: 24,
  stroke: tl.border,
  strokeWeight: 1.5,
});

rect(iosExtra, 'LS Phone', 32, 32, 376, 788, { fill: '#12151C', cornerRadius: 44, stroke: '#323746', strokeWeight: 2 });
text(iosExtra, 'LS Date', 'Tuesday, December 8', 60, 72, 320, 22, { fontSize: 15, fontStyle: 'Medium', textAlign: 'center', fill: '#D4D2CC' });
text(iosExtra, 'LS Time', '17:00', 60, 96, 320, 76, { fontFamily: 'Menlo', fontSize: 60, fontStyle: 'Bold', textAlign: 'center', fill: '#FFFFFF' });

rect(iosExtra, 'LS W1', 58, 192, 68, 68, { fill: '#1A202E', cornerRadius: 34, stroke: '#4D94FF', strokeWeight: 2 });
text(iosExtra, 'LS W1T', '4', 58, 210, 68, 26, { fontFamily: 'Menlo', fontSize: 20, fontStyle: 'Bold', textAlign: 'center', fill: '#FFFFFF' });
text(iosExtra, 'LS W1S', 'LEFT', 58, 234, 68, 14, { fontFamily: 'Menlo', fontSize: 9, fontStyle: 'Bold', textAlign: 'center', fill: '#4D94FF' });

rect(iosExtra, 'LS W2', 140, 192, 242, 68, { fill: '#1A202E', cornerRadius: 18, stroke: '#2F384B', strokeWeight: 1 });
text(iosExtra, 'LS W2H', 'NEXT UP · CIVICGRANT', 156, 204, 210, 14, { fontFamily: 'Menlo', fontSize: 10, fontStyle: 'Bold', fill: '#34C759' });
text(iosExtra, 'LS W2T', 'Submit flood-sensor grant', 156, 224, 210, 20, { fontSize: 13.5, fontStyle: 'Bold', fill: '#FFFFFF' });

rect(iosExtra, 'AK Card', 50, 294, 340, 210, { fill: '#2B1414', cornerRadius: 24, stroke: '#FF5A4E', strokeWeight: 2 });
drawIcon(iosExtra, 'AK Bell', 'bell', 70, 314, 22, '#FF5A4E', 2.2);
text(iosExtra, 'AK Tag', 'ALARMKIT · BREAKS SILENT & FOCUS', 100, 316, 260, 18, { fontFamily: 'Menlo', fontSize: 10, fontStyle: 'Bold', fill: '#FF5A4E' });
text(iosExtra, 'AK Title', 'Submit flood-sensor grant application', 70, 348, 300, 48, { fontSize: 18, fontStyle: 'Bold', fill: '#FFFFFF' });
text(iosExtra, 'AK Sub', 'Hard Deadline · #CivicGrant · Portal closes 17:00', 70, 400, 300, 18, { fontFamily: 'Menlo', fontSize: 11, fill: '#F8B4B4' });
pill(iosExtra, 'Complete Task', 70, 438, 152, 42, '#34C759', '#111214', 12.5, null, true);
pill(iosExtra, 'Snooze 10m', 234, 438, 136, 42, '#3D1E1E', '#FFFFFF', 12.5, '#FF5A4E', true);

rect(iosExtra, 'LA Card', 50, 526, 340, 126, { fill: '#181A22', cornerRadius: 24, stroke: '#FFCC00', strokeWeight: 1.5 });
drawIcon(iosExtra, 'LA Clk', 'clock', 70, 546, 20, '#FFCC00', 2);
text(iosExtra, 'LA H', 'FOCUS LIVE ACTIVITY', 98, 548, 180, 16, { fontFamily: 'Menlo', fontSize: 10, fontStyle: 'Bold', fill: '#FFCC00' });
text(iosExtra, 'LA Timer', '21:40', 284, 540, 86, 30, { fontFamily: 'Menlo', fontSize: 22, fontStyle: 'Bold', textAlign: 'right', fill: '#FFCC00' });
text(iosExtra, 'LA Task', 'SwiftData CloudKit migration tests', 70, 578, 290, 20, { fontSize: 14, fontStyle: 'Medium', fill: '#FFFFFF' });
rect(iosExtra, 'LA Bar BG', 70, 610, 298, 8, { fill: '#2B303D', cornerRadius: 4 });
rect(iosExtra, 'LA Bar FG', 70, 610, 164, 8, { fill: '#FFCC00', cornerRadius: 4 });

text(iosExtra, 'W H1', 'INTERACTIVE HOME SCREEN WIDGETS (SOFT ALABASTER)', 440, 40, 390, 18, { fontFamily: 'Menlo', fontSize: 10.5, fontStyle: 'Bold', fill: tl.ink2 });

rect(iosExtra, 'Med W', 440, 72, 384, 184, { fill: tl.surface, cornerRadius: 24, stroke: tl.border, strokeWeight: 1.2 });
text(iosExtra, 'Med WH', 'Today · CivicTask', 460, 90, 180, 20, { fontSize: 14, fontStyle: 'Bold', fill: tl.ink });
pill(iosExtra, '+ Add', 746, 86, 60, 24, tl.cobalt, '#FFFFFF', 10.5, null, true);
[
  ['Submit flood-sensor grant draft', '17:00', tl.crimson],
  ['Draft SwiftData migration tests', '21:40', tl.amber],
  ['Confirm volunteer shift leads', 'Shared', tl.emerald],
].forEach(([ttl, rt, col], i) => {
  const y = 126 + i * 40;
  checkbox(iosExtra, 'MW CB ' + i, 460, y + 6, 18, false, tl, col);
  text(iosExtra, 'MW T ' + i, ttl, 488, y + 5, 244, 18, { fontSize: 13, fontStyle: 'Medium', fill: tl.ink });
  text(iosExtra, 'MW R ' + i, rt, 738, y + 6, 66, 16, { fontFamily: 'Menlo', fontSize: 10.5, fontStyle: 'Bold', textAlign: 'right', fill: col });
});

rect(iosExtra, 'Sm W1', 440, 280, 182, 182, { fill: tl.surface, cornerRadius: 24, stroke: tl.border, strokeWeight: 1.2 });
drawIcon(iosExtra, 'Sm1 Star', 'star', 460, 298, 22, tl.cobalt, 2);
text(iosExtra, 'Sm1 N', '4', 460, 330, 80, 48, { fontFamily: 'Menlo', fontSize: 42, fontStyle: 'Bold', fill: tl.ink });
text(iosExtra, 'Sm1 L', 'Tasks left today', 460, 386, 140, 18, { fontSize: 12.5, fill: tl.ink2 });
pill(iosExtra, '1 Urgent Alarm', 460, 418, 124, 24, tl.crimsonSoft, tl.crimson, 10, tl.crimson, true);

rect(iosExtra, 'Sm W2', 642, 280, 182, 182, { fill: tl.emeraldSoft, cornerRadius: 24, stroke: tl.emerald, strokeWeight: 1.2 });
drawIcon(iosExtra, 'Sm2 Users', 'users', 662, 298, 22, tl.emerald, 2);
text(iosExtra, 'Sm2 H', 'CivicGrant', 662, 334, 140, 22, { fontSize: 16, fontStyle: 'Bold', fill: tl.ink });
text(iosExtra, 'Sm2 S', '3 of 5 completed', 662, 360, 140, 18, { fontFamily: 'Menlo', fontSize: 11.5, fill: tl.emerald });
rect(iosExtra, 'Sm2 PBG', 662, 392, 142, 8, { fill: '#C8E6D5', cornerRadius: 4 });
rect(iosExtra, 'Sm2 PFG', 662, 392, 86, 8, { fill: tl.emerald, cornerRadius: 4 });
text(iosExtra, 'Sm2 F', 'CKShare · Live', 662, 414, 140, 16, { fontFamily: 'Menlo', fontSize: 10.5, fill: tl.ink2 });

text(iosExtra, 'CC H', 'CONTROL CENTER & SPOTLIGHT (APPINTENTS)', 440, 494, 390, 18, { fontFamily: 'Menlo', fontSize: 10.5, fontStyle: 'Bold', fill: tl.cobalt });
rect(iosExtra, 'CC Card', 440, 524, 384, 296, { fill: tl.surface, cornerRadius: 24, stroke: tl.border, strokeWeight: 1 });

rect(iosExtra, 'CC Btn1', 464, 548, 160, 96, { fill: tl.cobaltSoft, cornerRadius: 20, stroke: tl.cobalt, strokeWeight: 1.2 });
drawIcon(iosExtra, 'CC I1', 'plus', 480, 566, 22, tl.cobalt, 2.2);
text(iosExtra, 'CC T1', 'Quick Capture', 480, 600, 130, 18, { fontSize: 13.5, fontStyle: 'Bold', fill: tl.ink });
text(iosExtra, 'CC S1', 'Control Center', 480, 620, 130, 14, { fontFamily: 'Menlo', fontSize: 10, fill: tl.cobalt });

rect(iosExtra, 'CC Btn2', 640, 548, 160, 96, { fill: tl.amberSoft, cornerRadius: 20, stroke: tl.amber, strokeWeight: 1.2 });
drawIcon(iosExtra, 'CC I2', 'play', 656, 566, 22, tl.amber, 2.2);
text(iosExtra, 'CC T2', 'Start Focus', 656, 600, 130, 18, { fontSize: 13.5, fontStyle: 'Bold', fill: tl.ink });
text(iosExtra, 'CC S2', 'Action Button', 656, 620, 130, 14, { fontFamily: 'Menlo', fontSize: 10, fill: tl.amber });

rect(iosExtra, 'Siri Box', 464, 664, 336, 136, { fill: tl.canvas, cornerRadius: 18, stroke: tl.border, strokeWeight: 1 });
drawIcon(iosExtra, 'Siri Sp', 'sparkles', 482, 682, 20, tl.cobalt, 2);
text(iosExtra, 'Siri H', 'Apple Intelligence & Spotlight', 510, 683, 276, 20, { fontSize: 13, fontStyle: 'Bold', fill: tl.ink });
text(iosExtra, 'Siri Q', '"Show my CivicGrant tasks with hard deadlines this week"', 482, 714, 300, 42, { fontSize: 13, fontStyle: 'Medium', fill: tl.cobalt });
text(iosExtra, 'Siri A', 'CoreSpotlight IndexedEntity · Zero cloud AI leak', 482, 768, 300, 16, { fontFamily: 'Menlo', fontSize: 10.5, fill: tl.emerald });

// =========================================================================
// PAGE 4: 04 watchOS (OLED Black #000000 Companion to Light/Dark Ledger)
// =========================================================================
addPage('04 watchOS', '#060709');
const tw = THEME.watch;

const w1 = frame('watchOS — 01 Today (Standalone)', 0, 0, 205, 251, {
  fill: '#000000', cornerRadius: 46, stroke: '#2E3340', strokeWeight: 2,
});
text(w1, 'W1 H', 'Today', 18, 14, 90, 18, { fontSize: 13.5, fontStyle: 'Bold', fill: tw.cobalt });
drawIcon(w1, 'W1 Cloud', 'cloud', 112, 16, 13, tw.emerald, 2);
text(w1, 'W1 T', '9:41', 132, 14, 54, 18, { fontFamily: 'Menlo', fontSize: 12, fontStyle: 'Bold', textAlign: 'right', fill: tw.ink2 });

[
  ['Flood-sensor grant', '17:00 Urgent', tw.crimson],
  ['CloudKit tests', '21:40 Focus', tw.amber],
  ['Volunteer leads', 'Clinic', tw.emerald],
].forEach(([ttl, sub, col], i) => {
  const y = 44 + i * 54;
  rect(w1, 'WT ' + i, 12, y, 181, 48, { fill: tw.surface, cornerRadius: 16, stroke: tw.border, strokeWeight: 1 });
  checkbox(w1, 'WCB ' + i, 22, y + 14, 20, false, tw, col);
  text(w1, 'WTT ' + i, ttl, 48, y + 7, 136, 18, { fontSize: 12.5, fontStyle: 'Bold', fill: tw.ink });
  text(w1, 'WTS ' + i, sub, 48, y + 26, 136, 14, { fontFamily: 'Menlo', fontSize: 10, fill: col });
});

rect(w1, 'W1 Add', 12, 208, 181, 32, { fill: tw.cobalt, cornerRadius: 16 });
drawIcon(w1, 'W1 Mic', 'mic', 54, 217, 14, '#FFFFFF', 2);
text(w1, 'W1 AddT', 'Voice Add', 74, 216, 90, 16, { fontSize: 12, fontStyle: 'Bold', fill: '#FFFFFF' });

const w2 = frame('watchOS — 02 Voice Capture & Reschedule', 245, 0, 205, 251, {
  fill: '#000000', cornerRadius: 46, stroke: '#2E3340', strokeWeight: 2,
});
text(w2, 'W2 H', 'Capture', 18, 14, 90, 18, { fontSize: 13.5, fontStyle: 'Bold', fill: tw.cobalt });
text(w2, 'W2 T', '9:41', 132, 14, 54, 18, { fontFamily: 'Menlo', fontSize: 12, fontStyle: 'Bold', textAlign: 'right', fill: tw.ink2 });

rect(w2, 'W2 Box', 12, 44, 181, 76, { fill: tw.cobaltSoft, cornerRadius: 16, stroke: tw.cobalt, strokeWeight: 1.2 });
drawIcon(w2, 'W2 Mic', 'mic', 24, 54, 16, tw.cobalt, 2);
text(w2, 'W2 Dict', '"Pick up clinic masks & water bottles"', 46, 52, 138, 56, { fontSize: 12, fontStyle: 'Medium', fill: tw.ink });

text(w2, 'W2 Lbl', 'QUICK SCHEDULE', 16, 130, 170, 14, { fontFamily: 'Menlo', fontSize: 9.5, fontStyle: 'Bold', fill: tw.ink3 });
pill(w2, 'Today', 12, 148, 86, 30, tw.cobalt, '#FFFFFF', 10.5, null, true);
pill(w2, 'Tonight', 106, 148, 86, 30, tw.amberSoft, tw.amber, 10.5, null, true);
pill(w2, 'Tomorrow', 12, 186, 86, 30, tw.surface, tw.ink, 10.5, tw.border, true);
pill(w2, '+1 Hour', 106, 186, 86, 30, tw.surface, tw.ink, 10.5, tw.border, true);

const w3 = frame('watchOS — 03 Focus Timer', 490, 0, 205, 251, {
  fill: '#000000', cornerRadius: 46, stroke: '#2E3340', strokeWeight: 2,
});
text(w3, 'W3 H', 'Focus', 18, 14, 90, 18, { fontSize: 13.5, fontStyle: 'Bold', fill: tw.amber });
text(w3, 'W3 T', '9:41', 132, 14, 54, 18, { fontFamily: 'Menlo', fontSize: 12, fontStyle: 'Bold', textAlign: 'right', fill: tw.ink2 });

ellipse(w3, 'W3 Ring', 48, 44, 108, 108, { fill: '#1B170B', stroke: tw.amber, strokeWeight: 6 });
text(w3, 'W3 Num', '21:40', 48, 78, 108, 32, { fontFamily: 'Menlo', fontSize: 24, fontStyle: 'Bold', textAlign: 'center', fill: tw.ink });
text(w3, 'W3 Sub', 'REMAINING', 48, 112, 108, 14, { fontFamily: 'Menlo', fontSize: 9.5, fontStyle: 'Bold', textAlign: 'center', fill: tw.amber });
text(w3, 'W3 Task', 'CloudKit migration tests', 14, 162, 177, 18, { fontSize: 11.5, fontStyle: 'Medium', textAlign: 'center', fill: tw.ink2 });

pill(w3, 'Pause', 14, 192, 84, 36, tw.amberSoft, tw.amber, 11, tw.amber, true);
pill(w3, 'Done', 106, 192, 84, 36, tw.emerald, '#111214', 11, null, true);

const w4 = frame('watchOS — Smart Stack & Complications', 735, 0, 580, 356, {
  fill: '#0D0E12', cornerRadius: 24, stroke: '#2B303D', strokeWeight: 1.5,
});
text(w4, 'WC Title', 'Apple Watch Smart Stack & Complications (OLED)', 28, 22, 480, 24, { fontSize: 16, fontStyle: 'Bold', fill: tw.ink });

rect(w4, 'WCC Card', 28, 64, 160, 120, { fill: tw.surface, cornerRadius: 18, stroke: tw.border, strokeWeight: 1 });
ellipse(w4, 'WCC Ring', 79, 78, 58, 58, { fill: '#000000', stroke: tw.cobalt, strokeWeight: 3.5 });
text(w4, 'WCC N', '4', 79, 93, 58, 26, { fontFamily: 'Menlo', fontSize: 20, fontStyle: 'Bold', textAlign: 'center', fill: tw.ink });
text(w4, 'WCC L', 'Graphic Circular', 28, 152, 160, 18, { fontFamily: 'Menlo', fontSize: 10.5, textAlign: 'center', fill: tw.ink2 });

rect(w4, 'WCK Card', 208, 64, 160, 120, { fill: tw.surface, cornerRadius: 18, stroke: tw.border, strokeWeight: 1 });
drawIcon(w4, 'WCK Ic', 'star', 274, 82, 28, tw.cobalt, 2.2);
text(w4, 'WCK T', '4 LEFT · 17:00', 216, 118, 144, 18, { fontFamily: 'Menlo', fontSize: 10.5, fontStyle: 'Bold', textAlign: 'center', fill: tw.cobalt });
text(w4, 'WCK L', 'Graphic Corner', 208, 152, 160, 18, { fontFamily: 'Menlo', fontSize: 10.5, textAlign: 'center', fill: tw.ink2 });

rect(w4, 'WCI Card', 388, 64, 164, 120, { fill: tw.surface, cornerRadius: 18, stroke: tw.border, strokeWeight: 1 });
rect(w4, 'WCI Pill', 400, 96, 140, 32, { fill: '#000000', cornerRadius: 16, stroke: tw.glassStroke, strokeWeight: 1 });
text(w4, 'WCI T', '4 Today · 17:00 Due', 404, 103, 132, 18, { fontFamily: 'Menlo', fontSize: 10, fontStyle: 'Bold', textAlign: 'center', fill: tw.ink });
text(w4, 'WCI L', 'Accessory Inline', 388, 152, 164, 18, { fontFamily: 'Menlo', fontSize: 10.5, textAlign: 'center', fill: tw.ink2 });

rect(w4, 'WCR Card', 28, 204, 524, 124, { fill: tw.surface, cornerRadius: 18, stroke: tw.border, strokeWeight: 1 });
rect(w4, 'WCR Face', 48, 222, 286, 88, { fill: '#000000', cornerRadius: 20, stroke: tw.cobalt, strokeWeight: 1.4 });
checkbox(w4, 'WCR CB', 64, 240, 22, false, tw, tw.crimson);
text(w4, 'WCR1', 'Submit flood-sensor grant', 96, 234, 224, 20, { fontSize: 13, fontStyle: 'Bold', fill: tw.ink });
text(w4, 'WCR2', '17:00 Urgent · Tap circle to finish', 96, 258, 224, 18, { fontFamily: 'Menlo', fontSize: 10.5, fill: tw.crimson });
pill(w4, 'Standalone iCloud', 96, 280, 124, 20, tw.emeraldSoft, tw.emerald, 9.5, null, true);

text(w4, 'WCR L', 'Interactive Smart Stack', 354, 242, 184, 22, { fontSize: 13.5, fontStyle: 'Bold', fill: tw.ink });
text(w4, 'WCR S', '1-tap task completion directly from watchOS Smart Stack without launching the full app.', 354, 268, 184, 48, {
  fontSize: 11, fill: tw.ink2,
});

const outJson = path.resolve('projects/life/civictask/design/commands.json');
fs.writeFileSync(outJson, JSON.stringify(cmds, null, 2));
console.log('Generated', cmds.length, 'FigCraft commands ->', outJson);
