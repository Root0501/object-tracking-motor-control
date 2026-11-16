// PDF에서 글자를 추출한다(PDF 렌더링 도구가 없을 때 쓴다). 사용: node scripts/pdf_extract_text.js 입력.pdf 출력.txt
// 압축(Flate) 스트림 안의 텍스트 연산자(Tj, TJ)를 읽는다. ST 문서(UM1724, DS10693, RM0390)에서 동작했다.
// 한계: 그림으로 된 PDF(예: datasheets/FIT0450 PDF)는 글자가 없어 0개가 나오고, 표의 열 순서는 섞일 수 있다.
const fs = require('fs'), zlib = require('zlib');
const buf = fs.readFileSync(process.argv[2]);
const s = buf.toString('latin1');
const out = [];
let pos = 0, n = 0;
function unesc(x) { return x.replace(/\\([()\\])/g, '$1'); }
while (true) {
  const a = s.indexOf('stream', pos);
  if (a < 0) break;
  let start = a + 6;
  if (s[start] === '\r') start++;
  if (s[start] === '\n') start++;
  const b = s.indexOf('endstream', start);
  if (b < 0) break;
  try {
    const d = zlib.inflateSync(buf.subarray(start, b));
    const t = d.toString('latin1');
    if (t.includes('BT') && /T[jJ]/.test(t)) {
      let txt = '';
      const re = /\[((?:[^\]\\]|\\.)*)\]\s*TJ|\(((?:[^()\\]|\\.)*)\)\s*Tj|(T\*|Td|TD|ET)/g;
      let m;
      while ((m = re.exec(t))) {
        if (m[1] !== undefined) {
          let piece = '';
          let mm;
          const re2 = /\(((?:[^()\\]|\\.)*)\)|(-?\d+\.?\d*)/g;
          while ((mm = re2.exec(m[1]))) {
            if (mm[1] !== undefined) piece += unesc(mm[1]);
            else if (parseFloat(mm[2]) < -200) piece += ' ';
          }
          txt += piece;
        } else if (m[2] !== undefined) txt += unesc(m[2]);
        else txt += ' ';
      }
      out.push('=== stream ' + n + ' ===\n' + txt.replace(/ +/g, ' '));
    }
  } catch (e) { /* not a flate stream */ }
  n++;
  pos = b + 9;
}
fs.writeFileSync(process.argv[3], out.join('\n'));
console.log('streams with text:', out.length, 'size', out.join('\n').length);
