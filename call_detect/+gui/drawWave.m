function drawWave(mainFig, xl_s)
%DRAWWAVE  Draw the waveform trace for the CURRENT view window xl_s = [tL tR].
%
%   Companion to gui.drawSpec.m — same idea, same call sites (redrawAll's
%   initial draw and onZoomPan's live updates), so the waveform panel
%   shows genuine full-resolution detail when zoomed in on a single call,
%   instead of a global decimation computed once over the whole recording.
%
%   BUG THIS FIXES: the waveform panel used to be drawn once via
%   detect.plotDecimated(t, app.rear, opts.maxSegForPlot) using the FULL
%   recording, then just cropped by xlim() on zoom/pan. With
%   maxSegForPlot=6000 bins spread across a multi-second recording, each
%   bin can span several milliseconds — so a ~4ms call viewed at typical
%   zoom only showed a handful of coarse min/max points: a blocky,
%   misleading trace, even though the call's on/off timing (from the
%   detection envelope) was correct all along. The spectrogram never had
%   this problem because gui.drawSpec.m already recomputes fresh from raw
%   samples for whatever window is in view — this does the same for the
%   waveform line.
%
%   Only manages the waveform LINE itself (a persistent handle,
%   app.hWaveLine, updated in place — same pattern as app.hSpecImg in
%   drawSpec.m). Call markers (stars/numbers for kept/excluded calls) are
%   drawn separately by redrawAll.m and are positioned in absolute data
%   coordinates, so they aren't affected by how the underlying line is
%   resolved.

app = guidata(mainFig);

tL = xl_s(1);
tR = xl_s(2);

pt1 = max(1, round(tL * app.fs) + 1);
pt2 = min(app.Nsamp, round(tR * app.fs) + 1);
if pt2 <= pt1
    return;
end

npts   = pt2 - pt1 + 1;
maxPts = app.opts.maxSegForPlot;

if npts <= maxPts
    % Narrow enough view — plot every raw sample, full resolution.
    tSeg = ((pt1:pt2) - 1) / app.fs;
    ySeg = app.rear(pt1:pt2);
    tSeg = tSeg(:);
    ySeg = ySeg(:);
else
    % Wide view — min/max decimate just THIS visible segment (not the
    % whole recording), same peak-preserving approach as detect.plotDecimated.m.
    nBins = max(1, floor(maxPts / 2));
    edges = round(linspace(pt1, pt2 + 1, nBins + 1));

    tSeg = zeros(2*nBins, 1);
    ySeg = zeros(2*nBins, 1);

    for k = 1:nBins
        i1 = edges(k);
        i2 = max(i1, edges(k+1) - 1);
        seg = app.rear(i1:i2);

        [yMn, iMn] = min(seg);
        [yMx, iMx] = max(seg);

        if iMn <= iMx
            tSeg(2*k-1) = (i1 + iMn - 2) / app.fs;  ySeg(2*k-1) = yMn;
            tSeg(2*k  ) = (i1 + iMx - 2) / app.fs;  ySeg(2*k  ) = yMx;
        else
            tSeg(2*k-1) = (i1 + iMx - 2) / app.fs;  ySeg(2*k-1) = yMx;
            tSeg(2*k  ) = (i1 + iMn - 2) / app.fs;  ySeg(2*k  ) = yMn;
        end
    end
end

if ~isfield(app,'hWaveLine') || isempty(app.hWaveLine) || ~isgraphics(app.hWaveLine)
    hold(app.axWave, 'on');
    app.hWaveLine = plot(app.axWave, tSeg, ySeg, 'Color', [0 0 0], 'LineWidth', 0.5);
    uistack(app.hWaveLine, 'bottom');   % markers/stars stay on top
    hold(app.axWave, 'off');
else
    set(app.hWaveLine, 'XData', tSeg, 'YData', ySeg);
end

guidata(mainFig, app);
end
