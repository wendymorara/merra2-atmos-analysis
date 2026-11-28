%% run_tests.m
% Runs every test in tests/, prints results, shows which requirements are
% covered, and saves the results so progress can be tracked across the project.
%
% Outputs (outputs/test_results/):
%   test_results_latest.csv      one row per test x requirement
%   requirement_coverage.csv     pass/fail status for DR-01 to DR-12
%   test_campaign_log.csv        one row per run (date, totals) - appended

clear; clc;
projectRoot = fileparts(fileparts(mfilename('fullpath')));
cd(projectRoot);

import matlab.unittest.TestSuite
import matlab.unittest.TestRunner

%% 1. Run
testDir = fullfile(projectRoot, 'tests');
suite   = TestSuite.fromFolder(testDir);
assert(~isempty(suite), ['No tests found in %s\n' ...
    'Check that test_import.m is saved in the tests folder (not src).'], testDir);
fprintf('Found %d tests in %s\n\n', numel(suite), testDir);

runner  = TestRunner.withTextOutput;
results = runner.run(suite);

%% 2. Per-test results with requirement tags
Test = strings(0,1); Requirement = strings(0,1); Result = strings(0,1); DurationSec = zeros(0,1);
for i = 1:numel(suite)
    tags = suite(i).Tags;
    if isempty(tags), tags = {'(untagged)'}; end
    if results(i).Failed
        status = "Failed";
    elseif results(i).Incomplete
        status = "Incomplete";
    else
        status = "Passed";
    end
    for t = 1:numel(tags)
        Test(end+1,1)        = string(suite(i).Name);   %#ok<SAGROW>
        Requirement(end+1,1) = string(tags{t});         %#ok<SAGROW>
        Result(end+1,1)      = status;                  %#ok<SAGROW>
        DurationSec(end+1,1) = results(i).Duration;     %#ok<SAGROW>
    end
end
testTable = table(Test, Requirement, Result, DurationSec);

%% 3. Requirement coverage (DR-01 to DR-12)
allReqs = "DR-" + compose("%02d", (1:12)');
Tests = zeros(12,1); Passed = zeros(12,1); Status = repmat("NOT YET TESTED", 12, 1);
for r = 1:12
    m = testTable.Requirement == allReqs(r);
    Tests(r)  = nnz(m);
    Passed(r) = nnz(m & testTable.Result == "Passed");
    if Tests(r) > 0
        if Passed(r) == Tests(r), Status(r) = "PASS"; else, Status(r) = "FAIL"; end
    end
end
coverage = table(allReqs, Tests, Passed, Status, 'VariableNames', {'Requirement','Tests','Passed','Status'});

fprintf('\n=== REQUIREMENT COVERAGE ===\n');
disp(coverage);

nTests  = numel(results);
nPass   = nnz([results.Passed]);
nFail   = nnz([results.Failed]);
nInc    = nnz([results.Incomplete]);
nCov    = nnz(Tests > 0);
fprintf('%d tests: %d passed, %d failed, %d incomplete | %d of 12 requirements have tests\n', ...
        nTests, nPass, nFail, nInc, nCov);

%% 4. Save
outDir = fullfile('outputs', 'test_results');
if ~isfolder(outDir), mkdir(outDir); end
writetable(testTable, fullfile(outDir, 'test_results_latest.csv'));
writetable(coverage,  fullfile(outDir, 'requirement_coverage.csv'));

logFile = fullfile(outDir, 'test_campaign_log.csv');
runRow = table(datetime('now', 'Format', 'yyyy-MM-dd HH:mm'), nTests, nPass, nFail, nInc, nCov, ...
    'VariableNames', {'RunTime','Tests','Passed','Failed','Incomplete','RequirementsCovered'});
if isfile(logFile)
    writetable(runRow, logFile, 'WriteMode', 'append');
else
    writetable(runRow, logFile);
end
fprintf('Results saved to %s\n', outDir);
