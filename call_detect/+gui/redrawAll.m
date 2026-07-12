function redrawAll(mainFig)
app = guidata(mainFig);

% Capture the current axSpec view window.
% With linkaxes removed, cla(axWave) no longer corrupts axSpec.XLim.
% We still read it here so we can restore both axes after waveform drawing.
xl_spec = get(app.axSpec, 'XLim');
tFull_  = (app.Nsamp - 1) / app.fs;
if isequal(xl_spec, [0 1]) || diff(xl_spec) <= 0
    xl_spec = [0, tFull_];   % not yet initialized — use full recording
end

% =========================================================
% OVERVIEW  (dB envelope + call markers)
% =========================================================
axes(app.axOverview); cla(app.axOverview);
t       = (0:numel(app.env_dB)-1)/app.fs;
envPlot = app.env_dB(:);

plot(app.axOverview, t, envPlot, 'Color',[0.15 0.15 0.15],'LineWidth',0.75);
hold(app.axOverview,'on');

thr  = app.noiseFloor_dB + app.state.thrAboveNoise_dB;
cThr = [0.10 0.65 0.10];
yl   = [min(envPlot) max(envPlot)];

% Viewport indicator — shows which time range the spectrogram/waveform
% panels below are currently zoomed into, same idea as the yellow patch
% on the All Channels window (gui.redrawAllCh.m / gui.updateViewport.m).
% xl_spec was captured at the top of this function, before axOverview's
% cla() — it reflects the CURRENT spectrogram/waveform view window.
app.overviewViewportPatch = patch(app.axOverview, ...
    [xl_spec(1) xl_spec(2) xl_spec(2) xl_spec(1)], ...
    [yl(1) yl(1) yl(2) yl(2)], ...
    [1 0.9 0], ...                  % yellow fill
    'FaceAlpha', 0.20, ...
    'EdgeColor', [0.85 0.65 0], ... % orange border
    'LineWidth', 1.5, ...
    'HitTest', 'off');              % don't block clicks on markers/threshold line

patch(app.axOverview, [t(1) t(end) t(end) t(1)], [thr thr yl(2) yl(2)], ...
    [0.90 1.00 0.90],'EdgeColor','none','FaceAlpha',0.30);
yline(app.axOverview, thr,'--','Color',cThr,'LineWidth',2);

above = envPlot > thr;
if any(above)
    envHi = envPlot; envHi(~above) = NaN;
    plot(app.axOverview, t, envHi,'Color',cThr,'LineWidth',1.0);
end

yTop     = yl(2);
yDotKeep = yTop - 0.5;
yTxtKeep = yTop - 1.3;
yDotBad  = yTop - 0.2;
cKeep    = [1 0 1];   % magenta — matches waveform panel; blue was hard to see on the green threshold band
cBad     = [0.85 0.10 0.10];

for kk = 1:numel(app.state.calls_on)
    tt = (app.state.calls_on(kk)-1)/app.fs;
    hDot = plot(app.axOverview, tt, yDotKeep,'o', ...
        'MarkerFaceColor',cKeep,'MarkerEdgeColor',cKeep,'MarkerSize',6);
    hTxt = text(app.axOverview, tt, yTxtKeep, sprintf('%d',kk), ...
        'HorizontalAlignment','center','VerticalAlignment','top', ...
        'FontSize',9,'FontWeight','bold','Color',cKeep,'Clipping','on');
    % Click the dot/number to select this call (jumps list + highlights it).
    set([hDot hTxt], 'ButtonDownFcn', @(~,~) gui.onCallMarkerClick(mainFig, kk));
end

if isfield(app.state,'calls_on_fixed') && ~isempty(app.state.calls_on_fixed)
    keepMask    = app.state.autoKeep_fixed(:) | app.state.manualKeep_fixed(:);
    excludedIdx = find(~keepMask);
    for ii = 1:numel(excludedIdx)
        fIdx = excludedIdx(ii);
        tt = (app.state.calls_on_fixed(fIdx)-1)/app.fs;
        hBad = plot(app.axOverview, tt, yDotBad,'o', ...
            'MarkerFaceColor',cBad,'MarkerEdgeColor',cBad,'MarkerSize',4);
        % Click a rejected (red) dot to force-keep it in one step.
        set(hBad, 'ButtonDownFcn', @(~,~) gui.onExcludedMarkerClick(mainFig, fIdx));
    end
end

xlabel(app.axOverview,'Time (s)');
ylabel(app.axOverview,'Env (dB)');
hold(app.axOverview,'off');

% Persist app.overviewViewportPatch NOW, before any of the sub-functions
% below (gui.drawWave, gui.redrawSelected -> gui.drawSpec, gui.redrawAllCh)
% do their own guidata(mainFig, app) fetch/save cycle. Each of those
% functions fetches its own local copy of app and saves it back
% independently — if we waited and set this field only in redrawAll's
% local copy, the next sub-function's save would overwrite the store with
% a copy that never knew this field existed, silently discarding it (the
% same class of bug fixed below in redrawSelected.m/onZoomPan.m for
% hSpecCallMarkers). Saving immediately means every later fetch already
% includes it.
guidata(mainFig, app);

% =========================================================
% WAVEFORM PANEL  (current view window, full call markers)
% =========================================================
try
    cla(app.axWave);
    axes(app.axWave);
    % Draw the waveform for the CURRENT view window only (gui.drawWave.m),
    % not a decimation of the whole recording — see drawWave.m header for
    % why the old detect.plotDecimated(t, app.rear, ...) call produced a
    % blocky/misleading trace when zoomed into a single call. cla() above
    % already wiped any previous hWaveLine, so drawWave.m recreates it
    % fresh here (its persistent-handle fast path matters most during
    % onZoomPan's live updates, not this full redraw).
    gui.drawWave(mainFig, xl_spec);
    app = guidata(mainFig);   % pick up app.hWaveLine set by drawWave
    hold(app.axWave,'on');

    yl = ylim(app.axWave);
    yNum = yl(2) * 0.55;   % number labels sit at ~55% of positive peak — above signal, below top

    % Excluded candidates: small red * at y=0
    if isfield(app.state,'calls_on_fixed') && ~isempty(app.state.calls_on_fixed)
        keepMask    = app.state.autoKeep_fixed(:) | app.state.manualKeep_fixed(:);
        excludedIdx = find(~keepMask);
        for ii = 1:numel(excludedIdx)
            fIdx = excludedIdx(ii);
            % peak sample within candidate window
            on_  = app.state.calls_on_fixed(fIdx);
            off_ = app.state.calls_off_fixed(fIdx);
            on_  = max(1, min(app.Nsamp, on_));
            off_ = max(1, min(app.Nsamp, off_));
            [~,iPk] = max(abs(app.rear(on_:off_)));
            tt = (on_ + iPk - 2)/app.fs;
            hBadW = plot(app.axWave, tt, 0,'r*','MarkerSize',7,'LineWidth',1);
            % Click a rejected (red) marker to force-keep it in one step.
            set(hBadW, 'ButtonDownFcn', @(~,~) gui.onExcludedMarkerClick(mainFig, fIdx));
        end
    end

    % Kept calls: magenta * at y=0 (like original); number above; orange if selected
    k = max(1, min(app.state.selectedIdx, numel(app.state.calls_on)));
    for kk = 1:numel(app.state.calls_on)
        on_  = max(1, min(app.Nsamp, app.state.calls_on(kk)));
        off_ = max(1, min(app.Nsamp, app.state.calls_off(kk)));
        [~,iPk] = max(abs(app.rear(on_:off_)));
        tt  = (on_ + iPk - 2)/app.fs;
        col = [1 0 1];               % magenta (like original)
        if kk == k, col = [1 0.50 0]; end   % orange = selected
        hStar = plot(app.axWave, tt, 0, '*', ...
            'Color',col,'MarkerSize',8,'LineWidth',1.5);
        hNum = text(app.axWave, tt, yNum, sprintf('%d',kk), ...
            'HorizontalAlignment','center','VerticalAlignment','bottom', ...
            'FontSize',9,'FontWeight','bold','Color',col,'Clipping','on');
        % Click the star/number to select this call.
        set([hStar hNum], 'ButtonDownFcn', @(~,~) gui.onCallMarkerClick(mainFig, kk));
    end

    xlabel(app.axWave,'Time (s)');
    ylabel(app.axWave,'Voltage (V)');
    title(app.axWave, sprintf('Ch %d  (Add: click here to mark a call  |  Remove Range: drag to delete)', app.chSel));
    hold(app.axWave,'off');
catch ME
    cla(app.axWave);
    title(app.axWave, ['Waveform error: ' ME.message]);
end

% =========================================================
% Lock both axes to the correct view window before redrawSelected.
% axWave: set explicitly (XLimMode→'manual') so auto-scaling from
%         any later rendering event cannot shrink/expand the view.
% axSpec: set explicitly to match (linkaxes removed, no propagation).
% =========================================================
xlim(app.axWave,  xl_spec);
set(app.axSpec, 'XLimMode', 'manual', 'XLim', xl_spec);

gui.refreshTable(mainFig);
% Keep the list row highlighted in sync with whichever call is selected,
% so clicking a dot/star on any figure panel highlights the matching row
% (older MATLAB uitable variants may not support programmatic Selection,
% hence the try/catch — non-fatal either way).
%
% NOTE: this table lives in a plain figure (not uifigure), so it's the
% legacy Java-backed uitable — the scroll() function (R2020a+) only
% supports uitables in uifigure/App Designer apps and silently does
% nothing here, so it's not used. The actual "jumps back to the top"
% fix is in refreshTable.m: it now only reassigns app.tbl.Data when the
% content actually changed, since that reassignment is what was resetting
% the scroll position on every redraw (including pure selection changes).
try
    nRows = size(app.tbl.Data,1);
    if nRows > 0
        selRow = max(1,min(app.state.selectedIdx,nRows));
        app.tbl.Selection = [selRow, 1];
    end
catch
end
gui.refreshSelectedText(mainFig);
gui.redrawSelected(mainFig);   % draws spectrogram for current xl_spec window
gui.redrawAllCh(mainFig);
end
