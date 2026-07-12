function [env_dB, noiseFloor_dB, chOfSample, segLog] = buildAutoChannelEnvelope(sig, fs, opts)
%BUILDAUTOCHANNELENVELOPE  Auto-follow the loudest mic as the bat moves.
%
%   [env_dB, noiseFloor_dB, chOfSample, segLog] = buildAutoChannelEnvelope(sig, fs, opts)
%
%   Splits the recording into sliding time bins, picks whichever channel
%   has the strongest signal (above its own noise floor) in each bin, and
%   splices those per-bin "winning channel" envelopes into ONE continuous
%   detection envelope. This replaces the idea of a single fixed
%   "detection channel" for the whole trial: as the bat moves around a
%   multi-mic room, the channel used for detection follows it.
%
%   Because only ONE channel is ever used to detect calls at any given
%   moment (never two channels in parallel), the same physical call can't
%   get double-counted across channels — there's nothing to de-duplicate
%   globally. The only place two channels' opinions are ever compared is
%   right at a bin boundary, when the winning channel is about to change;
%   there we search a small window around the nominal boundary and place
%   the cut at whichever sample is quietest on BOTH candidate channels,
%   so the splice lands in a gap between calls rather than through one.
%
%   INPUTS
%     sig  [Nsamp x Nch] raw multi-channel signal
%     fs   sample rate (Hz)
%     opts defaultOpts() struct; uses:
%            opts.bpHz                        — detection bandpass [lo hi] Hz
%            opts.envSmooth_ms                — envelope smoothing
%            opts.chSelectBin_s                — nominal bin length (s)
%            opts.chSelectSearchRadius_s       — boundary-refinement search radius (s)
%            opts.chSelectMinPeakAboveNoise_dB — min margin to accept a bin's
%                                                 winner as "real signal" before
%                                                 the bin is doubled and retried
%
%   OUTPUTS
%     env_dB        [Nsamp x 1] spliced composite envelope, dB
%     noiseFloor_dB scalar, median of the composite envelope
%     chOfSample    [Nsamp x 1] which channel each sample's envelope came
%                   from (piecewise-constant; use to read off channel_marked
%                   for a detected call via chOfSample(onsetSample))
%     segLog        struct array, one row per resolved (non-overlapping)
%                   segment — for audit/plotting only:
%                     .t_start_s, .t_end_s, .channel, .peak_dB

Nsamp = size(sig,1);
nCh   = size(sig,2);

% ---- Single-channel shortcut ----
if nCh == 1
    xBP = detect.bandpass3(sig, fs, opts.bpHz);
    e   = abs(hilbert(xBP));
    e   = movmean(e, max(1, round((opts.envSmooth_ms/1000)*fs)));
    env_dB        = 20*log10(e + eps);
    noiseFloor_dB = median(env_dB);
    chOfSample    = ones(Nsamp,1);
    segLog = struct('t_start_s',0,'t_end_s',(Nsamp-1)/fs,'channel',1,'peak_dB',max(env_dB));
    return;
end

% ---- Defaults (in case caller passes an opts struct missing these) ----
binSec    = getOpt_(opts, 'chSelectBin_s', 1.0);
searchSec = getOpt_(opts, 'chSelectSearchRadius_s', 0.05);
minMargin = getOpt_(opts, 'chSelectMinPeakAboveNoise_dB', 6.0);

% ---- Envelope (dB) for every channel ----
envAll_dB = zeros(Nsamp, nCh);
for c = 1:nCh
    xBP = detect.bandpass3(sig(:,c), fs, opts.bpHz);
    e   = abs(hilbert(xBP));
    e   = movmean(e, max(1, round((opts.envSmooth_ms/1000)*fs)));
    envAll_dB(:,c) = 20*log10(e + eps);
end
noiseFloor_perCh = median(envAll_dB, 1);   % 1 x nCh

% ---- Pass 1: sequential, non-overlapping bins; expand a bin (double it)
%              whenever no channel clears minMargin above its own noise
%              floor, i.e. a genuinely quiet stretch with no call on any mic.
binLen0 = max(1, round(binSec * fs));

rawBins = struct('a',{}, 'b',{}, 'ch',{}, 'peak_dB',{});
s = 1;
while s <= Nsamp
    binLen = binLen0;
    while true
        e = min(Nsamp, s + binLen - 1);
        peaks = max(envAll_dB(s:e,:), [], 1);          % 1 x nCh
        margin = peaks - noiseFloor_perCh;
        [bestMargin, chWin] = max(margin);
        if bestMargin >= minMargin || e >= Nsamp || binLen >= Nsamp
            break;
        end
        binLen = binLen * 2;                             % expand and retry
    end
    rawBins(end+1) = struct('a',s, 'b',e, 'ch',chWin, 'peak_dB',peaks(chWin)); %#ok<AGROW>
    if e >= Nsamp
        break;
    end
    s = e + 1;
end

% ---- Pass 2: merge consecutive bins that picked the same channel ----
segs = rawBins(1);
for i = 2:numel(rawBins)
    if rawBins(i).ch == segs(end).ch
        segs(end).b = rawBins(i).b;
        segs(end).peak_dB = max(segs(end).peak_dB, rawBins(i).peak_dB);
    else
        segs(end+1) = rawBins(i); %#ok<AGROW>
    end
end

% ---- Pass 3: refine the cut point at every channel-change boundary ----
% Search a small window straddling the nominal boundary and place the cut
% at the sample where BOTH candidate channels are quietest (max of the
% two envelopes is minimized) — i.e. a gap between calls, not through one.
searchS = max(1, round(searchSec * fs));
for i = 1:(numel(segs)-1)
    bd   = segs(i).b;                 % nominal boundary (last sample of seg i)
    chA  = segs(i).ch;
    chB  = segs(i+1).ch;
    lo   = max(segs(i).a,   bd - searchS);
    hi   = min(segs(i+1).b, bd + searchS);
    if hi <= lo
        continue;                     % window too small (shouldn't normally happen)
    end
    combined = max(envAll_dB(lo:hi, chA), envAll_dB(lo:hi, chB));
    [~, iMin] = min(combined);
    spliceSample = lo + iMin - 1;
    spliceSample = max(segs(i).a, min(segs(i+1).b - 1, spliceSample));
    segs(i).b     = spliceSample;
    segs(i+1).a   = spliceSample + 1;
end

% ---- Build the spliced composite envelope + per-sample channel map ----
env_dB     = zeros(Nsamp,1);
chOfSample = zeros(Nsamp,1);
for i = 1:numel(segs)
    a = segs(i).a; b = segs(i).b;
    if b < a, continue; end
    env_dB(a:b)     = envAll_dB(a:b, segs(i).ch);
    chOfSample(a:b) = segs(i).ch;
end

noiseFloor_dB = median(env_dB);

% ---- Audit log ----
segLog = struct('t_start_s', num2cell(([segs.a]-1)/fs), ...
                 't_end_s',   num2cell(([segs.b]-1)/fs), ...
                 'channel',   num2cell([segs.ch]), ...
                 'peak_dB',   num2cell([segs.peak_dB]));
end

function v = getOpt_(opts, field, default)
if isfield(opts, field) && ~isempty(opts.(field))
    v = opts.(field);
else
    v = default;
end
end
