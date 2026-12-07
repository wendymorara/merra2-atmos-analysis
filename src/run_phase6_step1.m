%% run_phase6_step1.m
% Phase 6, Step 1 - Run all tests, then generate docs/TEST_REPORT.md from the results.

clear; clc;
projectRoot = fileparts(fileparts(mfilename('fullpath')));
cd(projectRoot);
addpath(fullfile(projectRoot, 'src'));

fprintf('Running all tests (about a minute) ...\n');
out = write_test_report('RunTests', true);
fprintf('\nTest report written: %s\n', out.file);
fprintf('  Tests        : %d of %d passed\n', out.nPass, out.nTests);
fprintf('  Requirements : %d of 12 have tests\n', out.nCovered);
fprintf('  SIL scenarios: %d of %d passed\n', out.silPassed, out.silTotal);
fprintf('\nOpen it in MATLAB (it renders Markdown) or view it on GitHub after pushing.\n');
