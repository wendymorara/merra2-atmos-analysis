classdef test_anomalies < matlab.unittest.TestCase
    % TEST_ANOMALIES  Tests for detect_anomalies and remove_diurnal_cycle (DR-06).
    %
    % Planted-anomaly tests: a known outlier is inserted and must be the only
    % value flagged. The z-score method is also cross-checked against
    % MATLAB's built-in isoutlier as an independent reference.

    properties
        ds
    end

    methods (TestClassSetup)
        function loadData(tc)
            root = fileparts(fileparts(mfilename('fullpath')));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, 'src')));
            tc.ds = add_derived(load_merra2());
        end
    end

    methods (Test, TestTags = {'DR-06'})
        function zscoreFindsPlantedSpike(tc)
            x = sin((1:100)' / 5);              % smooth series, no outliers
            x(50) = 20;                         % planted spike
            flag = detect_anomalies(x, "zscore");
            tc.verifyEqual(find(flag), 50);
        end

        function zscoreMatchesIsoutlier(tc)
            rng(1);
            x = randn(200, 5);
            x(17, 2) = 9;  x(150, 4) = -8;      % planted
            flag = detect_anomalies(x, "zscore");
            tc.verifyEqual(flag, isoutlier(x, 'mean', 1), ...
                'Should agree with MATLAB isoutlier (mean +/- 3 std).');
        end

        function iqrFindsHighOutlier(tc)
            x = [1:10, 100]';
            [flag, score] = detect_anomalies(x, "iqr");
            tc.verifyEqual(find(flag), 11);
            tc.verifyGreaterThan(score(11), 0, 'High outlier should have a positive score.');
        end

        function iqrFindsLowOutlier(tc)
            x = [-100, 1:10]';
            [flag, score] = detect_anomalies(x, "iqr");
            tc.verifyEqual(find(flag), 1);
            tc.verifyLessThan(score(1), 0, 'Low outlier should have a negative score.');
        end

        function thresholdIsConfigurable(tc)
            rng(2);
            x = randn(500, 1);
            nStrict = nnz(detect_anomalies(x, "zscore", 'Threshold', 3));
            nLoose  = nnz(detect_anomalies(x, "zscore", 'Threshold', 2));
            tc.verifyGreaterThan(nLoose, nStrict);
        end

        function worksAlongTimeDimension(tc)
            x = repmat(reshape(sin((1:50) / 4), 1, 1, 50), 2, 2, 1);   % 2 x 2 x 50
            x(1, 2, 25) = 30;                                          % planted at one point/time
            flag = detect_anomalies(x, "zscore", 'Dim', 3);
            tc.verifySize(flag, [2 2 50]);
            tc.verifyEqual(find(flag), sub2ind([2 2 50], 1, 2, 25));
        end

        function nanIgnoredAndNeverFlagged(tc)
            x = sin((1:100)' / 5);  x(50) = 20;  x(10) = NaN;
            [flag, score] = detect_anomalies(x, "zscore");
            tc.verifyFalse(flag(10));
            tc.verifyTrue(isnan(score(10)));
            tc.verifyEqual(find(flag), 50);
        end

        function constantSeriesHasNoFlags(tc)
            [fz, sz] = detect_anomalies(5 * ones(20, 1), "zscore");
            [fq, ~]  = detect_anomalies(5 * ones(20, 1), "iqr");
            tc.verifyFalse(any(fz));
            tc.verifyFalse(any(fq));
            tc.verifyEqual(sz, zeros(20, 1));
        end

        function diurnalCycleRemoved(tc)
            d0  = datetime(2026, 7, 8, 'TimeZone', 'America/Phoenix');
            hrs = [2 5 8 11 14 17 20 23];
            t   = [d0 + hours(hrs), d0 + days(1) + hours(hrs), d0 + days(2) + hours(hrs)]';
            pattern = 30 + 10 * sin(2*pi*hour(t)/24);      % same daily cycle every day
            offset  = repelem([0; 1; 2], 8);              % day-to-day change
            r = remove_diurnal_cycle(pattern + offset, t);
            tc.verifyEqual(r, offset - 1, 'AbsTol', 1e-12);   % only the day-to-day change remains
        end

        function realDataFlagRateSane(tc)
            nLon = numel(tc.ds.lon); nLat = numel(tc.ds.lat); nT = numel(tc.ds.timeLocal);
            x = double(reshape(tc.ds.T_C(:, :, 72, :), nLon, nLat, nT));
            r = remove_diurnal_cycle(x, tc.ds.timeLocal, 3);
            flag = detect_anomalies(r, "zscore", 'Dim', 3);
            tc.verifySize(flag, [nLon nLat nT]);
            tc.verifyLessThan(100 * nnz(flag) / numel(flag), 5, ...
                'More than 5% flagged would suggest the method is miscalibrated.');
        end
    end
end
