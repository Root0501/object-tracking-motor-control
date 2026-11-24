% 엔코더 두 개 -> rpm_meas 변환(RpmMeas)을 시험한다. 설계: docs/rpm-meas-design.md 3절.
% 시험 대상: models/rpm_meas.slx 안의 최상위 서브시스템 RpmMeas (근호 님이 만든 것).
%   입력 1 cnt_fl, 2 cnt_rr (uint32) -> 출력 1 rpm_meas, 2 rpm_min, 3 rpm_fl, 4 rpm_rr (double, 바퀴 RPM)
% 원본 모델은 건드리지 않는다. 실행: matlab -batch "run('scripts/check_rpm_meas.m')"
% (다른 모델을 시험하려면 실행 전에 rpmMdlPath 변수에 .slx 경로를 넣는다.)
root = fileparts(fileparts(mfilename('fullpath')));
if exist('rpmMdlPath', 'var'), userMdl = rpmMdlPath; else, userMdl = fullfile(root, 'models', 'rpm_meas.slx'); end
assert(isfile(userMdl), '시험 대상이 없다: %s (서브시스템 RpmMeas를 만든 뒤 다시 실행한다)', userMdl);
[~, mdl] = fileparts(userMdl);
load_system(userMdl);
src = [mdl '/RpmMeas'];
assert(~isempty(find_system(mdl, 'SearchDepth', 1, 'Name', 'RpmMeas')), '%s 최상위에 RpmMeas 서브시스템이 없다', mdl);

% 포트 이름과 순서 확인
inNames = {'cnt_fl', 'cnt_rr'};
outNames = {'rpm_meas', 'rpm_min', 'rpm_fl', 'rpm_rr'};
assert(isequal(portNames(src, 'Inport'), inNames), '입력 포트가 {cnt_fl, cnt_rr} 순서가 아니다');
assert(isequal(portNames(src, 'Outport'), outNames), '출력 포트가 {rpm_meas, rpm_min, rpm_fl, rpm_rr} 순서가 아니다');

% 시험 입력: 스텝마다 카운트 증가량 d를 정하고 카운터를 만든다(FL은 16비트, RR은 32비트로 순환).
% 시험점(설계 3절): d = +-64(100 RPM), +-102(약 159.4 RPM), +16(25 RPM), 3(4.7 RPM),
% 한 바퀴만 정지(rpm_min = 0), 카운터 순환 경계(FL 65536 위아래, RR 0 위아래).
Ts = 0.01;
dfl = [0 64 102 3 -3 0 16 -64 0 40 0 30000 30000 5000 1000 -1000 -5000 -30000 -30000 -30000];
drr = -dfl;  drr(9) = -64; drr(10) = 0;   % 9, 10번 스텝은 한쪽만 움직여 평균과 min을 구분
cntFl = mod(cumsum(dfl), 65536);
cntRr = mod(cumsum(drr), 2^32);
N = numel(dfl);
t = (0:N-1)' * Ts;
fprintf('FL이 16비트 경계를 넘은 횟수 %d, RR이 0 경계를 넘은 횟수 %d\n', ...
    sum(abs(diff(floor(cumsum(dfl) / 65536))) > 0), sum(abs(diff(floor(cumsum(drr) / 2^32))) > 0));

% 시험 모델: From Workspace -> uint32 -> RpmMeas -> To Workspace 4개
sys = 'rm_chk';
if bdIsLoaded(sys), close_system(sys, 0); end
new_system(sys);
set_param(sys, 'SolverType', 'Fixed-step', 'Solver', 'FixedStepDiscrete', 'FixedStep', num2str(Ts));
add_block(src, [sys '/RpmMeas']);
ph = get_param([sys '/RpmMeas'], 'PortHandles');
data = {[t cntFl(:)], [t cntRr(:)]};
for i = 1:2
    nm = ['cnt_in' num2str(i)]; assignin('base', nm, data{i});
    b = add_block('simulink/Sources/From Workspace', [sys '/fw' num2str(i)], 'VariableName', nm, 'Interpolate', 'off', ...
        'OutputAfterFinalValue', 'Holding final value', 'SampleTime', num2str(Ts), 'Position', [20 40+80*i 100 70+80*i]);
    c = add_block('simulink/Signal Attributes/Data Type Conversion', [sys '/dtc' num2str(i)], 'OutDataTypeStr', 'uint32', ...
        'Position', [140 40+80*i 200 70+80*i]);
    add_line(sys, get_param(b, 'PortHandles').Outport(1), get_param(c, 'PortHandles').Inport(1));
    add_line(sys, get_param(c, 'PortHandles').Outport(1), ph.Inport(i));
end
for i = 1:4
    tw = add_block('simulink/Sinks/To Workspace', [sys '/tw' num2str(i)], 'VariableName', [outNames{i} '_out'], ...
        'SaveFormat', 'Array', 'Position', [400 20+60*i 470 50+60*i]);
    add_line(sys, ph.Outport(i), get_param(tw, 'PortHandles').Inport(1));
end
out = sim(sys, 'StopTime', num2str((N-1) * Ts));
got = zeros(N, 4);
for i = 1:4
    g = out.([outNames{i} '_out']);
    assert(numel(g) == N, '%s 출력 점 수가 %d개가 아니라 %d개다', outNames{i}, N, numel(g));
    got(:, i) = g(:);
end
close_system(sys, 0);

% 기대값: 카운트 1개 = 60/(3840*Ts) = 1.5625 RPM, FL은 +, RR은 - (전진 양수)
k = 60 / (3840 * Ts);
fl = dfl(:) * k;
rr = -drr(:) * k;
want = [(fl + rr) / 2, min(fl, rr), fl, rr];
err = abs(got - want);
bad = find(any(err > 1e-9, 2));
fprintf('%-4s %8s %8s | %9s %9s %9s %9s\n', '스텝', 'd_fl', 'd_rr', outNames{:});
for n = [2 3 4 7 9 10 12 13 14 15]
    fprintf('%-4d %8d %8d | %9.4f %9.4f %9.4f %9.4f\n', n, dfl(n), drr(n), got(n, :));
end
if isempty(bad)
    fprintf('통과: %d스텝 x 4출력이 기대값과 1e-9 안에서 일치한다.\n', N);
else
    for n = bad(:)'
        fprintf('불일치 스텝 %d: d_fl=%d d_rr=%d, 기대 %s, 실제 %s\n', n, dfl(n), drr(n), mat2str(want(n, :), 5), mat2str(got(n, :), 5));
    end
    error('check_rpm_meas:fail', '%d개 스텝이 기대값과 다르다', numel(bad));
end

function names = portNames(sub, type)
% 서브시스템 안의 Inport/Outport 이름을 포트 번호 순서로 돌려준다.
b = find_system(sub, 'SearchDepth', 1, 'BlockType', type);
p = cellfun(@(x) str2double(get_param(x, 'Port')), b);
[~, i] = sort(p);
names = cellstr(get_param(b(i), 'Name'))';
end
