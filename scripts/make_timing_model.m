% RUN-01 측정용 모델을 만든다: otmc_top을 복사해 models/experiments/otmc_timing.slx로 저장하고,
% DWT 사이클 카운터로 잰 "한 스텝 실행 시간"과 "스텝 간격"을 19바이트 로그의 cnt_fl, cnt_rr 자리에 싣는다(CPU 사이클, 84 MHz).
% otmc_top은 바꾸지 않는다. otmc_top을 고친 뒤에는 다시 실행해서 새로 만든다.
% 실행: matlab -batch "run('scripts/make_timing_model.m')"  -> otmc_timing을 열어 빌드해 올리고, 측정 뒤에는 otmc_top을 다시 올린다.
root = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(root, 'models'));
bdclose('all');
load_system('custcode');
load_system(fullfile(root, 'models', 'otmc_top.slx'));
save_system('otmc_top', fullfile(root, 'models', 'experiments', 'otmc_timing.slx'));
mdl = 'otmc_timing';

names = ["t_exec" "t_period"];
src = ["Encoder_FL/1" "Encoder_RR/1"];
for k = 1:2
    port = "Byte Pack/" + (9 + k);
    delete_line(mdl, src(k), port);
    add_block('simulink/Signal Routing/Data Store Memory', mdl + "/DSM_" + names(k), 'DataStoreName', names(k), ...
        'OutDataTypeStr', 'uint32', 'InitialValue', '0', 'StateStorageClass', 'ExportedGlobal', 'Position', [40 900+60*k 140 930+60*k]);
    add_block('simulink/Signal Routing/Data Store Read', mdl + "/Read_" + names(k), 'DataStoreName', names(k), ...
        'Position', [200 900+60*k 300 930+60*k]);
    add_line(mdl, "Read_" + names(k) + "/1", port, 'autorouting', 'on');
end

add_block('custcode/System Outputs', mdl + "/Timing", 'Position', [360 960 460 1000]);
code = struct('TLCFile', 'custcode', 'Location', 'System Outputs Function', ...
    'Top', 'uint32_t t_start;', ...
    'Middle', strjoin({ ...
        '{'
        '  static uint32_t prev;'
        '  if ((DWT->CTRL & DWT_CTRL_CYCCNTENA_Msk) == 0U) {'
        '    CoreDebug->DEMCR |= CoreDebug_DEMCR_TRCENA_Msk;'
        '    DWT->CTRL |= DWT_CTRL_CYCCNTENA_Msk;'
        '  }'
        '  t_start = DWT->CYCCNT;'
        '  t_period = t_start - prev;'
        '  prev = t_start;'
        '}'}', newline), ...
    'Bottom', 't_exec = DWT->CYCCNT - t_start;');
set_param(mdl + "/Timing", 'RTWdata', code);
set_param(mdl, 'CustomSourceCode', '#include "stm32f4xx.h"');
save_system(mdl);
disp("저장: models/experiments/otmc_timing.slx");
