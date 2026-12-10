classdef Bench < handle
    % 보드 시험대: 명령을 주고(폰 / 시리얼 포트 / 가상 보드) USART2 로그를 구간 단위로 읽는다.
    %   manual : 안내를 보고 사람이 폰 버튼을 누른다. 판정은 자동
    %   auto   : Stim 포트(HC-05에 이어진 COM 포트)로 20 Hz 명령을 직접 보낸다
    %   fake   : 보드 없이 설계 규칙을 흉내 낸 가상 차량(시험 프로그램 자체를 확인하는 용도)
    properties (Constant)
        RpmMax = 100   % 지령 120에 대응하는 RPM. 모델 Ctrl/TargetCalc/to_rpm과 같아야 한다
    end
    properties
        Mode (1,1) string
        Mutate (1,1) string = ""   % fake 전용: 일부러 틀리게 동작시켜 판정이 잡는지 본다
        Notes
        Raw = {}                    % 읽은 구간 원본
    end
    properties (Access = private)
        Log, Stim, Pi (1,1) string = ""
        V, V0                       % fake 상태와 부팅 직후 상태
    end

    methods
        function obj = Bench(opt)
            obj.Notes = containers.Map();   % 속성 기본값으로 두면 실행끼리 공유된다
            obj.Pi = opt.Pi;
            obj.Mutate = opt.Mutate;
            if opt.Port == "fake"
                obj.Mode = "fake";
                obj.V = struct('age', 30, 'spd', 0, 'lock', false, 'mode', "init", 't', 0, 'retry', 0, 'stallT', 0, ...
                    'tgt', 0, 'meas', 0, 'cap', 120, 'can', 0, 'canLeft', 0, 'held', false, 'rst', false);
                obj.V0 = obj.V;
                return
            end
            obj.Log = serialport(opt.Port, 115200);
            obj.Mode = "manual";
            if opt.Stim ~= ""
                obj.Stim = serialport(opt.Stim, 9600);
                obj.Mode = "auto";
            end
        end

        function f = act(obj, cmd, say, seconds)
            % cmd: "D000" "D075" "D120" "S" "R" "BAD"(체크섬 틀림) "OFF"(안 보냄)
            switch obj.Mode
                case "fake"
                    b = obj.simulate(cmd, round(seconds * 100));
                case "auto"
                    flush(obj.Log); t0 = tic;
                    while toc(t0) < seconds
                        if cmd ~= "OFF", write(obj.Stim, Bench.frame(cmd), "uint8"); end
                        pause(0.05);
                    end
                    b = obj.readLog();
                otherwise
                    fprintf('   >> %s   (%.0f초 동안 기록)\n', say, seconds);
                    flush(obj.Log); pause(seconds);
                    b = obj.readLog();
            end
            f = parse_top_log(b);
            obj.Raw{end+1} = struct('cmd', cmd, 'f', f);
            assert(numel(f.cmd) > 50 * seconds, 'Bench:noLog', '로그가 안 옵니다. 보드 전원, otmc_top 업로드, 다른 시리얼 프로그램을 확인하세요.');
        end

        function ready(obj, msg)
            if obj.Mode ~= "fake", input(sprintf('\n%s\n   준비되면 Enter ', msg), 's'); end
        end

        function ok = ask(obj, question)
            ok = obj.Mode == "fake" || strcmpi(input(['   ' question ' (y/n) '], 's'), 'y');
        end

        function hold(obj, on, say)
            if obj.Mode == "fake", obj.V.held = on; else, obj.ready(say); end
        end

        function can(obj, kmh, seconds)
            % 라즈베리파이에서 제한속도 프레임을 seconds 동안 10 Hz로 보낸다(Pi 옵션이 없으면 명령을 안내)
            cmd = sprintf('timeout %d bash -c ''while true; do cansend can0 100#%02X010101; sleep 0.1; done''', seconds, kmh);
            if obj.Mode == "fake"
                obj.V.can = kmh; obj.V.canLeft = seconds * 100;
            elseif obj.Pi ~= ""
                system(sprintf('ssh -o BatchMode=yes %s "%s" &', obj.Pi, cmd));
            else
                fprintf('   >> 지금 Pi에서 실행하세요:  %s\n', cmd);
            end
        end

        function reboot(obj)
            obj.V = obj.V0;      % fake 전용: 보드 리셋(상태와 저장한 상한이 지워짐)
        end

        function note(obj, text)
            s = dbstack; key = char(extractAfter(s(2).name, '.'));
            if isKey(obj.Notes, key), text = [obj.Notes(key) '; ' text]; end
            obj.Notes(key) = text;
            fprintf('   %s\n', text);
        end

        function delete(obj)
            if obj.Mode == "auto"       % 끝낼 때는 항상 정지 명령
                for k = 1:10, write(obj.Stim, Bench.frame("S"), "uint8"); pause(0.05); end
            end
        end
    end

    methods (Static)
        function b = frame(cmd)
            if cmd == "BAD", b = uint8(['$075D77' newline]); return, end
            c = char(cmd);
            if isscalar(c), body = ['000' c]; else, body = [c(2:4) c(1)]; end
            x = 0;
            for ch = double(body), x = bitxor(x, ch); end
            b = uint8(sprintf('$%s%02X\n', body, x));
        end
    end

    methods (Access = private)
        function b = readLog(obj)
            b = [];
            if obj.Log.NumBytesAvailable > 0, b = read(obj.Log, obj.Log.NumBytesAvailable, "uint8"); end
        end

        function b = simulate(obj, cmd, n)
            % 설계 문서의 규칙만 옮긴 10 ms 가상 차량. 실물 동작의 증거가 아니라 판정 코드의 시험용이다.
            v = obj.V; m = obj.Mutate; b = zeros(19, n, 'uint8');
            for k = 1:n
                valid = any(cmd == ["D000" "D075" "D120" "S" "R"]) || (cmd == "BAD" && m == "acceptBad");
                if startsWith(cmd, "D") || (cmd == "BAD" && m == "acceptBad")
                    s = str2double(extractAfter(cmd, 1)); if cmd == "BAD", s = 75; end
                    if ~v.lock || m == "noLock", v.spd = s; elseif s <= 1, v.lock = false; v.spd = s; end
                elseif cmd == "S"
                    v.lock = true; v.spd = 0;
                end
                if valid, v.age = 0; else, v.age = min(v.age + 1, 30); end
                flt = v.age >= 30;
                if v.canLeft > 0
                    v.canLeft = v.canLeft - 1;
                    if any(v.can == [30 60 90 120]) || m == "acceptAny", v.cap = v.can; end
                elseif m == "forgetCap"
                    v.cap = 120;
                end
                zero = v.spd <= 1;
                was = v.mode; v.t = v.t + 1;
                switch v.mode
                    case "init",  if ~flt && (zero || m == "noZeroAfterReset"), v.mode = "drive"; end
                    case "drive", if flt, v.mode = "hold"; end
                    case "hold",  if ~flt && m ~= "holdNoResume", v.mode = "drive"; elseif v.t >= 100, v.mode = "decel"; end
                    case "decel", if ~flt && (zero || m == "resumeNoZero"), v.mode = "drive"; end
                    case "safe",  if v.t >= 200, v.mode = "drive"; end
                    case "latched", if cmd == "R", v.mode = "init"; v.retry = 0; end
                end
                on = any(v.mode == ["drive" "hold" "decel"]);
                if on && v.held && v.tgt > 40, v.stallT = v.stallT + 1; else, v.stallT = 0; end
                if v.stallT >= 50
                    v.stallT = 0; v.retry = v.retry + 1;
                    if v.retry >= 4, v.mode = "latched"; else, v.mode = "safe"; end
                    on = false;
                end
                if v.mode ~= was, v.t = 0; end
                want = 0;
                if any(v.mode == ["drive" "hold"]), want = min(v.spd, v.cap) * Bench.RpmMax / 120; end
                if on, v.tgt = v.tgt + max(-Bench.RpmMax / 200, min(Bench.RpmMax / 100, want - v.tgt)); else, v.tgt = 0; end
                v.meas = v.meas + (min(v.tgt, 120) * (on && ~v.held) - v.meas) * 0.2;
                b(:, k) = [170, v.spd, flt, on, v.mode == "decel", min(100, round(v.tgt / 1.2)), 8 * (cmd ~= "OFF"), ...
                    typecast(int16(10 * v.tgt), 'uint8'), typecast(int16(10 * v.meas), 'uint8'), ...
                    typecast(uint32([168000, 840000 + 168000 * (m == "jitter" && mod(k, 100) == 0)]), 'uint8')];   % 2 ms, 10 ms
            end
            obj.V = v; b = b(:);
        end
    end
end
