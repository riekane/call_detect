function plotDecimated(t, y, maxN)
% plotDecimated  Plot y vs t preserving transient peaks via min/max decimation.
%
%   Standard linspace subsampling drops brief spikes (e.g. bat calls) if they
%   happen to fall between sampled indices.  Min/max decimation instead records
%   the minimum AND maximum sample within each display bin, so short transients
%   are always visible regardless of zoom level.
%
%   Inputs:
%     t    — time vector (same length as y)
%     y    — signal vector
%     maxN — max number of points to plot (actual output = 2*floor(maxN/2))

N = numel(y);
if N <= maxN
    plot(t, y, 'k');
    return;
end

nBins    = max(1, floor(maxN / 2));
edges    = round(linspace(1, N + 1, nBins + 1));

tOut = zeros(2*nBins, 1);
yOut = zeros(2*nBins, 1);

for k = 1:nBins
    i1  = edges(k);
    i2  = edges(k+1) - 1;
    seg = y(i1:i2);

    [yMn, iMn] = min(seg);
    [yMx, iMx] = max(seg);

    % Place min and max in chronological order
    if iMn <= iMx
        tOut(2*k-1) = t(i1 + iMn - 1);  yOut(2*k-1) = yMn;
        tOut(2*k  ) = t(i1 + iMx - 1);  yOut(2*k  ) = yMx;
    else
        tOut(2*k-1) = t(i1 + iMx - 1);  yOut(2*k-1) = yMx;
        tOut(2*k  ) = t(i1 + iMn - 1);  yOut(2*k  ) = yMn;
    end
end

plot(tOut, yOut, 'k');
end
