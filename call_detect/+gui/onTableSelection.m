function onTableSelection(mainFig, evt)
if isempty(evt.Indices)
    return;
end
app = guidata(mainFig);

row = evt.Indices(1);
row = max(1, min(row, numel(app.state.calls_on)));
app.state.selectedIdx = row;

guidata(mainFig, app);
% Full redraw (not just redrawSelected) so the orange highlight in the
% overview/waveform panels updates too, not only the spectrogram — this
% was previously stale until the next Add/Delete/Toggle redrew everything.
gui.redrawAll(mainFig);
end