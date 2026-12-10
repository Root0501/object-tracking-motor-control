% BtParser + otmc_ctrl 폐루프 시험. 폰 명령 바이트 스트림 -> BtParser -> otmc_ctrl(bt_cmd, bt_fault, reset_cmd) -> 가상 모터.
%   BtParser 출력 1 bt_cmd -> otmc_ctrl 입력 1, 출력 2 bt_fault -> 입력 6, 출력 3 reset_cmd -> 입력 7
%   나머지 입력(vref, control_state, hb_ok, init_done)은 check_otmc_ctrl.m과 같은 값, rpm_meas와 rpm_min은 가상 모터의 참 RPM(RpmMeas는 check_rpm_loop.m에서 시험함).
% 시험 대상: models/bt_parser.slx(BtParser), models/otmc_ctrl.slx. 원본 모델은 건드리지 않는다.
% 확인하려는 것: (1) 데이터형·포트가 그대로 이어지는지 (2) 바이트 스트림만으로 끊김(Hold -> Decel), 복구, 정지(S) 래치, 재개, 오류 해제(R)가 제어기에서 설계대로 보이는지
% 실행: matlab -batch "run('scripts/check_bt_loop.m')"   (다른 모델은 btMdlPath, ctrlMdlPath 변수에 .slx 경로를 넣고 실행)
root = fileparts(fileparts(mfilename('fullpath')));
if exist('btMdlPath', 'var'), btPath = btMdlPath; else, btPath = fullfile(root, 'models', 'bt_parser.slx'); end
if exist('ctrlMdlPath', 'var'), ctrlPath = ctrlMdlPath; else, ctrlPath = fullfile(root, 'models', 'otmc_ctrl.slx'); end
assert(isfile(btPath) && isfile(ctrlPath), '모델이 없다: %s, %s', btPath, ctrlPath);
[~, bm] = fileparts(btPath); [~, cm] = fileparts(ctrlPath);
load_system(btPath); load_system(ctrlPath);
assert(~isempty(find_system(bm, 'SearchDepth', 1, 'Name', 'BtParser')), '%s 최상위에 BtParser가 없다', bm);
nIn = numel(find_system(cm, 'SearchDepth', 1, 'BlockType', 'Inport'));
assert(nIn == 8 || nIn == 9, '%s 입력이 %d개다(8 또는 9개여야 한다)', cm, nIn);
inBlk = find_system([bm '/BtParser'], 'SearchDepth', 1, 'BlockType', 'Inport');
[~, ix] = sort(cellfun(@(x) str2double(get_param(x, 'Port')), inBlk)); inBlk = inBlk(ix);
lenType = get_param(inBlk{2}, 'OutDataTypeStr'); if startsWith(lenType, 'Inherit'), lenType = 'uint32'; end

% ---- 바이트 스트림 시나리오 (스텝 k = 시각/0.01) ----
Ts = 0.01; T = 30; N = T / Ts + 1;
chunks = repmat({uint8([])}, N, 1);
for k = 100:5:1195, chunks{k+1} = mkFrame(90, 'D'); end     % 1.0~11.95 s : 속도 90
% 12.0~15.95 s : 아무것도 안 옴 (끊김)
for k = 1600:5:1695, chunks{k+1} = mkFrame(90, 'D'); end    % 16.0 s : 연결 복구, 하지만 지령은 아직 90(안정 후 0일 때만 재개)
for k = 1700:5:1895, chunks{k+1} = mkFrame(0, 'D'); end     % 17.0 s : 지령 0
for k = 1900:5:2195, chunks{k+1} = mkFrame(90, 'D'); end    % 19.0 s : 속도 90
for k = 2200:5:2295, chunks{k+1} = mkFrame(0, 'S'); end     % 22.0 s : 정지(S)
for k = 2300:5:2595, chunks{k+1} = mkFrame(90, 'D'); end    % 23.0 s : 잠금 중 D090 (무시되어야 함)
for k = 2600:5:2645, chunks{k+1} = mkFrame(1, 'D'); end     % 26.0 s : D001로 해제
for k = 2650:5:2995, chunks{k+1} = mkFrame(90, 'D'); end    % 26.5 s : 재개
chunks{2800 + 1} = mkFrame(0, 'R');                         % 28.0 s : R 프레임 한 번(그 스텝의 D 대신)
rx = zeros(N, 32); len = zeros(N, 1);
for k = 1:N, b = chunks{k}; rx(k, 1:numel(b)) = double(b); len(k) = numel(b); end
t = (0:N-1)' * Ts;
assignin('base', 'bl_rx', [t rx]); assignin('base', 'bl_len', [t len]);

% ---- 시험 모델 ----
sys = 'bl_chk';
if bdIsLoaded(sys), close_system(sys, 0); end
new_system(sys);
set_param(sys, 'SolverType', 'Fixed-step', 'Solver', 'FixedStepDiscrete', 'FixedStep', num2str(Ts));
add_block([bm '/BtParser'], [sys '/BtParser']);
add_block('simulink/Ports & Subsystems/Model', [sys '/ctrl'], 'ModelName', cm);
P = @(blk) get_param(blk, 'PortHandles');
pb = P([sys '/BtParser']); pc = P([sys '/ctrl']);
dt = {'uint8', lenType}; vn = {'bl_rx', 'bl_len'};
for i = 1:2
    b = add_block('simulink/Sources/From Workspace', [sys '/fw_rx' num2str(i)], 'VariableName', vn{i}, 'Interpolate', 'off', ...
        'OutputAfterFinalValue', 'Holding final value', 'SampleTime', num2str(Ts));
    c = add_block('simulink/Signal Attributes/Data Type Conversion', [sys '/dtc_rx' num2str(i)], 'OutDataTypeStr', dt{i});
    add_line(sys, P(b).Outport(1), P(c).Inport(1)); add_line(sys, P(c).Outport(1), pb.Inport(i));
end
add_line(sys, pb.Outport(1), pc.Inport(1));   % bt_cmd
add_line(sys, pb.Outport(2), pc.Inport(6));   % bt_fault
add_line(sys, pb.Outport(3), pc.Inport(7));   % reset_cmd

others = {2, 'vref', 'uint8'; 3, 'control_state', 'uint8'; 4, 'hb_ok', 'boolean'; 5, 'init_done', 'boolean'};
for r = 1:size(others, 1)
    b = add_block('simulink/Sources/From Workspace', [sys '/fw_' others{r, 2}], 'VariableName', others{r, 2}, 'Interpolate', 'off', ...
        'OutputAfterFinalValue', 'Holding final value');
    c = add_block('simulink/Signal Attributes/Data Type Conversion', [sys '/dtc_' others{r, 2}], 'OutDataTypeStr', others{r, 3});
    add_line(sys, P(b).Outport(1), P(c).Inport(1)); add_line(sys, P(c).Outport(1), pc.Inport(others{r, 1}));
end
motor = add_block('simulink/Discrete/Discrete Transfer Fcn', [sys '/motor'], 'Numerator', '[1.6*(1-exp(-0.01/0.2))]', 'Denominator', '[1 -exp(-0.01/0.2)]', 'SampleTime', '0.01');
add_line(sys, pc.Outport(1), P(motor).Inport(1));                % duty -> 가상 모터
add_line(sys, P(motor).Outport(1), pc.Inport(8));                % rpm_meas
if nIn == 9, add_line(sys, P(motor).Outport(1), pc.Inport(9)); end   % rpm_min
outs = {'duty', 'target_out', 'pwm_en', 'stop'};
for k = 1:4
    tw = add_block('simulink/Sinks/To Workspace', [sys '/tw_' outs{k}], 'VariableName', ['o_' outs{k}], 'SaveFormat', 'Timeseries');
    add_line(sys, pc.Outport(k), P(tw).Inport(1));
end
tw = add_block('simulink/Sinks/To Workspace', [sys '/tw_rpm'], 'VariableName', 'o_rpm', 'SaveFormat', 'Timeseries'); add_line(sys, P(motor).Outport(1), P(tw).Inport(1));
bo = {'bt_cmd', 'bt_fault', 'reset_cmd'};
for k = 1:3
    tw = add_block('simulink/Sinks/To Workspace', [sys '/tw_' bo{k}], 'VariableName', ['o_' bo{k}], 'SaveFormat', 'Timeseries'); add_line(sys, pb.Outport(k), P(tw).Inport(1));
end
vref = pw([0 0; 5 60]); control_state = pw([0 0; 5 1]); hb_ok = pw([0 1]); init_done = pw([0 0; 0.1 1]);
for n = {'vref', 'control_state', 'hb_ok', 'init_done'}, assignin('base', n{1}, eval(n{1})); end
out = sim(sys, 'StopTime', num2str(T));
at = @(sig, tt) double(sig.Data(round(tt / Ts) + 1));

% ---- 시각별 기대값: [시각, 기대 target_rpm, 기대 참 rpm] ----
% 목표 RPM = min(지령, Vref 상한) / 120 x 160. 지령 90 -> 120 RPM, Vref 60 -> 상한 80 RPM
want = [ 0.5    0    0;     % 아직 프레임이 없음(bt_fault = 1)
         4.5  120  120;     % Vref를 받기 전이라 상한 없음
         7.0   80   80;     % Vref 60 상한
        11.5   80   80;
        13.0   80   80;     % 마지막 프레임(11.95) 후 0.3 s 만에 끊김 판정, 1 s Hold라 아직 80
        15.0    0    0;     % 감속을 마치고 정지
        16.5    0    0;     % 연결은 돌아왔지만 지령이 아직 90이라 재개하지 않음
        18.0    0    0;     % 지령 0
        20.5   80   80;     % 지령 90으로 재개
        21.8   80   80;
        24.0    0    0;     % S: 지령 0으로 감속하고 정지
        25.5    0    0;     % 잠금 중 D090은 무시
        28.5   80   80;     % D001로 해제한 뒤 D090으로 재개
        29.5   80   80];
want(:, 2:3) = want(:, 2:3) * 100/160;   % 위 기대값은 RPM_MAX 160 기준, 100으로 환산(2026-12-10)
n = size(want, 1); got = zeros(n, 2);
for k = 1:n, got(k, :) = [at(out.o_target_out, want(k, 1)), at(out.o_rpm, want(k, 1))]; end
disp(array2table([want(:, 1), want(:, 2), got(:, 1), want(:, 3), got(:, 2)], 'VariableNames', {'t_s', 'tgt_expect', 'tgt_got', 'rpm_expect', 'rpm_got'}));
ok = abs(got(:, 1) - want(:, 2)) < 2.5 & abs(got(:, 2) - want(:, 3)) < 4;
assert(all(ok), '목표 또는 속도가 기대와 다른 시각 %s (목표 허용 2.5 RPM, 속도 허용 4 RPM)', mat2str(want(~ok, 1)'));
% 끊김: 마지막 프레임(11.95 s) 후 0.3 s 뒤 bt_fault = 1, 복구 프레임(16.0 s)에서 0
assert(at(out.o_bt_fault, 0.1) == 1 && at(out.o_bt_fault, 1.1) == 0, '시작 직후 끊김(1) 또는 첫 프레임 후 해제(0)가 아니다');
assert(at(out.o_bt_fault, 12.2) == 0 && at(out.o_bt_fault, 12.3) == 1, '끊김 판정이 마지막 프레임 후 0.3 s가 아니다');
assert(at(out.o_bt_fault, 16.1) == 0, '연결이 돌아왔는데 bt_fault가 풀리지 않았다');
% Hold(1 s) 후 감속: 13.0 s까지 80이고 14.0 s 근처에서 내려가는 중
assert(at(out.o_target_out, 13.9) < 78 * 100/160 && at(out.o_target_out, 13.9) > 0, 'Hold 뒤 감속이 시작되지 않았다(13.9 s 목표 %.1f)', at(out.o_target_out, 13.9));
% 정지 래치: S(22.0~) 동안과 잠금 중 D090(23.0~25.95)에서 지령이 0, D001(26.0)로 풀림
assert(at(out.o_bt_cmd, 22.5) == 0 && at(out.o_bt_cmd, 24.5) == 0, 'S 이후 bt_cmd가 0이 아니다');
assert(at(out.o_bt_cmd, 26.2) == 1 && at(out.o_bt_cmd, 27.0) == 90, 'D001 해제 후 재개가 되지 않았다');
% 오류 해제: R 프레임(28.0 s) -> reset_cmd가 5스텝 켜짐(0.05 s), 그 뒤 0
assert(at(out.o_reset_cmd, 28.02) == 1 && at(out.o_reset_cmd, 28.1) == 0 && at(out.o_reset_cmd, 27.0) == 0, 'R 프레임에 대한 reset_cmd 동작이 다르다');
% 스톨 오검출 없음
assert(all(out.o_pwm_en.Data(round(0.2/Ts)+1 : end) == 1), '정상 시나리오 중 PWM 차단(스톨 오검출)이 일어났다');
close_system(sys, 0);
disp('check_bt_loop OK');

function f = mkFrame(spd, c)   % '$' + 속도 3자리 + 명령 + XOR 2자리(16진 대문자) + '\n'
body = [sprintf('%03d', spd) c];
x = uint8(0); for ch = body, x = bitxor(x, uint8(ch)); end
f = uint8(['$' body sprintf('%02X', x) 10]);
end
function u = pw(pairs)   % [시각 값; ...] -> 같은 시각 두 줄로 계단을 만든 [시각 값] (From Workspace용)
    u = [0 pairs(1, 2)];
    for k = 2:size(pairs, 1), u = [u; pairs(k, 1) pairs(k-1, 2); pairs(k, 1) pairs(k, 2)]; end %#ok<AGROW>
    u = [u; 30 pairs(end, 2)];
end
