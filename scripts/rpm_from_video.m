function rpm = rpm_from_video(videoPath, center)
% 출력축 끝면을 정면으로 찍은 영상에서 회전 속도(RPM)를 구한다. 영상 처리 툴박스 없이 동작한다.
%   원리: 흰 출력축(양쪽이 평평한 D자 단면)은 반 바퀴마다 같은 모양이 되므로, 흰 픽셀의 면적·분산이
%         회전수의 2배 주파수(f2)로 변한다. RPM = 30 x f2. 프레임 시각은 VFR 영상을 고려해 실제 타임스탬프를 쓴다.
%   사용: rpm_from_video("영상.mp4", [x y])   [x y]는 첫 프레임에서 축 중심의 대략적인 픽셀 위치(기본 [510 950]).
%   가정: 축 단면이 2회 대칭이다. 대칭이 아니면 점이 보이는 주기(1회전)와 함께 확인한다.
if nargin < 2, center = [510 950]; end
[t, S] = trackShaft(videoPath, center);
names = ["흰 면적" "분산 x" "분산 y" "공분산 xy"];
rpmEach = zeros(1, 4);
for i = 1:4
    rpmEach(i) = 30 * fitFreq(t, S(:, i));
    fprintf("%-9s f2 -> %.1f RPM\n", names(i), rpmEach(i));
end
rpm = median(rpmEach);
fprintf("프레임 %d, %.2f s, 회전 속도 %.1f RPM (네 신호 범위 %.1f ~ %.1f)\n", numel(t), t(end) - t(1), rpm, min(rpmEach), max(rpmEach));
end

function [t, S] = trackShaft(videoPath, c)
v = VideoReader(videoPath);
cx = c(1); cy = c(2);
t = zeros(0, 1); S = zeros(0, 4);
while hasFrame(v)
    f = readFrame(v);
    t(end + 1, 1) = v.CurrentTime; %#ok<AGROW>
    r = 130;
    x0 = max(1, round(cx - r)); x1 = min(size(f, 2), round(cx + r));
    y0 = max(1, round(cy - r)); y1 = min(size(f, 1), round(cy + r));
    blk = double(f(y0:y1, x0:x1, :));
    mn = min(blk, [], 3); mx = max(blk, [], 3);
    W = mn > 135 & (mx - mn) < 75; % 축은 약간 따뜻한 흰색으로 찍혀 임계값을 낮췄다
    [yy, xx] = find(W);
    if numel(xx) > 200
        S(end + 1, :) = [numel(xx), var(xx), var(yy), mean((xx - mean(xx)) .* (yy - mean(yy)))]; %#ok<AGROW>
        cx = x0 + mean(xx) - 1; cy = y0 + mean(yy) - 1; % 손으로 든 영상의 흔들림을 따라간다
    else
        S(end + 1, :) = NaN(1, 4); %#ok<AGROW>
    end
end
end

function f2 = fitFreq(t, y)
% 먼저 FFT로 대략의 주파수를 찾고, 그 근처를 최소제곱 사인 맞춤으로 다듬는다.
y(isnan(y)) = mean(y, 'omitnan'); y = y - mean(y);
n = numel(y); fs = (n - 1) / (t(end) - t(1));
w = 0.5 - 0.5 * cos(2 * pi * (0:n - 1)' / (n - 1));
nfft = 2^nextpow2(n * 16);
X = abs(fft(y .* w, nfft)); fa = (0:nfft / 2) * fs / nfft; X = X(1:nfft / 2 + 1);
ok = fa > 0.8 & fa < fs / 2 - 1;
[~, i] = max(X .* ok'); f0 = fa(i);
best = Inf; f2 = f0;
for f = f0 - 0.3:0.001:f0 + 0.3
    A = [cos(2 * pi * f * t) sin(2 * pi * f * t) ones(n, 1)];
    e = sum((y - A * (A \ y)).^2);
    if e < best, best = e; f2 = f; end
end
end
