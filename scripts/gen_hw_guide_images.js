// 하드웨어 제작 지침서(docs/hardware-build-guide.md)용 배선 그림을 SVG로 만든다. 실행: node scripts/gen_hw_guide_images.js
// 그림은 docs/images/guide-*.svg이고, PNG는 Edge로 변환한다(지침서 안내 참고). 핀 배정은 docs/pin-assignment.md와 같아야 한다.
const fs = require('fs');
const OUT = 'C:/OTMC_Project/docs/images/';
const C = { pwm: '#C2410C', dir: '#1D4ED8', stby: '#7C3AED', pwr: '#B91C1C', gnd: '#111827', v6: '#D97706', v5: '#15803D', v33: '#0F766E', sig: '#BE185D', can: '#6D28D9', motor: '#92400E', none: '#9CA3AF' };
const esc = s => String(s).replace(/&/g, '&amp;').replace(/</g, '&lt;');
const T = (x, y, s, o = {}) => `<text x="${x}" y="${y}" font-size="${o.size || 13}" font-weight="${o.weight || 400}" fill="${o.fill || '#111827'}" text-anchor="${o.anchor || 'start'}" dominant-baseline="central">${esc(s)}</text>`;
const R = (x, y, w, h, o = {}) => `<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="${o.rx ?? 8}" fill="${o.fill || '#FFFFFF'}" stroke="${o.stroke || '#6B7280'}" stroke-width="${o.sw || 1.2}"/>`;
const L = (x1, y1, x2, y2, col, w = 2) => `<line x1="${x1}" y1="${y1}" x2="${x2}" y2="${y2}" stroke="${col}" stroke-width="${w}" stroke-linecap="round"/>`;
const ARR = (x1, y1, x2, y2, col = '#374151') => {
  const a = Math.atan2(y2 - y1, x2 - x1), s = 8;
  const p = (d) => [x2 - s * Math.cos(a + d), y2 - s * Math.sin(a + d)];
  const [a1, b1] = p(0.45), [a2, b2] = p(-0.45);
  return L(x1, y1, x2, y2, col, 2) + `<polyline points="${a1},${b1} ${x2},${y2} ${a2},${b2}" fill="none" stroke="${col}" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>`;
};
const svg = (name, W, H, title, sub, body) => {
  const s = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${W} ${H}" width="${W}" height="${H}" font-family="'Malgun Gothic','Apple SD Gothic Neo',sans-serif"><rect width="${W}" height="${H}" fill="#FFFFFF"/>${T(30, 28, title, { size: 18, weight: 500 })}${sub ? T(30, 50, sub, { size: 12, fill: '#6B7280' }) : ''}${body}</svg>`;
  fs.writeFileSync(OUT + name + '.svg', s);
  console.log(name, W, H);
};
// 핀 상자: left/right = [{n:핀이름, tag:연결 설명, c:색 이름(없으면 안 쓰는 핀)}]
function module(x, y, w, title, sub, left, right, o = {}) {
  const RH = o.rh || 30, top = 56, h = top + Math.max(left.length, right.length) * RH + 14;
  let s = R(x, y, w, h, { fill: o.fill || '#F9FAFB', stroke: '#374151', sw: 1.6 }) + T(x + w / 2, y + 18, title, { size: 15, weight: 500, anchor: 'middle' }) + (sub ? T(x + w / 2, y + 38, sub, { size: 12, fill: '#6B7280', anchor: 'middle' }) : '');
  const side = (arr, isLeft) => arr.forEach((p, i) => {
    const py = y + top + i * RH + RH / 2, px = isLeft ? x : x + w, used = !!p.c, col = used ? C[p.c] : C.none;
    s += `<rect x="${px - 6}" y="${py - 6}" width="12" height="12" rx="2" fill="${used ? col : '#FFFFFF'}" stroke="${col}" stroke-width="1.5"/>`;
    s += T(isLeft ? x + 14 : x + w - 14, py, p.n, { size: 13, weight: used ? 500 : 400, fill: used ? '#111827' : '#6B7280', anchor: isLeft ? 'start' : 'end' });
    if (p.tag) {
      const x2 = isLeft ? x - 26 : x + w + 26;
      if (used) s += L(isLeft ? x - 8 : x + w + 8, py, x2, py, col, 2);
      s += T(isLeft ? x2 - 6 : x2 + 6, py, p.tag, { size: 13, fill: used ? col : '#6B7280', weight: used ? 500 : 400, anchor: isLeft ? 'end' : 'start' });
    }
  });
  side(left, true);
  side(right, false);
  return { s, h };
}
function legend(x, y, items) {
  let s = '', cx = x;
  items.forEach(([c, t]) => { s += `<rect x="${cx}" y="${y - 6}" width="12" height="12" rx="2" fill="${C[c]}"/>` + T(cx + 18, y, t, { size: 12 }); cx += 30 + t.length * 13; });
  return s;
}
const note = (x, y, w, h, title, lines) => R(x, y, w, h, { fill: '#F9FAFB', stroke: '#9CA3AF' }) + T(x + 20, y + 20, title, { size: 14, weight: 500 }) + lines.map((t, i) => T(x + 20, y + 44 + i * 20, t, { size: 12 })).join('');

// ---- 그림 1: 전원 구조 ----
(function () {
  const W = 1000, H = 760;
  let s = '';
  const box = (x, y, w, h, t, sub, col) => R(x, y, w, h, { fill: '#FFFFFF', stroke: col, sw: 2 }) + T(x + w / 2, y + 20, t, { size: 14, weight: 500, anchor: 'middle' }) + (sub ? T(x + w / 2, y + 40, sub, { size: 12, fill: '#4B5563', anchor: 'middle' }) : '');
  s += T(160, 84, '① 모터 전원 (6 V)', { size: 15, weight: 500, fill: C.v6, anchor: 'middle' }) + T(530, 84, '② 5 V (엔코더, 레벨시프터)', { size: 15, weight: 500, fill: C.v5, anchor: 'middle' }) + T(850, 84, '③ Nucleo 전원', { size: 15, weight: 500, fill: C.v33, anchor: 'middle' });
  s += box(60, 100, 200, 60, '2S 배터리 홀더', '리튬 2개 직렬 약 7.4 V (완충 8.4 V)', C.pwr);
  s += ARR(160, 160, 160, 190, C.pwr) + T(172, 175, '+ 선에 스위치 내장', { size: 11, fill: C.pwr });
  s += box(60, 190, 200, 56, '퓨즈 5 A (ATO)', '홀더 FHAM1, 빨강(+) 선에 직렬', C.pwr);
  s += ARR(160, 246, 160, 290, C.pwr) + `<circle cx="160" cy="268" r="5" fill="${C.pwr}"/>`;
  s += box(60, 290, 200, 56, 'XL4015 벅 (HW-316E)', '입력 IN+/IN−, 출력 6.0 V', C.v6);
  s += ARR(160, 346, 160, 380, C.v6);
  s += box(60, 380, 200, 50, '측정 지점 (단자)', '멀티미터를 직렬로 끼우는 자리', C.v6);
  s += ARR(160, 430, 160, 466, C.v6);
  s += box(60, 466, 200, 50, 'VM 버스 (6 V)', '두 TB6612로 분기', C.v6);
  s += ARR(110, 516, 90, 556, C.v6) + ARR(210, 516, 230, 556, C.v6);
  s += box(20, 556, 140, 56, 'TB6612 #1', '핀 VM (왼쪽)', C.v6) + box(160, 556, 140, 56, 'TB6612 #2', '핀 VM (오른쪽)', C.v6);
  s += R(40, 630, 240, 56, { fill: '#FFFBEB', stroke: C.v6 }) + T(160, 648, '각 TB6612의 VM과 GND 사이:', { size: 12, anchor: 'middle' }) + T(160, 668, '1000 µF 16 V (긴 다리 +) + 0.1 µF', { size: 12, weight: 500, anchor: 'middle' });
  s += L(160, 268, 400, 268, C.pwr, 2) + L(400, 268, 400, 130, C.pwr, 2) + ARR(400, 130, 440, 130, C.pwr) + T(330, 254, '퓨즈 뒤에서 분기(제안)', { size: 11, fill: C.pwr, anchor: 'middle' });
  s += box(440, 100, 200, 60, 'MP1584 벅', '입력 IN+/IN−, 출력 5.0 V (조정 완료)', C.v5);
  s += ARR(540, 160, 540, 200, C.v5);
  s += box(440, 200, 200, 50, '5 V 분배', '부하는 스위치 OFF에서 하나씩', C.v5);
  s += ARR(480, 250, 460, 290, C.v5) + ARR(600, 250, 620, 290, C.v5);
  s += box(400, 290, 120, 70, '엔코더 ×2', 'VCC (빨강)', C.v5) + box(560, 290, 120, 70, 'BSS138', '고전압 HV 핀', C.v5);
  s += R(420, 390, 250, 78, { fill: '#F0FDF4', stroke: C.v5 }) + T(545, 408, 'HC-05 VCC는 Nucleo 5V 핀 (CN6-5)에서', { size: 12, anchor: 'middle' }) + T(545, 428, '시험했던 그대로 시작 (제안)', { size: 12, anchor: 'middle' }) + T(545, 448, '5 V 전류 합산 확인 후 확정', { size: 12, anchor: 'middle', fill: '#4B5563' });
  s += box(750, 100, 200, 60, '9V 배터리', '스냅 커넥터, 약 9 V', C.v33);
  s += ARR(850, 160, 850, 200, C.v33);
  s += box(750, 200, 200, 56, 'Nucleo VIN 핀', 'JP5 캡 = E5V (외부 전원)', C.v33);
  s += R(740, 290, 220, 110, { fill: '#F0FDFA', stroke: C.v33 }) + T(850, 310, 'USB로 올리거나 로그를 읽을 때', { size: 12, anchor: 'middle' }) + T(850, 330, 'JP5 캡 = U5V (USB 전원)', { size: 12, weight: 500, anchor: 'middle' }) + T(850, 352, 'E5V에 두고 외부 전원 없이', { size: 12, anchor: 'middle', fill: C.pwr }) + T(850, 372, 'USB만 꽂으면 MCU 전원 없음', { size: 12, anchor: 'middle', fill: C.pwr });
  s += R(30, 710, 940, 30, { fill: '#F3F4F6', stroke: '#111827' }) + T(500, 725, '모든 GND (배터리 −, 벅 −, Nucleo GND, 모듈 GND)는 한 점에서 공통으로 묶는다. 모터 전류가 Nucleo GND로 흐르지 않게', { size: 12, anchor: 'middle' });
  s += legend(420, 590, [['pwr', '빨강 + 선'], ['v6', '6 V'], ['v5', '5 V'], ['v33', 'Nucleo']]);
  svg('guide-1-power', W, H, '그림 1. 전원 구조', '벅 컨버터 모듈은 입력 IN+/IN−, 출력 OUT+/OUT− 단자가 있다. 스위치를 끈 상태에서 배선하고 극성을 두 번 확인한다', s);
})();

// ---- 그림 2: TB6612 모듈 (왼쪽 #1, 오른쪽 #2) ----
function tb(name, isL) {
  const pwmPin = isL ? 'PA8 (D7, TIM1 CH1)' : 'PA9 (D8, TIM1 CH2)';
  const in1 = isL ? 'PB5 (D4)' : 'PA10 (D2)', in2 = isL ? 'PB10 (D6)' : 'PA4 (A2)';
  const mA = isL ? 'FL 모터 (엔코더 있음)' : 'RR 모터 (엔코더 있음)', mB = isL ? 'RL 모터 (일반 DC)' : 'FR 모터 (일반 DC)';
  const left = [
    { n: 'PWMA', tag: `Nucleo ${pwmPin}`, c: 'pwm' }, { n: 'AIN2', tag: `Nucleo ${in2}`, c: 'dir' }, { n: 'AIN1', tag: `Nucleo ${in1}`, c: 'dir' },
    { n: 'STBY', tag: 'Nucleo PB0 (A3)', c: 'stby' }, { n: 'BIN1', tag: `Nucleo ${in1} (AIN1과 묶음)`, c: 'dir' }, { n: 'BIN2', tag: `Nucleo ${in2} (AIN2와 묶음)`, c: 'dir' },
    { n: 'PWMB', tag: `Nucleo ${pwmPin} (PWMA와 묶음)`, c: 'pwm' }, { n: 'GND', tag: '공통 GND', c: 'gnd' }];
  const right = [
    { n: 'VM', tag: '벅 6 V (퓨즈·스위치 뒤)', c: 'v6' }, { n: 'VCC', tag: 'Nucleo 3V3 (CN6-4)', c: 'v33' }, { n: 'GND', tag: '공통 GND', c: 'gnd' },
    { n: 'AO1', tag: mA + ' 선 1', c: 'motor' }, { n: 'AO2', tag: mA + ' 선 2', c: 'motor' }, { n: 'BO2', tag: mB + ' 선 2', c: 'motor' }, { n: 'BO1', tag: mB + ' 선 1', c: 'motor' }, { n: 'GND', tag: '', c: null }];
  const m = module(330, 70, 280, `TB6612FNG 모듈 ${isL ? '#1 (왼쪽)' : '#2 (오른쪽)'}`, '핀 이름은 모듈 뒷면 인쇄 기준', left, right, { rh: 34 });
  let s = m.s;
  s += note(30, m.h + 90, 940, 110, '꽂기 규칙', [
    '• 같은 모듈의 A, B 입력(PWM, IN1, IN2)은 서로 묶어서 Nucleo 핀 하나에 꽂는다. 출력(AO, BO)은 채널마다 모터 하나씩이다.',
    '• 출력은 인쇄된 핀 이름(AO1/AO2, BO1/BO2)을 보고 연결한다. B 쪽은 BO2, BO1 순서로 인쇄되어 있다.',
    '• 단계 D(좌우 1개씩)에서는 A 채널만 모터를 연결하고 B 채널은 비워 둔다. 전진 방향(IN1, IN2)은 거울 배치라 반대일 수 있어 모터 시험으로 정한다.']);
  s += legend(30, m.h + 222, [['pwm', 'PWM'], ['dir', '방향 IN1/IN2'], ['stby', 'STBY'], ['v6', '모터 전원'], ['v33', '로직 3.3 V'], ['gnd', 'GND'], ['motor', '모터']]);
  svg(name, 1000, m.h + 250, `그림 2${isL ? 'a' : 'b'}. TB6612 모듈 ${isL ? '#1 (왼쪽)' : '#2 (오른쪽)'} 배선`, 'Nucleo 쪽 핀은 USB 커넥터를 위로 둔 방향의 Arduino 소켓(회색 암 소켓)에 꽂는다', s);
}
tb('guide-2a-tb6612-left', true);
tb('guide-2b-tb6612-right', false);

// ---- 그림 3: 엔코더 + BSS138 ----
(function () {
  let s = '';
  const encY = (k, j) => 90 + k * 250 + 70 + j * 30;
  [['FL', 0], ['RR', 1]].forEach(([nm, k]) => {
    const y = 90 + k * 250;
    s += R(30, y, 200, 190, { fill: '#F9FAFB', stroke: '#374151', sw: 1.6 }) + T(130, y + 18, `FIT0450 엔코더 ${nm}`, { size: 14, weight: 500, anchor: 'middle' }) + T(130, y + 38, nm === 'FL' ? '왼쪽 앞바퀴' : '오른쪽 뒷바퀴', { size: 12, fill: '#6B7280', anchor: 'middle' });
    [['VCC', '빨강', C.pwr], ['GND', '검정', C.gnd], ['A', '초록', '#15803D'], ['B', '파랑', '#1D4ED8']].forEach(([n, col, c], j) => {
      const py = encY(k, j);
      s += `<rect x="224" y="${py - 6}" width="12" height="12" rx="2" fill="${c}"/>` + T(44, py, `${n} (${col})`, { size: 13, weight: 500 });
    });
  });
  const bx = 430, by = 90;
  s += R(bx, by, 220, 330 + 110, { fill: '#F9FAFB', stroke: '#374151', sw: 1.6 }) + T(bx + 110, by + 18, 'BSS138 레벨시프터 4채널', { size: 14, weight: 500, anchor: 'middle' }) + T(bx + 110, by + 38, '왼쪽 HV 5 V, 오른쪽 LV 3.3 V', { size: 12, fill: '#6B7280', anchor: 'middle' });
  const hv = [['HV', 'v5'], ['HV1', 'sig'], ['HV2', 'sig'], ['HV3', 'sig'], ['HV4', 'sig'], ['GND', 'gnd']];
  const lv = [['LV', 'v33', 'Nucleo 3V3 (CN6-4)'], ['LV1', 'sig', 'PA6 (D12)  FL A'], ['LV2', 'sig', 'PA7 (D11)  FL B'], ['LV3', 'sig', 'PA0 (A0)  RR A'], ['LV4', 'sig', 'PA1 (A1)  RR B'], ['GND', 'gnd', 'GND']];
  const rowY = j => by + 80 + j * 52;
  hv.forEach(([n, c], j) => { s += `<rect x="${bx - 6}" y="${rowY(j) - 6}" width="12" height="12" rx="2" fill="${C[c]}"/>` + T(bx + 14, rowY(j), n, { size: 13, weight: 500 }); });
  lv.forEach(([n, c, t], j) => { const py = rowY(j); s += `<rect x="${bx + 214}" y="${py - 6}" width="12" height="12" rx="2" fill="${C[c]}"/>` + T(bx + 206, py, n, { size: 13, weight: 500, anchor: 'end' }) + L(bx + 226, py, bx + 262, py, C[c], 2) + T(bx + 270, py, t, { size: 13, weight: 500, fill: C[c] }); });
  [[0, 2, 1], [0, 3, 2], [1, 2, 3], [1, 3, 4]].forEach(([k, j, r]) => {
    const col = j === 2 ? '#15803D' : '#1D4ED8', y1 = encY(k, j), y2 = rowY(r);
    s += `<polyline points="236,${y1} 330,${y1} 330,${y2} ${bx - 8},${y2}" fill="none" stroke="${col}" stroke-width="2"/>`;
  });
  const y5 = rowY(0), yg = rowY(5);
  s += `<polyline points="236,${encY(0, 0)} 290,${encY(0, 0)} 290,${y5} ${bx - 8},${y5}" fill="none" stroke="${C.pwr}" stroke-width="2"/>` + L(236, encY(1, 0), 290, encY(1, 0), C.pwr, 2) + L(290, encY(1, 0), 290, encY(0, 0), C.pwr, 2);
  s += `<polyline points="236,${encY(0, 1)} 270,${encY(0, 1)} 270,${yg} ${bx - 8},${yg}" fill="none" stroke="${C.gnd}" stroke-width="2"/>` + L(236, encY(1, 1), 270, encY(1, 1), C.gnd, 2) + L(270, encY(1, 1), 270, encY(0, 1), C.gnd, 2);
  s += T(345, y5 - 16, '5 V 레일 (MP1584)', { size: 12, fill: C.pwr, anchor: 'start' });
  s += note(30, 560, 940, 120, '꽂기 규칙', [
    '• 엔코더를 5 V로 구동하면 A, B가 5 V 논리라서 반드시 레벨시프터를 거쳐 3.3 V로 낮춘다 (2026-11-24 측정, 직결 금지).',
    '• 모듈 실물의 HV/LV 라벨 위치와 채널 이름(HV1~HV4, LV1~LV4)을 확인하고 같은 번호끼리 짝이 맞게 꽂는다 (확인 필요).',
    '• 엔코더 4선(빨강, 검정, 초록, 파랑)은 모터 전원 2선과 다른 구멍으로, 모터 전원선과 떨어뜨려 지나가게 한다.']);
  svg('guide-3-encoder', 1000, 700, '그림 3. 엔코더 2개와 BSS138 레벨시프터', 'FL = TIM3 (PA6, PA7), RR = TIM2 (PA0, PA1). 엔코더 케이블 색은 2026-11-15 확인 (빨강 VCC, 초록 A, 파랑 B, 검정 GND)', s);
})();

// ---- 그림 4: 통신·표시 모듈 ----
(function () {
  let s = '';
  const a = module(300, 70, 240, 'HC-05 (ZS-040)', '블루투스, 신호 3.3 V', [
    { n: 'VCC', tag: 'Nucleo 5V (CN6-5)', c: 'v5' }, { n: 'GND', tag: 'GND', c: 'gnd' }, { n: 'TXD', tag: 'Nucleo PC7 (D9)  USART6 RX', c: 'sig' }, { n: 'RXD', tag: 'Nucleo PC6 (Morpho CN10-4)  USART6 TX', c: 'sig' },
    { n: 'STATE', tag: 'Nucleo PB1 (Morpho CN10-24), 제안', c: 'sig' }, { n: 'EN', tag: '(연결 안 함)', c: null }], [], { rh: 30 });
  s += a.s;
  const yb = 70 + a.h + 40;
  const b = module(300, yb, 240, 'SN65HVD230 CAN 모듈', '신호 3.3 V', [
    { n: '3V3', tag: 'Nucleo 3V3 (CN6-4)', c: 'v33' }, { n: 'GND', tag: 'GND', c: 'gnd' }, { n: 'D (TXD)', tag: 'Nucleo PB9 (D14)  CAN1 TX', c: 'can' }, { n: 'R (RXD)', tag: 'Nucleo PB8 (D15)  CAN1 RX', c: 'can' }],
    [{ n: 'CANH', tag: '버스 CANH (꼬임선)', c: 'can' }, { n: 'CANL', tag: '버스 CANL (꼬임선)', c: 'can' }], { rh: 30 });
  s += b.s;
  const yc = yb + b.h + 40;
  const c = module(300, yc, 240, '0.96" OLED (SSD1306)', 'I2C, 3.3 V', [
    { n: 'VCC', tag: 'Nucleo 3V3 (CN6-4)', c: 'v33' }, { n: 'GND', tag: 'GND', c: 'gnd' }, { n: 'SCL', tag: 'Nucleo PB6 (D10)  I2C1 SCL', c: 'sig' }, { n: 'SDA', tag: 'Nucleo PB7 (Morpho CN7-21)  I2C1 SDA', c: 'sig' }], [], { rh: 30 });
  s += c.s;
  const y0 = yc + c.h + 30;
  s += note(30, y0, 940, 130, '꽂기 규칙', [
    '• 통신선은 교차한다: 모듈 TXD는 Nucleo RX 쪽 (PC7)에, 모듈 RXD는 Nucleo TX 쪽 (PC6)에 꽂는다.',
    '• SN65HVD230: 모듈에 종단 저항(120 Ω)이 있는지 회로도로 확인한다. 버스 양 끝에만 있어야 하고 CANH/CANL은 꼬임선으로 한다 (확인 필요).',
    '• OLED: 모듈 핀 순서가 모델마다 다를 수 있으니 인쇄된 이름(VCC, GND, SCL, SDA)을 보고 꽂는다. 풀업 저항이 모듈에 있는지 확인한다.',
    '• PC7(D9)은 Arduino 소켓, PC6, PB1, PB7은 Morpho 수 핀이다. Morpho 핀은 Arduino 라벨과 행이 같아도 신호가 다르니 CN 번호로 찾는다.']);
  s += legend(30, y0 + 158, [['v5', '5 V'], ['v33', '3.3 V'], ['gnd', 'GND'], ['sig', '신호'], ['can', 'CAN']]);
  svg('guide-4-comms', 1000, y0 + 185, '그림 4. HC-05, SN65HVD230 CAN, OLED 배선', '핀 이름은 모듈에 인쇄된 이름 기준. HC-05의 EN 핀은 쓰지 않는다', s);
})();

// ---- 그림 5: 차체 배치와 모터 연결 ----
(function () {
  let s = '';
  s += R(300, 120, 300, 420, { fill: '#F3F4F6', stroke: '#6B7280', sw: 2 }) + T(450, 78, '앞 (진행 방향)', { size: 14, weight: 500, anchor: 'middle' }) + ARR(450, 116, 450, 96, '#374151');
  const wheel = (x, y, label, sub, col, enc) => R(x, y, 90, 130, { fill: enc ? '#DBEAFE' : '#FEF3C7', stroke: col, sw: 2 }) + T(x + 45, y + 40, label, { size: 18, weight: 500, anchor: 'middle' }) + T(x + 45, y + 70, sub, { size: 12, anchor: 'middle' }) + T(x + 45, y + 92, enc ? '엔코더 있음' : '엔코더 없음', { size: 12, anchor: 'middle', fill: enc ? '#1D4ED8' : '#92400E' });
  s += wheel(190, 150, 'FL', '왼쪽 앞', '#1D4ED8', true) + wheel(190, 400, 'RL', '왼쪽 뒤', '#92400E', false) + wheel(620, 150, 'FR', '오른쪽 앞', '#92400E', false) + wheel(620, 400, 'RR', '오른쪽 뒤', '#1D4ED8', true);
  s += R(340, 220, 220, 100, { fill: '#FFFFFF', stroke: '#374151' }) + T(450, 242, 'Nucleo, 브레드보드, HC-05', { size: 12, anchor: 'middle' }) + T(450, 262, 'SN65HVD230, OLED (위 판)', { size: 12, anchor: 'middle' }) + T(450, 288, '배터리, TB6612 ×2, 벅 (아래층)', { size: 12, anchor: 'middle', fill: '#4B5563' });
  s += R(20, 150, 140, 100, { fill: '#FFF7ED', stroke: C.pwm, sw: 2 }) + T(90, 172, 'TB6612 #1', { size: 14, weight: 500, anchor: 'middle' }) + T(90, 194, '왼쪽 모듈', { size: 12, anchor: 'middle' }) + T(90, 216, 'A 채널 → FL', { size: 12, anchor: 'middle', fill: '#1D4ED8' }) + T(90, 234, 'B 채널 → RL', { size: 12, anchor: 'middle', fill: '#92400E' });
  s += R(740, 150, 140, 100, { fill: '#FFF7ED', stroke: C.pwm, sw: 2 }) + T(810, 172, 'TB6612 #2', { size: 14, weight: 500, anchor: 'middle' }) + T(810, 194, '오른쪽 모듈', { size: 12, anchor: 'middle' }) + T(810, 216, 'A 채널 → RR', { size: 12, anchor: 'middle', fill: '#1D4ED8' }) + T(810, 234, 'B 채널 → FR', { size: 12, anchor: 'middle', fill: '#92400E' });
  s += ARR(160, 200, 188, 200, '#1D4ED8') + `<polyline points="90,250 90,465 160,465" fill="none" stroke="#92400E" stroke-width="2"/>` + ARR(160, 465, 188, 465, '#92400E');
  s += ARR(740, 200, 712, 200, '#92400E') + `<polyline points="810,250 810,465 750,465" fill="none" stroke="#1D4ED8" stroke-width="2"/>` + ARR(750, 465, 712, 465, '#1D4ED8');
  s += note(20, 570, 860, 130, '모터 구성', [
    '• FL과 RR (대각선)은 FIT0450 + 엔코더, FR과 RL은 자석 없는 일반 DC 모터다. 같은 듀티에서 일반 DC가 더 빨라 4모터 시험 때 바퀴 간 속도 차를 본다.',
    '• 단계 D (좌우 1개씩)에서는 FL → 모듈 #1의 A, RR → 모듈 #2의 A만 연결한다. 4모터 단계에서 RL → #1의 B, FR → #2의 B를 더한다.',
    '• PWM은 좌우 2채널이라 같은 쪽의 두 모터는 같은 듀티를 받는다. 엔코더 피드백은 FL과 RR 2개만 쓴다.',
    '• 모터 선에 FL, RL, FR, RR 라벨을 붙이고, 모터 단자 사이에 0.1 µF 세라믹을 단다.']);
  svg('guide-5-car-layout', 900, 730, '그림 5. 차체 위 모터와 TB6612 연결', '위에서 본 모습. 파란 바퀴 = 엔코더 있음', s);
})();
