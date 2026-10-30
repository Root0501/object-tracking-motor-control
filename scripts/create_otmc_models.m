% data/otmc.sldd, models/otmc_ctrl.slx, models/otmc_sim.slx 를 새로 만든다 (재실행 가능, 기존 파일 덮어씀).
% 내부 속도 단위: Vref/bt_target는 0..120 척도, rpm = 척도 * RPM_MAX / 120.
root = fileparts(fileparts(mfilename('fullpath')));
proj = openProject(fullfile(root, 'otmc.prj'));
bdclose all
if ~isfolder(fullfile(root, 'data')), mkdir(fullfile(root, 'data')); end
if ~isfolder(fullfile(root, 'models', 'reference')), mkdir(fullfile(root, 'models', 'reference')); end
if ~any(strcmp({proj.ProjectPath.File}, fullfile(root, 'data'))), addPath(proj, fullfile(root, 'data')); end

Ts = 0.01;
tau = 0.3;  % 시뮬 전용 모터 1차 지연 (실측 전 임시값)

%% 1) 데이터 딕셔너리
ddFile = fullfile(root, 'data', 'otmc.sldd');
if isfile(ddFile), Simulink.data.dictionary.closeAll('-discard'); delete(ddFile); end
dd = Simulink.data.dictionary.create(ddFile);
sec = getSection(dd, 'Design Data');
addParam(sec, 'TS',             Ts,  'double', '제어 주기 [s]');
addParam(sec, 'RPM_MAX',        160, 'double', 'TBD: 척도 120에 대응하는 RPM. 부하 실측 후 확정 (160은 무부하 공칭)');
addParam(sec, 'SPEED_MAX',      120, 'double', '척도 상한 (확정)');
addParam(sec, 'DELTA_V',        5,   'double', 'TBD: 과속 진입 히스테리시스 [척도]');
addParam(sec, 'V_TOL',          1,   'double', 'TBD: 과속 해제 허용 오차 [척도]. 지령으로 수렴하는 V가 Vref를 정확히 못 넘기 때문에 추가');
addParam(sec, 'V_STOP_EPS',     0.5, 'double', 'TBD: 정지/중립 판정 문턱 [척도]');
addParam(sec, 'SAFE_CAP',       30,  'double', 'TBD: 하트비트 두절 시 안전 상한 [척도] (HB_LOSS_POLICY=1일 때)');
addParam(sec, 'HB_LOSS_POLICY', 0,   'uint8',  'TBD(결정 필요): 0=마지막 Vref 유지, 1=SAFE_CAP 적용');
saveChanges(dd); close(dd);

%% 2) 제어 모델
m = 'ref_otmc_ctrl';
new_system(m);
set_param(m, 'DataDictionary', 'otmc.sldd', 'Solver', 'FixedStepDiscrete', 'FixedStep', 'TS');

in = {'control_state','uint8'; 'vref','uint8'; 'hb_ok','boolean'; 'bt_link_ok','boolean'; ...
      'bt_stop','boolean'; 'bt_target','double'; 'v_meas_rpm','double'; 'stall','boolean'; 'init_done','boolean'};
for i = 1:size(in,1)
    add_block('simulink/Sources/In1', [m '/' in{i,1}], 'Position', [20 30+45*i 50 44+45*i], ...
        'OutDataTypeStr', in{i,2});
end
add_block('simulink/Math Operations/Gain', [m '/rpm2scale'], 'Gain', '120/RPM_MAX', 'Position', [140 30+45*7 190 44+45*7]);
add_block('simulink/Math Operations/Gain', [m '/scale2rpm'], 'Gain', 'RPM_MAX/120', 'Position', [620 60 670 90]);
add_block('sflib/Chart', [m '/ModeLogic'], 'Position', [300 40 500 460]);
out = {'rpm_target','drive_en','mode','fault_code'};
for i = 1:numel(out)
    add_block('simulink/Sinks/Out1', [m '/' out{i}], 'Position', [760 30+45*i 790 44+45*i]);
end
buildChart(find(sfroot, '-isa', 'Stateflow.Chart', 'Path', [m '/ModeLogic']));

% 챠트 입력 순서 = buildChart의 Input 선언 순서
chIn = {'control_state','vref','hb_ok','bt_link_ok','bt_stop','bt_target','v_meas','stall','init_done'};
for i = 1:numel(chIn)
    if strcmp(chIn{i}, 'v_meas')
        add_line(m, 'v_meas_rpm/1', 'rpm2scale/1');
        add_line(m, 'rpm2scale/1',  sprintf('ModeLogic/%d', i));
    else
        add_line(m, [chIn{i} '/1'], sprintf('ModeLogic/%d', i));
    end
end
% 챠트 출력 순서: v_target, drive_en, mode, fault_code
add_line(m, 'ModeLogic/1', 'scale2rpm/1');
add_line(m, 'scale2rpm/1', 'rpm_target/1');
for i = 2:4, add_line(m, sprintf('ModeLogic/%d', i), [out{i} '/1']); end
save_system(m, fullfile(root, 'models', 'reference', 'ref_otmc_ctrl.slx'));

%% 3) 시뮬 모델: 시나리오 입력 + 모터 1차 지연 플랜트 (PID는 아직 없음)
s = 'ref_otmc_sim';
new_system(s);
set_param(s, 'DataDictionary', 'otmc.sldd', 'Solver', 'FixedStepDiscrete', 'FixedStep', 'TS', 'StopTime', '30', ...
    'SaveOutput', 'on', 'SaveFormat', 'Dataset');
add_block('simulink/Ports & Subsystems/Model', [s '/ctrl'], 'ModelName', 'ref_otmc_ctrl', 'Position', [400 40 520 460]);

% 구간 상수 시나리오 [시간 값]: 같은 시간을 두 번 써서 계단 변화를 만든다
scn = {
    'control_state', 'uint8',   [0 0; 3 0; 3 1; 20 1; 20 0; 30 0]
    'vref',          'uint8',   [0 60; 8 60; 8 90; 10 90; 10 77; 11 77; 11 90; 12 90; 12 30; 30 30]
    'hb_ok',         'boolean', [0 1; 13 1; 13 0; 14 0; 14 1; 30 1]
    'bt_link_ok',    'boolean', [0 1; 16 1; 16 0; 17 0; 17 1; 30 1]
    'bt_stop',       'boolean', [0 0; 5 0; 5 1; 5.5 1; 5.5 0; 30 0]
    'bt_target',     'double',  [0 0; 1 0; 1 100; 17.5 100; 17.5 0; 19 0; 19 100; 26 100; 26 0; 28 0; 28 100; 30 100]
    'v_meas_rpm',    '',        []
    'stall',         'boolean', [0 0; 24 0; 24 1; 25 1; 25 0; 30 0]
    'init_done',     'boolean', [0 0; 0.1 0; 0.1 1; 30 1]};
for i = 1:size(scn,1)
    if isempty(scn{i,3}), continue; end
    % From Workspace의 행렬 입력은 double만 가능하므로 뒤에서 형 변환
    add_block('simulink/Sources/From Workspace', [s '/' scn{i,1}], 'VariableName', mat2str(scn{i,3}), ...
        'SampleTime', 'TS', 'Interpolate', 'off', ...
        'OutputAfterFinalValue', 'Holding final value', 'Position', [100 30+45*i 200 50+45*i]);
    add_block('simulink/Signal Attributes/Data Type Conversion', [s '/' scn{i,1} '_t'], ...
        'OutDataTypeStr', scn{i,2}, 'Position', [260 30+45*i 310 50+45*i]);
    add_line(s, [scn{i,1} '/1'], [scn{i,1} '_t/1']);
    add_line(s, [scn{i,1} '_t/1'], sprintf('ctrl/%d', i));
end

a = exp(-Ts/tau);
add_block('simulink/Signal Attributes/Data Type Conversion', [s '/en2dbl'], 'OutDataTypeStr', 'double', 'Position', [570 130 620 160]);
add_block('simulink/Math Operations/Product', [s '/gate'], 'Position', [660 100 690 150]);
add_block('simulink/Discrete/Discrete Transfer Fcn', [s '/motor'], 'Numerator', sprintf('[%.12g]', 1-a), ...
    'Denominator', sprintf('[1 %.12g]', -a), 'SampleTime', 'TS', 'Position', [730 100 830 150]);
add_line(s, 'ctrl/2', 'en2dbl/1');
add_line(s, 'ctrl/1', 'gate/1');
add_line(s, 'en2dbl/1', 'gate/2');
add_line(s, 'gate/1', 'motor/1');
add_line(s, 'motor/1', 'ctrl/7');  % 피드백: 엔코더 속도 = 모터 응답

so = {'mode', 3; 'fault_code', 4; 'rpm_target', 1; 'v_meas_rpm', 0};
for i = 1:size(so,1)
    add_block('simulink/Sinks/Out1', [s '/' so{i,1}], 'Position', [900 30+45*i 930 44+45*i]);
    if so{i,2} > 0
        add_line(s, sprintf('ctrl/%d', so{i,2}), [so{i,1} '/1']);
    else
        add_line(s, 'motor/1', [so{i,1} '/1']);
    end
end
save_system(s, fullfile(root, 'models', 'reference', 'ref_otmc_sim.slx'));
close_system(s, 0); close_system(m, 0);

%% 4) 프로젝트에 등록
for f = [dir(fullfile(root, 'data', '*.sldd')); dir(fullfile(root, 'models', 'reference', '*.slx'))]'
    p = fullfile(f.folder, f.name);
    if ~any(strcmp({proj.Files.Path}, p)), addFile(proj, p); end
end
disp('done');

%% 로컬 함수
function addParam(sec, name, val, type, desc)
    p = Simulink.Parameter(val);
    p.DataType = type;
    p.Description = desc;
    addEntry(sec, name, p);
end

function addData(ch, name, scope, type, init)
    d = Stateflow.Data(ch);
    d.Name = name;
    d.Scope = scope;
    d.DataType = type;
    if nargin > 4, d.Props.InitialValue = init; end
end

function t = addTr(parent, src, dst, label)
    t = Stateflow.Transition(parent);
    if isempty(src)  % 기본 전이: 대상 상태 위쪽에서 시작
        % 순서 중요: SourceEndpoint를 Destination보다 먼저 줘야 부모가 상위 상태로 유지됨
        t.SourceEndpoint = dst.Position(1:2) + [dst.Position(3)/2, -25];
        t.Destination = dst;
        t.DestinationOClock = 0;
    else
        t.Source = src;
        t.Destination = dst;
    end
    if nargin > 3, t.LabelString = label; end
end

function buildChart(ch)
    ch.ActionLanguage = 'MATLAB';  % C 액션 언어는 if 문을 지원하지 않음
    inputs = {'control_state','uint8'; 'vref','uint8'; 'hb_ok','boolean'; 'bt_link_ok','boolean'; ...
              'bt_stop','boolean'; 'bt_target','double'; 'v_meas','double'; 'stall','boolean'; 'init_done','boolean'};
    for i = 1:size(inputs,1), addData(ch, inputs{i,1}, 'Input', inputs{i,2}); end
    addData(ch, 'v_target',   'Output', 'double');
    addData(ch, 'drive_en',   'Output', 'boolean');
    addData(ch, 'mode',       'Output', 'uint8');   % 0 Init, 1 User, 2 Speed정속, 3 Speed과속, 4 SafeStop
    addData(ch, 'fault_code', 'Output', 'uint8');   % 0 없음, 1 BT 끊김/타임아웃, 3 스톨
    addData(ch, 'vref_lat',   'Local',  'double', '120');
    addData(ch, 'vref_eff',   'Local',  'double', '120');
    for n = {'SPEED_MAX','DELTA_V','V_TOL','V_STOP_EPS','SAFE_CAP'}, addData(ch, n{1}, 'Parameter', 'double'); end
    addData(ch, 'HB_LOSS_POLICY', 'Parameter', 'uint8');

    nl = newline;
    stopCmd = 'if bt_stop, v_target = 0; end';  % STOP 명령 최우선
    clampUser  = ['v_target = min(max(bt_target, 0), SPEED_MAX);' nl stopCmd];
    clampSpeed = ['v_target = min(max(bt_target, 0), vref_eff);' nl stopCmd];

    init = Stateflow.State(ch);
    init.Position = [40 40 250 90];
    init.LabelString = ['Init' nl 'en: mode = 0; drive_en = false; v_target = 0; fault_code = 0;'];

    user = Stateflow.State(ch);
    user.Position = [40 220 250 120];
    user.LabelString = ['User_Control' nl 'en,du:' nl 'mode = 1; drive_en = true;' nl clampUser];

    speed = Stateflow.State(ch);
    speed.Position = [380 30 460 420];
    speed.LabelString = ['Speed_Control' nl 'en,du:' nl ...
        'if any(vref == [30 60 90 120]), vref_lat = double(vref); end' nl ...
        'vref_eff = vref_lat;' nl ...
        'if ~hb_ok && HB_LOSS_POLICY == 1, vref_eff = min(vref_eff, SAFE_CAP); end' nl ...
        'drive_en = true;' nl clampSpeed];

    norm = Stateflow.State(speed);
    norm.Position = [410 260 190 60];
    norm.LabelString = ['Normal' nl 'en: mode = 2;'];

    over = Stateflow.State(speed);
    over.Position = [410 360 190 60];
    over.LabelString = ['Over' nl 'en: mode = 3;'];

    stop = Stateflow.State(ch);
    stop.Position = [40 420 250 100];
    stop.LabelString = ['Safe_Stop' nl 'en: mode = 4; drive_en = false; v_target = 0;'];

    addTr(ch, [], init);
    addTr(speed, [], norm);
    addTr(ch, init, user, '[init_done]');
    addTr(ch, user,  speed, '[control_state == 1 && bt_link_ok && ~stall]');
    addTr(ch, speed, user,  '[control_state == 0 && bt_link_ok && ~stall]');
    addTr(speed, norm, over, '[v_meas > vref_eff + DELTA_V]');
    addTr(speed, over, norm, '[v_meas <= vref_eff + V_TOL]');
    fault = '[~bt_link_ok || stall]{fault_code = uint8(1 + 2*double(stall));}';  % 1=BT 끊김, 3=스톨(우선)
    addTr(ch, user,  stop, fault);
    addTr(ch, speed, stop, fault);
    addTr(ch, stop, user, ...
        '[bt_link_ok && ~stall && v_meas < V_STOP_EPS && bt_target < V_STOP_EPS]{fault_code = 0;}');
end
