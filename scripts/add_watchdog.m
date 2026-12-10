% R-SAF-04: otmc_top에 독립 워치독(IWDG)을 넣고 저장한다. 제어 스텝이 약 100 ms 동안 안 돌면 보드가 리셋된다.
% STM32 블록셋에 워치독 블록이 없어 코드 삽입 블록(System Outputs)으로 레지스터를 직접 쓴다. .ioc는 바꾸지 않는다.
% 실행: matlab -batch "run('scripts/add_watchdog.m')"  (다시 실행해도 같은 결과)
root = fileparts(fileparts(mfilename('fullpath')));
bdclose('all');
load_system('custcode');
load_system(fullfile(root, 'models', 'otmc_top.slx'));
mdl = 'otmc_top';

blk = [mdl '/Watchdog'];
if getSimulinkBlockHandle(blk) > 0, delete_block(blk); end
pos = get_param(find_system(mdl, 'SearchDepth', 1, 'Type', 'block'), 'Position');
y = max(cellfun(@(p) p(4), pos)) + 60;
add_block('custcode/System Outputs', blk, 'Position', [40 y 140 y + 40]);
% 첫 스텝에서 켠다(초기화가 길어도 영향 없음). LSI 32 kHz/32 = 1 kHz, 100카운트 = 100 ms (LSI 17~47 kHz면 68~188 ms)
set_param(blk, 'RTWdata', struct('TLCFile', 'custcode', 'Location', 'System Outputs Function', ...
    'Top', '', 'Middle', '', 'Bottom', strjoin({ ...
    '{'
    '  static uint8_T wd_on = 0U;'
    '  if (wd_on == 0U) {'
    '    IWDG->KR = 0xCCCCU;   /* start (LSI on) */'
    '    IWDG->KR = 0x5555U;   /* unlock PR, RLR */'
    '    IWDG->PR = 3U;        /* /32 */'
    '    IWDG->RLR = 99U;'
    '    wd_on = 1U;'
    '  }'
    '  IWDG->KR = 0xAAAAU;     /* refresh */'
    '}'}', newline)));

inc = '#include "stm32f4xx.h"';
src = get_param(mdl, 'CustomSourceCode');
if ~contains(src, inc), set_param(mdl, 'CustomSourceCode', strtrim([src newline inc])); end
save_system(mdl);
disp('otmc_top에 Watchdog 추가');
