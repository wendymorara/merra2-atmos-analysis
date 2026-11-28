function ds = load_merra2(options)
%LOAD_MERRA2  Import MERRA-2 M2I3NVASM regional files into one dataset.
%
%   ds = load_merra2()  loads Phoenix local days 2026-07-08 to 2026-07-14
%   from data/raw, combines the daily files along time, converts times to
%   local time, trims to complete local days, and adds surface elevation and
%   height above ground.
%
%   ds = load_merra2('StartLocal', datetime(2026,7,10), 'EndLocal', datetime(2026,7,12))
%   loads a different range of local days (inclusive).
%
%   Output ds (struct):
%     lon, lat, lev            coordinates (17, 21, 72)
%     timeUTC, timeLocal       datetime column vectors (UTC and local)
%     T, U, V, QV, RH, OMEGA, H, PL   4-D arrays, lon x lat x lev x time (single)
%     PS                       3-D array, lon x lat x time
%     PHIS                     2-D surface geopotential, lon x lat
%     elevation                2-D surface elevation (m) = PHIS / g
%     heightAGL                4-D height above ground (m) = H - elevation
%     units                    struct of units by variable name
%     quality                  table of value counts, NaNs, min, max
%     meta                     source files, region, time zone, notes
%
%   Requirements: DR-01 (import + metadata), DR-02 (time filtering),
%                 DR-03 (missing/invalid value check).
%   Dataset: NASA MERRA-2 M2I3NVASM v5.12.4 (GES DISC)

arguments
    options.DataDir    (1,1) string   = ""
    options.StartLocal (1,1) datetime = datetime(2026,7,8)
    options.EndLocal   (1,1) datetime = datetime(2026,7,14)
    options.TimeZone   (1,1) string   = "America/Phoenix"
end

g = 9.80665;                                   % standard gravity, m/s^2
vars4 = ["T","U","V","QV","RH","OMEGA","H","PL"];

%% 1. Locate files
if options.DataDir == ""
    projectRoot = fileparts(fileparts(mfilename('fullpath')));
    options.DataDir = fullfile(projectRoot, 'data', 'raw');
end

tz = char(options.TimeZone);
startLocal = options.StartLocal; startLocal.TimeZone = tz;
endLocal   = options.EndLocal;   endLocal.TimeZone   = tz;
startLocal = dateshift(startLocal, 'start', 'day');
endLocalExclusive = dateshift(endLocal, 'start', 'day') + days(1);
assert(endLocalExclusive > startLocal, 'EndLocal must be on or after StartLocal.');

% UTC days needed to cover the local window
s = startLocal; s.TimeZone = 'UTC';
e = endLocalExclusive - seconds(1); e.TimeZone = 'UTC';
utcDays = dateshift(s, 'start', 'day') : dateshift(e, 'start', 'day');

files = strings(numel(utcDays), 1);
for i = 1:numel(utcDays)
    files(i) = fullfile(options.DataDir, ...
        "MERRA2_400.inst3_3d_asm_Nv." + string(utcDays(i), 'yyyyMMdd') + "_SW.nc4");
    assert(isfile(files(i)), 'Missing file for UTC day %s:\n  %s', ...
        string(utcDays(i), 'yyyy-MM-dd'), files(i));
end

%% 2. Read each file
nF = numel(files);
parts  = struct();
for v = vars4, parts.(v) = cell(1, nF); end
psParts = cell(1, nF); timeParts = cell(nF, 1);

for i = 1:nF
    f = char(files(i));
    lon_i = ncread(f, 'lon'); lat_i = ncread(f, 'lat'); lev_i = ncread(f, 'lev');
    if i == 1
        lon = lon_i; lat = lat_i; lev = lev_i;
        units = struct();
        for v = [vars4, "PS", "PHIS"]
            units.(v) = string(ncreadatt(f, char(v), 'units'));
        end
    else
        assert(isequal(lon_i, lon) && isequal(lat_i, lat) && isequal(lev_i, lev), ...
            'Coordinates in %s do not match the first file.', f);
    end

    timeParts{i} = readTimeUTC(f);
    for v = vars4
        parts.(v){i} = ncread(f, char(v));
    end
    psParts{i} = ncread(f, 'PS');

    phis_i = ncread(f, 'PHIS'); phis_i = phis_i(:, :, 1);
    if i == 1
        PHIS = phis_i;
    else
        assert(max(abs(phis_i - PHIS), [], 'all') < 1, ...
            'PHIS differs between files (it should be constant).');
    end
end

%% 3. Combine along time, sort, check spacing
timeUTC = vertcat(timeParts{:});
[timeUTC, order] = sort(timeUTC);
assert(numel(unique(timeUTC)) == numel(timeUTC), 'Duplicate timestamps found.');
assert(all(diff(timeUTC) == hours(3)), 'Timestamps are not evenly spaced at 3 hours.');

ds = struct();
ds.lon = double(lon); ds.lat = double(lat); ds.lev = double(lev);
for v = vars4
    x = cat(4, parts.(v){:});
    ds.(v) = x(:, :, :, order);
end
PS = cat(3, psParts{:});
ds.PS = PS(:, :, order);

%% 4. Local time and trim to complete local days
timeLocal = timeUTC; timeLocal.TimeZone = tz;
keep = timeLocal >= startLocal & timeLocal < endLocalExclusive;
ds.timeUTC   = timeUTC(keep);
ds.timeLocal = timeLocal(keep);
for v = vars4
    ds.(v) = ds.(v)(:, :, :, keep);
end
ds.PS = ds.PS(:, :, keep);

%% 5. Surface elevation and height above ground
ds.PHIS      = PHIS;
ds.elevation = PHIS / g;                        % m above sea level
ds.heightAGL = ds.H - ds.elevation;             % implicit expansion over lev, time
units.elevation = "m";
units.heightAGL = "m";
ds.units = units;

%% 6. Data quality summary (DR-03)
qVars = [vars4, "PS"];
Variable = qVars'; NumValues = zeros(numel(qVars),1); NumNaN = NumValues;
MinValue = NumValues; MaxValue = NumValues; Units = strings(numel(qVars),1);
for k = 1:numel(qVars)
    x = ds.(qVars(k));
    NumValues(k) = numel(x);
    NumNaN(k)    = nnz(isnan(x) | abs(x) > 1e14);   % NaN or leftover fill values
    MinValue(k)  = double(min(x, [], 'all', 'omitnan'));
    MaxValue(k)  = double(max(x, [], 'all', 'omitnan'));
    Units(k)     = units.(qVars(k));
end
ds.quality = table(Variable, Units, NumValues, NumNaN, MinValue, MaxValue);

%% 7. Metadata
[~, names, exts] = fileparts(files);
ds.meta = struct( ...
    'source',      "NASA MERRA-2 M2I3NVASM v5.12.4 (GES DISC), via OPeNDAP", ...
    'files',       names + exts, ...
    'region',      "30-40N, 115-105W", ...
    'localDays',   string(startLocal, 'yyyy-MM-dd') + " to " + string(endLocalExclusive - days(1), 'yyyy-MM-dd'), ...
    'timeZone',    string(tz), ...
    'dimOrder',    "lon x lat x lev x time (level 1 = top of atmosphere, 72 = lowest layer)", ...
    'notes',       "Instantaneous 3-hourly fields. H is height above sea level; heightAGL = H - PHIS/g.", ...
    'created',     datetime('now'));
end

%% --- local function ---
function t = readTimeUTC(f)
% Convert the file's time variable to UTC datetimes.
    tRaw   = double(ncread(f, 'time'));
    tUnits = string(ncreadatt(f, 'time', 'units'));     % "minutes since YYYY-MM-DD HH:MM:SS"
    parts  = split(tUnits, " since ");
    try
        base = datetime(strtrim(parts(2)), 'InputFormat', 'yyyy-MM-dd HH:mm:ss', 'TimeZone', 'UTC');
    catch
        base = datetime(strtrim(parts(2)), 'TimeZone', 'UTC');
    end
    switch lower(strtrim(parts(1)))
        case "minutes", t = base + minutes(tRaw);
        case "hours",   t = base + hours(tRaw);
        otherwise,      error('Unexpected time unit in %s: %s', f, parts(1));
    end
    t = t(:);
end
