function f = parse_top_log(b)
% otmc_top의 19바이트 로그 바이트열을 프레임 구조체로 바꾼다(형식은 read_top_log 참고). read_top_log와 tests/Bench가 같이 쓴다.
% 헤더 170이 19바이트 간격으로 이어질 때만 프레임으로 인정한다(값 안의 170과 구분).
L = 19;
b = uint8(b(:)); % read는 "uint8"을 지정해도 double을 돌려주므로 여기서 변환한다
n = numel(b);
f = struct('cmd', zeros(0, 1), 'flt', zeros(0, 1), 'en', zeros(0, 1), 'stop', zeros(0, 1), 'duty', zeros(0, 1), 'rxlen', zeros(0, 1), ...
    'tgt', zeros(0, 1), 'meas', zeros(0, 1), 'fl', zeros(0, 1, 'uint32'), 'rr', zeros(0, 1, 'uint32'));
i = 1;
while i + L - 1 <= n
    if b(i) == 170 && (i + L > n || b(i + L) == 170)
        f.cmd(end + 1, 1) = b(i + 1); %#ok<AGROW>
        f.flt(end + 1, 1) = b(i + 2); %#ok<AGROW>
        f.en(end + 1, 1) = b(i + 3); %#ok<AGROW>
        f.stop(end + 1, 1) = b(i + 4); %#ok<AGROW>
        f.duty(end + 1, 1) = b(i + 5); %#ok<AGROW>
        f.rxlen(end + 1, 1) = b(i + 6); %#ok<AGROW>
        f.tgt(end + 1, 1) = double(typecast(b(i + 7:i + 8), 'int16')) / 10; %#ok<AGROW>
        f.meas(end + 1, 1) = double(typecast(b(i + 9:i + 10), 'int16')) / 10; %#ok<AGROW>
        f.fl(end + 1, 1) = typecast(b(i + 11:i + 14), 'uint32'); %#ok<AGROW>
        f.rr(end + 1, 1) = typecast(b(i + 15:i + 18), 'uint32'); %#ok<AGROW>
        i = i + L;
    else
        i = i + 1;
    end
end
end
