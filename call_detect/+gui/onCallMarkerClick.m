function onCallMarkerClick(mainFig, kDisp)
%ONCALLMARKERCLICK  Select a call by clicking its marker directly in the
%overview, waveform, or spectrogram panel (instead of only via the list).
%   kDisp is the DISPLAY index (position within app.state.calls_on), i.e.
%   the same indexing used by the call-number labels drawn on the figures.
%
%   This makes the call # shown on the figures match the call # / row you
%   select — click the dot/star for call 7, it becomes the selected call
%   (orange), the list scrolls to row 7, and Delete/Toggle now act on it.

app = guidata(mainFig);
n = numel(app.state.calls_on);
if n == 0
    return;
end

app.state.selectedIdx = max(1, min(round(kDisp), n));

guidata(mainFig, app);
gui.redrawAll(mainFig);
end
