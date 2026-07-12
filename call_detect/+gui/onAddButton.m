function onAddButton(mainFig)
% onAddButton  Add a call by clicking on the waveform (like original GUI).
%   Workflow:
%     1. Bring mainFig forward; user clicks anywhere on axWave
%     2. Snap click to nearest local envelope peak (±1 ms)
%     3. Expand bounds using current threshold
%     4. Optionally refine to main burst
%     5. Append to candidate pool as force-kept

app = guidata(mainFig);

% Prompt user in status text
app.txtSel.String = 'CLICK on the waveform at the call peak  (press Esc or click outside to cancel)';
guidata(mainFig, app);
drawnow;

% Bring main figure forward; set waveform as current axes
figure(mainFig);
axes(app.axWave);

% Wait for one click
try
    [tClick, ~, btn] = ginput(1);
catch
    app.txtSel.String = 'Add cancelled.';
    guidata(mainFig, app);
    return;
end

if isempty(tClick) || btn == 27   % Esc or no click
    app.txtSel.String = 'Add cancelled.';
    guidata(mainFig, app);
    return;
end

% Re-read app (may have been updated during ginput)
app = guidata(mainFig);

% Convert click time to sample index
sClick = max(1, min(numel(app.env_dB), round(tClick * app.fs) + 1));

% Snap to local envelope peak (±1 ms)
pkWinS = max(1, round(0.001 * app.fs));
aPk = max(1, sClick - pkWinS);
bPk = min(numel(app.env_dB), sClick + pkWinS);
[~, iPk] = max(app.env_dB(aPk:bPk));
sPk = aPk + iPk - 1;

% Expand on/off from peak using current threshold
thr = app.noiseFloor_dB + app.state.thrAboveNoise_dB;

on = sPk;
while on > 1 && app.env_dB(on) > thr
    on = on - 1;
end

off = sPk;
while off < numel(app.env_dB) && app.env_dB(off) > thr
    off = off + 1;
end

% Optional bound refinement
if isfield(app.opts,'boundRefine_enable') && app.opts.boundRefine_enable
    [on, off] = gui.refineBoundsMainBurst(app.env_dB, app.fs, on, off, app.opts);
end

% Guarantee minimum window (avoids NaN in feature table when click lands
% below threshold so envelope expansion produces on == off).
minSamp = max(2, round(app.opts.minCallDur_ms/1000 * app.fs));
if off <= on
    on  = max(1,          sPk - floor(minSamp/2));
    off = min(app.Nsamp,  sPk + ceil(minSamp/2));
elseif (off - on) < minSamp
    pad = ceil((minSamp - (off-on)) / 2);
    on  = max(1,         on  - pad);
    off = min(app.Nsamp, off + pad);
end

% Append to candidate pool; mark as force-kept.
% Record the DISPLAY channel as the source for this call's timestamp —
% the user clicked while viewing this channel, so onset reflects its arrival time.
app.state.calls_on_fixed(end+1)      = on;
app.state.calls_off_fixed(end+1)     = off;
app.state.manualKeep_fixed(end+1)    = true;
app.state.channel_marked_fixed(end+1) = app.chSel;

% Sort all candidates chronologically (keep every per-candidate array in sync)
[app.state.calls_on_fixed, ord] = sort(app.state.calls_on_fixed(:));
app.state.calls_off_fixed       = app.state.calls_off_fixed(ord);
app.state.manualKeep_fixed      = app.state.manualKeep_fixed(ord);
app.state.channel_marked_fixed  = app.state.channel_marked_fixed(ord);

[app.state.calls_on_fixed, app.state.calls_off_fixed] = gui.scrubBounds( ...
    app.state.calls_on_fixed, app.state.calls_off_fixed, app.Nsamp);

% Must use the FROZEN composite (env_dB_det), not the current display
% channel's env_dB — otherwise which OTHER candidates stay kept would
% depend on whichever channel happens to be on screen. See onThrChanged.m.
app.state.autoKeep_fixed = gui.computeAutoKeepMask( ...
    app.env_dB_det, app.noiseFloor_dB_det, app.state.thrAboveNoise_dB, ...
    app.state.calls_on_fixed, app.state.calls_off_fixed);

[app.state.calls_on, app.state.calls_off, app.state.dispToFixed] = gui.applyFilter(app.state);

% Select the newly added call
newFixedIdx = find(app.state.manualKeep_fixed, 1, 'last');
newDispIdx  = find(app.state.dispToFixed == newFixedIdx, 1, 'first');
if ~isempty(newDispIdx)
    app.state.selectedIdx = newDispIdx;
end

guidata(mainFig, app);
gui.redrawAll(mainFig);
end
