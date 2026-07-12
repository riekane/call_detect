function onThrChanged(mainFig)
app = guidata(mainFig);

app.state.thrAboveNoise_dB = app.sld.Value;
app.txtThr.String = sprintf('%.1f dB', app.state.thrAboveNoise_dB);

% Threshold-only keep mask (bw filter applied in applyFilter).
% Always evaluate against the DETECTION channel envelope, not the current
% display channel — otherwise call counts vary with channel switching.
app.state.autoKeep_fixed = gui.computeAutoKeepMask( ...
    app.env_dB_det, app.noiseFloor_dB_det, app.state.thrAboveNoise_dB, ...
    app.state.calls_on_fixed, app.state.calls_off_fixed);

[app.state.calls_on, app.state.calls_off, app.state.dispToFixed] = gui.applyFilter(app.state);

n = numel(app.state.calls_on);
app.state.selectedIdx = max(1, min(app.state.selectedIdx, max(1,n)));

guidata(mainFig, app);
gui.redrawAll(mainFig);
end