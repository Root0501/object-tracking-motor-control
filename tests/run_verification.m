function results = run_verification(port, opt)
% 검증 자동화: PC 시뮬레이션 검사 + 보드 시험을 돌리고 결과 보고서를 work/verification에 남긴다.
%   run_verification                      PC 검사만 (check_*.m)
%   run_verification("COM4")              + 보드 시험. 폰 버튼은 안내에 따라 직접 누름 (MATLAB 명령창에서)
%   run_verification("COM4", Stim="COM7") 명령도 PC가 보냄 (HC-05에 이어진 COM 포트가 있을 때)
%   run_verification(..., Pi="pi@주소")   CAN 프레임도 ssh로 자동 송신 (암호 없는 ssh 설정 필요)
%   run_verification("COM4", Only="latch") 이름에 해당 글자가 든 보드 시험만
%   run_verification("COM4", Only=["btLoss" "canCap"])  여러 개 (통과한 시험은 빼고 다시 할 때)
%   run_verification("selftest")          보드 없이 판정 코드 자체를 확인
% 주의: 보드 시험은 반드시 바퀴를 띄우고 한다.
arguments
    port (1,1) string = ""
    opt.Stim (1,1) string = ""
    opt.Pi (1,1) string = ""
    opt.Only (1,:) string = ""
    opt.Mutate (1,1) string = ""
end
root = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(root, 'tests'), fullfile(root, 'scripts'));
if port == "selftest", selftest(); return, end

import matlab.unittest.TestSuite
if port == ""
    suite = TestSuite.fromClass(?SimTest);
else
    if port ~= "fake" && all(opt.Only == "")
        suite = [TestSuite.fromClass(?SimTest), TestSuite.fromClass(?BoardTest)];
    else
        suite = TestSuite.fromClass(?BoardTest);
    end
    if any(opt.Only ~= "")
        suite = suite(contains({suite.Name}, opt.Only));
    elseif port ~= "fake"
        suite = suite(~contains({suite.Name}, ["timing" "watchdog"]));   % 시험용 모델이 필요해 Only로만
    end
    opt.Port = port;
    bench = Bench(opt);
    setappdata(0, 'otmcBench', bench);
    cleanup = onCleanup(@() rmappdata(0, 'otmcBench'));
    if bench.Mode ~= "fake"
        assert(strcmpi(input('바퀴가 모두 바닥에서 떠 있나요? (y/n) ', 's'), 'y'), '바퀴를 띄운 뒤 다시 실행하세요');
    end
end

runner = matlab.unittest.TestRunner.withTextOutput;
results = runner.run(suite);
if port ~= "fake"
    report(root, results, port);
end
end

function report(root, results, port)
folder = fullfile(root, 'work', 'verification');
if ~isfolder(folder), mkdir(folder); end
stamp = string(datetime('now', 'Format', 'yyyyMMdd_HHmmss'));
notes = containers.Map();
if port ~= ""
    bench = getappdata(0, 'otmcBench');
    notes = bench.Notes;
    raw = bench.Raw;
    save(fullfile(folder, "raw_" + stamp + ".mat"), 'raw');
end
fid = fopen(fullfile(folder, "report_" + stamp + ".md"), 'w', 'n', 'UTF-8');
fprintf(fid, '# 검증 보고서 %s\n\n| 시험 | 요구 | 결과 | 측정 |\n| --- | --- | --- | --- |\n', stamp);
for r = results
    name = extractAfter(r.Name, '/');
    req = regexp(name, '(SPD|CAN|BT|SAF|HMI|RUN)(\d\d)', 'tokens');
    req = strjoin(cellfun(@(c) ['R-' c{1} '-' c{2}], req, 'UniformOutput', false), ', ');
    state = '통과';
    if r.Failed, state = '**실패**'; elseif r.Incomplete, state = '건너뜀'; end
    note = '';
    if isKey(notes, name), note = notes(name); end
    fprintf(fid, '| %s | %s | %s | %s |\n', name, req, state, note);
end
fclose(fid);
fprintf('\n통과 %d, 실패 %d, 건너뜀 %d\n보고서: %s\n', nnz([results.Passed]), nnz([results.Failed]), ...
    nnz([results.Incomplete] & ~[results.Failed]), fullfile(folder, "report_" + stamp + ".md"));
end

function selftest()
% 0) 자동 모드가 보내는 명령 바이트가 사양(docs/bt-command-spec.md)과 같은지
want = ["D000" "$000D74"; "D075" "$075D76"; "D120" "$120D77"; "S" "$000S63"; "R" "$000R62"];
for k = 1:size(want, 1)
    assert(isequal(Bench.frame(want(k, 1)), uint8([char(want(k, 2)) newline])), '명령 프레임이 사양과 다름: %s', want(k, 1));
end
% 1) 설계대로 동작하는 가상 차량에서는 모두 통과해야 하고
% 2) 일부러 틀리게 만든 가상 차량에서는 해당 시험이 실패해야 한다(판정이 실제로 잡는지)
r = run_verification("fake");
assert(all([r.Passed]), '가상 차량(정상)에서 실패한 시험이 있음');
cases = ["resumeNoZero" "btLoss"; "holdNoResume" "holdResume"; "jitter" "timing"; "noLock" "stopLock"; "acceptBad" "badFrame"; ...
    "noZeroAfterReset" "latch"; "noZeroAfterReset" "watchdog"; "acceptAny" "canCap"; "forgetCap" "canCap"];
for k = 1:size(cases, 1)
    r = run_verification("fake", Mutate=cases(k, 1), Only=cases(k, 2));
    assert(any([r.Failed]), '결함 "%s"를 %s 시험이 못 잡음', cases(k, 1), cases(k, 2));
end
disp('run_verification selftest OK');
end
