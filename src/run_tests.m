%% run_tests.m
% Run every automated test, show requirement coverage, and save the results.
% (The work is done by run_test_suite.m so run_all and the menu can reuse it.)

clear; clc;
projectRoot = fileparts(fileparts(mfilename('fullpath')));
cd(projectRoot);
addpath(fullfile(projectRoot, 'src'));

out = run_test_suite();
