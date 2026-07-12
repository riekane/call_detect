function opts = defaultOpts()
%Central place for all tunable parameters.

opts = struct();

% Detection band (rear only)
opts.bpHz = [20000 100000];

% FIRST HARMONIC band for all spectral features + displayed spectrograms
opts.harmBand_kHz = [20 70];

% Envelope smoothing
opts.envSmooth_ms = 0.6;

% Detection criteria (candidate creation)
opts.minCallDur_ms = 0.5;    % ignore fragments shorter than this
opts.minCallSep_ms = 10.0;   % suppress second onset within 10 ms of previous
opts.mergeGap_ms   = 5.0;    % merge fragments whose gap is ≤ 5 ms (within-call dips)

% Baseline threshold (your "good" default)
opts.initThrAboveNoise_dB = 12;

% Windows
opts.callHalfWin_s    = 0.020;
opts.contextHalfWin_s = 1.50;

% Tight display padding around editable bounds
opts.callPad_s     = 0.002;
opts.callSpecPad_s = 0.030;

% Fixed spectrogram settings for FEATURE EXTRACTION ONLY (ridge/bandwidth/
% peak-freq functions: feature_ridgeFreqs.m, minMaxFreqFromSpec.m,
% ridgeStartEndFreqFromSpec.m). NOT used by the live spectrogram display —
% gui/drawSpec.m intentionally computes its own nfft that scales with the
% current view width, matching the original call_detection_gui.m's
% zoom-adaptive behavior. Do not point drawSpec.m at these fixed values;
% that reintroduces the old blur-at-wide-zoom bug (oversized FFT window
% smears a ~1-5ms call across a much longer time span).
opts.specWin  = 256;
opts.specOvl  = 192;
opts.specNfft = 512;

% Plot decimation
opts.maxSegForPlot = 6000;   % min/max pairs → 3000 bins; keeps spikes sharp

% --- Auto boundary refinement to cut off echoes (main burst) ---
opts.boundRefine_enable = true;
opts.boundRefine_dropFromPeak_dB = 14;
opts.boundRefine_quiet_ms = 0.20;
opts.boundRefine_pad_ms = 0.30;
opts.boundRefine_startDrop_dB = 18;

% --- Ridge frequency logic knobs ---
% ridgeEdgeDropEnd_dB: how far below the slice peak (at call end) to consider
% as "signal" for endLow_kHz.  36 dB was too loose — at nfft=512/fs=250kHz
% the lowest bin ≥20 kHz is 20.0195 kHz, and broad background noise fills
% the band within 36 dB, so endLow always hit that floor bin.  18 dB is
% tighter: captures the main FM sweep energy without including noise floor.
opts.ridgeActiveDrop_dB = 12;
opts.ridgeEdgeDropStart_dB = 18;
opts.ridgeEdgeDropEnd_dB   = 18;
% NOTE: feature_ridgeFreqs.m and friends (minMaxFreqFromSpec.m,
% ridgeStartEndFreqFromSpec.m, feature_peakFreqWelch.m) are currently NOT
% called anywhere in the marking pipeline (see deriveCallTable_full.m).
% Per-call spectral features were deliberately deferred to a later,
% separate analysis stage rather than computed automatically at marking
% time, since a single mic's measured frequency/amplitude/bandwidth isn't
% reliably representative of what the bat actually emitted (distance, mic
% directionality, and atmospheric absorption all distort it) — especially
% here, where the detection channel changes as the bat moves around the
% room. These functions are kept in the codebase, unused for now, so a
% future feature-extraction script (ideally combined with position data)
% can reuse them.

% ==============================================================
% Auto-channel selection (bat-follows-mic detection)
% ==============================================================
% See detect.buildAutoChannelEnvelope.m. Splits the recording into bins,
% picks whichever channel is loudest in each bin, and splices those
% per-bin envelopes into one continuous detection signal — so detection
% automatically follows the bat around a multi-mic room instead of being
% tied to one fixed channel for the whole trial.

opts.chSelectBin_s = 0.5;                 % nominal bin length (s); doubles
                                           % automatically when no channel
                                           % clears chSelectMinPeakAboveNoise_dB
                                           % (i.e. a genuinely quiet stretch)
opts.chSelectSearchRadius_s = 0.05;       % +/- window (s) around a nominal
                                           % bin boundary to search for the
                                           % quietest splice point when the
                                           % winning channel is about to change
opts.chSelectMinPeakAboveNoise_dB = 5;    % min margin above a channel's own
                                           % noise floor to accept it as a
                                           % bin's "winner" (this is a coarse
                                           % gate on WHICH CHANNEL to use, not
                                           % the call-acceptance threshold —
                                           % that's opts.initThrAboveNoise_dB,
                                           % set interactively in Step 2)
end
