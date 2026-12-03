function r = remove_diurnal_cycle(x, timeLocal, dim)
%REMOVE_DIURNAL_CYCLE  Subtract the average daily cycle from a time series (DR-06).
%
%   r = remove_diurnal_cycle(x, timeLocal)        % time along dimension 1
%   r = remove_diurnal_cycle(x, timeLocal, 3)     % e.g. lon x lat x time
%
%   For each clock hour, subtracts the mean of all values at that hour.
%   Without this step, every hot afternoon would look "anomalous" for
%   temperature; afterwards, what remains is how unusual each time was
%   compared with the same hour on other days.

arguments
    x double
    timeLocal datetime
    dim (1,1) double {mustBeInteger, mustBePositive} = 1
end

assert(size(x, dim) == numel(timeLocal), ...
    'remove_diurnal_cycle: size of x along dim %d must equal numel(timeLocal).', dim);

nd   = max(ndims(x), dim);
perm = [dim, setdiff(1:nd, dim)];
xp   = permute(x, perm);
szp  = size(xp); szp(end+1:nd) = 1;
X    = reshape(xp, szp(1), []);

h = hour(timeLocal(:));
R = X;
for H = unique(h)'
    rows = (h == H);
    R(rows, :) = X(rows, :) - mean(X(rows, :), 1, 'omitnan');
end

r = ipermute(reshape(R, szp), perm);
end
