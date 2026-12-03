%% run_phase4_step3.m
% Phase 4, Step 3 - SIL scenario results, decision map, Phoenix timeline.
%   1. Software-in-the-loop (SIL) scenarios: scripted inputs vs expected decisions
%   2. Decision map: share of time GO and NO-GO at every grid point
%   3. Phoenix decision timeline with the first rain and severe storms marked
%   4. Exports

clear; clc;
projectRoot = fileparts(fileparts(mfilename('fullpath')));
cd(projectRoot);
addpath(fullfile(projectRoot, 'src'));
figDir = fullfile('outputs', 'figures');      if ~isfolder(figDir), mkdir(figDir); end
expDir = fullfile('outputs', 'exports');      if ~isfolder(expDir), mkdir(expDir); end
valDir = fullfile('outputs', 'test_results'); if ~isfolder(valDir), mkdir(valDir); end
degC = [char(176) 'C'];

%% 1. SIL scenarios
R = run_sil_scenarios();
fprintf('=== SIL SCENARIO TESTS ===\n');
disp(R(:, {'ID', 'Requirement', 'ExpectedDecision', 'ActualDecision', 'Pass', 'Description'}));
fprintf('%d of %d scenarios passed\n\n', nnz(R.Pass), height(R));
writetable(R, fullfile(valDir, 'sil_scenario_results.csv'));

%% 2. Advisor on the data
S   = load(fullfile('data', 'processed', 'merra2_SW_2026-07-08_to_14.mat'));
ds  = add_derived(S.ds);
cfg = advisor_settings();
t    = ds.timeLocal;
nLon = numel(ds.lon); nLat = numel(ds.lat); nT = numel(t);
k    = find(ds.lev == cfg.level);
lay  = @(v) double(reshape(ds.(v)(:, :, k, :), nLon, nLat, nT));
wind = lay("windSpeed");  temp = lay("T_C");
da   = density_altitude(lay("PL"), lay("T"), lay("QV"));
[dec, why] = go_no_go(wind, temp, da, cfg);

pctGO   = 100 * mean(dec == 0, 3);
pctNOGO = 100 * mean(dec == 2, 3);
[iLon, iLat, lonP, latP] = nearest_point(ds, 33.45, -112.07);
fprintf('=== DECISION MAP ===\n');
fprintf('  Grid points GO at least half the time: %d of %d\n', nnz(pctGO >= 50), numel(pctGO));
fprintf('  Phoenix: GO %.0f%% of the time, NO-GO %.0f%%\n\n', pctGO(iLon, iLat), pctNOGO(iLon, iLat));

% Map figure
shp = shaperead('usastatelo.shp', 'UseGeoCoords', true);
greenMap = [linspace(1, 0.20, 64)' linspace(1, 0.63, 64)' linspace(1, 0.17, 64)'];
redMap   = [linspace(1, 0.85, 64)' linspace(1, 0.15, 64)' linspace(1, 0.15, 64)'];
panels = {pctGO, "Share of time GO", greenMap; pctNOGO, "Share of time NO-GO", redMap};

fig1 = figure('Name', 'Decision map', 'Position', [80 100 1200 520]);
tl1 = tiledlayout(1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
for p = 1:2
    ax = nexttile(tl1, p);
    imagesc(ax, ds.lon, ds.lat, panels{p, 1}'); set(ax, 'YDir', 'normal'); hold(ax, 'on');
    for s = 1:numel(shp), plot(ax, shp(s).Lon, shp(s).Lat, 'k-', 'LineWidth', 0.7); end
    plot(ax, lonP, latP, 'kp', 'MarkerFaceColor', 'w', 'MarkerSize', 12);
    xlim(ax, [min(ds.lon) max(ds.lon)]); ylim(ax, [min(ds.lat) max(ds.lat)]);
    daspect(ax, [1 cosd(35) 1]);
    colormap(ax, panels{p, 3}); clim(ax, [0 100]);
    cb = colorbar(ax); cb.Label.String = '% of the 56 times';
    xlabel(ax, 'Longitude'); ylabel(ax, 'Latitude'); title(ax, panels{p, 2});
    hold(ax, 'off');
end
title(tl1, sprintf('Drone go/no-go advisor, Jul 8-14, 2026 (%s)', cfg.name));
drawnow;
exportgraphics(fig1, fullfile(figDir, 'advisor_decision_map.png'), 'Resolution', 200);

%% 3. Phoenix timeline
dP = squeeze(dec(iLon, iLat, :));
tP = squeeze(temp(iLon, iLat, :));
wP = squeeze(wind(iLon, iLat, :));
tz = t.TimeZone;
evT = [datetime(2026, 7, 13, 1, 13, 0, 'TimeZone', tz), datetime(2026, 7, 14, 18, 0, 0, 'TimeZone', tz)];
evL = ["First rain", "Severe storms"];
evColor = [0 0.45 0.74; 0.55 0.25 0.65];
colors = [0.20 0.63 0.17; 0.99 0.75 0.20; 0.85 0.15 0.15];   % GO, CAUTION, NO-GO

fig2 = figure('Name', 'Phoenix decisions', 'Position', [80 80 1300 620]);
tl2 = tiledlayout(2, 1, 'TileSpacing', 'compact', 'Padding', 'compact');

ax1 = nexttile(tl2, 1); hold(ax1, 'on');
for i = 1:nT
    plot(ax1, [t(i) - minutes(90), t(i) + minutes(90)], [1 1], '-', 'LineWidth', 30, ...
         'Color', colors(dP(i) + 1, :), 'HandleVisibility', 'off');
end
for j = 1:3                                                  % legend entries
    plot(ax1, NaT('TimeZone', tz), NaN, 's', 'MarkerSize', 12, 'MarkerFaceColor', colors(j, :), ...
         'MarkerEdgeColor', 'none', 'DisplayName', cfg.labels(j));
end
ylim(ax1, [0.4 1.6]); yticks(ax1, []);
legend(ax1, 'Location', 'northoutside', 'Orientation', 'horizontal');
iStorm = find(t == datetime(2026, 7, 14, 17, 0, 0, 'TimeZone', tz), 1);
if ~isempty(iStorm)
    text(ax1, t(iStorm), 0.55, sprintf('%s at 5 PM, ~1 h before severe storms', cfg.labels(dP(iStorm) + 1)), ...
         'HorizontalAlignment', 'right', 'FontSize', 9, 'FontWeight', 'bold');
end
title(ax1, 'Advisor decision (each block = one 3-hourly snapshot)');

ax2 = nexttile(tl2, 2);
yyaxis(ax2, 'left');
plot(ax2, t, tP, '-o', 'MarkerSize', 3, 'LineWidth', 1.3);
yline(ax2, cfg.temp.caution, '--', sprintf('Temp CAUTION %d%s', cfg.temp.caution, degC), 'Color', colors(2, :));
yline(ax2, cfg.temp.nogo,    '--', sprintf('Temp NO-GO %d%s',   cfg.temp.nogo, degC),    'Color', colors(3, :));
ylabel(ax2, ['Temperature (' degC ')']);
yyaxis(ax2, 'right');
plot(ax2, t, wP, ':', 'LineWidth', 1.3);
ylabel(ax2, 'Wind speed (m/s)'); ylim(ax2, [0, cfg.wind.nogo + 2]);
grid(ax2, 'on');
title(ax2, sprintf('Advisor inputs at Phoenix (wind limits: CAUTION %d, NO-GO %d m/s)', cfg.wind.caution, cfg.wind.nogo));

for ax = [ax1 ax2]
    for e = 1:2
        if ax == ax1, lbl = evL(e); else, lbl = ""; end
        xline(ax, evT(e), '-', lbl, 'Color', evColor(e, :), 'LineWidth', 1.5, ...
              'LabelOrientation', 'horizontal', 'LabelVerticalAlignment', 'top', ...
              'HandleVisibility', 'off');
    end
end
linkaxes([ax1 ax2], 'x');
xlim(ax1, [t(1) - hours(2), t(end) + hours(2)]);
title(tl2, sprintf('Phoenix grid point (%.2f%cN, %.3f%cW): go/no-go advisor, Jul 8-14, 2026 (MST)', ...
      latP, char(176), abs(lonP), char(176)));
drawnow;
exportgraphics(fig2, fullfile(figDir, 'advisor_phoenix_timeline.png'), 'Resolution', 200);

% Phoenix by day
dayOf = dateshift(t, 'start', 'day');  days0 = unique(dayOf);
Day = string(days0, 'eee MMM dd');
GO = arrayfun(@(d) nnz(dP(dayOf == d) == 0), days0);
CAUTION = arrayfun(@(d) nnz(dP(dayOf == d) == 1), days0);
NOGO = arrayfun(@(d) nnz(dP(dayOf == d) == 2), days0);
phxDaily = table(Day, GO, CAUTION, NOGO);
fprintf('=== PHOENIX DECISIONS BY DAY (8 snapshots per day) ===\n');
disp(phxDaily);

%% 4. Exports
[LONg, LATg] = ndgrid(ds.lon, ds.lat);
mapTable = table(LONg(:), LATg(:), pctGO(:), pctNOGO(:), ...
                 'VariableNames', {'Lon', 'Lat', 'PctTimeGO', 'PctTimeNOGO'});
writetable(mapTable, fullfile(expDir, 'advisor_decision_map.csv'));
writetable(phxDaily, fullfile(expDir, 'phoenix_decisions_by_day.csv'));
fprintf('Figures: advisor_decision_map.png, advisor_phoenix_timeline.png\n');
fprintf('SIL results: %s\n', fullfile(valDir, 'sil_scenario_results.csv'));
