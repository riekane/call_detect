function app = initState(sig, fs, opts, meta, chSel, env_dB_auto, noiseFloor_dB_auto, chOfSample_auto)
%INITSTATE_V7 Initialize analysis + detection + candidate pool. No UI here.
%
%   chSel (optional): which column of sig to use as the STARTING DISPLAY
%   channel (default 1). This no longer determines detection — see below.
%
%   env_dB_auto / noiseFloor_dB_auto / chOfSample_auto: the composite,
%   auto-channel-following detection envelope built once by
%   detect.buildAutoChannelEnvelope.m (same object used for the Step 2
%   threshold preview, passed through here so it's computed only once per
%   file). Detection candidates come from THIS envelope, not from a single
%   fixed channel — each candidate's channel_marked is read off
%   chOfSample_auto at that candidate's onset sample, i.e. whichever mic
%   was "winning" (loudest) at that moment.
%
%   Threshold comes directly from opts.initThrAboveNoise_dB — no auto-bumping.
%
%   NOTE: there is deliberately no bandwidth-validity gate here (an earlier
%   version silently dropped candidates with near-zero measured ridge
%   bandwidth). That relied on the same kind of single-channel frequency
%   estimate this pipeline no longer trusts for anything but coarse
%   detection — see defaultOpts.m's note on deferred spectral features.
%   Detection now relies purely on amplitude threshold + duration/
%   separation, same as the original call_detection_gui.m.

if nargin < 5 || isempty(chSel)
    chSel = 1;
end

Nsamp = size(sig,1);
nCh   = size(sig,2);

% Display-channel signal (spectrogram + waveform panels only; NOT detection)
rear   = sig(:, chSel);
rearBP = detect.bandpass3(rear, fs, opts.bpHz);

% Display-channel envelope, for the OVERVIEW panel only — matches whatever
% gui.onChangeChannel.m computes when you switch channels, so the overview
% panel always shows the same channel as the spectrogram/waveform below it.
% This is entirely separate from detection (see env_dB_auto below).
envDisp = abs(hilbert(rearBP));
envDisp = movmean(envDisp, max(1, round((opts.envSmooth_ms/1000)*fs)));
env_dB_disp        = 20*log10(envDisp + eps);
noiseFloor_dB_disp = median(env_dB_disp);

% -------------------------------------------------------
% Initial detection ONCE, on the composite auto-channel envelope
% -------------------------------------------------------
env_dB_auto        = env_dB_auto(:);
thrDetect          = opts.initThrAboveNoise_dB;
[cOn, cOff] = detect.detectCalls_dB(env_dB_auto, fs, noiseFloor_dB_auto, thrDetect, opts);
[cOn, cOff] = gui.scrubBounds(cOn, cOff, Nsamp);

% Optional: refine bounds to main burst to trim echoes
if isfield(opts,'boundRefine_enable') && opts.boundRefine_enable && ~isempty(cOn)
    for k = 1:numel(cOn)
        [cOn(k), cOff(k)] = gui.refineBoundsMainBurst(env_dB_auto, fs, cOn(k), cOff(k), opts);
    end
    [cOn, cOff] = gui.scrubBounds(cOn, cOff, Nsamp);
end

% -------------------------------------------------------
% Use threshold exactly as set by the user (no auto-bumping).
% opts.initThrAboveNoise_dB was set interactively in selectThreshold.
% -------------------------------------------------------
thrStart = opts.initThrAboveNoise_dB;

% -------------------------------------------------------
% State
% -------------------------------------------------------
state = struct();
state.thrAboveNoise_dB = thrStart;

state.calls_on_fixed  = cOn;
state.calls_off_fixed = cOff;

% Per-candidate channel: whichever mic was "winning" (loudest, per
% detect.buildAutoChannelEnvelope) at this candidate's onset sample.
% Manually added calls (onAddButton) record whichever channel was
% actively displayed when the user clicked instead.
chOfSample_auto = chOfSample_auto(:);
if isempty(cOn)
    state.channel_marked_fixed = zeros(0,1);
else
    onClamped = max(1, min(Nsamp, round(cOn)));
    state.channel_marked_fixed = chOfSample_auto(onClamped);
end

% Manual override per candidate (Toggle forces keep)
state.manualKeep_fixed = false(numel(cOn),1);

% Auto keep mask at START threshold
state.autoKeep_fixed = gui.computeAutoKeepMask(env_dB_auto, noiseFloor_dB_auto, thrStart, cOn, cOff);

% Working list (kept)
[state.calls_on, state.calls_off, state.dispToFixed] = gui.applyFilter(state);

% GUI interaction state
state.selectedIdx = min(1, max(1, numel(state.calls_on)));
state.mode = "none";
state.accepted = false;

% Precompute decimated rough sig for all-channel display (same as original chsel_gui)
deci_len = 1000;
nFull    = floor(size(sig,1) / deci_len) * deci_len;
sigRough = zeros(nFull/deci_len, nCh);
for iCh_ = 1:nCh
    ch_ = sig(1:nFull, iCh_);
    sigRough(:,iCh_) = max(reshape(ch_, deci_len, []), [], 1);
end
sigRough_t = (0:size(sigRough,1)-1) / fs * deci_len;
shift_gap  = max(sigRough(:));
shift_gap  = ceil(shift_gap / 0.01) * 0.01;

% App container
app = struct();
app.sig  = sig;
app.fs   = fs;
app.opts = opts;
app.meta = meta;
app.rear        = rear;    % current DISPLAY channel signal (raw)
app.rearBP      = rearBP;  % bandpass-filtered version — used for clean waveform display
app.chSel       = chSel;   % current DISPLAY channel (changes with ◀▶) — display only
app.nCh   = nCh;
app.sigRough   = sigRough;
app.sigRough_t = sigRough_t;
app.shift_gap  = shift_gap;

% Overview panel envelope — follows the DISPLAY channel (updated by
% gui.onChangeChannel.m on every channel switch), so the overview panel
% always matches whatever's shown in the spectrogram/waveform below it.
app.env_dB        = env_dB_disp;
app.noiseFloor_dB = noiseFloor_dB_disp;

% Composite auto-channel-following envelope — DRIVES detection. Frozen:
% does NOT change when the user switches the display channel. Detection
% decisions (autoKeep_fixed, threshold slider) always evaluate against
% this, never against app.env_dB above.
app.env_dB_det        = env_dB_auto;
app.noiseFloor_dB_det = noiseFloor_dB_auto;
app.chOfSample_det     = chOfSample_auto;   % per-sample "which mic is loudest" map

app.Nsamp = Nsamp;
app.state = state;
% Spectrogram child handles — drawSpec deletes/replaces these each redraw
% instead of calling cla() (which resets XLimMode and corrupts zoom stack).
app.hSpecImg          = [];
app.hSpecCallMarkers  = gobjects(0);
end
