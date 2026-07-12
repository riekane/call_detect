function T = deriveCallTable_full(sig, fs, calls, meta, opts)
%DERIVECALLTABLE_FULL  Build export table from detected calls.
%
%   sig   — [Nsamp × Nch] signal matrix (all channels). Kept as an input
%           for interface stability / future use; not indexed for
%           per-call features at this stage (see note below).
%   fs    — sample rate
%   calls — struct array with fields on_samp, off_samp, channel_marked
%   meta  — session metadata struct
%   opts  — defaultOpts struct (unused at this stage; kept for interface
%           stability so callers don't need to change their call sites)
%
% Output columns:
%   Metadata : bat, date, trial, condition, catchTrial, temperature_C, humidity_pct
%   Channel  : call_number, channel_marked
%   Timing   : timestamp_s, duration_ms
%
% SCOPE NOTE: per-call spectral/amplitude features (peak frequency,
% start/end frequency, bandwidth, FM slope, peak amplitude) are
% deliberately NOT computed here. A single mic's measured frequency and
% amplitude aren't reliably representative of what the bat actually
% emitted — distance, mic directionality, and atmospheric absorption all
% distort it, and here the marked channel changes as the bat moves around
% the room. Matching the original call_detection_gui.m's scope: mark call
% timing/location/channel now, defer proper acoustic feature extraction to
% a later, separate analysis stage (ideally combined with position data so
% the right channel/distance correction can be applied). The functions to
% compute these (detect.feature_ridgeFreqs.m, detect.feature_peakFreqWelch.m)
% are still in the codebase, unused, for that later stage to reuse.
%
% timestamp_s is the ARRIVAL time at channel_marked (raw onset sample /
% fs), not a corrected emission time.

if isvector(sig)
    sig = sig(:);   % accept single-channel vector for backward compatibility
end
n   = numel(calls);
nCh = size(sig, 2);

% -------------------------
% Safe metadata extraction
% -------------------------
function v = safeMeta(meta, field, default)
    if isstruct(meta) && isfield(meta, field)
        v = meta.(field);
    else
        v = default;
    end
end

batVal   = string(safeMeta(meta,'bat',   ""));
dateVal  = string(safeMeta(meta,'date',  ""));
trialVal = string(safeMeta(meta,'trial', ""));
condVal  = string(safeMeta(meta,'condition', ""));
catchVal = logical(safeMeta(meta,'catchTrial', false));
tempVal  = double(safeMeta(meta,'temperature_C', NaN));
humVal   = double(safeMeta(meta,'humidity_pct',  NaN));

bat            = repmat(batVal,   n, 1);
date           = repmat(dateVal,  n, 1);
trial          = repmat(trialVal, n, 1);
condition      = repmat(condVal,  n, 1);
catchTrial     = repmat(catchVal, n, 1);
temperature_C  = repmat(tempVal,  n, 1);
humidity_pct   = repmat(humVal,   n, 1);
call_number    = (1:n)';

% Per-call channel: read from calls struct if present, else 0 (unknown)
channel_marked = zeros(n,1);
for k = 1:n
    if isfield(calls(k), 'channel_marked') && ~isempty(calls(k).channel_marked)
        channel_marked(k) = double(calls(k).channel_marked);
    end
end

% -------------------------
% Per-call timing only
% -------------------------
timestamp_s = nan(n,1);
duration_ms = nan(n,1);

for k = 1:n
    on  = calls(k).on_samp;
    off = calls(k).off_samp;
    if off <= on, continue; end

    chK = channel_marked(k);
    if chK < 1 || chK > nCh
        % channel unknown/out of range — timing is still channel-independent
        % (onset/offset are sample indices computed from the composite
        % detection envelope, not from a specific column of sig)
    end

    timestamp_s(k) = (on-1)/fs;
    duration_ms(k) = (off-on+1)/fs * 1000;
end

% -------------------------
% Assemble table
% -------------------------
T = table( ...
    bat, date, trial, condition, catchTrial, temperature_C, humidity_pct, ...
    call_number, channel_marked, ...
    timestamp_s, duration_ms);

end
