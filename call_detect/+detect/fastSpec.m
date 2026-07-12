function [SdB,Fk,Tk] = fastSpec(x, fs, opts)
%FASTSPEC  UNUSED by the live spectrogram display — nothing currently calls
%   this. gui/drawSpec.m computes its own spectrogram inline instead, using
%   an nfft that scales with the CURRENT VIEW WIDTH (matching the original
%   call_detection_gui.m's zoom-adaptive behavior — wider view = bigger
%   window, narrower view/zoomed-in = smaller window, so a fast FM sweep
%   never gets smeared across an oversized FFT window).
%   This function uses a FIXED window/overlap/nfft (opts.specWin/specOvl/
%   specNfft) instead, which is the right choice for the ridge/bandwidth
%   FEATURE extraction functions (feature_ridgeFreqs.m, minMaxFreqFromSpec.m,
%   ridgeStartEndFreqFromSpec.m all use opts.specWin/specNfft directly) but
%   would reintroduce the old blur bug if used for the live display at wide
%   zoom. Do not wire this into drawSpec.m without also making the window
%   size view-width-adaptive.
win  = opts.specWin;
ovl  = opts.specOvl;
nfft = opts.specNfft;

[S,F,T] = spectrogram(double(x), win, ovl, nfft, fs, 'yaxis');
SdB = 20*log10(abs(S)+eps);
Fk  = F/1000; % kHz
Tk  = T;      % seconds
end