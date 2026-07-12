function [thrAboveNoise_dB, minIPI_ms, ok] = selectThreshold(env_dB, noiseFloor_dB, fs, opts)
%SELECTTHRESHOLD_V7  Interactive threshold + IPI selection with live preview.
%
%   [thrAboveNoise_dB, minIPI_ms, ok] = selectThreshold(env_dB, noiseFloor_dB, fs, opts)
%
%   env_dB / noiseFloor_dB are the COMPOSITE auto-channel-following envelope
%   built once by detect.buildAutoChannelEnvelope.m (loudest channel per
%   time bin, spliced together) — NOT a single fixed channel. That means
%   this preview shows exactly what Step 3's detection will actually find,
%   including calls that only ever crossed threshold on a mic other than
%   whatever channel happened to be displayed first.
%
%   Shows the detection envelope in dB. User can:
%     - Click anywhere on the plot  →  sets threshold to clicked level
%     - Type a value in the edit box  →  sets threshold to typed value
%   Both update the live preview (red dots = detected call onsets) instantly.
%   User also sets minimum pulse interval (IPI) in ms.
%
%   Returns:
%     thrAboveNoise_dB : threshold in dB above the estimated noise floor
%     minIPI_ms        : minimum onset-to-onset interval (ms)
%     ok               : false if user cancelled

env_dB = env_dB(:);
t_s    = (0:numel(env_dB)-1) / fs;

% ---- Initial parameter values ----
thrCurr = opts.initThrAboveNoise_dB;
ipiCurr = opts.minCallSep_ms;
ok      = false;

% ---- Build figure ----
fig = figure('Name','Set Detection Threshold', 'Color','w', ...
    'Units','normalized', 'Position',[0.08 0.15 0.84 0.68], ...
    'CloseRequestFcn', @(~,~) doCancel());

ax = axes(fig, 'Units','normalized', 'Position',[0.06 0.26 0.92 0.66]);
plot(ax, t_s, env_dB, 'Color',[0.3 0.5 0.9], 'LineWidth',0.7);
hold(ax, 'on');
thrLine   = yline(ax, noiseFloor_dB + thrCurr, 'r-', 'LineWidth',1.8);
nfLine    = yline(ax, noiseFloor_dB, 'k--', 'LineWidth',1.0);           %#ok<NASGU>
pkScatter = scatter(ax, [], [], 70, 'r', 'filled', 'MarkerFaceAlpha',0.75);
hold(ax, 'off');
xlabel(ax, 'Time (s)');
ylabel(ax, 'Envelope (dB)');
title(ax, ['Click on plot to set threshold  |  or type below  |  ' ...
           'black dashed line = noise floor  |  envelope auto-follows the loudest mic'], ...
      'FontWeight','normal');

% ---- Threshold row ----
uicontrol(fig,'Style','text','Units','normalized','Position',[0.06 0.16 0.22 0.06],...
    'String','Threshold (dB above noise):', 'BackgroundColor','w',...
    'HorizontalAlignment','left','FontSize',10);
edtThr = uicontrol(fig,'Style','edit','Units','normalized','Position',[0.29 0.16 0.09 0.06],...
    'String',sprintf('%.1f', thrCurr), 'FontSize',10, ...
    'Callback', @(~,~) onThrEdit());

% ---- IPI row ----
uicontrol(fig,'Style','text','Units','normalized','Position',[0.42 0.16 0.22 0.06],...
    'String','Min pulse interval (ms):', 'BackgroundColor','w',...
    'HorizontalAlignment','left','FontSize',10);
edtIPI = uicontrol(fig,'Style','edit','Units','normalized','Position',[0.65 0.16 0.08 0.06],...
    'String',sprintf('%.1f', ipiCurr), 'FontSize',10, ...
    'Callback', @(~,~) onIPIEdit());

% ---- Call count display ----
countTxt = uicontrol(fig,'Style','text','Units','normalized','Position',[0.06 0.08 0.40 0.06],...
    'String','Calls detected: —', 'BackgroundColor','w',...
    'HorizontalAlignment','left','FontSize',11,'FontWeight','bold');

% ---- Buttons ----
uicontrol(fig,'Style','pushbutton','Units','normalized','Position',[0.74 0.05 0.12 0.09],...
    'String','Accept','FontWeight','bold','FontSize',11,...
    'BackgroundColor',[0.6 0.9 0.6], 'Callback', @(~,~) doAccept());
uicontrol(fig,'Style','pushbutton','Units','normalized','Position',[0.87 0.05 0.10 0.09],...
    'String','Cancel','FontSize',11, 'Callback', @(~,~) doCancel());

% ---- Enable click-on-axes to set threshold ----
fig.WindowButtonDownFcn = @(~,~) onAxesClick();

% ---- Initial preview ----
updatePreview();

uiwait(fig);

if ishandle(fig)
    delete(fig);
end

% =========================================================
% Nested callbacks
% =========================================================

    function onAxesClick()
        % Only act if click is inside the axes area
        cp = ax.CurrentPoint;
        xl = ax.XLim;  yl = ax.YLim;
        cx = cp(1,1);  cy = cp(1,2);
        if cx >= xl(1) && cx <= xl(2) && cy >= yl(1) && cy <= yl(2)
            newThr = cy - noiseFloor_dB;
            if isfinite(newThr)
                thrCurr = newThr;
                edtThr.String = sprintf('%.1f', thrCurr);
                updatePreview();
            end
        end
    end

    function onThrEdit()
        v = str2double(edtThr.String);
        if isfinite(v)
            thrCurr = v;
            updatePreview();
        end
    end

    function onIPIEdit()
        v = str2double(edtIPI.String);
        if isfinite(v) && v > 0
            ipiCurr = v;
            updatePreview();
        end
    end

    function updatePreview()
        optsLocal             = opts;
        optsLocal.minCallSep_ms = ipiCurr;

        [onS, ~] = detect.detectCalls_dB(env_dB, fs, noiseFloor_dB, thrCurr, optsLocal);

        % Update threshold line
        thrLine.Value = noiseFloor_dB + thrCurr;

        % Update scatter
        if isempty(onS)
            pkScatter.XData = [];
            pkScatter.YData = [];
            countTxt.String = 'Calls detected: 0';
        else
            onS_clamped       = min(onS, numel(t_s));
            pkScatter.XData   = t_s(onS_clamped);
            pkScatter.YData   = env_dB(onS_clamped);
            countTxt.String   = sprintf('Calls detected: %d', numel(onS));
        end
    end

    function doAccept()
        thrAboveNoise_dB = thrCurr;
        minIPI_ms        = ipiCurr;
        ok               = true;
        uiresume(fig);
    end

    function doCancel()
        ok = false;
        uiresume(fig);
    end
end
