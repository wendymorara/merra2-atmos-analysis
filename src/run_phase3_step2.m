%% run_phase3_step2.m
% Phase 3, Step 2 - Time analysis at Phoenix (DR-05).
%   1. Precipitable water (column moisture) for every grid point and time
%   2. Validation: MERRA-2 precipitable water vs the Phoenix weather balloon
%   3. Figure: Phoenix time series with key weather events marked
%   4. Figure: daily heating cycle, one line per day
%   5. Exports for the dashboard (outputs/exports/)

clear; clc;
projectRoot = fileparts(fileparts(mfilename('fullpath')));
cd(projectRoot);
addpath(fullfile(projectRoot, 'src'));
figDir = fullfile('outputs', 'figures');  if ~isfolder(figDir), mkdir(figDir); end
expDir = fullfile('outputs', 'exports');  if ~isfolder(expDir), mkdir(expDir); end
valDir = fullfile('outputs', 'test_results'); if ~isfolder(valDir), mkdir(valDir); end
degC = [char(176) 'C'];

%% Load, derive, precipitable water
S  = load(fullfile('data', 'processed', 'merra2_SW_2026-07-08_to_14.mat'));
ds = add_derived(S.ds);
ds.PW = precipitable_water(ds.QV, ds.PL, ds.PS);
ds.units.PW = "mm";

%% Phoenix point series (lowest model layer, ~65 m above ground)
[iLon, iLat, lonP, latP] = nearest_point(ds, 33.45, -112.07);
t  = ds.timeLocal;
pw = squeeze(ds.PW(iLon, iLat, :));
qv = squeeze(ds.QV_gkg(iLon, iLat, 72, :));
tc = squeeze(ds.T_C(iLon, iLat, 72, :));
rh = squeeze(ds.RH_pct(iLon, iLat, 72, :));
ws = squeeze(ds.windSpeed(iLon, iLat, 72, :));
wd = squeeze(ds.windDirFrom(iLon, iLat, 72, :));

%% Reference observations and events (sources in docs/data_log.md)
tz = 'America/Phoenix';
obsPW = 36;                                                   % mm (1.42 in), Phoenix balloon sounding
obsT  = datetime(2026, 7, 8, 5, 0, 0, 'TimeZone', tz);        % 5 AM MST = 12 UTC
evT   = [datetime(2026, 7, 13, 1, 13, 0, 'TimeZone', tz), ...
         datetime(2026, 7, 14, 18, 0, 0, 'TimeZone', tz)];
evL   = ["First rain", "Severe storms"];   % Sky Harbor 1:13 AM Jul 13; warnings ~6 PM Jul 14

%% 1. Validation: precipitable water vs balloon (T-11)
[dtMin, iObs] = min(abs(t - obsT));
assert(dtMin < minutes(1), 'No MERRA-2 timestamp matches the balloon time.');
pwModel = pw(iObs);
nb = ds.PW(max(iLon-1,1):min(iLon+1,numel(ds.lon)), max(iLat-1,1):min(iLat+1,numel(ds.lat)), iObs);
diffMM = pwModel - obsPW;
tolMM  = 5;                                                   % acceptance criterion
if abs(diffMM) <= tolMM, status = "PASS"; else, status = "FAIL"; end

fprintf('=== VALIDATION: precipitable water vs Phoenix balloon, %s ===\n', string(obsT, 'MMM dd HH:mm z'));
fprintf('  Observed (balloon)          : %5.1f mm\n', obsPW);
fprintf('  MERRA-2 (nearest grid point): %5.1f mm   (difference %+5.1f mm, %+5.1f%%)\n', ...
        pwModel, diffMM, 100*diffMM/obsPW);
fprintf('  MERRA-2 3x3 neighborhood    : %5.1f to %5.1f mm\n', min(nb, [], 'all'), max(nb, [], 'all'));
fprintf('  Criterion |difference| <= %d mm  ->  %s\n\n', tolMM, status);

validation = table("T-11", "Precipitable water vs Phoenix balloon", string(obsT, 'yyyy-MM-dd HH:mm z'), ...
    obsPW, pwModel, diffMM, tolMM, status, ...
    'VariableNames', {'TestID','Description','Time','Observed_mm','Model_mm','Difference_mm','Tolerance_mm','Result'});
writetable(validation, fullfile(valDir, 'validation_pw.csv'));

%% 2. Day-by-day precipitable water at Phoenix
dayOf  = dateshift(t, 'start', 'day');
days0  = unique(dayOf);
PWmean_mm = arrayfun(@(d) mean(pw(dayOf == d)), days0);
PWmax_mm  = arrayfun(@(d) max(pw(dayOf == d)),  days0);
Day = string(days0, 'eee MMM dd');
pwDaily = table(Day, PWmean_mm, PWmax_mm);
fprintf('=== PHOENIX PRECIPITABLE WATER, DAY BY DAY ===\n');
disp(pwDaily);

%% 3. Figure: Phoenix time series
fig1 = figure('Name', 'Phoenix time series', 'Position', [100 50 950 950]);
tl = tiledlayout(4, 1, 'TileSpacing', 'compact', 'Padding', 'compact');
ax = gobjects(4, 1);

ax(1) = nexttile;
plot(t, pw, '-o', 'MarkerSize', 3, 'LineWidth', 1.3); hold on;
plot(obsT, obsPW, 'kp', 'MarkerFaceColor', 'y', 'MarkerSize', 13);
yline(25.4, ':', '1 inch (monsoon-moist)', 'LabelHorizontalAlignment', 'right', ...
      'HandleVisibility', 'off');
ylim([10 55]);
ylabel('mm'); title('Precipitable water (whole air column)');
legend({'MERRA-2', 'Balloon observation'}, 'Location', 'south', ...
       'Orientation', 'horizontal', 'AutoUpdate', 'off');

ax(2) = nexttile;
plot(t, qv, '-o', 'MarkerSize', 3, 'LineWidth', 1.3);
ylabel('g/kg'); title('Specific humidity, lowest layer (~65 m)');

ax(3) = nexttile;
plot(t, tc, '-o', 'MarkerSize', 3, 'LineWidth', 1.3);
ylabel(degC); title('Temperature, lowest layer');

ax(4) = nexttile;
plot(t, ws, '-o', 'MarkerSize', 3, 'LineWidth', 1.3);
ylabel('m/s'); title('Wind speed, lowest layer (3-hourly snapshots miss short storm gusts)');

evColor = [0 0.45 0.74; 0.85 0.33 0.10];
for k = 1:4
    grid(ax(k), 'on');
    for e = 1:2
        if k == 1, lbl = evL(e); else, lbl = ""; end      % label only the top panel
        xline(ax(k), evT(e), '--', lbl, 'Color', evColor(e, :), 'LineWidth', 1.2, ...
              'LabelOrientation', 'horizontal', 'LabelVerticalAlignment', 'top', ...
              'LabelHorizontalAlignment', 'left', 'HandleVisibility', 'off');
    end
end
linkaxes(ax, 'x');
xlim(ax(1), [t(1) - hours(2), t(end) + hours(2)]);
title(tl, sprintf('Phoenix grid point (%.2f%cN, %.3f%cW) - MERRA-2, Jul 8-14, 2026 (local time, MST)', ...
      latP, char(176), abs(lonP), char(176)));
exportgraphics(fig1, fullfile(figDir, 'phx_timeseries.png'), 'Resolution', 200);

%% 4. Figure: daily heating cycle
D = diurnal_cycle(t, tc);
fig2 = figure('Name', 'Daily heating cycle', 'Position', [150 150 800 500]);
hold on;
nd = numel(days0);
cmap = interp1([0 1], [0.85 0.33 0.10; 0 0.45 0.74], linspace(0, 1, nd));   % orange (early) -> blue (late)
for d = 1:nd
    m = dayOf == days0(d);
    plot(hour(t(m)), tc(m), '-o', 'Color', cmap(d, :), 'LineWidth', 1.3, ...
         'MarkerSize', 4, 'DisplayName', string(days0(d), 'eee MMM dd'));
end
plot(D.Hour, D.Mean, 'k-', 'LineWidth', 2.5, 'DisplayName', 'Week mean');
xticks(D.Hour); xlim([0 24]);
xlabel('Local hour (MST)'); ylabel(['Temperature (' degC ')']);
title('Daily heating cycle at Phoenix, lowest model layer');
legend('Location', 'northwest'); grid on; hold off;
exportgraphics(fig2, fullfile(figDir, 'phx_diurnal_T.png'), 'Resolution', 200);

%% 5. Exports for the dashboard
TimeLocal = string(t, 'yyyy-MM-dd HH:mm');
phxSeries = table(TimeLocal, pw, qv, tc, rh, ws, wd, 'VariableNames', ...
    {'TimeLocal','PW_mm','QV_gkg','T_C','RH_pct','WindSpeed_ms','WindDirFrom_deg'});
writetable(phxSeries, fullfile(expDir, 'phoenix_timeseries.csv'));
writetable(pwDaily,   fullfile(expDir, 'phoenix_daily_pw.csv'));
writetable(D,         fullfile(expDir, 'phoenix_diurnal_T.csv'));

fprintf('Figures saved to %s (phx_timeseries.png, phx_diurnal_T.png)\n', figDir);
fprintf('Exports saved to %s; validation saved to %s\n', expDir, valDir);
