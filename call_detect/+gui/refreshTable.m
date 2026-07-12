function refreshTable(mainFig)
% refreshTable  Rebuild the call-list table contents.
%
% IMPORTANT: only reassign app.tbl.Data/ColumnName if the content actually
% changed. listFig's table is a plain uicontrol-style uitable (built in a
% regular figure, not uifigure), which is the legacy Java-backed
% component -- reassigning its Data property resets the scroll position
% to the top, even when the new value is identical to the old one, and
% the modern scroll()/uifigure fix for this doesn't apply to this
% component type. redrawAll.m calls this function on every redraw
% (including pure selection changes, e.g. clicking a different row or a
% marker elsewhere), so without this guard the list would jump back to
% the top every single time you selected a call -- the content hadn't
% changed, but the unconditional reassignment still reset the scroll.
app = guidata(mainFig);

if isempty(app.state.calls_on)
    T = detect.deriveCallTable_full(app.sig, app.fs, struct([]), app.meta, app.opts);
    newData = cell(0, width(T));
    newCols = T.Properties.VariableNames;
else
    n    = numel(app.state.calls_on);
    chK  = app.state.channel_marked_fixed(app.state.dispToFixed);   % per-call channel
    calls = repmat(struct('on_samp',[],'off_samp',[],'channel_marked',[]), n, 1);
    for k = 1:n
        calls(k).on_samp        = app.state.calls_on(k);
        calls(k).off_samp       = app.state.calls_off(k);
        calls(k).channel_marked = chK(k);
    end

    T = detect.deriveCallTable_full(app.sig, app.fs, calls, app.meta, app.opts);
    newData = sanitizeForUITable(table2cell(T));
    newCols = T.Properties.VariableNames;
end

if ~isequal(app.tbl.Data, newData)
    app.tbl.Data = newData;
end
if ~isequal(app.tbl.ColumnName, newCols)
    app.tbl.ColumnName = newCols;
end
try, app.tbl.ColumnWidth = 'auto'; catch, end
guidata(mainFig, app);
end

% -----------------------------------------------------------------------
function c = sanitizeForUITable(c)
for i = 1:numel(c)
    v = c{i};
    if isa(v,'string')
        c{i} = char(v);
    elseif isa(v,'categorical') || isa(v,'datetime') || isa(v,'duration')
        c{i} = char(string(v));
    elseif iscell(v)
        try, c{i} = char(string(v)); catch, c{i} = '?'; end
    end
end
end
