function [t, rpm] = wheel_rpm_from_video(videoPath, roiX, roiY, pngPath)
% 노란 5살 휠을 비스듬히 찍은 영상에서 시간에 따른 RPM을 구한다. 영상 처리 툴박스 없이 동작한다.
%   원리: 휠 중심 둘레의 타원 위 밝기는 살이 지나가는 주파수(5 x 회전 주파수)로 변한다. 1 s 창으로 FFT한다.
%   사용: wheel_rpm_from_video("영상.mp4", 1130:2020, 990:1540, "그래프.png")  % roi는 휠만 들어가는 범위
%   한계: 살이 5개인 노란 휠 전용. 1 s 창이라 속도가 바뀌는 순간은 뭉개진다. fps/2보다 빠른 살 통과는 못 잰다.
v = VideoReader(videoPath);
th = (0:5:355) * pi / 180;
t = []; G = []; A = [];
while hasFrame(v)
    now_ = v.CurrentTime; f = readFrame(v); a = double(f(roiY, roiX, :));
    [y, x] = find(a(:,:,1) > 140 & a(:,:,2) > 110 & a(:,:,3) < 0.65 * a(:,:,2));
    if isempty(A), A = 2 * sqrtm(cov(x, y)); end        % 첫 프레임의 노란 영역으로 타원 크기·기울기
    p = [mean(x); mean(y)] + A * 0.6 * [cos(th); sin(th)];
    G(end+1, :) = interp2((a(:,:,1) + a(:,:,2)) / 2 - a(:,:,3), p(1,:), p(2,:), 'linear', 0); %#ok<AGROW>
    t(end+1, 1) = now_; %#ok<AGROW>
end

fs = 60; tu = (t(1):1/fs:t(end))'; G = interp1(t, G, tu);   % VFR 대비 균일 시간축
n = fs; nfft = 4096; w = 0.5 - 0.5 * cos(2 * pi * (0:n-1)' / (n-1));
fr = (0:nfft-1)' * fs / nfft; band = fr > 1.5 & fr < 12;
t = []; rpm = [];
for k = 1:6:numel(tu) - n + 1
    g = G(k:k+n-1, :); moving = mean(std(g)) > 6;       % 정지 1.3~5.3, 회전 7.1~9.6(2026-12-10 영상). 조명이 바뀌면 다시 맞춘다
    g = (g - mean(g)) .* w;
    P = sum(abs(fft(g, nfft)).^2, 2);
    [~, i] = max(P .* band);
    t(end+1, 1) = tu(k) + 0.5; %#ok<AGROW>
    rpm(end+1, 1) = fr(i) / 5 * 60 * moving; %#ok<AGROW>
end

if nargin > 3
    fig = figure('Visible', 'off', 'Position', [0 0 1200 420], 'Color', 'w');
    plot(t, rpm, 'LineWidth', 1.5); grid on; ylim([0 120]);
    yline(40, ':', '40'); yline(80, ':', '80'); yline(100, ':', '100');
    xlabel('영상 시간 (s)'); ylabel('바퀴 RPM (영상)');
    exportgraphics(fig, pngPath, 'Resolution', 130);
end
end
