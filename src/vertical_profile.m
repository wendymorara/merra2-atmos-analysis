function P = vertical_profile(ds, iLon, iLat, varNames, options)
%VERTICAL_PROFILE  Time-averaged vertical profile at one grid point (DR-05).
%
%   P = vertical_profile(ds, iLon, iLat, ["QV_gkg","T_C"], 'TimeRange', [t1 t2])
%
%   Returns a table with one row per model level, sorted from the ground up:
%     Level, HeightAGL_m (time-mean height above ground), then one column per variable.
%   Uses height above ground (not level number) because model levels are not
%   evenly spaced. For "windDirFrom" the time average is the circular mean.

arguments
    ds (1,1) struct
    iLon (1,1) double {mustBeInteger, mustBePositive}
    iLat (1,1) double {mustBeInteger, mustBePositive}
    varNames string
    options.TimeRange datetime = datetime.empty
end

assert(isfield(ds, 'heightAGL'), 'vertical_profile: dataset needs heightAGL (from load_merra2).');

if isempty(options.TimeRange)
    iT = 1:numel(ds.timeLocal);
else
    tr = options.TimeRange;
    assert(numel(tr) == 2, 'TimeRange must be [start end].');
    if isempty(tr.TimeZone), tr.TimeZone = ds.timeLocal.TimeZone; end
    iT = find(ds.timeLocal >= tr(1) & ds.timeLocal <= tr(2));
    assert(~isempty(iT), 'No timestamps in the requested TimeRange.');
end

nLev = numel(ds.lev);
h = double(reshape(ds.heightAGL(iLon, iLat, :, iT), nLev, []));
P = table(ds.lev(:), mean(h, 2), 'VariableNames', {'Level', 'HeightAGL_m'});

for v = varNames(:)'
    assert(isfield(ds, v), 'vertical_profile: no variable "%s".', v);
    x = double(reshape(ds.(v)(iLon, iLat, :, iT), nLev, []));
    if v == "windDirFrom"
        m = mod(atan2d(mean(sind(x), 2, 'omitnan'), mean(cosd(x), 2, 'omitnan')), 360);
        m(abs(m - 360) < 1e-9) = 0;
    else
        m = mean(x, 2, 'omitnan');
    end
    P.(char(v)) = m;
end

P = sortrows(P, 'HeightAGL_m');           % ground first
end
