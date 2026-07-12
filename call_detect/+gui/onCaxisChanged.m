function onCaxisChanged(mainFig)
% onCaxisChanged  Update spectrogram color range when contrast slider moves.
app = guidata(mainFig);

pmin = app.curr_caxis_range(1);
pmax = app.curr_caxis_range(2);
cmin = pmin + (pmax - pmin) * app.sldCaxis.Value;

try
    caxis(app.axSpec, [cmin, pmax]);
catch
end

app.txtCaxis.String = sprintf('%d%%', round(app.sldCaxis.Value * 100));
guidata(mainFig, app);
end
