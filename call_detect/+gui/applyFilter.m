function [onW, offW, dispToFixed] = applyFilter(state)
%APPLYFILTER_V7 Build working list from candidate pool robustly.
%
% keepMask = autoKeep_fixed OR manualKeep_fixed
% manualKeep always overrides (keeps even if threshold would reject it).
%
% NOTE: there used to be an additional bandwidth-validity mask (bwOk_fixed)
% ANDed into autoKeep here. It was removed deliberately — it silently
% dropped candidates based on a single-channel ridge-frequency estimate,
% which this pipeline no longer treats as reliable ground truth (see
% defaultOpts.m). Detection now relies purely on amplitude threshold +
% duration/separation, same as the original call_detection_gui.m.

% Candidate count (ground truth)
nCand = numel(state.calls_on_fixed);

% Normalize masks to length nCand safely
auto = false(nCand,1);
man  = false(nCand,1);

if isfield(state,'autoKeep_fixed') && ~isempty(state.autoKeep_fixed)
    a = logical(state.autoKeep_fixed(:));
    auto(1:min(nCand,numel(a))) = a(1:min(nCand,numel(a)));
end

if isfield(state,'manualKeep_fixed') && ~isempty(state.manualKeep_fixed)
    m = logical(state.manualKeep_fixed(:));
    man(1:min(nCand,numel(m))) = m(1:min(nCand,numel(m)));
end

keepMask = auto | man;

dispToFixed = find(keepMask);
onW  = state.calls_on_fixed(keepMask);
offW = state.calls_off_fixed(keepMask);
end
