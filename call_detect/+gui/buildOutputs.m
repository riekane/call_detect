function [calls, detInfo] = buildOutputs(app)
calls   = struct([]);
detInfo = struct('accepted', false, 'saveStatus', '');

if ~isfield(app,'state') || ~isfield(app.state,'accepted') || ~app.state.accepted
    return;
end

onK  = app.state.calls_on(:);
offK = app.state.calls_off(:);
chK  = app.state.channel_marked_fixed(app.state.dispToFixed);  % per-call channel

for k = 1:numel(onK)
    calls(k).on_samp        = onK(k);
    calls(k).off_samp       = offK(k);
    calls(k).channel_marked = chK(k);   % which mic this call's timestamp comes from
end

detInfo.accepted          = true;
detInfo.saveStatus        = app.state.saveStatus;   % 'Done' or 'In Progress'
detInfo.thrAboveNoise_dB  = app.state.thrAboveNoise_dB;
detInfo.noiseFloor_dB     = app.noiseFloor_dB;
detInfo.n_candidates      = numel(app.state.calls_on_fixed);
detInfo.n_kept            = numel(app.state.calls_on);
detInfo.chSel         = app.chSel;          % display channel at time of OK
detInfo.chOfSample_det = app.chOfSample_det; % per-sample "which mic is loudest" map —
                                              % there is no single "detection channel"
                                              % anymore; each call's channel_marked
                                              % (above) is the authoritative per-call value.

% Pass decimated rough signal so main script can include it in _detected.mat
detInfo.sig_rough   = app.sigRough;
detInfo.sig_rough_t = app.sigRough_t;
detInfo.shift_gap   = app.shift_gap;
detInfo.nCh         = app.nCh;
end
