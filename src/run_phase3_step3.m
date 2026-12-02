%% run_phase3_step3.m
% Phase 3, Step 3 - Spatial maps and vertical profiles (DR-05).
% Compares "before" (Jul 8-9) with "first rain and storms" (Jul 13-14):
%   1. Regional precipitable water maps + change map, with mid-level winds
%   2. Phoenix vertical profiles: moisture, humidity, temperature, wind
%   3. Exports for the dashboard (outputs/exports/)

clear; clc;
projectRoot = fileparts(fileparts(mfilename('fullpath')));
cd(projectRoot);
addpath(fullfile(projectRoot, 'src'));
figDir = fullfile('outputs', 'figures');  if ~isfolder(figDir), mkdir(figDir); end
expDir = fullfile('outputs', 'exports');  if ~isfolder(expDir), mkdir(expDir); end
degC = [char(176) 'C'];

%% Load, derive, precipitable water
S  = load(fullfile('data', 'processed', 'merra2_SW_2026-07-08_to_14.mat'));
ds = add_derived(S.ds);
ds.PW = precipitable_water(ds.QV, ds.PL, ds.PS);
ds.units.PW = "mm";

tz    = ds.timeLocal.TimeZone;
early = [datetime(2026,7,8,'TimeZone',tz),  datetime(2026,7,10,'TimeZone',tz) - seconds(1)];
late  = [datetime(2026,7,13,'TimeZone',tz), datetime(2026,7,15,'TimeZone',tz) - seconds(1)];
lblE  = "Jul 8-9 (before)";
lblL  = "Jul 13-14 (first rain and storms)";
colE  = [0.85 0.33 0.10];   % orange
colL  = [0 0.45 0.74];      % blue

[iLon, iLat, lonP, latP] = nearest_point(ds, 33.45, -112.07);

%% 1. Regional precipitable water maps
pwE = time_mean_map(ds, "PW", 'TimeRange', early);
pwL = time_mean_map(ds, "PW", 'TimeRange', late);
dPW = pwL - pwE;

% Mid-level "steering" winds: the model level whose regional mean pressure is closest to 600 hPa
plMean = squeeze(mean(ds.PL_hPa, [1 2 4]));
[~, kSteer] = min(abs(plMean - 600));
steerLev = ds.lev(kSteer);
steerH   = mean(ds.H(:, :, kSteer, :), 'all') / 1000;     % km above sea level
uE = time_mean_map(ds, "U", 'TimeRange', early, 'Level', steerLev);
vE = time_mean_map(ds, "V", 'TimeRange', early, 'Level', steerLev);
uL = time_mean_map(ds, "U", 'TimeRange', late,  'Level', steerLev);
vL = time_mean_map(ds, "V", 'TimeRange', late,  'Level', steerLev);

oneInch = 25.4;
fprintf('=== REGIONAL PRECIPITABLE WATER (30-40N, 115-105W) ===\n');
fprintf('  %-34s mean %5.1f mm | area >= 1 inch: %5.1f%%\n', lblE, mean(pwE, 'all'), 100*mean(pwE(:) >= oneInch));
fprintf('  %-34s mean %5.1f mm | area >= 1 inch: %5.1f%%\n', lblL, mean(pwL, 'all'), 100*mean(pwL(:) >= oneInch));
fprintf('  Change: mean %+5.1f mm | largest increase %+5.1f mm\n', mean(dPW, 'all'), max(dPW, [], 'all'));
fprintf('  Phoenix grid point: %5.1f -> %5.1f mm\n', pwE(iLon, iLat), pwL(iLon, iLat));
fprintf('  Wind arrows: model level %d (mean %.0f hPa, ~%.1f km above sea level)\n\n', ...
        steerLev, plMean(kSteer), steerH);

% Map figure
shp = shaperead('usastatelo.shp', 'UseGeoCoords', true);
[LON, LAT] = meshgrid(ds.lon, ds.lat);
sk = 2;                                                     % plot every 2nd wind arrow
pwLim = [min([pwE(:); pwL(:)]), max([pwE(:); pwL(:)])];
dMax  = max(abs(dPW(:)));
divMap = [linspace(0.55,1,32)' linspace(0.35,1,32)' linspace(0.15,1,32)'; ...   % brown -> white
          linspace(1,0.05,32)' linspace(1,0.45,32)' linspace(1,0.35,32)'];      % white -> green

fig1 = figure('Name', 'PW maps', 'Position', [50 100 1500 520]);
tl1 = tiledlayout(1, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
maps   = {pwE, pwL, dPW};
titles = {"Precipitable water: " + lblE, "Precipitable water: " + lblL, "Change (late minus early)"};
winds  = {{uE, vE}, {uL, vL}, {}};
for p = 1:3
    ax = nexttile(tl1, p);                                  % explicit tile and axes for every call
    imagesc(ax, ds.lon, ds.lat, maps{p}');
    set(ax, 'YDir', 'normal');
    hold(ax, 'on');
    for s = 1:numel(shp)
        plot(ax, shp(s).Lon, shp(s).Lat, 'k-', 'LineWidth', 0.7);
    end
    if ~isempty(winds{p})
        u = winds{p}{1}'; v = winds{p}{2}';
        quiver(ax, LON(1:sk:end, 1:sk:end), LAT(1:sk:end, 1:sk:end), ...
               u(1:sk:end, 1:sk:end), v(1:sk:end, 1:sk:end), 'k', 'LineWidth', 0.9);
    end
    plot(ax, lonP, latP, 'kp', 'MarkerFaceColor', 'w', 'MarkerSize', 12);
    xlim(ax, [min(ds.lon) max(ds.lon)]);
    ylim(ax, [min(ds.lat) max(ds.lat)]);
    daspect(ax, [1 cosd(35) 1]);
    xlabel(ax, 'Longitude'); ylabel(ax, 'Latitude'); title(ax, titles{p});
    cb = colorbar(ax);
    if p < 3
        colormap(ax, parula); clim(ax, pwLim); cb.Label.String = 'mm';
    else
        colormap(ax, divMap); clim(ax, [-dMax dMax]); cb.Label.String = 'mm (green = moister)';
    end
    hold(ax, 'off');
end
drawnow;
title(tl1, sprintf('MERRA-2 column moisture over the Southwest, 2026 (arrows: winds at ~%.0f hPa)', plMean(kSteer)));
exportgraphics(fig1, fullfile(figDir, 'pw_maps_early_late.png'), 'Resolution', 200);

%% 2. Phoenix vertical profiles
pv = ["QV_gkg", "RH_pct", "T_C", "windSpeed", "windDirFrom"];
pE = vertical_profile(ds, iLon, iLat, pv, 'TimeRange', early);
pL = vertical_profile(ds, iLon, iLat, pv, 'TimeRange', late);
zMax = 14000;                                               % plot up to 14 km above ground

fig2 = figure('Name', 'Phoenix profiles', 'Position', [100 80 1300 600]);
tl2 = tiledlayout(1, 4, 'TileSpacing', 'compact', 'Padding', 'compact');
panels = {"QV_gkg", "Specific humidity (g/kg)"; "RH_pct", "Relative humidity (%)"; ...
          "T_C", ['Temperature (' degC ')']; "windSpeed", "Wind speed (m/s)"};
for p = 1:4
    nexttile; hold on;
    kE = pE.HeightAGL_m <= zMax; kL = pL.HeightAGL_m <= zMax;
    plot(pE.(panels{p,1})(kE), pE.HeightAGL_m(kE)/1000, '-', 'Color', colE, 'LineWidth', 2, 'DisplayName', lblE);
    plot(pL.(panels{p,1})(kL), pL.HeightAGL_m(kL)/1000, '-', 'Color', colL, 'LineWidth', 2, 'DisplayName', lblL);
    xlabel(panels{p,2}); ylim([0 zMax/1000]); grid on;
    if p == 1, ylabel('Height above ground (km)'); legend('Location', 'northeast'); end
    hold off;
end
title(tl2, sprintf('Phoenix grid point (%.2f%cN, %.3f%cW): vertical profiles, mean of each period', ...
      latP, char(176), abs(lonP), char(176)));
exportgraphics(fig2, fullfile(figDir, 'phx_profiles_early_late.png'), 'Resolution', 200);

% Profile summary at selected heights (nearest model level)
targets = [0.5 1 3 5 7]';                                   % km above ground
n = numel(targets);
[QV_early, QV_late, RH_early, RH_late, WS_early, WS_late, WD_early, WD_late] = deal(nan(n, 1));
for k = 1:n
    [~, a] = min(abs(pE.HeightAGL_m/1000 - targets(k)));
    [~, b] = min(abs(pL.HeightAGL_m/1000 - targets(k)));
    QV_early(k) = pE.QV_gkg(a);    QV_late(k) = pL.QV_gkg(b);
    RH_early(k) = pE.RH_pct(a);    RH_late(k) = pL.RH_pct(b);
    WS_early(k) = pE.windSpeed(a); WS_late(k) = pL.windSpeed(b);
    WD_early(k) = pE.windDirFrom(a); WD_late(k) = pL.windDirFrom(b);
end
Height_km = targets;
profSummary = table(Height_km, QV_early, QV_late, RH_early, RH_late, WS_early, WS_late, WD_early, WD_late);
fprintf('=== PHOENIX PROFILE: early (Jul 8-9) vs late (Jul 13-14), nearest model level ===\n');
fprintf('  QV = g/kg, RH = %%, WS = wind speed m/s, WD = direction wind blows FROM (deg, 0 = N)\n');
disp(profSummary);

%% 3. Exports
Lon = LON'; Lat = LAT';                                     % lon x lat to match maps
pwMaps = table(Lon(:), Lat(:), pwE(:), pwL(:), dPW(:), ...
               'VariableNames', {'Lon','Lat','PW_early_mm','PW_late_mm','PW_change_mm'});
writetable(pwMaps,      fullfile(expDir, 'pw_maps_early_late.csv'));
writetable(profSummary, fullfile(expDir, 'phoenix_profile_summary.csv'));
pE.Period = repmat("early", height(pE), 1);
pL.Period = repmat("late",  height(pL), 1);
writetable([pE; pL], fullfile(expDir, 'phoenix_profiles_early_late.csv'));

fprintf('Figures saved to %s (pw_maps_early_late.png, phx_profiles_early_late.png)\n', figDir);
fprintf('Exports saved to %s\n', expDir);
