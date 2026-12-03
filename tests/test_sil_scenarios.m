classdef test_sil_scenarios < matlab.unittest.TestCase
    % TEST_SIL_SCENARIOS  Software-in-the-loop scenario tests for the advisor.
    %
    %   DR-10  Produce a go/caution/no-go decision
    %   DR-11  Return NO-GO when advisor inputs are missing or invalid (fail-safe)
    %   DR-12  Report the reason(s) behind each decision
    %
    % Scenarios live in tests/scenarios/advisor_scenarios.csv. Each test runs
    % every scenario for its requirement and reports each failure by ID.

    properties
        R       % scenario results
    end

    methods (TestClassSetup)
        function runScenarios(tc)
            root = fileparts(fileparts(mfilename('fullpath')));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, 'src')));
            tc.R = run_sil_scenarios();
        end
    end

    methods (Test, TestTags = {'DR-10'})
        function decisionScenarios(tc)
            checkRows(tc, "DR-10");
        end
    end

    methods (Test, TestTags = {'DR-11'})
        function failSafeScenarios(tc)
            checkRows(tc, "DR-11");
        end

        function infiniteInputIsNoGo(tc)
            [d, r] = go_no_go(3, 25, Inf);
            tc.verifyEqual(d, 2);
            tc.verifyEqual(r, "NO-GO: density altitude missing or invalid");
        end

        function missingValueOnlyAffectsItsOwnPoint(tc)
            d = go_no_go([3 NaN 3], 25, 800);
            tc.verifyEqual(d, [0 2 0], 'A gap at one point must not change its neighbors.');
        end
    end

    methods (Test, TestTags = {'DR-12'})
        function reasonScenarios(tc)
            checkRows(tc, "DR-12");
        end
    end
end

%% --- helper ---
function checkRows(tc, req)
    rows = tc.R(tc.R.Requirement == req, :);
    tc.verifyGreaterThan(height(rows), 0, "No scenarios found for " + req);
    for i = 1:height(rows)
        tc.verifyTrue(rows.Pass(i), sprintf('%s (%s): expected %s, got %s | reason: %s', ...
            rows.ID(i), rows.Description(i), rows.ExpectedDecision(i), ...
            rows.ActualDecision(i), rows.ActualReason(i)));
    end
end
