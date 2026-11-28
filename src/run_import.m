%% run_import.m
% Phase 2, Step 2 - Import the 8 downloaded days, check the result, and
% save a processed dataset to data/processed/.

clear; clc;
projectRoot = fileparts(fileparts(mfilename('fullpath')));
cd(projectRoot);
addpath(fullfile(projectRoot, 'src'));

%% Import
tic;
ds = load_merra2();                     % defaults: Phoenix local days Jul 8-14, 2026
fprintf('Import finished in %.1f s\n\n', toc);

%% Summary
fprintf('=== DATASET ===\n');
fprintf('  Files used : %d\n', numel(ds.meta.files));
fprintf('  Local days : %s (%s)\n', ds.meta.localDays, ds.meta.timeZone);
fprintf('  Timestamps : %d   (expected 56 = 7 days x 8)\n', numel(ds.timeLocal));
fprintf('  First      : %s local  (%s UTC)\n', string(ds.timeLocal(1),'MMM dd HH:mm'), string(ds.timeUTC(1),'MMM dd HH:mm'));
fprintf('  Last       : %s local  (%s UTC)\n', string(ds.timeLocal(end),'MMM dd HH:mm'), string(ds.timeUTC(end),'MMM dd HH:mm'));
fprintf('  size(T)    : [%s]   (expected [17 21 72 56])\n', num2str(size(ds.T)));
fprintf('  Values per 4-D variable: %d   (expected 1439424)\n\n', numel(ds.T));

fprintf('=== DATA QUALITY ===\n');
disp(ds.quality);

%% Height-above-ground check
% The lowest model layer should sit a few tens of meters above the ground
% everywhere. If so, H is height above sea level and heightAGL is correct.
low = ds.heightAGL(:, :, end, :);
fprintf('=== HEIGHT ABOVE GROUND, lowest layer ===\n');
fprintf('  min %.1f m | mean %.1f m | max %.1f m   (expected roughly 50-70 m everywhere)\n', ...
        min(low, [], 'all'), mean(low, 'all'), max(low, [], 'all'));
fprintf('  Surface elevation range: %.0f to %.0f m\n\n', min(ds.elevation, [], 'all'), max(ds.elevation, [], 'all'));

%% Save
outDir = fullfile('data', 'processed');
if ~isfolder(outDir), mkdir(outDir); end
outFile = fullfile(outDir, 'merra2_SW_2026-07-08_to_14.mat');
save(outFile, 'ds', '-v7');
d = dir(outFile);
fprintf('Saved %s (%.1f MB)\n', outFile, d.bytes/1e6);
