function drawSpec(mainFig, xl_s)
% drawSpec  Compute and draw spectrogram for the time window xl_s = [tL, tR].
%
% CRITICAL DESIGN RULE — never call xlim() inside this function.
%
% Why: calling xlim() inside ActionPostCallback pushes a new entry onto
% MATLAB's internal zoom stack.  The stack then looks like:
%   ... → [zoomed-in] → [zoomed-out] → [zoomed-out again (our xlim call)]
% so the NEXT zoom-out goes back to the zoomed-in level, making zoom-out
% appear to zoom IN.
%
% Fix: use hold(ax,'on') before imagesc so MATLAB never calls newplot/cla.
% cla is what resets XLimMode→'auto' and lets imagesc snap XLim to the
% data extent.  With hold on, XLimMode stays 'manual', XLim stays exactly
% as the zoom/pan tool set it, and the zoom stack is never corrupted.
%
% Callers (redrawSelected, onZoomPan, callDetectGUI) set xlim BEFORE
% calling drawSpec when they want to change the view.

app = guidata(mainFig);

tL = xl_s(1);
tR = xl_s(2);

pt1 = max(1, round(tL * app.fs) + 1);
pt2 = min(app.Nsamp, round(tR * app.fs) + 1);
if pt2 <= pt1 + 10
    return;
end

seg  = app.rear(pt1:pt2);
npts = pt2 - pt1 + 1;

% Match the original call_detection_gui.m scaling exactly:
%   pt_len_fft = max(2^(nextpow2(npts/1000)-1), 128)
% The previous version here divided by 100 (not 1000) and skipped the
% "-1" power-of-two step-down, which made nfft 16-32x too large at
% typical view widths (e.g. ~32768 pts instead of ~1024 for an 8 s / 2M
% sample recording). An oversized nfft means each FFT window spans far
% more time than a bat call lasts (~1-5 ms), so the call's fast FM sweep
% gets averaged/smeared across the window -> blurry spectrogram.
nfft = max(2^(nextpow2(npts/1000)-1), 128);
novl = round(nfft * 0.9);

try
    [~, F, T, P] = spectrogram(double(seg), nfft, novl, nfft, app.fs);
    P = 10*log10(abs(P) + eps);
    % spectrogram()'s T is already centered on each window (T(1) ~= nfft/(2*fs)
    % for a window starting at the segment's first sample), so the absolute
    % time of column k is just (pt1-1)/fs + T(k). The previous line here
    % subtracted an extra nfft/(2*fs), which the original call_detection_gui.m
    % never did (it used T*1e3 + pt_range(1)/fs*1e3, no half-window term) —
    % that extra subtraction shifted the whole spectrogram image half a
    % window-length EARLIER than true time, while the on/off boundary lines
    % (drawn from raw sample/fs, unshifted) stayed at the correct time. At
    % small nfft the shift is sub-millisecond, but it grows with nfft/fs.
    t_off = (pt1-1)/app.fs;

    % --- Delete only our managed objects; leave xlines (specBounds) intact ---
    % We do NOT call cla() — that resets XLimMode→'auto' and wipes zoom stack.
    if isfield(app,'hSpecImg') && ~isempty(app.hSpecImg) && isgraphics(app.hSpecImg)
        delete(app.hSpecImg);
    end
    if isfield(app,'hSpecCallMarkers') && ~isempty(app.hSpecCallMarkers)
        ok = isgraphics(app.hSpecCallMarkers);
        delete(app.hSpecCallMarkers(ok));
    end
    app.hSpecCallMarkers = gobjects(0);

    % --- Draw with hold ON so imagesc cannot call newplot/cla ---
    hold(app.axSpec, 'on');

    app.hSpecImg = imagesc(app.axSpec, T + t_off, F/1000, P);
    uistack(app.hSpecImg, 'bottom');   % image sits below markers + xlines

    set(app.axSpec, 'YDir', 'normal'); % axis xy equivalent, avoids any limit side-effects
    ylim(app.axSpec, app.opts.harmBand_kHz);

    % Colormap + contrast
    if exist('parula','file')
        colormap(app.axSpec, 'parula');
    else
        colormap(app.axSpec, 'jet');
    end
    pmin = min(P(:));  pmax = max(P(:));
    cmin = pmin + (pmax - pmin) * app.sldCaxis.Value;
    caxis(app.axSpec, [cmin, pmax]);
    app.curr_caxis_range = [pmin, pmax];

    % Labels + title
    xlabel(app.axSpec, 'Time (s)');
    ylabel(app.axSpec, 'Freq (kHz)');
    k = max(1, min(app.state.selectedIdx, numel(app.state.calls_on)));
    if ~isempty(app.state.calls_on)
        tOn  = (app.state.calls_on(k)-1)/app.fs;
        tOff = (app.state.calls_off(k)-1)/app.fs;
        durSamp = app.state.calls_off(k) - app.state.calls_on(k) + 1;
        % Each call carries its OWN channel_marked now (whichever mic was
        % loudest when it was detected, or whichever was displayed when it
        % was manually added) — compare that to the currently viewed channel.
        callCh = app.state.channel_marked_fixed(app.state.dispToFixed(k));
        if app.chSel == callCh
            chStr = sprintf('Ch %d', app.chSel);
        else
            chStr = sprintf('Ch %d (view) | marked on Ch %d', app.chSel, callCh);
        end
        title(app.axSpec, sprintf('Call %d/%d — %s  |  on %.4fs  off %.4fs  dur %.1fms', ...
            k, numel(app.state.calls_on), chStr, tOn, tOff, durSamp/app.fs*1000));
    else
        title(app.axSpec, sprintf('Ch %d spectrogram', app.chSel));
    end

    % Call markers (numbered dots).
    % Compute yMark directly from opts (not from ylim()) to avoid any
    % stale-YLim issue when hold(on) is active.
    yLo   = app.opts.harmBand_kHz(1);
    yHi   = app.opts.harmBand_kHz(2);
    yMark = yLo + 0.82*(yHi - yLo);   % 82% up — leaves headroom below title
    cKeep  = [1 0 1];   % magenta — matches waveform panel; blue was hard to see on the parula colormap
    hMarkers = gobjects(0);
    for kk = 1:numel(app.state.calls_on)
        tt = (app.state.calls_on(kk)-1)/app.fs;
        if tt >= tL && tt <= tR
            col = cKeep;
            if kk == k, col = [1 0.50 0]; end
            hp = plot(app.axSpec, tt, yMark, 'o', ...
                'MarkerFaceColor', col, 'MarkerEdgeColor', col, 'MarkerSize', 6);
            ht = text(app.axSpec, tt, yMark, sprintf('%d', kk), ...
                'HorizontalAlignment','center','VerticalAlignment','top', ...
                'FontSize',8,'Color',col,'Clipping','on');
            % Click the dot/number to select this call.
            set([hp ht], 'ButtonDownFcn', @(~,~) gui.onCallMarkerClick(mainFig, kk));
            hMarkers(end+1) = hp; %#ok<AGROW>
            hMarkers(end+1) = ht; %#ok<AGROW>
        end
    end
    app.hSpecCallMarkers = hMarkers;

    hold(app.axSpec, 'off');

    % xlim() is intentionally absent — see header comment.

catch ME
    hold(app.axSpec, 'off');
    title(app.axSpec, ['Spec error: ' ME.message]);
end

guidata(mainFig, app);
end
