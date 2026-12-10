classdef SimTest < matlab.unittest.TestCase
    % scripts/check_*.m (PC 시뮬레이션 검사)를 한 번에 돌린다. 스크립트가 error를 내면 실패.
    properties (TestParameter)
        script = SimTest.list();
    end

    methods (Static)
        function s = list()
            d = dir(fullfile(fileparts(fileparts(mfilename('fullpath'))), 'scripts', 'check_*.m'));
            s = cell2struct(fullfile({d.folder}, {d.name}), erase({d.name}, '.m'), 2);
        end
    end

    methods (Test)
        function check(testCase, script)
            here = pwd;
            testCase.addTeardown(@() cd(here));
            testCase.addTeardown(@() bdclose('all'));
            testCase.addTeardown(@() close('all', 'force'));
            runIsolated(script);
        end
    end
end

function runIsolated(p)
% 스크립트의 변수·clear가 시험 객체를 건드리지 않게 따로 실행
run(p);
end
