function moveBound(mainFig, roiHandle, which)
app = guidata(mainFig);
if isempty(app.state.calls_on)
    return;
end

kDisp = max(1, min(app.state.selectedIdx, numel(app.state.calls_on)));
fixedIdx = app.state.dispToFixed(kDisp);

pos = roiHandle.Position;
sNew = round(pos(1,1)*app.fs) + 1;
sNew = max(1, min(numel(app.rear), sNew));

minDurS = round((app.opts.minCallDur_ms/1000)*app.fs);

onS  = app.state.calls_on_fixed(fixedIdx);
offS = app.state.calls_off_fixed(fixedIdx);

if which == "on"
    onS = min(sNew, offS - minDurS);
else
    offS = max(sNew, onS + minDurS);
end

app.state.calls_on_fixed(fixedIdx)  = onS;
app.state.calls_off_fixed(fixedIdx) = offS;

[app.state.calls_on_fixed, app.state.calls_off_fixed] = gui.scrubBounds(app.state.calls_on_fixed, app.state.calls_off_fixed, app.Nsamp);

% NOTE: must evaluate against the FROZEN composite (env_dB_det), not the
% current display channel's env_dB — otherwise which candidates are kept
% would depend on whichever channel happens to be on screen when you drag
% a bound. See gui.onThrChanged.m for the same rule.
app.state.autoKeep_fixed = gui.computeAutoKeepMask( ...
    app.env_dB_det, app.noiseFloor_dB_det, app.state.thrAboveNoise_dB, ...
    app.state.calls_on_fixed, app.state.calls_off_fixed);

[app.state.calls_on, app.state.calls_off, app.state.dispToFixed] = gui.applyFilter(app.state);

guidata(mainFig, app);
gui.redrawAll(mainFig);
end
