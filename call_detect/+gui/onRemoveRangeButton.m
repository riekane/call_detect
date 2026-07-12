function onRemoveRangeButton(mainFig)
%ONREMOVERANGEBUTTON  Drag-select a time range on the waveform and delete
%   every kept call whose onset falls inside it — the multi-select delete
%   from the original call_detection_gui.m's button_remove_mark (rbbox
%   drag), reintroduced here alongside the table's one-at-a-time Delete.

app = guidata(mainFig);
app.txtSel.String = 'DRAG a box on the waveform to remove all calls in that range (click without dragging to cancel)';
guidata(mainFig, app);
drawnow;

figure(mainFig);
axes(app.axWave);

try
    waitforbuttonpress;
    p1   = get(app.axWave, 'CurrentPoint');
    rbbox;
    p2   = get(app.axWave, 'CurrentPoint');
catch
    app = guidata(mainFig);
    app.txtSel.String = 'Remove Range cancelled.';
    guidata(mainFig, app);
    return;
end

app = guidata(mainFig);  % re-read — state may have changed during the drag

tRange = sort([p1(1,1) p2(1,1)]);
if diff(tRange) <= 0
    app.txtSel.String = 'Remove Range cancelled (no range selected).';
    guidata(mainFig, app);
    return;
end

sRange = round(tRange * app.fs) + 1;

% Find KEPT calls (working list) whose onset falls in this range
inRange = app.state.calls_on >= sRange(1) & app.state.calls_on <= sRange(2);
if ~any(inRange)
    app.txtSel.String = 'No calls in that range.';
    guidata(mainFig, app);
    return;
end

fixedIdxToDelete = app.state.dispToFixed(inRange);

keep = true(numel(app.state.calls_on_fixed),1);
keep(fixedIdxToDelete) = false;

app.state.calls_on_fixed       = app.state.calls_on_fixed(keep);
app.state.calls_off_fixed      = app.state.calls_off_fixed(keep);
app.state.manualKeep_fixed     = app.state.manualKeep_fixed(keep);
app.state.channel_marked_fixed = app.state.channel_marked_fixed(keep);

% Must use the FROZEN composite (env_dB_det), not the current display
% channel's env_dB — otherwise which OTHER candidates stay kept would
% depend on whichever channel happens to be on screen. See onThrChanged.m.
app.state.autoKeep_fixed = gui.computeAutoKeepMask( ...
    app.env_dB_det, app.noiseFloor_dB_det, app.state.thrAboveNoise_dB, ...
    app.state.calls_on_fixed, app.state.calls_off_fixed);

[app.state.calls_on, app.state.calls_off, app.state.dispToFixed] = gui.applyFilter(app.state);

n = numel(app.state.calls_on);
app.state.selectedIdx = max(1, min(app.state.selectedIdx, max(1,n)));

app.txtSel.String = sprintf('Removed %d call(s).', numel(fixedIdxToDelete));

guidata(mainFig, app);
gui.redrawAll(mainFig);
end
