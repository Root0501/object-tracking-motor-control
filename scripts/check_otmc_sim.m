% otmc_sim 시나리오를 돌리고 상태 전이를 단언으로 확인한다. 실패하면 error.
proj = openProject(fullfile(fileparts(fileparts(mfilename('fullpath'))), 'otmc.prj'));
o = sim('ref_otmc_sim');
outNames = {'mode', 'fault_code', 'rpm_target', 'v_meas_rpm'};  % otmc_sim의 Outport 순서
y = @(n) o.yout{find(strcmp(outNames, n))}.Values;
at = @(n, t) interp1(y(n).Time, double(y(n).Data), t, 'previous');
k = 160/120;  % RPM_MAX/120 (임시값 160)

%        시각  신호            기대값
chk = {  0.05, 'mode',        0     % Init
         2,    'mode',        1     % User, control_state=0
         2,    'rpm_target',  100*k % 제한 없음
         3.1,  'mode',        3     % Speed 진입 직후 V가 Vref(60)보다 큼 -> 과속
         5.2,  'rpm_target',  0     % STOP 명령 최우선
         7,    'mode',        2     % 정속 이하
         7,    'rpm_target',  60*k
         10.5, 'rpm_target',  90*k  % 잘못된 Vref(77)는 무시
         12.2, 'mode',        3     % Vref 30으로 변경 -> 과속
         12.2, 'rpm_target',  30*k
         13.5, 'rpm_target',  30*k  % 하트비트 두절, 정책 0 = 마지막 Vref 유지
         15,   'mode',        2
         16.5, 'mode',        4     % BT 끊김
         16.5, 'fault_code',  1
         17.2, 'mode',        4     % 링크 복구돼도 중립 입력 전엔 유지
         18.9, 'mode',        2     % 정지 + 중립 + 정상 -> User 복귀 후 control_state=1이라 바로 Speed
         18.9, 'fault_code',  0
         21,   'mode',        1     % control_state=0
         24.5, 'mode',        4     % 스톨
         24.5, 'fault_code',  3
         25.5, 'mode',        4
         29,   'mode',        1};
for i = 1:size(chk, 1)
    v = at(chk{i,2}, chk{i,1});
    assert(abs(v - chk{i,3}) < 1e-6, 't=%g %s: 기대 %g, 실제 %g', chk{i,1}, chk{i,2}, chk{i,3}, v);
end
disp('ref_otmc_sim OK');
