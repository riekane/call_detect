function chSel = selectChannel(sig, fs)
%SELECTCHANNEL  Show all channels and let user pick a STARTING DISPLAY channel.
%   Matches the style of the original chsel_gui.m:
%   - 1000-point decimation for rough display
%   - Channels stacked with fixed shift_gap (ytick labels = channel numbers)
%   - Default selection = middle channel
%   - Auto-select if only 1 channel
%
%   NOTE: this no longer picks "the detection channel" — with
%   detect.buildAutoChannelEnvelope.m, detection auto-follows whichever
%   channel is loudest per time bin, for the whole trial. This screen only
%   sets which channel is showing in the spectrogram/waveform when Step 3
%   first opens; you can switch channels freely there without affecting
%   detection at all.

nCh = size(sig, 2);

% Auto-select if only one channel
if nCh == 1
    chSel = 1;
    return;
end

% ---- Decimate (1000 pts per bin, same as original) ----
deci_len = 1000;
nFull    = floor(size(sig,1) / deci_len) * deci_len;
sigRough = zeros(nFull/deci_len, nCh);
for iCh = 1:nCh
    ch = sig(1:nFull, iCh);
    sigRough(:,iCh) = max(reshape(ch, deci_len, []), [], 1);
end
t_s = (0:size(sigRough,1)-1) / fs * deci_len;

% Fixed shift_gap (same formula as original)
shift_gap = max(sigRough(:));
shift_gap = ceil(shift_gap / 0.01) * 0.01;

% ---- Figure ----
fig = figure('Name','Select Starting Display Channel', 'Color','w', ...
    'Units','normalized', 'Position',[0.10 0.15 0.80 0.65], ...
    'CloseRequestFcn', @(~,~) doOK());

ax = axes(fig, 'Units','normalized', 'Position',[0.07 0.22 0.90 0.70]);

plot(ax, t_s, sigRough + repmat((1:nCh) .* shift_gap, size(sigRough,1), 1));
xlim(ax, t_s([1 end]));
set(ax, 'YTick', (1:nCh)*shift_gap, 'YTickLabel', num2str((1:nCh)'));
ylim(ax, [0 (nCh+1)*shift_gap]);
xlabel(ax, 'Time (s)');
ylabel(ax, 'Channel');
title(ax, ['All channels — enter the channel number to START reviewing on. ' ...
           'Detection is automatic (auto-follows the loudest channel) — see Step 2.'], ...
      'FontWeight','normal');

% ---- Controls ----
defCh = round(nCh / 2);   % default = middle channel (same as original)

uicontrol(fig, 'Style','text', 'Units','normalized', 'Position',[0.07 0.09 0.25 0.07], ...
    'String','Starting display channel:', 'BackgroundColor','w', ...
    'HorizontalAlignment','left', 'FontSize',11);

edtCh = uicontrol(fig, 'Style','edit', 'Units','normalized', 'Position',[0.33 0.09 0.07 0.07], ...
    'String', num2str(defCh), 'FontSize',11);

uicontrol(fig, 'Style','pushbutton', 'Units','normalized', 'Position',[0.76 0.03 0.12 0.10], ...
    'String','OK', 'FontWeight','bold', 'FontSize',11, ...
    'BackgroundColor',[0.6 0.9 0.6], 'Callback', @(~,~) doOK());

chSel = defCh;

uiwait(fig);

if ishandle(fig)
    delete(fig);
end

    function doOK()
        v = round(str2double(edtCh.String));
        if v >= 1 && v <= nCh
            chSel = v;
            uiresume(fig);
        else
            errordlg(sprintf('Please enter a number between 1 and %d', nCh), 'Invalid channel');
        end
    end
end
