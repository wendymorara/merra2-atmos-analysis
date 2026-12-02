function out = subset_merra2(ds, options)
%SUBSET_MERRA2  Select a region, model levels and/or time window (DR-02).
%
%   out = subset_merra2(ds, 'LatRange', [33 34], 'LonRange', [-112.5 -111.25], ...
%                           'Levels', 60:72, 'TimeRange', [t1 t2])
%
%   All ranges are inclusive. Levels are model level numbers (1 = top,
%   72 = lowest layer). TimeRange is in local time; an unzoned datetime is
%   treated as the dataset's local time zone. Every variable in ds is
%   subset consistently; an empty selection is an error.

arguments
    ds (1,1) struct
    options.LatRange  (1,2) double = [-Inf Inf]
    options.LonRange  (1,2) double = [-Inf Inf]
    options.Levels    double       = []
    options.TimeRange datetime     = datetime.empty
end

tol  = 1e-6;
iLat = find(ds.lat >= options.LatRange(1) - tol & ds.lat <= options.LatRange(2) + tol);
iLon = find(ds.lon >= options.LonRange(1) - tol & ds.lon <= options.LonRange(2) + tol);

if isempty(options.Levels)
    iLev = 1:numel(ds.lev);
else
    iLev = find(ismember(ds.lev, options.Levels));
end

if isempty(options.TimeRange)
    iT = 1:numel(ds.timeLocal);
else
    tr = options.TimeRange;
    assert(numel(tr) == 2, 'subset_merra2: TimeRange must be [start end].');
    if isempty(tr.TimeZone), tr.TimeZone = ds.timeLocal.TimeZone; end
    iT = find(ds.timeLocal >= tr(1) & ds.timeLocal <= tr(2));
end

assert(~isempty(iLat) && ~isempty(iLon) && ~isempty(iLev) && ~isempty(iT), ...
    'subset_merra2: selection is empty (lat %d, lon %d, levels %d, times %d).', ...
    numel(iLat), numel(iLon), numel(iLev), numel(iT));

vars2 = ["PHIS", "elevation"];                     % lon x lat
vars3 = ["PS", "PS_hPa", "PW"];                    % lon x lat x time
skip  = ["lon","lat","lev","timeUTC","timeLocal","units","quality","meta","subset"];

out = ds;
out.lon = ds.lon(iLon);
out.lat = ds.lat(iLat);
out.lev = ds.lev(iLev);
out.timeLocal = ds.timeLocal(iT);
if isfield(ds, 'timeUTC'), out.timeUTC = ds.timeUTC(iT); end

for f = string(fieldnames(ds))'
    if ismember(f, skip) || ~isnumeric(ds.(f)), continue; end
    x = ds.(f);
    if ismember(f, vars2)
        out.(f) = x(iLon, iLat);
    elseif ismember(f, vars3)
        out.(f) = x(iLon, iLat, iT);
    else                                           % lon x lat x lev x time
        out.(f) = x(iLon, iLat, iLev, iT);
    end
end

out.subset = struct('LatRange', options.LatRange, 'LonRange', options.LonRange, ...
                    'Levels', ds.lev(iLev)', 'NumTimes', numel(iT));
end
