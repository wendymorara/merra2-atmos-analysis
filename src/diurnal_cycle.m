function D = diurnal_cycle(timeLocal, x)
%DIURNAL_CYCLE  Average a time series by local hour of day (DR-05).
%
%   D = diurnal_cycle(timeLocal, x)
%
%   Groups x by the local clock hour of each timestamp and returns a table
%   with Hour, N, Mean, Min and Max. NaNs are ignored.

arguments
    timeLocal datetime
    x double
end

timeLocal = timeLocal(:);
x = x(:);
assert(numel(timeLocal) == numel(x), 'diurnal_cycle: timeLocal and x must have the same length.');

h    = hour(timeLocal);
Hour = unique(h);
n    = numel(Hour);
[N, Mean, MinV, MaxV] = deal(nan(n, 1));
for k = 1:n
    v = x(h == Hour(k) & ~isnan(x));
    N(k) = numel(v);
    if isempty(v), continue; end
    Mean(k) = mean(v);
    MinV(k) = min(v);
    MaxV(k) = max(v);
end
D = table(Hour, N, Mean, MinV, MaxV, 'VariableNames', {'Hour','N','Mean','Min','Max'});
end
