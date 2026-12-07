classdef test_menu < matlab.unittest.TestCase
    % TEST_MENU  Tests for the menu interface and the one-command pipeline.
    %
    %   DR-09  Provide a menu interface with input validation
    %
    % The menu runs in scripted mode: answers are fed in order through
    % 'Inputs', and what it printed is checked in the transcript.
    % (Menu option 9, "run all tests", is not exercised here, to avoid
    % running the test suite from inside itself.)

    properties
        ds
        outDir
    end

    methods (TestClassSetup)
        function setup(tc)
            root = fileparts(fileparts(mfilename('fullpath')));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, 'src')));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(root));          % run_all.m
            tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            tc.outDir = string(tmp.Folder);
            tc.ds = load_merra2();
        end
    end

    methods (Test, TestTags = {'DR-09'})
        function exitImmediately(tc)
            [log, tr] = tc.menu("0");
            tc.verifyEqual(log, "exit");
            tc.verifySubstring(tr, "Goodbye");
        end

        function invalidChoicesAreRejected(tc)
            [log, tr] = tc.menu(["42", "abc", "", "2.5", "1", "0"]);
            tc.verifyEqual(log, ["dataset_info"; "exit"]);
            tc.verifyEqual(count(tr, "Invalid choice"), 4, 'Each bad entry should be rejected once.');
        end

        function datasetInfoShown(tc)
            [~, tr] = tc.menu(["1", "0"]);
            tc.verifySubstring(tr, "Timestamps      : 56");
        end

        function statisticsValidatesVariableAndScope(tc)
            [log, tr] = tc.menu(["3", "99", "1", "3", "2", "0"]);   % bad variable, good; bad scope, good
            tc.verifyEqual(log, ["statistics"; "exit"]);
            tc.verifyEqual(count(tr, "Invalid choice"), 2);
            tc.verifySubstring(tr, "Temperature (C), Phoenix");
        end

        function advisorQueryAtPhoenixStormTime(tc)
            [log, tr] = tc.menu(["5", "33.45", "-112.07", "2026-07-14 17:00", "0"]);
            tc.verifyEqual(log, ["advisor_query"; "exit"]);
            tc.verifySubstring(tr, "DECISION        : CAUTION");
            tc.verifySubstring(tr, "CAUTION: temperature 38.2 C >= 35 C");
        end

        function advisorRejectsBadPlaceAndTime(tc)
            [~, tr] = tc.menu(["5", "50", "33.45", "-120", "-112.07", ...
                               "July 14", "2026-08-01 12:00", "2026-07-14 17:00", "0"]);
            tc.verifySubstring(tr, "Invalid latitude ""50""");
            tc.verifySubstring(tr, "Invalid longitude ""-120""");
            tc.verifySubstring(tr, "Invalid time ""July 14""");
            tc.verifySubstring(tr, "is outside the data");
            tc.verifySubstring(tr, "DECISION");
        end

        function scenarioTestsFromMenu(tc)
            [~, tr] = tc.menu(["6", "0"]);
            tc.verifySubstring(tr, "16 of 16 scenarios passed");
        end

        function reportFromMenu(tc)
            [log, tr] = tc.menu(["8", "0"]);
            tc.verifyEqual(log, ["report"; "exit"]);
            tc.verifySubstring(tr, "Workbook written with 14 sheets");
            tc.verifyTrue(isfile(fullfile(tc.outDir, "exports", "NASA_MERRA2_Analysis_Report.xlsx")));
        end

        function runsOutOfInputsCleanly(tc)
            tc.verifyError(@() merra2_menu('ds', tc.ds, 'Inputs', "1", 'OutDir', tc.outDir, 'Quiet', true), ...
                           'merra2_menu:noInput');
        end

        function pipelineRunsEndToEnd(tc)
            % Tests stage skipped here (it would run this suite from inside itself).
            out = fullfile(tc.outDir, "pipeline");
            s = run_all('RunTests', false, 'Figures', false, 'Report', true, 'TestReport', false, ...
                        'ProcessedFile', fullfile(out, "ds.mat"), 'OutDir', out, 'Quiet', true);
            tc.verifyTrue(s.ok);
            tc.verifyEqual(s.stages.Status', ["ok", "ok", "ok", "skipped", "skipped", "ok", "skipped"]);
            tc.verifyTrue(isfile(fullfile(out, "ds.mat")));
            tc.verifyTrue(isfile(fullfile(out, "exports", "NASA_MERRA2_Analysis_Report.xlsx")));
        end
    end

    methods
        function [log, tr] = menu(tc, inputs)
            [log, tr] = merra2_menu('ds', tc.ds, 'Inputs', inputs, 'OutDir', tc.outDir, 'Quiet', true);
        end
    end
end
