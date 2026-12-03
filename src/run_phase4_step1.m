%% run_phase4_step1.m
% Phase 4, Step 1 - Density altitude and a preview of the advisor inputs.
%   1. Density altitude at the flight layer (lowest model layer, ~65 m AGL)
%   2. How often each factor (wind, temperature, density altitude) crosses
%      the CAUTION / NO-GO limits in advisor_settings.m
%   3. Figure: afternoon density-altitude map + Phoenix density-altitude timeline
%   4. Exports for the dashboard

clear; clc;
projectRoot = fileparts(fileparts(mfilename('fullpath')));
cd(projectRoot);
addpath(fullfile(projectRoot, 'src'));
figDir = fullfile('outputs', 'figures');  if ~isfolder(figDir), mkdir(figDir); end
expDir = fullfile('outputs', 'exports');  if ~isfolder(expDir), mkdir(expDir); end

%% Load and derive
S   = load(fullfile('data', 'processed', 'merra2_SW_2026-07-08_to_14.mat'));
ds  = add_derived(S.ds);
cfg = advisor_settings();

t    = ds.timeLocal;
nLon = numel(ds.lon); nLat = numel(ds.lat); nT = numel(t);
k    = find(ds.lev == cfg.level);
lay  = @(v) double(reshape(ds.(v)(:, :, k, :), nLon, nLat, nT));   % flight layer, lon x lat x time

wind = lay("windSpeed");
temp = lay("T_C");
DA   = density_altitude(lay("PL"), lay("T"), lay("QV"));
hAGL = lay("heightAGL");

[iLon, iLat, lonP, latP] = nearest_point(ds, 33.45, -112.07);

%% 1. Density altitude summary
fprintf('=== DENSITY ALTITUDE at the flight layer (level %d, ~%.0f m above ground) ===\n', cfg.level, mean(hAGL, 'all'));
fprintf('  Region : %6.0f to %6.0f m (mean %5.0f m)\n', min(DA, [], 'all'), max(DA, [], 'all'), mean(DA, 'all'));
daP = squeeze(DA(iLon, iLat, :));
fprintf('  Phoenix: %6.0f to %6.0f m (mean %5.0f m); ground elevation of grid cell %4.0f m\n\n', ...
        min(daP), max(daP), mean(daP), ds.elevation(iLon, iLat));

%% 2. Preview: how often each factor crosses the limits
factors = {"Wind (m/s)", wind, cfg.wind; "Temperature (C)", temp, cfg.temp; "Density altitude (m)", DA, cfg.da};
Factor = strings(3,1); Caution_limit = zeros(3,1); NoGo_limit = zeros(3,1);
Pct_GO = zeros(3,1); Pct_CAUTION = zeros(3,1); Pct_NOGO = zeros(3,1);
Phx_CAUTION = zeros(3,1); Phx_NOGO = zeros(3,1);
for f = 1:3
    x = factors{f, 2}; lim = factors{f, 3};
    Factor(f) = factors{f, 1};
    Caution_limit(f) = lim.caution;  NoGo_limit(f) = lim.nogo;
    Pct_GO(f)      = 100 * mean(x(:) <  lim.caution);
    Pct_CAUTION(f) = 100 * mean(x(:) >= lim.caution & x(:) <= lim.nogo);
    Pct_NOGO(f)    = 100 * mean(x(:) >  lim.nogo);
    xp = squeeze(x(iLon, iLat, :));
    Phx_CAUTION(f) = nnz(xp >= lim.caution & xp <= lim.nogo);
    Phx_NOGO(f)    = nnz(xp > lim.nogo);
end
preview = table(Factor, Caution_limit, NoGo_limit, Pct_GO, Pct_CAUTION, Pct_NOGO, Phx_CAUTION, Phx_NOGO);
fprintf('=== ADVISOR INPUT PREVIEW (%s) ===\n', cfg.name);
fprintf('  Pct_* = share of all grid-point times in the region; Phx_* = number of the 56 Phoenix times\n');
disp(preview);

%% 3. Figure
hrs = hour(t);
aft = hrs == 14 | hrs == 17;                       % afternoon snapshots (2 PM and 5 PM local)
daAft = mean(DA(:, :, aft), 3);
shp = shaperead('usastatelo.shp', 'UseGeoCoords', true);

fig = figure('Name', 'Density altitude', 'Position', [100 100 1300 500]);
tl = tiledlayout(1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');

ax1 = nexttile(tl, 1);
imagesc(ax1, ds.lon, ds.lat, daAft'); set(ax1, 'YDir', 'normal'); hold(ax1, 'on');
for s = 1:numel(shp), plot(ax1, shp(s).Lon, shp(s).Lat, 'k-', 'LineWidth', 0.7); end
contour(ax1, ds.lon, ds.lat, daAft', [cfg.da.caution cfg.da.caution], 'w-', 'LineWidth', 1.5);
contour(ax1, ds.lon, ds.lat, daAft', [cfg.da.nogo cfg.da.nogo], 'r-', 'LineWidth', 1.5);
plot(ax1, lonP, latP, 'kp', 'MarkerFaceColor', 'w', 'MarkerSize', 12);
xlim(ax1, [min(ds.lon) max(ds.lon)]); ylim(ax1, [min(ds.lat) max(ds.lat)]);
daspect(ax1, [1 cosd(35) 1]);
cb = colorbar(ax1); cb.Label.String = 'Density altitude (m)';
xlabel(ax1, 'Longitude'); ylabel(ax1, 'Latitude');
title(ax1, {'Mean afternoon density altitude (2 PM and 5 PM)', ...
            sprintf('white = CAUTION (%d m), red = NO-GO (%d m)', cfg.da.caution, cfg.da.nogo)});
hold(ax1, 'off');

ax2 = nexttile(tl, 2);
plot(ax2, t, daP, '-o', 'MarkerSize', 3, 'LineWidth', 1.3); hold(ax2, 'on');
yline(ax2, cfg.da.caution, '--', 'CAUTION', 'Color', [0.93 0.69 0.13], 'LineWidth', 1.2);
yline(ax2, cfg.da.nogo,    '--', 'NO-GO',   'Color', [0.85 0.10 0.10], 'LineWidth', 1.2);
yline(ax2, ds.elevation(iLon, iLat), ':', 'Ground elevation', 'LabelHorizontalAlignment', 'left');
ylabel(ax2, 'Density altitude (m)'); grid(ax2, 'on');
title(ax2, sprintf('Phoenix grid point (%.2f%cN, %.3f%cW), flight layer', latP, char(176), abs(lonP), char(176)));
ylim(ax2, [0, max(cfg.da.nogo * 1.1, max(daP) * 1.1)]);
hold(ax2, 'off');

title(tl, 'Density altitude: how high the air "feels" to a drone (MERRA-2, Jul 8-14, 2026)');
drawnow;
exportgraphics(fig, fullfile(figDir, 'density_altitude.png'), 'Resolution', 200);

%% 4. Exports
TimeLocal = string(t, 'yyyy-MM-dd HH:mm');
phx = table(TimeLocal, squeeze(wind(iLon, iLat, :)), squeeze(temp(iLon, iLat, :)), daP, ...
            'VariableNames', {'TimeLocal', 'WindSpeed_ms', 'T_C', 'DensityAltitude_m'});
writetable(phx,     fullfile(expDir, 'phoenix_advisor_inputs.csv'));
writetable(preview, fullfile(expDir, 'advisor_input_preview.csv'));
fprintf('Figure saved to %s\n', fullfile(figDir, 'density_altitude.png'));
fprintf('Exports saved to %s\n', expDir);
