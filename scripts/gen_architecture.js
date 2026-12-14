// 그림 생성: 같은 상자·선 목록으로 drawio의 "시스템 아키텍처", "스테이트플로우" 페이지와
// docs/images/system-architecture.svg, stateflow.svg를 함께 만든다. 설명은 docs/system-architecture.md.
// 스테이트플로우는 otmc_top의 Ctrl/Chart를 손으로 옮긴 것이라 차트를 바꾸면 여기도 고친다.
// 실행: node scripts/gen_architecture.js  (drawio의 두 페이지를 덮어쓴다)
const fs = require('fs');
const path = require('path');
const assert = require('assert');
const root = path.join(__dirname, '..');

const C = { mcu: ['#EEF4FF', '#1D4ED8'], hw: ['#FFFFFF', '#374151'], enc: ['#E0F2FE', '#0369A1'], pwr: ['#FFF7ED', '#C2410C'], ext: ['#F3F4F6', '#6B7280'] };

// 상자: [id, x, y, w, h, 색, 줄...]
const arch = { id: 'arch', name: '시스템 아키텍처', svg: 'system-architecture', W: 1520, H: 900 };
arch.boxes = [
  ['cam', 30, 100, 150, 80, 'ext', '카메라'],
  ['pi', 240, 90, 200, 100, 'ext', 'Raspberry Pi 4', '표지판 인식 (팀원)', 'CAN HAT (MCP2518FD)'],
  ['xcv', 510, 100, 150, 80, 'hw', 'SN65HVD230', 'CAN 트랜시버', '3V3'],
  ['phone', 30, 230, 150, 70, 'ext', '휴대폰', 'BT 터미널 앱'],
  ['hc05', 240, 230, 200, 70, 'hw', 'HC-05', '블루투스 SPP, 5V'],
  ['oled', 240, 340, 200, 60, 'hw', 'OLED SSD1306', '상한·직전 상한·CAN·BT'],
  ['pc', 240, 430, 200, 60, 'ext', 'PC (시험 때만)', 'ST-LINK 가상 COM'],
  ['mcu', 750, 80, 280, 500, 'mcu', 'STM32 Nucleo-F446RE', 'Simulink otmc_top', '10 ms 베어메탈', '', 'BtParser: 조종 명령', 'CanParser: 속도 상한', 'RpmMeas: 바퀴 RPM', '', 'Ctrl', '· 모드 상태 차트', '· TargetCalc (상한, 가감속)', '· PID', '· StallDetect', '', 'OLED 문자, PC 로그', 'Watchdog (IWDG 100 ms)'],
  ['tb1', 1140, 100, 170, 110, 'hw', 'TB6612FNG #1', '왼쪽', 'VCC 3V3, VM 6V'],
  ['tb2', 1140, 290, 170, 110, 'hw', 'TB6612FNG #2', '오른쪽', 'VCC 3V3, VM 6V'],
  ['fl', 1370, 100, 110, 50, 'enc', 'FL FIT0450', '+ 엔코더'],
  ['rl', 1370, 160, 110, 50, 'hw', 'RL 일반 DC'],
  ['fr', 1370, 290, 110, 50, 'hw', 'FR 일반 DC'],
  ['rr', 1370, 350, 110, 50, 'enc', 'RR FIT0450', '+ 엔코더'],
  ['ls', 1140, 480, 170, 80, 'hw', 'BSS138', '레벨시프터 4채널', '5V → 3.3V'],

  ['pb', 30, 660, 150, 50, 'pwr', '보조배터리 5V'],
  ['pi2', 240, 660, 200, 50, 'ext', 'Raspberry Pi'],
  ['b9', 30, 780, 150, 50, 'pwr', '9V 배터리'],
  ['nu2', 240, 780, 200, 50, 'mcu', 'Nucleo VIN', 'JP5 = E5V'],
  ['n5', 510, 745, 180, 50, 'pwr', 'Nucleo 5V → HC-05'],
  ['n3', 510, 810, 240, 60, 'pwr', 'Nucleo 3V3 →', 'SN65HVD230, OLED,', 'TB6612 VCC, BSS138 LV'],
  ['li', 750, 660, 150, 50, 'pwr', '리튬 2S 7.4V', '스위치 내장 홀더'],
  ['fuse', 950, 660, 150, 50, 'pwr', 'XT30 충전 포트', '→ 퓨즈 5A'],
  ['b6', 1150, 660, 160, 50, 'pwr', 'XL4015 벅 6V'],
  ['vm', 1370, 645, 120, 80, 'hw', 'TB6612 VM', '1000 µF +', '0.1 µF'],
  ['b5', 1150, 770, 160, 50, 'pwr', 'MP1584 벅 5V'],
  ['v5', 1370, 765, 130, 60, 'hw', '엔코더 VCC', 'BSS138 HV'],
];

// 선: [from, to, 꺾는 점(양 끝 포함), 글자, 글자 위치, 양방향]
arch.edges = [
  ['cam', 'pi', [[180, 140], [240, 140]], '영상', [210, 132]],
  ['pi', 'xcv', [[440, 140], [510, 140]], 'CANH/L', [475, 132], 1],
  ['xcv', 'mcu', [[660, 140], [750, 140]], 'CAN1 PB8/9', [705, 132], 1],
  ['phone', 'hc05', [[180, 265], [240, 265]], 'SPP', [210, 257], 1],
  ['hc05', 'mcu', [[440, 265], [750, 265]], 'USART6 PC7/PC6, 9600', [595, 257], 1],
  ['mcu', 'oled', [[750, 370], [440, 370]], 'I2C1 PB6/PB7', [595, 362]],
  ['mcu', 'pc', [[750, 460], [440, 460]], 'USART2 115200, 19B 100Hz', [595, 452]],
  ['mcu', 'tb1', [[1030, 150], [1140, 150]], 'PWM, 방향', [1085, 142]],
  ['mcu', 'tb2', [[1030, 340], [1140, 340]], 'PWM, 방향', [1085, 332]],
  ['tb1', 'fl', [[1310, 125], [1370, 125]], '', null],
  ['tb1', 'rl', [[1310, 185], [1370, 185]], '', null],
  ['tb2', 'fr', [[1310, 315], [1370, 315]], '', null],
  ['tb2', 'rr', [[1310, 375], [1370, 375]], '', null],
  ['fl', 'ls', [[1480, 125], [1500, 125], [1500, 540], [1310, 540]], 'FL A/B (5V)', [1405, 557]],
  ['rr', 'ls', [[1425, 400], [1425, 500], [1310, 500]], 'RR A/B (5V)', [1370, 492]],
  ['ls', 'mcu', [[1140, 520], [1030, 520]], '3.3V', [1085, 512]],
  ['pb', 'pi2', [[180, 685], [240, 685]], '', null],
  ['b9', 'nu2', [[180, 805], [240, 805]], '', null],
  ['nu2', 'n5', [[440, 795], [475, 795], [475, 770], [510, 770]], '', null],
  ['nu2', 'n3', [[440, 815], [475, 815], [475, 840], [510, 840]], '', null],
  ['li', 'fuse', [[900, 685], [950, 685]], '', null],
  ['fuse', 'b6', [[1100, 685], [1150, 685]], '', null],
  ['b6', 'vm', [[1310, 685], [1370, 685]], '6V', [1340, 677]],
  ['fuse', 'b5', [[1120, 685], [1120, 795], [1150, 795]], '', null],
  ['b5', 'v5', [[1310, 795], [1370, 795]], '5V', [1340, 787]],
];

arch.titles = [
  [30, 40, 20, '시스템 아키텍처 (최종, 2026-12-14)'],
  [30, 64, 12, '파란 상자 = Nucleo(내 담당), 하늘색 = 엔코더 있는 바퀴, 회색 = 외부 장치. 핀은 docs/pin-assignment.md, PWM: FL PA8, RR PA9, RL PA10, FR PA11 / 방향: PB5, PB10, PA12, PA4 / STBY PB0 / 엔코더: FL PA6·PA7, RR PA0·PA1'],
  [30, 630, 15, '전원 (모든 GND는 한 점에서 공통, 모터 단자마다 0.1 µF)'],
];

// 스테이트플로우 (otmc_top/Ctrl/Chart). 선의 ①②는 같은 상태에서 먼저 검사하는 순서
const chart = { id: 'sf', name: '스테이트플로우', svg: 'stateflow', W: 1420, H: 860 };
chart.titles = [
  [30, 34, 20, '스테이트플로우: otmc_top의 Ctrl/Chart (2026-12-14)'],
  [30, 800, 12, 'stall = 듀티 30 % 이상인데 5 RPM 미만이 0.5 s (임시값) · bt_fault = 명령 0.3 s 무수신 · bt_cmd_zero = 속도 지령 1 이하 · ①② = 검사 순서'],
  [30, 824, 12, '속도 상한, S(정지) 잠금, 가감속 제한, PID는 차트 밖(BtParser, TargetCalc)에 있다. 차트는 구동 허용(pwm_enable)과 정지(stop_cmd)만 정한다'],
];
chart.boxes = [
  ['on', 50, 190, 40, 40, 'ext', 'ON'],
  ['init', 130, 160, 210, 100, 'mcu', 'Init', 'pwm_enable = 0', 'stop_cmd = 1', 'retry_cnt = 0'],
  ['drive', 530, 160, 260, 100, 'mcu', 'Drive', 'pwm_enable = 1, stop_cmd = 0', '10 s 지나면 retry_cnt = 0'],
  ['lost', 1000, 100, 340, 560, 'ext'],
  ['hold', 1040, 160, 260, 90, 'mcu', 'Hold', '마지막 지령 유지', '(구동은 그대로)'],
  ['decel', 1040, 350, 260, 80, 'mcu', 'Decel', 'stop_cmd = 1 (감속 정지)'],
  ['rec', 1040, 540, 260, 80, 'mcu', 'Recovering', '연결이 안정되는지 확인'],
  ['safe', 530, 500, 260, 100, 'pwr', 'Safe_Stop (스톨)', 'pwm_enable = 0, stop_cmd = 1', 'retry_cnt + 1'],
  ['latch', 130, 500, 210, 100, 'pwr', 'Fault_Latched', 'pwm_enable = 0', 'stop_cmd = 1'],
];
chart.labels = [[1170, 128, 'BT_Lost (블루투스 끊김)']];
chart.edges = [
  ['on', 'init', [[90, 210], [130, 210]], '', null],
  ['init', 'drive', [[340, 210], [530, 210]], 'init_done && bt_cmd_zero', [435, 200]],
  ['drive', 'lost', [[790, 180], [1000, 180]], '② bt_fault && ~stall', [895, 170]],
  ['hold', 'drive', [[1040, 232], [790, 232]], '~bt_fault', [895, 250]],
  ['drive', 'safe', [[600, 260], [600, 500]], '① stall', [568, 385]],
  ['safe', 'drive', [[720, 500], [720, 260]], '① 2 s 뒤 [~bt_fault && retry_cnt <= 3]', [852, 385]],
  ['lost', 'safe', [[1000, 550], [790, 550]], '① stall', [895, 540]],
  ['safe', 'latch', [[530, 550], [340, 550]], '② retry_cnt > 3', [435, 540]],
  ['latch', 'init', [[235, 500], [235, 260]], 'R (reset_cmd 0→1) && ~stall', [328, 385]],
  ['hold', 'decel', [[1170, 250], [1170, 350]], '1 s 뒤', [1204, 304]],
  ['decel', 'rec', [[1080, 430], [1080, 540]], '↓ ~bt_fault && bt_cmd_zero', [1176, 470]],
  ['rec', 'decel', [[1280, 540], [1280, 430]], '↑ ② bt_fault || ~bt_cmd_zero', [1185, 508]],
  ['rec', 'drive', [[1300, 580], [1380, 580], [1380, 70], [660, 70], [660, 160]], '① Recovering에서 0.5 s 뒤', [900, 62]],
];

const esc = s => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');
const file = path.join(root, 'docs/OTMC_architecture_stateflow.drawio');
let drawio = fs.readFileSync(file, 'utf8');

for (const { id: pid, name, svg, W, H, titles, boxes, edges, labels = [] } of [arch, chart]) {
  // 자체 확인: 상자끼리 겹치지 않고(안에 담는 것은 허용), 선의 양 끝이 해당 상자의 변에 닿는다
  const byId = Object.fromEntries(boxes.map(b => [b[0], b]));
  const inside = (a, b) => a[1] >= b[1] && a[2] >= b[2] && a[1] + a[3] <= b[1] + b[3] && a[2] + a[4] <= b[2] + b[4];
  boxes.forEach((a, i) => boxes.slice(i + 1).forEach(b => assert(inside(a, b) || inside(b, a) ||
    a[1] + a[3] <= b[1] || b[1] + b[3] <= a[1] || a[2] + a[4] <= b[2] || b[2] + b[4] <= a[2], `겹침 ${a[0]} ${b[0]}`)));
  const onEdge = ([x, y], [, bx, by, bw, bh]) => x >= bx && x <= bx + bw && y >= by && y <= by + bh && (x === bx || x === bx + bw || y === by || y === by + bh);
  edges.forEach(([f, t, p]) => {
    if (!(f === 'fuse' && t === 'b5')) assert(onEdge(p[0], byId[f]), `시작점 ${f}→${t}`);   // 5V 벅은 퓨즈 뒤 선에서 분기
    assert(onEdge(p[p.length - 1], byId[t]), `끝점 ${f}→${t}`);
  });

  // SVG
  let s = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${W} ${H}" width="${W}" height="${H}" font-family="'Malgun Gothic','Apple SD Gothic Neo',sans-serif">`
    + `<defs><marker id="a" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse"><path d="M0 0L10 5L0 10z" fill="#374151"/></marker></defs><rect width="${W}" height="${H}" fill="#fff"/>`;
  for (const [x, y, size, text] of titles) s += `<text x="${x}" y="${y}" font-size="${size}" fill="#111827">${esc(text)}</text>`;
  for (const [, x, y, w, h, c, ...lines] of boxes) {
    s += `<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="6" fill="${C[c][0]}" stroke="${C[c][1]}" stroke-width="1.5"/>`;
    const y0 = y + h / 2 - (lines.length - 1) * 9;
    lines.forEach((t, i) => { s += `<text x="${x + w / 2}" y="${y0 + i * 18 + 4}" font-size="${i ? 12 : 13}"${i ? '' : ' font-weight="bold"'} fill="#111827" text-anchor="middle">${esc(t)}</text>`; });
  }
  for (const [x, y, text] of labels) s += `<text x="${x}" y="${y}" font-size="13" font-weight="bold" fill="#111827" text-anchor="middle">${esc(text)}</text>`;
  for (const [, , p, label, at, both] of edges) {
    s += `<polyline points="${p.map(q => q.join(',')).join(' ')}" fill="none" stroke="#374151" stroke-width="1.5" marker-end="url(#a)"${both ? ' marker-start="url(#a)"' : ''}/>`;
    if (label) s += `<text x="${at[0]}" y="${at[1]}" font-size="11" fill="#374151" text-anchor="middle">${esc(label)}</text>`;
  }
  fs.writeFileSync(path.join(root, `docs/images/${svg}.svg`), s + '</svg>\n');

  // drawio
  const style = c => `rounded=1;arcSize=8;whiteSpace=wrap;html=1;fontSize=12;fillColor=${C[c][0]};strokeColor=${C[c][1]};`;
  const cell = (id, value, st, x, y, w, h) => `        <mxCell id="${id}" value="${value}" style="${st}" vertex="1" parent="1"><mxGeometry x="${x}" y="${y}" width="${w}" height="${h}" as="geometry"/></mxCell>`;
  const out = [];
  const k = pid === 'arch' ? 'a' : 's';
  titles.forEach(([x, y, size, text], i) => out.push(cell(`${k}_t${i}`, esc(text), `text;html=1;align=left;verticalAlign=middle;fontSize=${size};`, x, y - size, W - 70, size + 8)));
  boxes.forEach(([id, x, y, w, h, c, ...lines]) => out.push(cell(`${k}_${id}`, lines.map((t, i) => esc(i ? esc(t) : `<b>${t}</b>`)).join(esc('<br>')), style(c), x, y, w, h)));
  labels.forEach(([x, y, text], i) => out.push(cell(`${k}_l${i}`, esc(text), 'text;html=1;align=center;verticalAlign=middle;fontSize=13;fontStyle=1;', x - 150, y - 16, 300, 22)));
  edges.forEach(([, , p, label, at, both], i) => {
    const pt = ([x, y], as) => `<mxPoint x="${x}" y="${y}"${as ? ` as="${as}"` : ''}/>`;
    out.push(`        <mxCell id="${k}_e${i}" value="" style="html=1;rounded=0;endArrow=block;${both ? 'startArrow=block;' : ''}" edge="1" parent="1"><mxGeometry relative="1" as="geometry">${pt(p[0], 'sourcePoint')}${pt(p[p.length - 1], 'targetPoint')}<Array as="points">${p.slice(1, -1).map(q => pt(q)).join('')}</Array></mxGeometry></mxCell>`);
    // 글자는 SVG와 같은 자리에 따로 둔다(선 가운데에 겹치지 않게)
    if (label) out.push(cell(`${k}_el${i}`, esc(esc(label)), 'text;html=1;align=center;verticalAlign=middle;fontSize=11;', at[0] - 120, at[1] - 13, 240, 18));
  });
  const page = `<diagram id="${pid}" name="${name}">
    <mxGraphModel dx="1600" dy="900" grid="1" gridSize="10" page="1" pageWidth="${W}" pageHeight="${H}">
      <root>
        <mxCell id="0"/>
        <mxCell id="1" parent="0"/>
${out.join('\n')}
      </root>
    </mxGraphModel>
  </diagram>`;
  const re = new RegExp(`<diagram id="${pid}"[\\s\\S]*?</diagram>`);
  assert(re.test(drawio), `${name} 페이지를 찾지 못함`);
  drawio = drawio.replace(re, () => page);
  console.log(`${name}: 상자 ${boxes.length}개, 선 ${edges.length}개`);
}
fs.writeFileSync(file, drawio);
