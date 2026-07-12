function redrawAllCh(mainFig)
%REDRAWALLCH  Draw stacked all-channel view with current channel highlighted.
%   Also draws a yellow viewport patch showing the current view window.
%   Call gui.updateViewport(mainFig) (cheap) to move the patch on zoom/pan
%   without redrawing all channels.

app = guidata(mainFig);
ax  = app.axAllCh;
cla(ax);

t   = app.sigRough_t;
sg  = app.sigRough;
gap = app.shift_gap;
nCh = app.nCh;

% All channels in gray; selected channel in red
hold(ax, 'on');
for iCh = 1:nCh
    offset = iCh * gap;
    if iCh == app.chSel
        plot(ax, t, sg(:,iCh) + offset, 'r-', 'LineWidth', 1.5);
    else
        plot(ax, t, sg(:,iCh) + offset, 'Color', [0.6 0.6 0.6], 'LineWidth', 0.7);
    end
end

% Viewport patch — yellow shaded region showing what is currently visible
% in the main spectrogram/waveform.  Updated cheaply by updateViewport.
tFull = t([1 end]);
try
    xl = xlim(app.axSpec);
    if ~isfinite(xl(1)) || diff(xl) <= 0, xl = tFull; end
catch
    xl = tFull;
end
ylAll = [0, (nCh+1)*gap];
app.viewportPatch = patch(ax, ...
    [xl(1) xl(2) xl(2) xl(1)], ...
    [ylAll(1) ylAll(1) ylAll(2) ylAll(2)], ...
    [1 0.9 0], ...                  % yellow fill
    'FaceAlpha', 0.20, ...
    'EdgeColor', [0.85 0.65 0], ... % orange border
    'LineWidth', 1.5, ...
    'HitTest', 'off');              % don't block mouse on channels

hold(ax, 'off');

set(ax, 'YTick', (1:nCh)*gap, 'YTickLabel', num2str((1:nCh)'));
xlim(ax, tFull);
ylim(ax, ylAll);
xlabel(ax, 'Time (s)');
ylabel(ax, 'Ch');
title(ax, sprintf('All channels  (Ch %d active — use ◀ ▶ to switch)', app.chSel), ...
    'FontWeight', 'normal', 'FontSize', 9);

guidata(mainFig, app);
end
