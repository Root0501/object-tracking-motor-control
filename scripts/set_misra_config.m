% otmc_top의 코드 생성 설정을 MISRA C:2023 권장값으로 바꾸고 저장한다 (docs/misra-check.md).
% 실행: matlab -batch "run('scripts/set_misra_config.m')"
root = fileparts(fileparts(mfilename('fullpath')));
load_system(fullfile(root, 'models', 'otmc_top.slx'));
want = {
    'CastingMode'                       'Standards'
    'ParenthesesLevel'                  'Maximum'
    'UtilityFuncGeneration'             'Shared location'
    'GenerateSharedConstants'           'off'
    'SuppressErrorStatus'               'on'
    'SuppressUnreachableDefaultCases'   'off'
    'EnableSignedLeftShifts'            'off'
    'EnableSignedRightShifts'           'off'
    'ProdShiftRightIntArith'            'off'
    'UseDivisionForNetSlopeComputation' 'on'
    'EnableRuntimeRecursion'            'off'
    'CompileTimeRecursionLimit'         0
    'CodeReplacementLibrary'            'None'
    'SignalInfNanChecking'              'warning'
    'MATLABFcnDesc'                     'on'
    'AssertControl'                     'DisableAll'
    };
for k = 1:size(want, 1)
    [name, value] = want{k, :};
    before = get_param('otmc_top', name);
    try
        set_param('otmc_top', name, value);
    catch e
        fprintf('실패 %-34s %s\n', name, e.message);
        continue
    end
    fprintf('%-34s %s -> %s\n', name, string(before), string(get_param('otmc_top', name)));
end
save_system('otmc_top');
close_system('otmc_top');
