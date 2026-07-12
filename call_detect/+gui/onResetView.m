function onResetView(mainFig)
% onResetView  Reset spectrogram + waveform to full-recording view.
%   Equivalent to double-clicking to zoom out, but always reliable
%   regardless of MATLAB's internal zoom history state.

app = guidata(mainFig);
if ~isgraphics(app.axSpec), return; end

tFull = (app.Nsamp - 1) / app.fs;
xlim(app.axSpec, [0, tFull]);
xlim(app.axWave,  [0, tFull]);  % manual sync (linkaxes removed)

% Redraw spectrogram + waveform for full window and update viewport patch
gui.onZoomPan(mainFig);

% Force an immediate repaint. Without this, the axis limits/data change
% programmatically but the figure can visually stay on the old view until
% some other event (a click, a pan) forces MATLAB to repaint — which
% looks exactly like "button does nothing" the first time, then "works"
% once you interact with the plot again (that interaction is what finally
% triggers the repaint of the change this button already made).
drawnow;
end
