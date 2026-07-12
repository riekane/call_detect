function wireCallbacks(mainFig)
% wireCallbacks  Attach callbacks.  All callbacks read/write via guidata(mainFig).

app = guidata(mainFig);

% Main controls
app.sld.Callback   = @(~,~) gui.onThrChanged(mainFig);
app.btnOK.Callback = @(~,~) gui.onOK(mainFig);
app.btnX.Callback  = @(~,~) gui.onCancel(mainFig);

% Channel switching
app.btnChPrev.Callback = @(~,~) gui.onChangeChannel(mainFig, -1);
app.btnChNext.Callback = @(~,~) gui.onChangeChannel(mainFig, +1);
app.txtChSel.Callback  = @(~,~) gui.onTypedChannel(mainFig);
app.txtChSel.String    = num2str(app.chSel);

% List controls
app.btnAdd.Callback    = @(~,~) gui.onAddButton(mainFig);
app.btnToggle.Callback = @(~,~) gui.onToggleManual(mainFig);
app.btnDelete.Callback = @(~,~) gui.onDeleteCall(mainFig);
app.btnRemoveRange.Callback = @(~,~) gui.onRemoveRangeButton(mainFig);

% Table selection
app.tbl.CellSelectionCallback = @(~,evt) gui.onTableSelection(mainFig, evt);

% Spectrogram contrast slider
app.sldCaxis.Callback = @(~,~) gui.onCaxisChanged(mainFig);

% Reset view button
app.btnResetView.Callback = @(~,~) gui.onResetView(mainFig);

% Zoom + pan: horizontal on both axes.
% axWave is synced manually in onZoomPan (linkaxes removed).
% drawSpec never calls xlim() — so the zoom stack stays clean and
% zoom-out always works correctly.
hZ = zoom(mainFig);
hP = pan(mainFig);
setAxesZoomMotion(hZ, app.axSpec, 'horizontal');
setAxesZoomMotion(hZ, app.axWave, 'horizontal');
setAxesPanMotion( hP, app.axSpec, 'horizontal');
setAxesPanMotion( hP, app.axWave, 'horizontal');
set(hZ, 'ActionPostCallback', @(~,~) gui.onZoomPan(mainFig));
set(hP, 'ActionPostCallback', @(~,~) gui.onZoomPan(mainFig));

% Disable old click-to-add mode (ginput/rbbox handled inside
% onAddButton.m / onRemoveRangeButton.m now)
set(mainFig,'WindowButtonDownFcn',[]);

guidata(mainFig, app);
end
