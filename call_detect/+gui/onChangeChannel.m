function onChangeChannel(mainFig, direction, targetCh)
%ONCHANGECHANNEL  Switch the display channel without re-detecting calls.
%
%   The call pool (calls_on_fixed, calls_off_fixed, etc.) already comes
%   from the composite auto-channel-following envelope built by
%   detect.buildAutoChannelEnvelope.m (loudest mic per time bin), so it
%   already reflects the bat moving around the room — switching the
%   DISPLAY channel here is purely for visual inspection and does not
%   affect detection at all.
%
%   app.env_dB / app.noiseFloor_dB ARE updated here — they drive the
%   overview panel, which now shows the currently-viewed channel's own
%   envelope, matching the spectrogram and waveform panels below it. The
%   frozen composite used for actual detection/threshold decisions lives
%   separately in app.env_dB_det / app.noiseFloor_dB_det and is NEVER
%   touched by a channel switch.
%
%   direction: +1 (next channel), -1 (previous channel), or 0 (use targetCh)
%   targetCh:  (optional) absolute channel number; used when direction == 0

app = guidata(mainFig);

if nargin >= 3 && ~isempty(targetCh)
    newCh = targetCh;                          % direct jump
else
    newCh = app.chSel + direction;
    newCh = mod(newCh - 1, app.nCh) + 1;      % wrap around 1..nCh
end

% --- Update display channel (signal only) ---
app.chSel  = newCh;
app.rear   = app.sig(:, newCh);
app.rearBP = detect.bandpass3(app.rear, app.fs, app.opts.bpHz);

% Recompute envelope for the overview display panel (display only — the
% candidate pool and its autoKeep_fixed mask are NOT touched here; those
% always evaluate against the frozen composite, app.env_dB_det).
env = abs(hilbert(app.rearBP));
env = movmean(env, max(1, round((app.opts.envSmooth_ms/1000)*app.fs)));
app.env_dB        = 20*log10(env + eps);
app.noiseFloor_dB = median(app.env_dB);

% NOTE: app.state.calls_on/off/fixed/autoKeep/manualKeep are NOT changed
% here. The call list is the same regardless of which channel you're viewing.

% Update channel label
app.txtChSel.String = num2str(newCh);

% Save current view window so it survives the redraw
try
    xl = xlim(app.axSpec);
    if ~isfinite(xl(1)) || ~isfinite(xl(2)) || diff(xl) <= 0
        xl = [];
    end
catch
    xl = [];
end

guidata(mainFig, app);
gui.redrawAll(mainFig);
gui.redrawAllCh(mainFig);

% Restore the same time window (channel switch must not reset view position)
if ~isempty(xl)
    app = guidata(mainFig);
    xlim(app.axSpec, xl);
    xlim(app.axWave,  xl);  % manual sync (linkaxes removed)
    gui.drawSpec(mainFig, xl);
    gui.drawWave(mainFig, xl);
    % Re-fetch AFTER drawSpec/drawWave, not before — both fetch their own
    % copy of app, update their own handles, and save independently via
    % guidata. Saving the app copy fetched above (before they ran) would
    % clobber their updates. See gui.redrawSelected.m for the same fix and
    % the ghost-marker bug this exact pattern caused elsewhere.
    app = guidata(mainFig);
    gui.updateViewport(mainFig);
    guidata(mainFig, app);
end
end
