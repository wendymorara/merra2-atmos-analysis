function M = time_mean_map(ds, varName, options)
%TIME_MEAN_MAP  Time-averaged map (lon x lat) of one variable (DR-05).
%
%   M = time_mean_map(ds, "PW", 'TimeRange', [t1 t2])          % 3-D field (lon x lat x time)
%   M = time_mean_map(ds, "QV_gkg", 'Level', 72, 'TimeRange', [t1 t2])   % 4-D field: pick one level
%
%   TimeRange is in local time and inclusive; omit it to use all times.
%   For "windDirFrom" the time average is the circular (vector) mean.

arguments
    ds (1,1) struct
    varName (1,1) string
    options.TimeRange datetime = datetime.empty
    options.Level     double   = []
end

assert(isfield(ds, varName), 'time_mean_map: no variable "%s".', varName);
vars2 = ["PHIS", "elevation"];             % lon x lat (no time)
vars3 = ["PS", "PS_hPa", "PW"];            % lon x lat x time

x  = ds.(varName);
if ismember(varName, vars2)
    M = x;
    return
end

iT = timeIndices(ds, options.TimeRange);
nLon = numel(ds.lon); nLat = numel(ds.lat);

if ismember(varName, vars3)
    xs = x(:, :, iT);
else
    assert(isscalar(options.Level), ...
        'time_mean_map: "%s" is 4-D, so give one model level, e.g. ''Level'', 72.', varName);
    iLev = find(ds.lev == options.Level);
    assert(~isempty(iLev), 'time_mean_map: level %g not in dataset.', options.Level);
    xs = reshape(x(:, :, iLev, iT), nLon, nLat, numel(iT));
end
xs = double(xs);

if varName == "windDirFrom"
    M = mod(atan2d(mean(sind(xs), 3, 'omitnan'), mean(cosd(xs), 3, 'omitnan')), 360);
    M(abs(M - 360) < 1e-9) = 0;
else
    M = mean(xs, 3, 'omitnan');
end
end

function iT = timeIndices(ds, tr)
    if isempty(tr)
        iT = 1:numel(ds.timeLocal);
        return
    end
    assert(numel(tr) == 2, 'TimeRange must be [start end].');
    if isempty(tr.TimeZone), tr.TimeZone = ds.timeLocal.TimeZone; end
    iT = find(ds.timeLocal >= tr(1) & ds.timeLocal <= tr(2));
    assert(~isempty(iT), 'No timestamps in the requested TimeRange.');
end
