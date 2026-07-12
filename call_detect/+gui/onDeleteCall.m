function onDeleteCall(mainFig)
% Delete selected call permanently from candidate pool.

app = guidata(mainFig);

if isempty(app.state.calls_on)
    return;
end

% Selected call in WORKING list
kDisp = max(1, min(app.state.selectedIdx, numel(app.state.calls_on)));
fixedIdx = app.state.dispToFixed(kDisp);

% Remove from candidate pool arrays (fixed)
keep = true(numel(app.state.calls_on_fixed),1);
keep(fixedIdx) = false;

app.state.calls_on_fixed       = app.state.calls_on_fixed(keep);
app.state.calls_off_fixed      = app.state.calls_off_fixed(keep);
app.state.manualKeep_fixed     = app.state.manualKeep_fixed(keep);
app.state.channel_marked_fixed = app.state.channel_marked_fixed(keep);

% Recompute auto mask under current threshold. Must use the FROZEN
% composite (env_dB_det), not the current display channel's env_dB —
% otherwise which candidates stay kept would depend on whichever channel
% happens to be on screen when you delete. See gui.onThrChanged.m.
app.state.autoKeep_fixed = gui.computeAutoKeepMask( ...
    app.env_dB_det, app.noiseFloor_dB_det, app.state.thrAboveNoise_dB, ...
    app.state.calls_on_fixed, app.state.calls_off_fixed);

% Rebuild working list
[app.state.calls_on, app.state.calls_off, app.state.dispToFixed] = gui.applyFilter(app.state);

% Update selection
n = numel(app.state.calls_on);
app.state.selectedIdx = max(1, min(kDisp, max(1,n)));

guidata(mainFig, app);
gui.redrawAll(mainFig);
end
