function onAddToggle(mainFig)
%ONADDTOGGLE  DEPRECATED / UNUSED — not wired to any control.
%   This assumed app.btnAdd was a togglebutton (checking .Value to arm/disarm
%   an "add" mode). buildUI.m creates btnAdd as a plain pushbutton wired
%   directly to onAddButton.m, which handles the whole click-to-add flow
%   itself via ginput. This function is never called. Kept only so nothing
%   breaks if some external code still references it; safe to remove.
%   See onAddButton.m for the current, live Add workflow.
app = guidata(mainFig);
if app.btnAdd.Value
    app.state.mode = "add";
else
    app.state.mode = "none";
end
guidata(mainFig, app);
end