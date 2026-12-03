%% run_phase4_step2.m
% Phase 4, Step 2 - Run the go/no-go advisor on the whole dataset.
%   1. Decision for every grid point and time (flight layer, ~65 m AGL)
%   2. Region summary: share of GO / CAUTION / NO-GO, by day, and which
%      factor limits flying
%   3. Phoenix: decision and reason for each of the 56 times
%   4. Exports for the dashboard
% (Decision map and timeline figures come in Step 3.)

clear; clc;
projectRoot = fileparts(fileparts(mfilename('fullpath')));
cd(projectRoot);
addpath(fullfile(projectRoot, 'src'));
expDir = fullfile('outputs', 'exports');  if ~isfolder(expDir), mkdir(expDir); end

%% Inputs at the flight layer
S   = load(fullfile('data', 'processed', 'merra2_SW_2026-07-08_to_14.mat'));
ds  = add_derived(S.ds);
cfg = advisor_settings();

t    = ds.timeLocal;
nLon = numel(ds.lon); nLat = numel(ds.lat); nT = numel(t);
k    = find(ds.lev == cfg.level);
lay  = @(v) double(reshape(ds.(v)(:, :, k, :), nLon, nLat, nT));

wind = lay("windSpeed");
temp = lay("T_C");
da   = density_altitude(lay("PL"), lay("T"), lay("QV"));

%% 1. Run the advisor
tic;
[dec, why, codes] = go_no_go(wind, temp, da, cfg);
fprintf('Advisor evaluated %d grid-point times in %.2f s\n\n', numel(dec), toc);

%% 2. Region summary
pct = @(x) 100 * mean(x(:));
fprintf('=== REGION (%s) ===\n', cfg.name);
fprintf('  GO %5.1f%% | CAUTION %5.1f%% | NO-GO %5.1f%%\n\n', pct(dec == 0), pct(dec == 1), pct(dec == 2));

% By day
dayOf = dateshift(t, 'start', 'day');
days0 = unique(dayOf);
nd = numel(days0);
[GO_pct, CAUTION_pct, NOGO_pct] = deal(zeros(nd, 1));
for d = 1:nd
    x = dec(:, :, dayOf == days0(d));
    GO_pct(d) = pct(x == 0); CAUTION_pct(d) = pct(x == 1); NOGO_pct(d) = pct(x == 2);
end
Day = string(days0, 'eee MMM dd');
byDay = table(Day, GO_pct, CAUTION_pct, NOGO_pct);
fprintf('=== REGION BY DAY (%% of grid-point times) ===\n');
disp(byDay);

% Which factor limits flying (a factor "limits" when its code equals the overall decision > 0)
notGo = dec > 0;
Factor = ["Wind"; "Temperature"; "Density altitude"];
LimitingShare_pct = 100 * [nnz(notGo & codes.wind == dec); nnz(notGo & codes.temp == dec); ...
                           nnz(notGo & codes.da == dec)] / max(nnz(notGo), 1);
limiting = table(Factor, LimitingShare_pct);
fprintf('=== WHAT LIMITS FLYING (share of non-GO decisions; can exceed 100%% in total when factors tie) ===\n');
disp(limiting);

%% 3. Phoenix
[iLon, iLat, lonP, latP] = nearest_point(ds, 33.45, -112.07);
dP = squeeze(dec(iLon, iLat, :));
TimeLocal = string(t, 'eee MMM dd HH:mm');
Decision  = cfg.labels(dP + 1)';
phx = table(TimeLocal, squeeze(wind(iLon, iLat, :)), squeeze(temp(iLon, iLat, :)), ...
            squeeze(da(iLon, iLat, :)), Decision, squeeze(why(iLon, iLat, :)), ...
            'VariableNames', {'TimeLocal','Wind_ms','T_C','DensityAlt_m','Decision','Reason'});
fprintf('=== PHOENIX (%.2fN, %.3fW): GO %d | CAUTION %d | NO-GO %d of %d times ===\n', ...
        latP, abs(lonP), nnz(dP == 0), nnz(dP == 1), nnz(dP == 2), nT);
fprintf('Non-GO times:\n');
disp(phx(dP > 0, {'TimeLocal','Decision','Reason'}));

%% 4. Exports
writetable(phx,      fullfile(expDir, 'phoenix_decisions.csv'));
writetable(byDay,    fullfile(expDir, 'region_decisions_by_day.csv'));
writetable(limiting, fullfile(expDir, 'region_limiting_factors.csv'));
fprintf('Exports saved to %s\n', expDir);
