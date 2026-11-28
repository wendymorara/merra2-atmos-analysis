%% run_phase3_step1.m
% Phase 3, Step 1 - Derived variables and descriptive statistics.
% Prints statistics for the whole region and for Phoenix (lowest model
% layer, ~65 m above ground), a day-by-day Phoenix summary, and saves the
% tables to outputs/exports/.

clear; clc;
projectRoot = fileparts(fileparts(mfilename('fullpath')));
cd(projectRoot);
addpath(fullfile(projectRoot, 'src'));

%% Load processed data and add derived variables
S  = load(fullfile('data', 'processed', 'merra2_SW_2026-07-08_to_14.mat'));
ds = add_derived(S.ds);

vars = ["T_C", "windSpeed", "windDirFrom", "QV_gkg", "RH_pct"];
show = {'Variable','Units','N','Mean','Median','Std','Min','Max','P5','P95'};

%% Whole region, lowest model layer
statsRegion = describe_stats(ds, vars, 'Levels', 72);
fprintf('=== WHOLE REGION, lowest model layer, Jul 8-14 (local) ===\n');
disp(statsRegion(:, show));

%% Phoenix grid point, lowest model layer
[~, iLat] = min(abs(ds.lat - 33.45));
[~, iLon] = min(abs(ds.lon - (-112.07)));
phxLat = ds.lat(iLat) * [1 1];
phxLon = ds.lon(iLon) * [1 1];
statsPhx = describe_stats(ds, vars, 'Levels', 72, 'LatRange', phxLat, 'LonRange', phxLon);
fprintf('=== PHOENIX (%.3fN, %.3fE), lowest model layer ===\n', phxLat(1), phxLon(1));
disp(statsPhx(:, show));

%% Day-by-day Phoenix summary (first look toward Step 2)
days0 = dateshift(ds.timeLocal(1), 'start', 'day') : dateshift(ds.timeLocal(end), 'start', 'day');
nd = numel(days0);
[Tmax_C, Tmean_C, QVmean_gkg, QVmax_gkg, RHmean_pct, WindMax_ms] = deal(nan(nd, 1));
for d = 1:nd
    win = [days0(d), days0(d) + days(1) - seconds(1)];
    s = describe_stats(ds, ["T_C", "QV_gkg", "RH_pct", "windSpeed"], 'Levels', 72, ...
                       'LatRange', phxLat, 'LonRange', phxLon, 'TimeRange', win);
    Tmax_C(d)     = s.Max(1);   Tmean_C(d)    = s.Mean(1);
    QVmean_gkg(d) = s.Mean(2);  QVmax_gkg(d)  = s.Max(2);
    RHmean_pct(d) = s.Mean(3);  WindMax_ms(d) = s.Max(4);
end
Day = string(days0', 'eee MMM dd');
phxDaily = table(Day, Tmax_C, Tmean_C, QVmean_gkg, QVmax_gkg, RHmean_pct, WindMax_ms);
fprintf('=== PHOENIX DAY BY DAY, lowest model layer (8 snapshots/day) ===\n');
disp(phxDaily);

%% Save
outDir = fullfile('outputs', 'exports');
if ~isfolder(outDir), mkdir(outDir); end
writetable(statsRegion, fullfile(outDir, 'stats_region_lowest_layer.csv'));
writetable(statsPhx,    fullfile(outDir, 'stats_phoenix_lowest_layer.csv'));
writetable(phxDaily,    fullfile(outDir, 'phoenix_daily_summary.csv'));
fprintf('Tables saved to %s\n', outDir);
