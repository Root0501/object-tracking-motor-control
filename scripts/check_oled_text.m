% oled_text_fcn이 보내는 바이트를 가상 SSD1306에 넣어 화면을 만들고 확인한다.
% 실행: matlab -batch "run('scripts/check_oled_text.m')"  (화면 그림: work/oled_preview.png)
root = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(root, 'models'));
clear oled_text_fcn
ram = uint8(randi([0 255], 8, 128));   % 전원 직후의 RAM은 쓰레기 값
win = [0 127 0 7]; pos = [0 0];        % [열 시작, 열 끝, 페이지 시작, 페이지 끝], [열, 페이지]

% 장면: [vref, control_state, hb_ok, bt_fault], 각 장면은 두 바퀴(256스텝)
scenes = {[0 0 0 1], [90 1 1 0], [30 1 1 0], [0 0 1 0], [30 1 0 0]};
shot = cell(1, numel(scenes));
for s = 1:numel(scenes)
    in = scenes{s};
    for step = 1:256
        tx = oled_text_fcn(uint8(in(1)), uint8(in(2)), logical(in(3)), logical(in(4)));
        assert(isa(tx, 'uint8') && isequal(size(tx), [13 1]), 'tx는 uint8 13x1이어야 한다');
        [ram, win, pos] = oled(ram, win, pos, double(tx));
    end
    shot{s} = image128(ram);
end

margin = cellfun(@(p) nnz(p(:, 121:128)), shot);
assert(all(margin == 0), '오른쪽 8열에 쓰레기 값이 남았다');
rows = @(p, r) p((r - 1) * 16 + (1:16), :);
assert(isequal(shot{4}, shot{3}), 'byte0 = 0(송신 쪽 재시작)에서 상한 표시가 바뀌었다');
assert(isequal(rows(shot{5}, 1), rows(shot{3}, 1)) && isequal(rows(shot{5}, 2), rows(shot{3}, 2)), '두절 중에 상한 표시가 바뀌었다');
assert(~isequal(rows(shot{5}, 3), rows(shot{3}, 3)), '두절인데 CAN 줄이 그대로다');
assert(~isequal(rows(shot{3}, 1), rows(shot{2}, 1)), '상한이 90 -> 30으로 바뀌었는데 첫 줄이 같다');
assert(~isequal(rows(shot{2}, 4), rows(shot{1}, 4)), 'BT 연결 상태가 표시에 반영되지 않았다');

gap = true(8, 128);
img = [shot{1}; gap(1:6, :); shot{2}; gap(1:6, :); shot{3}; gap(1:6, :); shot{5}];
if ~isfolder(fullfile(root, 'work')), mkdir(fullfile(root, 'work')); end
imwrite(imresize(uint8(img) * 255, 4, 'nearest'), fullfile(root, 'work', 'oled_preview.png'));
disp('check_oled_text OK');

function [ram, win, pos] = oled(ram, win, pos, tx)   % 이 코드가 쓰는 명령만 아는 가상 SSD1306
if tx(1) == 64
    for b = tx(2:end)'
        ram(pos(2) + 1, pos(1) + 1) = b;
        pos(1) = pos(1) + 1;
        if pos(1) > win(2)
            pos(1) = win(1); pos(2) = pos(2) + 1;
            if pos(2) > win(4), pos(2) = win(3); end
        end
    end
    return
end
assert(tx(1) == 0, '알 수 없는 제어 바이트 %d', tx(1));
i = 2;
while i <= numel(tx)
    switch tx(i)
        case 33, win(1:2) = tx(i+1:i+2)'; pos(1) = win(1); i = i + 3;
        case 34, win(3:4) = tx(i+1:i+2)'; pos(2) = win(3); i = i + 3;
        case 32, assert(tx(i+1) == 0, '가로 주소 모드가 아니다'); i = i + 2;
        case 141, i = i + 2;
        case {161, 200, 164, 175, 227}, i = i + 1;
        otherwise, error('알 수 없는 명령 %d', tx(i));
    end
end
end
function p = image128(ram)   % 8x128 페이지 -> 64x128 화면
p = false(64, 128);
for page = 0:7
    for b = 0:7
        p(page * 8 + b + 1, :) = bitget(ram(page + 1, :), b + 1) == 1;
    end
end
end
