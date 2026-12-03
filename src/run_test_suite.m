function out = run_test_suite(options)
%RUN_TEST_SUITE  Run every test in tests/, report requirement coverage, save results.
%
%   out = run_test_suite()                       % print progress and coverage, save CSVs
%   out = run_test_suite('Verbose', false)       % quiet (used by run_all and the menu)
%   out = run_test_suite('Save', false)          % do not write CSVs or the campaign log
%
%   Saves to outputs/test_results/:
%     test_results_latest.csv     one row per test x requirement
%     requirement_coverage.csv    pass/fail status for DR-01 to DR-12
%     test_campaign_log.csv       one row per run (appended)
%
%   Returns a struct: results, testTable, coverage, nTests, nPass, nFail, nIncomplete, nCovered.

arguments
    options.Verbose (1,1) logical = true
    options.Save    (1,1) logical = true
end

import matlab.unittest.TestSuite
import matlab.unittest.TestRunner

root    = fileparts(fileparts(mfilename('fullpath')));
testDir = fullfile(root, 'tests');
suite   = TestSuite.fromFolder(testDir);
assert(~isempty(suite), 'No tests found in %s.', testDir);

if options.Verbose
    fprintf('Found %d tests in %s\n\n', numel(suite), testDir);
    runner = TestRunner.withTextOutput;
else
    runner = TestRunner.withNoPlugins;
end
results = runner.run(suite);

% Per-test results with requirement tags
Test = strings(0,1); Requirement = strings(0,1); Result = strings(0,1); DurationSec = zeros(0,1);
for i = 1:numel(suite)
    tags = suite(i).Tags;
    if isempty(tags), tags = {'(untagged)'}; end
    if results(i).Failed,         status = "Failed";
    elseif results(i).Incomplete, status = "Incomplete";
    else,                         status = "Passed";
    end
    for t = 1:numel(tags)
        Test(end+1,1)        = string(suite(i).Name);   %#ok<AGROW>
        Requirement(end+1,1) = string(tags{t});         %#ok<AGROW>
        Result(end+1,1)      = status;                  %#ok<AGROW>
        DurationSec(end+1,1) = results(i).Duration;     %#ok<AGROW>
    end
end
testTable = table(Test, Requirement, Result, DurationSec);

% Requirement coverage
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

out.results     = results;
out.testTable   = testTable;
out.coverage    = coverage;
out.nTests      = numel(results);
out.nPass       = nnz([results.Passed]);
out.nFail       = nnz([results.Failed]);
out.nIncomplete = nnz([results.Incomplete]);
out.nCovered    = nnz(Tests > 0);

if options.Verbose
    fprintf('\n=== REQUIREMENT COVERAGE ===\n');
    disp(coverage);
    fprintf('%d tests: %d passed, %d failed, %d incomplete | %d of 12 requirements have tests\n', ...
            out.nTests, out.nPass, out.nFail, out.nIncomplete, out.nCovered);
end

if options.Save
    outDir = fullfile(root, 'outputs', 'test_results');
    if ~isfolder(outDir), mkdir(outDir); end
    writetable(testTable, fullfile(outDir, 'test_results_latest.csv'));
    writetable(coverage,  fullfile(outDir, 'requirement_coverage.csv'));
    logFile = fullfile(outDir, 'test_campaign_log.csv');
    runRow = table(datetime('now', 'Format', 'yyyy-MM-dd HH:mm'), out.nTests, out.nPass, out.nFail, ...
                   out.nIncomplete, out.nCovered, 'VariableNames', ...
                   {'RunTime','Tests','Passed','Failed','Incomplete','RequirementsCovered'});
    if isfile(logFile)
        writetable(runRow, logFile, 'WriteMode', 'append');
    else
        writetable(runRow, logFile);
    end
    if options.Verbose, fprintf('Results saved to %s\n', outDir); end
end
end
