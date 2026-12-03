%% run_phase3_step4.m
% Phase 3, Step 4 - Anomaly detection (DR-06).
%
% For four fields (precipitable water, and lowest-layer moisture,
% temperature and wind speed), each grid point is compared with its own
% week. The daily cycle is removed first, so a value is "anomalous" when it
% is unusual for that time of day. Two methods: z-score (|z| > 3) and
% IQR (outside 1.5 x IQR fences).
%
% Outputs: printed summaries, a figure of anomalies per day, an anomaly
% log and summary in outputs/exports/.

clear; clc;
projectRoot = fileparts(fileparts(mfilename('fullpath')));
cd(projectRoot);
addpath(fullfile(projectRoot, 'src'));
figDir = fullfile('outputs', 'figures');  if ~isfolder(figDir), mkdir(figDir); end
expDir = fullfile('outputs', 'exports');  if ~isfolder(expDir), mkdir(expDir); end

%% Load, derive, precipitable water
S  = load(fullfile('data', 'processed', 'merra2_SW_2026-07-08_to_14.mat'));
ds = add_derived(S.ds);
ds.PW = precipitable_water(ds.QV, ds.PL, ds.PS);

t    = ds.timeLocal;
nLon = numel(ds.lon); nLat = numel(ds.lat); nT = numel(t);
low  = @(v) reshape(ds.(v)(:, :, 72, :), nLon, nLat, nT);   % lowest layer as lon x lat x time

fields = struct( ...
    'name',  {"PW",          "QV_gkg",                 "T_C",                    "windSpeed"}, ...
    'label', {"Precipitable water (mm)", "Moisture, lowest layer (g/kg)", ...
              "Temperature, lowest layer (C)", "Wind speed, lowest layer (m/s)"}, ...
    'data',  {double(ds.PW), double(low("QV_gkg")), double(low("T_C")), double(low("windSpeed"))});
methods = ["zscore", "iqr"];

[LONg, LATg] = ndgrid(ds.lon, ds.lat);                      % lon x lat, matches the fields
[iLonP, iLatP] = nearest_point(ds, 33.45, -112.07);

%% Detect
logRows = {};
dayOf   = dateshift(t, 'start', 'day');
days0   = unique(dayOf);
nd      = numel(days0);
counts  = zeros(nd, numel(fields), numel(methods));          % day x field x method
Variable = strings(0,1); Method = strings(0,1); Flagged = zeros(0,1); PctFlagged = zeros(0,1);
PctHigh = zeros(0,1); PhoenixFlags = zeros(0,1);
flagStore = cell(numel(fields), numel(methods));

for f = 1:numel(fields)
    x = fields(f).data;
    r = remove_diurnal_cycle(x, t, 3);                       % departure from the usual value at that hour
    for m = 1:numel(methods)
        [flag, score] = detect_anomalies(r, methods(m), 'Dim', 3);
        flagStore{f, m} = flag;

        idx = find(flag);
        [i1, i2, i3] = ind2sub(size(flag), idx);
        n = numel(idx);
        if n > 0
            logRows(end+1, :) = {repmat(fields(f).name, n, 1), repmat(methods(m), n, 1), ...
                string(t(i3), 'yyyy-MM-dd HH:mm'), LATg(sub2ind([nLon nLat], i1, i2)), ...
                LONg(sub2ind([nLon nLat], i1, i2)), x(idx), r(idx), score(idx)}; %#ok<SAGROW>
        end
        for d = 1:nd
            counts(d, f, m) = nnz(flag(:, :, dayOf == days0(d)));
        end

        Variable(end+1,1)   = fields(f).name;                %#ok<SAGROW>
        Method(end+1,1)     = methods(m);                    %#ok<SAGROW>
        Flagged(end+1,1)    = n;                             %#ok<SAGROW>
        PctFlagged(end+1,1) = 100 * n / numel(flag);         %#ok<SAGROW>
        PctHigh(end+1,1)    = 100 * nnz(score(idx) > 0) / max(n, 1);  %#ok<SAGROW>
        PhoenixFlags(end+1,1) = nnz(flag(iLonP, iLatP, :));  %#ok<SAGROW>
    end
end

summary = table(Variable, Method, Flagged, PctFlagged, PctHigh, PhoenixFlags);
fprintf('=== ANOMALY SUMMARY (each grid point vs its own week, daily cycle removed) ===\n');
fprintf('  PctHigh = share of flags that are unusually HIGH (rest are unusually low)\n');
disp(summary);

% Method agreement
fprintf('=== METHOD AGREEMENT (share of z-score flags also flagged by IQR) ===\n');
for f = 1:numel(fields)
    zf = flagStore{f, 1}; qf = flagStore{f, 2};
    fprintf('  %-10s %5.1f%%   (z-score %d, IQR %d)\n', fields(f).name, ...
            100 * nnz(zf & qf) / max(nnz(zf), 1), nnz(zf), nnz(qf));
end
fprintf('\n');

% Flags per day (z-score)
Day = string(days0, 'eee MMM dd');
perDay = array2table(counts(:, :, 1), 'VariableNames', cellstr([fields.name]));
perDay = [table(Day) perDay];
fprintf('=== Z-SCORE FLAGS PER LOCAL DAY (whole region) ===\n');
disp(perDay);

%% Anomaly log
if isempty(logRows)
    anomalyLog = table();
else
    cols = cell(1, 8);
    for c = 1:8, cols{c} = vertcat(logRows{:, c}); end
    anomalyLog = table(cols{:}, 'VariableNames', ...
        {'Variable','Method','TimeLocal','Lat','Lon','Value','DepartureFromUsual','Score'});
    anomalyLog = sortrows(anomalyLog, {'Variable','Method','TimeLocal'});
end

%% Figure: anomalies per day
fig = figure('Name', 'Anomalies per day', 'Position', [100 100 1100 700]);
tl = tiledlayout(2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
for f = 1:numel(fields)
    ax = nexttile(tl, f);
    b = bar(ax, 1:nd, squeeze(counts(:, f, :)), 'grouped');
    b(1).FaceColor = [0 0.45 0.74]; b(2).FaceColor = [0.85 0.33 0.10];
    set(ax, 'XTick', 1:nd, 'XTickLabel', string(days0, 'MMM dd'));
    ylim(ax, [0, 1.25 * max(counts(:, f, :), [], 'all') + 1]);     % headroom above the tallest bar
    iRain = find(days0 == datetime(2026, 7, 13, 'TimeZone', t.TimeZone));
    xline(ax, iRain - 0.5, '--k', 'First rain (1:13 AM Jul 13)', 'LabelOrientation', 'horizontal', ...
          'LabelVerticalAlignment', 'top', 'LabelHorizontalAlignment', 'left', 'HandleVisibility', 'off');
    ylabel(ax, 'Flagged grid-point times'); title(ax, fields(f).label);
    grid(ax, 'on');
end
lg = legend(nexttile(tl, 1), {'z-score (|z| > 3)', 'IQR (1.5 x IQR)'}, 'Orientation', 'horizontal');
lg.Layout.Tile = 'south';                                        % legend below all panels
title(tl, 'Anomalies per local day across the region (each point vs its own week, daily cycle removed)');
drawnow;
exportgraphics(fig, fullfile(figDir, 'anomalies_per_day.png'), 'Resolution', 200);

%% Exports
writetable(summary,    fullfile(expDir, 'anomaly_summary.csv'));
writetable(perDay,     fullfile(expDir, 'anomalies_per_day.csv'));
writetable(anomalyLog, fullfile(expDir, 'anomaly_log.csv'));
fprintf('Anomaly log: %d rows -> %s\n', height(anomalyLog), fullfile(expDir, 'anomaly_log.csv'));
fprintf('Figure saved to %s\n', fullfile(figDir, 'anomalies_per_day.png'));
