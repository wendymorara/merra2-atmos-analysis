classdef test_go_no_go < matlab.unittest.TestCase
    % TEST_GO_NO_GO  Tests for the go/no-go advisor.
    %
    %   DR-10  Produce a go/caution/no-go decision from wind, temperature and density altitude
    %   DR-12  Report the reason(s) behind each decision
    %
    % Limits (advisor_settings): wind 8/12 m/s, temperature 35/40 C, density altitude 2000/3000 m.
    % Rule: GO if x < caution; CAUTION if caution <= x <= nogo; NO-GO if x > nogo.

    properties
        cfg
        ds
    end

    methods (TestClassSetup)
        function setup(tc)
            root = fileparts(fileparts(mfilename('fullpath')));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, 'src')));
            tc.cfg = advisor_settings();
            tc.ds  = add_derived(load_merra2());
        end
    end

    %% DR-10: decisions
    methods (Test, TestTags = {'DR-10'})
        function allWithinLimitsIsGo(tc)
            tc.verifyEqual(go_no_go(5, 25, 1000), 0);
        end

        function eachFactorCanCauseCaution(tc)
            tc.verifyEqual(go_no_go(10, 25, 1000), 1, 'Wind 10 m/s');
            tc.verifyEqual(go_no_go(5, 37, 1000),  1, 'Temperature 37 C');
            tc.verifyEqual(go_no_go(5, 25, 2500),  1, 'Density altitude 2500 m');
        end

        function eachFactorCanCauseNoGo(tc)
            tc.verifyEqual(go_no_go(13, 25, 1000), 2, 'Wind 13 m/s');
            tc.verifyEqual(go_no_go(5, 41, 1000),  2, 'Temperature 41 C');
            tc.verifyEqual(go_no_go(5, 25, 3200),  2, 'Density altitude 3200 m');
        end

        function boundariesFollowTheRule(tc)
            % caution limit itself is CAUTION; nogo limit itself is CAUTION; just above nogo is NO-GO
            w = [7.999 8 12 12.001];
            tc.verifyEqual(go_no_go(w, 25, 1000), [0 1 1 2]);
            T = [34.999 35 40 40.001];
            tc.verifyEqual(go_no_go(5, T, 1000), [0 1 1 2]);
            d = [1999.9 2000 3000 3000.1];
            tc.verifyEqual(go_no_go(5, 25, d), [0 1 1 2]);
        end

        function worstFactorWins(tc)
            tc.verifyEqual(go_no_go(10, 41, 1000), 2, 'CAUTION wind + NO-GO temperature = NO-GO');
            tc.verifyEqual(go_no_go(10, 37, 2500), 1, 'Three CAUTIONs = CAUTION');
        end

        function scalarsExpandToArrays(tc)
            [d, r] = go_no_go([5 10 13; 5 5 5], 25, 1000);
            tc.verifySize(d, [2 3]);
            tc.verifySize(r, [2 3]);
            tc.verifyEqual(d, [0 1 2; 0 0 0]);
        end

        function settingsDriveTheDecision(tc)
            c = tc.cfg;  c.wind.caution = 5;  c.wind.nogo = 7;       % a more fragile drone
            tc.verifyEqual(go_no_go(6, 25, 1000, c), 1);
            tc.verifyEqual(go_no_go(6, 25, 1000),    0, 'Default settings unaffected.');
        end

        function realDataComplete(tc)
            cfg = tc.cfg;
            nLon = numel(tc.ds.lon); nLat = numel(tc.ds.lat); nT = numel(tc.ds.timeLocal);
            k = find(tc.ds.lev == cfg.level);
            lay = @(v) double(reshape(tc.ds.(v)(:, :, k, :), nLon, nLat, nT));
            da = density_altitude(lay("PL"), lay("T"), lay("QV"));
            [d, r] = go_no_go(lay("windSpeed"), lay("T_C"), da, cfg);
            tc.verifySize(d, [nLon nLat nT]);
            tc.verifyTrue(all(ismember(d(:), [0 1 2])));
            tc.verifyFalse(any(r(:) == ""), 'Every decision needs a reason.');
        end
    end

    %% DR-12: reasons
    methods (Test, TestTags = {'DR-12'})
        function goReasonSaysSo(tc)
            [~, r] = go_no_go(5, 25, 1000);
            tc.verifyEqual(r, "GO: all factors within limits");
        end

        function reasonNamesFactorValueAndLimit(tc)
            [~, r] = go_no_go(13.4, 25, 1000);
            tc.verifyEqual(r, "NO-GO: wind 13.4 m/s > 12 m/s");
        end

        function reasonListsAllFactorsWorstFirst(tc)
            [~, r] = go_no_go(9.1, 41.2, 2500);
            tc.verifyEqual(r, "NO-GO: temperature 41.2 C > 40 C | CAUTION: wind 9.1 m/s >= 8 m/s" + ...
                              " | CAUTION: density altitude 2500 m >= 2000 m");
        end

        function cautionReasonUsesCautionLimit(tc)
            [~, r] = go_no_go(5, 25, 2150);
            tc.verifyEqual(r, "CAUTION: density altitude 2150 m >= 2000 m");
        end
    end
end
