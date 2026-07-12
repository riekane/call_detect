function redrawSelected(mainFig)
% redrawSelected  Update spectrogram for the current view and mark the selected call.
%   Does NOT auto-zoom — the user controls the view by zooming/panning manually,
%   just like the original GUI.  onZoomPan syncs axWave manually and recomputes
%   the spectrogram whenever the user pans or zooms.

app = guidata(mainFig);

% ------------------------------------------------------------------
% Nothing to show
% ------------------------------------------------------------------
if isempty(app.state.calls_on)
    cla(app.axSpec);
    title(app.axSpec, 'No calls — adjust threshold or add manually');
    guidata(mainFig, app);
    return;
end

k   = max(1, min(app.state.selectedIdx, numel(app.state.calls_on)));
on  = max(1, min(app.Nsamp, app.state.calls_on(k)));
off = max(1, min(app.Nsamp, app.state.calls_off(k)));
if off < on, tmp = on; on = off; off = tmp; end

tOn  = (on -1)/app.fs;
tOff = (off-1)/app.fs;

% ------------------------------------------------------------------
% Compute and draw spectrogram for whatever window is currently shown.
% On first draw, axSpec spans the full recording (auto-scaled by MATLAB).
% ------------------------------------------------------------------
xl = xlim(app.axSpec);
gui.drawSpec(mainFig, xl);

% Re-fetch AFTER drawSpec, not before.  drawSpec.m fetches its own copy of
% app, updates app.hSpecImg/app.hSpecCallMarkers, and saves via its own
% guidata(mainFig, app) call. If we kept using the copy of app fetched at
% the top of this function (from BEFORE drawSpec ran), our own guidata
% save below would overwrite the store with a stale copy that never knew
% about drawSpec's fresh markers — silently reverting app.hSpecCallMarkers
% to whatever it was before this call. Next time drawSpec ran, it would
% see that stale/empty value and skip deleting the (still-visible,
% now-orphaned) old markers before drawing new ones. This was the cause of
% deleted/renumbered calls leaving a "ghost" marker behind on the
% spectrogram — the delete never actually took visual effect because the
% handle deleting it was pointing at the wrong generation of markers.
app = guidata(mainFig);

% ------------------------------------------------------------------
% Overlay on/off boundaries on axSpec
% ------------------------------------------------------------------
hold(app.axSpec,'on');
try
    if isgraphics(app.specBounds.on),  delete(app.specBounds.on);  end
    if isgraphics(app.specBounds.off), delete(app.specBounds.off); end
catch
end
app.specBounds.on  = xline(app.axSpec, tOn,  'g--','LineWidth',1.5);
app.specBounds.off = xline(app.axSpec, tOff, 'b--','LineWidth',1.5);
hold(app.axSpec,'off');

% ------------------------------------------------------------------
% No boundary overlays on axWave — the waveform is kept clean.
% Boundaries are visible on the spectrogram above.
% ------------------------------------------------------------------
app.roi = detect.clearROIs(app.roi);   % clear any leftover ROIs

guidata(mainFig, app);
end
