% MISRA 모델링 점검의 코드 경고 3곳을 고친다(2026-12-14, 동작은 같음 → docs/misra-check.md).
% 대상: models/*.m 원본, bt_parser.slx, otmc_top.slx 안의 MATLAB Function. 다시 실행해도 같은 결과.
% PID 블록 안의 실수 비교는 고치지 않는다(편차 기록).
% 실행: matlab -batch "run('scripts/fix_misra_code.m')"
root = fileparts(fileparts(mfilename('fullpath')));
bt = { 'if idx == FRAME_LEN', 'if idx >= FRAME_LEN'
       'x  = bitxor(bitxor(buf(2), buf(3)), bitxor(buf(4), buf(5)));', ...
       'x = buf(2); for q = uint8(3):uint8(5), x = bitxor(x, buf(q)); end' };
oled = { 'for b = 0:6', 'for b = uint8(0):uint8(6)' };   % 시프트 횟수를 부호 없는 정수로

fixFile(fullfile(root, 'models', 'bt_parser_fcn.m'), bt);
fixFile(fullfile(root, 'models', 'oled_text_fcn.m'), oled);

bdclose('all');
for name = ["bt_parser" "otmc_top"]
    load_system(fullfile(root, 'models', name + ".slx"));
    charts = find(sfroot, '-isa', 'Stateflow.EMChart');
    n = 0;
    for c = charts(:)'
        if ~startsWith(c.Path, name + "/"), continue; end
        s = c.Script;
        if contains(s, 'FRAME_LEN'), s = fix(s, bt, c.Path);
        elseif contains(s, 'function g = glyph'), s = fix(s, oled, c.Path);
        else, continue;
        end
        c.Script = s; n = n + 1;
    end
    assert(n == 1 + (name == "otmc_top"), '%s: 고친 함수 수가 다름(%d)', name, n);
    save_system(name);
    close_system(name);
    fprintf('%s: %d개 함수 수정\n', name, n);
end

function s = fix(s, pairs, where)
for i = 1:size(pairs, 1)
    if contains(s, pairs{i, 2}), continue; end
    assert(count(s, pairs{i, 1}) == 1, '%s: 찾는 줄이 없음: %s', where, pairs{i, 1});
    s = strrep(s, pairs{i, 1}, pairs{i, 2});
end
end

function fixFile(file, pairs)
fid = fopen(file, 'r', 'n', 'UTF-8'); s = fread(fid, inf, '*char')'; fclose(fid);
t = fix(s, pairs, file);
if ~strcmp(s, t)
    fid = fopen(file, 'w', 'n', 'UTF-8'); fwrite(fid, t, 'char'); fclose(fid);
end
end
