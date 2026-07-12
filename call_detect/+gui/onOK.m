function onOK(mainFig)
app = guidata(mainFig);

if isempty(app.state.calls_on)
    choice = questdlg('No calls in the kept list. Save anyway?', ...
        'Save with no calls', 'Save as In Progress', 'Cancel', 'Cancel');
    if isempty(choice) || strcmp(choice,'Cancel'), return; end
    app.state.saveStatus = 'In Progress';
else
    choice = questdlg( ...
        sprintf('Trial has %d kept calls.\nIs annotation fully complete?', ...
                numel(app.state.calls_on)), ...
        'Save Status', ...
        'Done', 'In Progress', 'Cancel', 'Done');
    if isempty(choice) || strcmp(choice,'Cancel'), return; end
    app.state.saveStatus = choice;   % 'Done' or 'In Progress'
end

app.state.accepted = true;
guidata(mainFig, app);
uiresume(mainFig);
end
