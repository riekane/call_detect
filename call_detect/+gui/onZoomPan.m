function onZoomPan(mainFig)
% onZoomPan  Recompute spectrogram + waveform when user pans or zooms axSpec/axWave.
%   Registered as ActionPostCallback on the zoom and pan objects in wireCallbacks.

app = guidata(mainFig);
if ~isgraphics(app.axSpec), return; end

xl = xlim(app.axSpec);

% Sync axWave manually (linkaxes removed — see buildUI comment).
xlim(app.axWave, xl);

gui.drawSpec(mainFig, xl);
gui.drawWave(mainFig, xl);

% Re-fetch AFTER drawSpec/drawWave, not before. Both of those functions
% fetch their own copy of app, update their own handles (hSpecImg,
% hSpecCallMarkers, hWaveLine), and save via their own guidata(mainFig,
% app) call. If we kept using the copy fetched at the top of this
% function, our own guidata save below would overwrite the store with a
% stale copy that never knew about those updates — silently reverting
% them. See gui.redrawSelected.m for the same fix and the visible bug
% (ghost call markers after delete) this caused.
app = guidata(mainFig);

% Re-draw on/off boundary lines for selected call
if ~isempty(app.state.calls_on)
    k   = max(1, min(app.state.selectedIdx, numel(app.state.calls_on)));
    tOn  = (app.state.calls_on(k)-1)/app.fs;
    tOff = (app.state.calls_off(k)-1)/app.fs;

    hold(app.axSpec,'on');
    try
        if isgraphics(app.specBounds.on),  delete(app.specBounds.on);  end
        if isgraphics(app.specBounds.off), delete(app.specBounds.off); end
    catch
    end
    app.specBounds.on  = xline(app.axSpec, tOn,  'g--','LineWidth',1.5);
    app.specBounds.off = xline(app.axSpec, tOff, 'b--','LineWidth',1.5);
    hold(app.axSpec,'off');
end

guidata(mainFig, app);

% Move viewport patches (all-channels window + main overview panel) —
% cheap, just updates XData on already-created patches.
gui.updateViewport(mainFig);

% Force an immediate repaint so the new view is visible right away rather
% than waiting for the next unrelated event to trigger a redraw (see
% gui.onResetView.m for the symptom this fixes: a reset/zoom-out that
% "goes through" with no visible change until you interact again).
drawnow;
end
