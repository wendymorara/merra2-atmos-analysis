%% inspect_merra2.m
% Phase 1, Step 3 - Inspect the MERRA-2 M2I3NVASM regional subset.
%
% Confirms the region, dimensions, units, time convention and vertical
% orientation of the downloaded file, checks for missing values, writes a
% data dictionary to docs/, and makes a first map.
%
% Run from the project root:  Documents\MATLAB\merra2-atmos-analysis
% Dataset: NASA MERRA-2 M2I3NVASM v5.12.4 (GES DISC), 2026-07-01, 30-40N, 115-105W

clear; clc;

%% 0. Go to the project root (this script lives in <project>/src)
% run() switches into the script's own folder, so build paths from the
% script's location instead of relying on the current folder.
projectRoot = fileparts(fileparts(mfilename('fullpath')));
cd(projectRoot);
fprintf('Project root: %s\n\n', projectRoot);

%% 1. File
dataFile = fullfile('data','raw','MERRA2_400.inst3_3d_asm_Nv.20260701_SW.nc4');
if ~isfile(dataFile)
    % Fall back to any NetCDF file in data/raw (e.g., if it wasn't renamed)
    d = dir(fullfile('data','raw','*.nc4*'));
    assert(~isempty(d), ['No NetCDF file found in %s.\n' ...
        'Make sure the downloaded file is in data\\raw.'], fullfile(projectRoot,'data','raw'));
    dataFile = fullfile(d(1).folder, d(1).name);
    fprintf('Note: using %s (rename it to the standard name when convenient)\n\n', d(1).name);
end

info = ncinfo(dataFile);
fprintf('=== FILE ===\n%s\nFormat: %s\n\n', dataFile, info.Format);

%% 2. Dimensions
fprintf('=== DIMENSIONS ===\n');
for k = 1:numel(info.Dimensions)
    fprintf('  %-5s %4d\n', info.Dimensions(k).Name, info.Dimensions(k).Length);
end
fprintf('  Expected: lon 17, lat 21, lev 72, time 8\n\n');

%% 3. Variables -> data dictionary
fprintf('=== VARIABLES (sizes in MATLAB order) ===\n');
nV = numel(info.Variables);
Name = strings(nV,1); LongName = Name; Units = Name; Dims = Name; MatlabSize = Name;
for k = 1:nV
    v = info.Variables(k);
    Name(k)       = v.Name;
    LongName(k)   = getAtt(v, 'long_name');
    Units(k)      = getAtt(v, 'units');
    if isempty(v.Dimensions)
        Dims(k) = "scalar";
    else
        Dims(k) = strjoin(string({v.Dimensions.Name}), ' x ');
    end
    MatlabSize(k) = strjoin(string(v.Size), ' x ');
    fprintf('  %-6s %-18s %-12s %s\n', Name(k), MatlabSize(k), "[" + Units(k) + "]", LongName(k));
end

dict = table(Name, LongName, Units, Dims, MatlabSize);
if ~isfolder('docs'), mkdir('docs'); end
writetable(dict, fullfile('docs','data_dictionary.csv'));
fprintf('\n  Data dictionary written to docs/data_dictionary.csv\n\n');

%% 4. Coordinates - is this the right region?
lon = ncread(dataFile,'lon');
lat = ncread(dataFile,'lat');
lev = ncread(dataFile,'lev');
t   = ncread(dataFile,'time');

fprintf('=== COORDINATES ===\n');
fprintf('  lon : %2d points, %8.3f to %8.3f deg (step %.3f)   expected -115 to -105\n', ...
        numel(lon), min(lon), max(lon), mean(diff(lon)));
fprintf('  lat : %2d points, %8.3f to %8.3f deg (step %.3f)   expected 30 to 40\n', ...
        numel(lat), min(lat), max(lat), mean(diff(lat)));
fprintf('  lev : %2d levels, %g to %g\n\n', numel(lev), min(lev), max(lev));

%% 5. Time - UTC and Phoenix local time
tUnits = string(ncreadatt(dataFile,'time','units'));   % e.g. "minutes since 2026-07-01 00:00:00"
parts  = split(tUnits, " since ");
try
    baseUTC = datetime(strtrim(parts(2)), 'InputFormat','yyyy-MM-dd HH:mm:ss', 'TimeZone','UTC');
catch
    baseUTC = datetime(strtrim(parts(2)), 'TimeZone','UTC');
end
switch lower(strtrim(parts(1)))
    case "minutes", timeUTC = baseUTC + minutes(double(t));
    case "hours",   timeUTC = baseUTC + hours(double(t));
    otherwise,      error('Unexpected time unit: %s', parts(1));
end
timePHX = timeUTC;
timePHX.TimeZone = 'America/Phoenix';   % UTC-7, no daylight saving

fprintf('=== TIME ===\n  Units in file: "%s"\n', tUnits);
fprintf('  %-4s %-18s %-18s\n', 'idx', 'UTC', 'Phoenix (MST)');
for k = 1:numel(t)
    fprintf('  %-4d %-18s %-18s\n', k, string(timeUTC(k),'MMM dd HH:mm'), string(timePHX(k),'MMM dd HH:mm'));
end
fprintf('\n');

%% 6. Array shape - confirm MATLAB dimension order
T = ncread(dataFile,'T');
fprintf('=== ARRAY SHAPE ===\n');
fprintf('  size(T) = [%s]   expected [17 21 72 8] = lon x lat x lev x time\n\n', num2str(size(T)));

%% 7. Vertical orientation - which end is level 1?
PL = ncread(dataFile,'PL');   % mid-level pressure, Pa
H  = ncread(dataFile,'H');    % mid-layer height, m
fprintf('=== VERTICAL ORIENTATION ===\n');
fprintf('  Level  1: mean pressure %9.3f hPa, mean height %7.2f km\n', ...
        mean(PL(:,:,1,:),'all','omitnan')/100, mean(H(:,:,1,:),'all','omitnan')/1000);
fprintf('  Level 72: mean pressure %9.1f hPa, mean height %7.2f km\n', ...
        mean(PL(:,:,end,:),'all','omitnan')/100, mean(H(:,:,end,:),'all','omitnan')/1000);
if mean(PL(:,:,1,:),'all','omitnan') < mean(PL(:,:,end,:),'all','omitnan')
    fprintf('  => Level 1 is the TOP of the atmosphere; level 72 is the lowest layer.\n\n');
else
    fprintf('  => Level 1 is the BOTTOM. (Unexpected - tell Claude.)\n\n');
end

%% 8. Missing / invalid values
% ncread converts _FillValue to NaN; the >1e14 check catches any fill value that slipped through.
fprintf('=== MISSING VALUES ===\n');
checkVars = {'T','U','V','QV','RH','OMEGA','H','PL','PS'};
for k = 1:numel(checkVars)
    x = ncread(dataFile, checkVars{k});
    fprintf('  %-6s %9d values   NaN: %d   fill-like (>1e14): %d\n', ...
            checkVars{k}, numel(x), nnz(isnan(x)), nnz(abs(x) > 1e14));
end
fprintf('\n');

%% 9. Sanity ranges - do the values make physical sense?
QV = ncread(dataFile,'QV');
RH = ncread(dataFile,'RH');
PS = ncread(dataFile,'PS');
Tlow = T(:,:,end,:) - 273.15;
fprintf('=== SANITY RANGES ===\n');
fprintf('  Lowest-layer T   : %6.1f to %6.1f degC\n', min(Tlow,[],'all'), max(Tlow,[],'all'));
fprintf('  Surface pressure : %6.0f to %6.0f hPa (lower over mountains)\n', min(PS,[],'all')/100, max(PS,[],'all')/100);
fprintf('  Specific humidity: max %.2f g/kg\n', max(QV,[],'all')*1000);
fprintf('  Relative humidity: %.2f to %.2f (fraction, x100 for %%)\n\n', min(RH,[],'all'), max(RH,[],'all'));

%% 10. First look at Phoenix
phx = [33.45, -112.07];                       % lat, lon
[~, iLat] = min(abs(lat - phx(1)));
[~, iLon] = min(abs(lon - phx(2)));
Tphx = squeeze(T(iLon, iLat, end, :)) - 273.15;
fprintf('=== PHOENIX (nearest grid point %.3fN, %.3fE), lowest model layer ===\n', lat(iLat), lon(iLon));
for k = 1:numel(Tphx)
    fprintf('  %s MST   %5.1f degC\n', string(timePHX(k),'MMM dd HH:mm'), Tphx(k));
end
fprintf('\n');

%% 11. First map - mean lowest-layer temperature with state borders
Tmean = mean(T(:,:,end,:), 4, 'omitnan') - 273.15;   % lon x lat

figure('Name','Step 3 - first look');
imagesc(lon, lat, Tmean');                 % transpose: imagesc wants rows = lat
set(gca, 'YDir','normal'); axis image;
cb = colorbar; cb.Label.String = 'Temperature (degC)';
hold on;
S = shaperead('usastatelo.shp', 'UseGeoCoords', true);
for s = 1:numel(S)
    plot(S(s).Lon, S(s).Lat, 'k-', 'LineWidth', 0.8);
end
plot(lon(iLon), lat(iLat), 'kp', 'MarkerFaceColor','w', 'MarkerSize',12);
text(lon(iLon)+0.3, lat(iLat), 'Phoenix', 'FontWeight','bold');
xlim([min(lon) max(lon)]); ylim([min(lat) max(lat)]);
xlabel('Longitude (deg)'); ylabel('Latitude (deg)');
title({'MERRA-2 mean lowest-layer temperature', '2026-07-01 (8 timestamps, UTC day)'});
hold off;

if ~isfolder(fullfile('outputs','figures')), mkdir(fullfile('outputs','figures')); end
exportgraphics(gcf, fullfile('outputs','figures','step3_mean_lowest_layer_T.png'), 'Resolution', 200);
fprintf('Figure saved to outputs/figures/step3_mean_lowest_layer_T.png\n');

%% --- local function ---
function s = getAtt(v, attName)
    % Return a variable attribute as a string, or "" if absent.
    s = "";
    if isempty(v.Attributes), return; end
    idx = find(strcmp({v.Attributes.Name}, attName), 1);
    if ~isempty(idx)
        val = v.Attributes(idx).Value;
        if ischar(val) || isstring(val)
            s = string(val);
        else
            s = string(num2str(val));
        end
    end
end
