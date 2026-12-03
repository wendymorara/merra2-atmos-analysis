%% run_phase5_step1.m
% Phase 5, Step 1 - Regenerate all portfolio figures with make_figures (DR-07).

clear; clc;
projectRoot = fileparts(fileparts(mfilename('fullpath')));
cd(projectRoot);
addpath(fullfile(projectRoot, 'src'));

tic;
files = make_figures();
fprintf('=== FIGURES (%.1f s) ===\n', toc);
disp(files(:, {'Name', 'Created', 'SizeKB', 'Message'}));
fprintf('%d of %d figures created in outputs/figures\n', nnz(files.Created), height(files));
