function onExcludedMarkerClick(mainFig, fixedIdx)
%ONEXCLUDEDMARKERCLICK  Click a red (auto-rejected) marker to force-keep it
%in one step — equivalent to selecting that candidate and pressing Toggle,
%but red/excluded candidates have no display index to select via the list
%(they aren't in app.state.calls_on), so they need their own click path
%keyed on the FIXED candidate-pool index instead.

app = guidata(mainFig);
nFixed = numel(app.state.calls_on_fixed);
fixedIdx = round(fixedIdx);
if fixedIdx < 1 || fixedIdx > nFixed
    return;
end

app.state.manualKeep_fixed(fixedIdx) = true;

[app.state.calls_on, app.state.calls_off, app.state.dispToFixed] = gui.applyFilter(app.state);

newDisp = find(app.state.dispToFixed == fixedIdx, 1, 'first');
if ~isempty(newDisp)
    app.state.selectedIdx = newDisp;
end

guidata(mainFig, app);
gui.redrawAll(mainFig);
end
