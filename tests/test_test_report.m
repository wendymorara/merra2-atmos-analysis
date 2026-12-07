classdef test_test_report < matlab.unittest.TestCase
    % TEST_TEST_REPORT  Tests for write_test_report (DR-08: export results).
    %
    % Uses small synthetic results files in a temporary folder, so the
    % expected numbers are known and the real docs/TEST_REPORT.md is untouched.

    properties
        ds
        tmp
    end

    methods (TestClassSetup)
        function setup(tc)
            root = fileparts(fileparts(mfilename('fullpath')));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, 'src')));
            f = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            tc.tmp = string(f.Folder);
            tc.ds = load_merra2();
        end
    end

    methods (Test, TestTags = {'DR-08'})
        function allSectionsPresent(tc)
            txt = tc.writeReport("allpass", ["Passed", "Passed", "Passed"]);
            for h = ["## 1. Summary", "## 2. Scope", "## 3. Test approach", ...
                     "## 4. Requirements traceability matrix", "## 5. Test campaign history", ...
                     "## 6. SIL scenario results", "## 7. Validation and anomalies", ...
                     "## 8. Verification vs validation finding", "## 9. Known limitations", ...
                     "## 10. How to reproduce"]
                tc.verifySubstring(txt, h);
            end
        end

        function countsComeFromResults(tc)
            txt = tc.writeReport("counts", ["Passed", "Failed", "Passed"]);
            tc.verifySubstring(txt, "**2 of 3 passed** (1 failed)");
        end

        function everyRequirementHasARow(tc)
            txt = tc.writeReport("rows", ["Passed", "Passed", "Passed"]);
            for r = 1:12
                tc.verifySubstring(txt, sprintf("| DR-%02d |", r));
            end
        end

        function failedRequirementMarkedFail(tc)
            txt = tc.writeReport("fail", ["Passed", "Failed", "Passed"]);
            tc.verifySubstring(txt, "| DR-02 | Filter data by time, latitude/longitude and vertical level | 1 | 0 | **FAIL** |");
        end

        function campaignShowsOnlyMilestones(tc)
            txt = tc.writeReport("camp", ["Passed", "Passed", "Passed"]);
            tc.verifySubstring(txt, "(4 runs logged in total)");
            tc.verifyEqual(count(txt, "| 2026-12-0"), 3, 'Expected rows for 18, 33 and the latest run only.');
        end

        function validationAndLimitationReported(tc)
            txt = tc.writeReport("val", ["Passed", "Passed", "Passed"]);
            tc.verifySubstring(txt, "| T-11 |");
            tc.verifySubstring(txt, "**FAIL**");
            tc.verifySubstring(txt, "best flying day of the week");
        end

        function missingResultsGiveClearError(tc)
            empty = fullfile(tc.tmp, "empty"); mkdir(empty);
            tc.verifyError(@() write_test_report('ResultsDir', empty, 'OutFile', fullfile(empty, "r.md"), 'ds', tc.ds), ...
                           'write_test_report:noResults');
        end
    end

    methods
        function txt = writeReport(tc, name, results)
            % Synthetic results: 3 tests tracing to DR-01, DR-02, DR-03
            d = fullfile(tc.tmp, name); mkdir(d);
            Test = ["test_a/one"; "test_a/two"; "test_b/three"];
            Requirement = ["DR-01"; "DR-02"; "DR-03"];
            Result = results(:); DurationSec = [0.1; 0.2; 0.3];
            writetable(table(Test, Requirement, Result, DurationSec), fullfile(d, "test_results_latest.csv"));

            Req = "DR-" + compose("%02d", (1:12)');
            Tests = [1; 1; 1; zeros(9, 1)];
            Passed = double([results(:) == "Passed"; zeros(9, 1)]);
            Status = repmat("NOT YET TESTED", 12, 1);
            Status(1:3) = "PASS"; Status([results(:) ~= "Passed"; false(9, 1)]) = "FAIL";
            writetable(table(Req, Tests, Passed, Status, 'VariableNames', {'Requirement','Tests','Passed','Status'}), ...
                       fullfile(d, "requirement_coverage.csv"));

            RunTime = ["2026-12-01 10:00"; "2026-12-01 11:00"; "2026-12-02 09:00"; "2026-12-02 10:00"];
            camp = table(RunTime, [18; 18; 33; 33], [18; 18; 33; 33], [0; 0; 0; 0], [0; 0; 0; 0], [4; 4; 4; 4], ...
                'VariableNames', {'RunTime','Tests','Passed','Failed','Incomplete','RequirementsCovered'});
            writetable(camp, fullfile(d, "test_campaign_log.csv"));

            out = fullfile(d, "TEST_REPORT.md");
            write_test_report('ResultsDir', d, 'OutFile', out, 'ds', tc.ds);
            txt = string(fileread(out));
        end
    end
end
