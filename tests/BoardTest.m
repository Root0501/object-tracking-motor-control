classdef BoardTest < matlab.unittest.TestCase
    % 실물 보드(otmc_top) 시험. 이름 끝의 SPD05 등은 docs/requirements-traceability.md의 요구 번호.
    % 시간은 보드 로그(100 Hz)의 프레임 수로 잰다. run_verification으로 실행한다.
    properties
        bench
        k = Bench.RpmMax / 120   % 지령(척도) 1당 RPM
    end

    methods (TestClassSetup)
        function connect(testCase)
            testCase.bench = getappdata(0, 'otmcBench');
            testCase.assertNotEmpty(testCase.bench, 'run_verification으로 실행하세요');
        end
    end

    methods (Access = private)
        function start(testCase, msg)
            % 안내 -> "정상 주행 상태, 지령 0". 안내를 기다리는 동안 끊겨도 D000으로 복구된다
            testCase.bench.ready(msg);
            f = testCase.bench.act("D000", "D000 반복을 켜 주세요", 3);
            testCase.assertEqual(double(f.en(end)), 1, 'D000을 보내도 주행 상태가 아님 (보드 리셋 후 다시)');
        end
    end

    methods (Test)
        function decel_SPD05(testCase)
            b = testCase.bench;
            testCase.start('[최고 속도 감속] 바퀴를 띄우고 모터 전원을 켜 두세요. 보드를 방금 리셋해 상한이 없어야 합니다.');
            a = b.act("D120", "D120 반복", 6);
            testCase.assertGreaterThan(max(a.tgt), 117 * testCase.k, '목표가 최고에 못 감 (CAN 상한이 남아 있으면 보드 리셋)');
            f = b.act("D000", "D000 반복", 6);
            i = find(f.cmd == 0, 1);
            testCase.assertNotEmpty(i, 'D000이 감지되지 않음');
            j = find(f.meas(i:end) <= 6 * testCase.k, 1);         % 최고의 5 %
            testCase.assertNotEmpty(j, '정지하지 않음');
            t = (j - 1) * 0.01;
            b.note(sprintf('최고 %.0f RPM에서 5%% 이하까지 %.2f s', max(a.meas), t));
            testCase.verifyLessThanOrEqual(t, 2.0, '2 s 안에 정지해야 함');
            testCase.verifyGreaterThan(t, 1.0, '감속 제한 없이 급정지함');
        end

        function btLoss_BT02_BT03_HMI01(testCase)
            b = testCase.bench;
            testCase.start('[블루투스 끊김과 복구]');
            a = b.act("D075", "D075 반복", 4);
            testCase.assertGreaterThan(a.tgt(end), 68 * testCase.k);
            f = b.act("OFF", "반복 전송을 끄세요 (버튼을 다시 누름)", 7);
            i = find(f.flt == 1, 1);
            testCase.assertNotEmpty(i, '끊김이 감지되지 않음');
            testCase.assertTrue(all(f.flt(i:end) == 1), '끊은 뒤 명령이 다시 들어옴 (버튼은 한 번만, 다시 실행)');
            j = find(f.tgt(i:end) == 0, 1);
            testCase.assertNotEmpty(j, '정지하지 않음');
            t = (j - 1) * 0.01;
            b.note(sprintf('끊김 판단 뒤 목표 0까지 %.2f s (유지 1 s + 감속)', t));
            testCase.verifyEqual(t, 2.25, 'AbsTol', 0.3);

            c = b.act("D075", "D075 반복을 다시 켜세요", 8);
            i = find(c.flt == 0, 1);
            testCase.assertNotEmpty(i, '재연결이 감지되지 않음');
            testCase.assertEqual(c.cmd(end), 75, 'D075가 아닌 버튼이 눌림 (판정 불가)');
            testCase.assertGreaterThanOrEqual(numel(c.flt) - i, 100, '재연결 뒤 관찰이 1 s 미만 (더 빨리 누르고 다시 실행)');
            testCase.verifyEqual(max(c.tgt(i:end)), 0, '지령 0 없이 다시 출발함');
            b.act("D000", "D000 반복", 3);
            e = b.act("D075", "D075 반복", 4);
            testCase.verifyGreaterThan(max(e.tgt), 68 * testCase.k, '지령 0을 보낸 뒤에도 재개하지 않음');
            b.note('감속 뒤에는 지령 0 이후에만 재개');
            testCase.verifyTrue(b.ask('전송을 끊은 동안 OLED가 BT -- 였나요?'), 'BT -- 표시 확인 실패');
        end

        function holdResume_BT03(testCase)
            b = testCase.bench;
            testCase.start('[유지 중 복구] 안내가 나오면 D075를 껐다가 1초 안에 다시 켭니다 (버튼 두 번 톡톡)');
            b.act("D075", "D075 반복", 4);
            if b.Mode == "manual"
                f = b.act("D075", "D075 버튼을 눌러 끄고 곧바로 다시 눌러 켜세요 (1초 안)", 8);
            else
                o = b.act("OFF", "", 0.6);
                c = b.act("D075", "", 3);
                f = struct('flt', [o.flt; c.flt], 'tgt', [o.tgt; c.tgt]);
            end
            i = find(f.flt == 1, 1);
            testCase.assertNotEmpty(i, '끊김이 안 생김 (0.3 s보다 빨리 다시 켬, 다시 실행)');
            j = find(f.flt(i:end) == 0, 1);
            testCase.assertNotEmpty(j, '다시 켜지지 않음');
            gap = (j - 1) * 0.01;                                 % 끊김 판정부터 복구까지, 유지 시간은 1 s
            testCase.assertLessThan(gap, 1.0, '1 s를 넘겨 감속 구간에서 복구 (판정 불가, 다시 실행)');
            testCase.verifyGreaterThan(min(f.tgt), 68 * testCase.k, '유지 중 복구인데 속도가 떨어짐');
            b.note(sprintf('끊김 판정 %.2f s 만에 복구, 목표 최저 %.0f RPM', gap, min(f.tgt)));
        end

        function stopLock_BT04(testCase)
            b = testCase.bench;
            testCase.start('[S 정지와 재개]');
            b.act("D075", "D075 반복", 4);
            s = b.act("S", "S 를 누르세요 (반복)", 4);
            testCase.verifyEqual(s.tgt(end), 0, 'S로 정지하지 않음');
            c = b.act("D075", "D075 반복", 4);
            testCase.verifyEqual(max(c.tgt), 0, 'S 뒤에 지령 0 없이 다시 출발함');
            testCase.verifyGreaterThan(sum(double(c.rxlen)), 0, '명령이 안 들어옴 (판정 불가)');
            b.act("D000", "D000 반복", 3);
            e = b.act("D075", "D075 반복", 4);
            testCase.verifyGreaterThan(max(e.tgt), 68 * testCase.k, '지령 0 뒤에도 재개하지 않음');
            b.note('S 정지 뒤에는 지령 0 이후에만 재개');
        end

        function badFrame_BT01(testCase)
            b = testCase.bench;
            testCase.start('[틀린 프레임 거부] D030 버튼 값을 $075D77 (체크섬 틀림), 50 ms 반복으로 바꿔 두세요');
            b.act("D075", "D075 반복", 4);
            f = b.act("BAD", "$075D77 반복", 4);
            i = find(f.flt == 1, 1);
            testCase.assertNotEmpty(i, '틀린 프레임을 받아들임 (끊김으로 판단하지 않음)');
            n = sum(double(f.rxlen(i:end)));
            testCase.verifyGreaterThan(n, 0, '바이트가 안 들어옴 (거부인지 무수신인지 구분 불가)');
            b.note(sprintf('끊김 판단 뒤에도 %d바이트가 들어왔지만 버림', n));
        end

        function latch_BT05_SAF01_SAF03(testCase)
            b = testCase.bench;
            b.hold(true, '[스톨 래치와 해제] 왼쪽 앞바퀴(FL)를 손으로 단단히 잡고 놓지 마세요');
            testCase.start('바퀴는 계속 잡은 채로');
            a = b.act("D075", "D075 반복 (바퀴를 계속 잡고)", 15);
            drops = sum(diff(double(a.en)) == -1);
            b.note(sprintf('PWM 차단 %d회', drops));
            testCase.assertGreaterThanOrEqual(drops, 4, '4번째 스톨까지 가지 않음');
            testCase.assertEqual(max(a.en(end-200:end)), 0, '래치되지 않고 다시 켜짐');
            b.hold(false, '바퀴를 놓으세요');
            c = b.act("D075", "D075 반복", 3);
            testCase.verifyEqual(max(c.en), 0, 'R 없이 래치가 풀림');
            if b.Mode == "manual"
                d = b.act("R", "R 을 한 번 누르고 바로 D075 반복", 6);
            else
                b.act("R", "", 0.3);
                d = b.act("D075", "", 5);
            end
            testCase.assertEqual(d.flt(end), 0, 'R 뒤에 D075가 안 들어옴 (판정 불가)');
            testCase.verifyEqual(max(d.en), 0, 'R 직후 이전 지령으로 출발함');
            b.act("D000", "D000 반복", 3);
            e = b.act("D075", "D075 반복", 4);
            testCase.verifyGreaterThan(max(e.meas), 30, 'R과 지령 0 뒤에도 모터가 안 돎 (R이 안 눌렸는지 확인)');
        end

        function timing_RUN01(testCase)
            % otmc_timing(scripts/make_timing_model.m)을 올렸을 때만: 로그의 cnt_fl, cnt_rr 자리에 실행 시간, 스텝 간격(CPU 사이클)
            b = testCase.bench;
            testCase.start('[제어 주기 측정] 보드에 otmc_timing이 올라가 있어야 합니다. 바퀴를 띄우고 모터 전원을 켜 두세요.');
            f = b.act("D075", "D075 반복", 20);
            cyclesPerMs = 84e3;                                   % cubemx/can_test.ioc의 SYSCLK 84 MHz
            period = double(f.rr) / cyclesPerMs;
            exec = double(f.fl) / cyclesPerMs;
            testCase.assumeEqual(median(period), 10, 'AbsTol', 0.5, '측정용 모델이 아님 (otmc_timing을 올리고 실행)');
            b.note(sprintf('실행 시간 중앙값 %.2f / 최대 %.2f ms, 스텝 간격 %.3f ~ %.3f ms (%d스텝)', ...
                median(exec), max(exec), min(period), max(period), numel(period)));
            testCase.verifyLessThan(max(exec), 10, '한 스텝 실행이 주기 10 ms를 넘음');
            testCase.verifyEqual(max(abs(period - 10)), 0, 'AbsTol', 1, '스텝 간격이 10 ± 1 ms를 벗어남 (기준은 제안값)');
        end

        function watchdog_SAF04(testCase)
            % otmc_wdtest(scripts/make_watchdog_test.m)를 올렸을 때만: 모터가 3 s 돌면 스텝이 일부러 멈춘다
            b = testCase.bench;
            testCase.start('[워치독] 보드에 otmc_wdtest가 올라가 있어야 합니다. 바퀴를 띄우고 모터 전원을 켠 뒤 보드를 리셋하세요.');
            if b.Mode == "fake"
                a = b.act("D075", "", 3);
                b.reboot();
                c = b.act("D075", "", 3);
                f = struct('cmd', [a.cmd; c.cmd], 'tgt', [a.tgt; c.tgt], 'meas', [a.meas; c.meas]);
            else
                f = b.act("D075", "D075 반복 (3초쯤 뒤 바퀴가 서면 정상, 그대로 두기)", 10);
            end
            i = find(diff(double(f.tgt)) < -20, 1);   % 감속 제한으로는 한 스텝에 이만큼 못 줄어든다
            testCase.assertNotEmpty(i, '리셋이 안 보임 (otmc_wdtest를 올리고 보드를 리셋한 뒤 다시 실행)');
            testCase.assertEqual(f.cmd(end), 75, 'D075가 계속 들어오지 않음 (판정 불가)');
            testCase.assertGreaterThan(numel(f.tgt) - i, 200, '리셋 뒤를 볼 시간이 부족함');
            testCase.verifyEqual(max(f.tgt(i+1:end)), 0, '리셋 뒤 지령 0 없이 다시 출발함');
            testCase.verifyLessThan(max(abs(f.meas(i+100:end))), 5, '리셋 1 s 뒤에도 바퀴가 돎');
            b.note(sprintf('스텝 멈춤 뒤 리셋, 리셋 1 s 뒤 최대 %.1f RPM', max(abs(f.meas(i+100:end)))));
            b.act("D000", "D000 반복", 3);
            e = b.act("D075", "D075 반복", 4);
            testCase.verifyGreaterThan(max(e.meas), 30, '지령 0을 보낸 뒤에도 모터가 안 돎');
        end

        function canCap_SPD04_CAN02_CAN03_HMI01(testCase)
            % 상한은 전원이 꺼질 때까지 남으므로 마지막에 둔다
            b = testCase.bench;
            testCase.start('[CAN 상한] Pi의 인식 프로그램을 끄고 can0을 500 kbit/s로 올려 두세요. 보드 리셋(상한 지우기).');
            a = b.act("D120", "D120 반복", 5);
            testCase.assertEqual(double(a.stop(end)), 0, '버튼을 늦게 바꿔 감속 잠금 (D000에서 D120으로 1초 안에, 다시 실행)');
            testCase.assertGreaterThan(max(a.tgt), 117 * testCase.k, '시작 전에 상한이 있음 (보드 리셋)');

            b.can(60, 5);
            f = b.act("D120", "D120 반복 유지", 20);
            i = find(abs(f.tgt - 60 * testCase.k) < 1, 1);
            testCase.assertNotEmpty(i, '상한 60이 적용되지 않음');
            testCase.assertGreaterThan(numel(f.tgt) - i, 800, '송신이 끝난 뒤를 볼 시간이 부족함 (더 빨리 실행)');
            testCase.verifyEqual(max(abs(f.tgt(i:end) - 60 * testCase.k)), 0, 'AbsTol', 1, '송신이 끝난 뒤 상한이 풀림');
            b.note('상한 60 적용, 송신이 끝난 뒤에도 유지');

            b.can(45, 4);
            g = b.act("D120", "D120 반복 유지", 10);
            testCase.verifyEqual(max(abs(g.tgt - 60 * testCase.k)), 0, 'AbsTol', 1, '잘못된 값 45를 상한으로 받음');

            b.can(90, 4);
            h = b.act("D120", "D120 반복 유지", 10);
            testCase.verifyEqual(h.tgt(end), 90 * testCase.k, 'AbsTol', 1, '상한 90이 적용되지 않음');
            % 로그에 hb_ok가 없어서 CAN 표시는 눈으로 확인. 45가 안 왔으면 위 판정이 무의미하므로 함께 묻는다
            testCase.verifyTrue(b.ask('45 송신 중 CAN OK였고, 지금은 CAN -- 에 LIMIT 90인가요?'), 'CAN 표시 확인 실패');
            b.act("D000", "D000 반복", 2);
        end
    end
end
