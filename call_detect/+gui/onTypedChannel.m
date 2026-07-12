function onTypedChannel(mainFig)
% onTypedChannel  Handle direct channel number entry in the txtChSel edit box.
%   Fires when the user presses Enter or clicks away from the field.
%   Validates the typed value; if invalid or out of range, restores the
%   previous channel number and shows an error.

app = guidata(mainFig);

str = strtrim(get(app.txtChSel, 'String'));
val = str2double(str);

% Validate: must be an integer in [1, nCh]
if isnan(val) || ~isfinite(val) || val ~= round(val) || val < 1 || val > app.nCh
    set(app.txtChSel, 'String', num2str(app.chSel));  % restore old value
    errordlg(sprintf('"%s" is not a valid channel.\nEnter an integer between 1 and %d.', ...
        str, app.nCh), 'Invalid Channel');
    return;
end

newCh = round(val);
if newCh == app.chSel
    % No change — just make sure display is clean
    set(app.txtChSel, 'String', num2str(app.chSel));
    return;
end

% Delegate to onChangeChannel using absolute-mode (direction=0, targetCh supplied)
gui.onChangeChannel(mainFig, 0, newCh);
end
