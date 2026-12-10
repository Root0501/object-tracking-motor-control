% R-SAF-04 시험용 모델: otmc_top(워치독 포함)을 복사해 models/experiments/otmc_wdtest.slx로 저장하고,
% 모터가 3 s 돌면(FL 듀티 20 % 초과) 제어 스텝이 일부러 멈추게 한다. 워치독 리셋으로 켜진 뒤에는 멈추지 않는다.
% 보드 리셋 버튼을 누르면 다시 장전된다. 시험 뒤에는 반드시 otmc_top을 다시 올린다.
% 실행: matlab -batch "run('scripts/make_watchdog_test.m')" -> otmc_wdtest 빌드·업로드 -> run_verification("COM4", Only="watchdog")
root = fileparts(fileparts(mfilename('fullpath')));
bdclose('all');
load_system('custcode');
load_system(fullfile(root, 'models', 'otmc_top.slx'));
save_system('otmc_top', fullfile(root, 'models', 'experiments', 'otmc_wdtest.slx'));
mdl = 'otmc_wdtest';

add_block('custcode/System Outputs', [mdl '/HangTest'], 'Position', [200 1200 300 1240]);
set_param([mdl '/HangTest'], 'RTWdata', struct('TLCFile', 'custcode', 'Location', 'System Outputs Function', ...
    'Top', '', 'Bottom', '', 'Middle', strjoin({ ...
    '{'
    '  static uint32_T n = 0U;'
    '  static uint8_T first = 1U;'
    '  static uint8_T woke = 0U;'
    '  if (first != 0U) {'
    '    woke = (uint8_T)((RCC->CSR & RCC_CSR_IWDGRSTF) != 0U);'
    '    RCC->CSR |= RCC_CSR_RMVF;   /* clear reset flags so the reset button re-arms */'
    '    first = 0U;'
    '  }'
    '  n = (TIM1->CCR1 > (TIM1->ARR / 5U)) ? (n + 1U) : 0U;'
    '  if ((woke == 0U) && (n >= 300U)) {'
    '    for (;;) { __NOP(); }       /* hang on purpose */'
    '  }'
    '}'}', newline)));
save_system(mdl);
disp('저장: models/experiments/otmc_wdtest.slx');
