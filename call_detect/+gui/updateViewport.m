function updateViewport(mainFig)
%UPDATEVIEWPORT  Move the viewport patches on the all-channels window AND
%   the main overview panel to match the current xlim of axSpec. Called
%   from onZoomPan on every pan/zoom so both patches track the view in
%   real time without a full redraw.

app = guidata(mainFig);

try
    xl = xlim(app.axSpec);
catch
    return;
end
if ~isfinite(xl(1)) || ~isfinite(xl(2)) || diff(xl) <= 0
    return;
end

% All-channels window patch
if isfield(app, 'viewportPatch') && isgraphics(app.viewportPatch)
    app.viewportPatch.XData = [xl(1) xl(2) xl(2) xl(1)];
end

% Main overview panel patch
if isfield(app, 'overviewViewportPatch') && isgraphics(app.overviewViewportPatch)
    app.overviewViewportPatch.XData = [xl(1) xl(2) xl(2) xl(1)];
end
end
