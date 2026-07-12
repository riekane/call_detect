function [calls, detInfo] = callDetectGUI(sig, fs, opts, meta, chSel, env_dB_auto, noiseFloor_dB_auto, chOfSample_auto)
%CALLDETECTGUI Modular GUI entry point (now includes meta for export-preview table).
%
%   chSel (optional): STARTING DISPLAY column of sig (default 1). Detection
%   no longer depends on this — see env_dB_auto/chOfSample_auto below.
%
%   env_dB_auto/noiseFloor_dB_auto/chOfSample_auto: composite, auto-channel-
%   following detection envelope from detect.buildAutoChannelEnvelope.m —
%   required (built once in Call_detect.m and reused for the Step 2
%   threshold preview and here, so it's only computed once per file).

if nargin < 4 || isempty(meta)
    meta = struct('bat',"", 'date',"", 'trial',"");
end
if nargin < 5 || isempty(chSel)
    chSel = 1;
end
if nargin < 8
    error('callDetectGUI: env_dB_auto/noiseFloor_dB_auto/chOfSample_auto are required — build them with detect.buildAutoChannelEnvelope.m first.');
end

if ~isnumeric(sig) || ndims(sig) ~= 2 || size(sig,1) < 1
    error('sig must be a numeric Nsamp x N matrix.');
end
if ~isscalar(fs) || ~isfinite(fs) || fs <= 0
    error('fs must be a positive finite scalar.');
end

% Build initial state (detection happens ONCE here, on the composite envelope)
app = gui.initState(sig, fs, opts, meta, chSel, env_dB_auto, noiseFloor_dB_auto, chOfSample_auto);

% Build UI (two windows) and store handles into app
app = gui.buildUI(app);

% Wire callbacks
gui.wireCallbacks(app.mainFig);

% Set initial xlim on both axes (linkaxes removed — synced manually).
tFull = (app.Nsamp - 1) / fs;
xlim(app.axSpec, [0, tFull]);
xlim(app.axWave,  [0, tFull]);

% Initial draw.
gui.redrawAll(app.mainFig);

% Block until OK/Cancel
uiwait(app.mainFig);

% If figures were closed unexpectedly
if ~ishandle(app.mainFig)
    calls = struct([]);
    detInfo = struct('accepted',false);
    return;
end

% Pull final app state
app = guidata(app.mainFig);

% Build outputs
[calls, detInfo] = gui.buildOutputs(app);

% Close windows
gui.safeClose(app);
end
