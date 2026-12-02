classdef test_time_analysis < matlab.unittest.TestCase
    % TEST_TIME_ANALYSIS  Tests for precipitable_water, diurnal_cycle and nearest_point.
    %
    %   DR-02  Filter data by time, latitude/longitude and vertical level
    %   DR-05  Analyze temporal, spatial and vertical patterns
    %
    % Known-answer tests use synthetic columns where the integral is exact.

    properties
        ds
    end

    methods (TestClassSetup)
        function loadData(tc)
            root = fileparts(fileparts(mfilename('fullpath')));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, 'src')));
            tc.ds = add_derived(load_merra2());
            tc.ds.PW = precipitable_water(tc.ds.QV, tc.ds.PL, tc.ds.PS);
        end
    end

    %% DR-05: precipitable water
    methods (Test, TestTags = {'DR-05'})
        function pwConstantHumidity(tc)
            % q = 0.01 kg/kg from 0 to 1000 hPa  ->  PW = 0.01 * 100000 / g
            p  = reshape(linspace(0, 1e5, 11), 1, 1, 11, 1);
            PW = precipitable_water(0.01 * ones(size(p)), p, 1e5);
            tc.verifyEqual(PW, 0.01 * 1e5 / 9.80665, 'AbsTol', 1e-9);
        end

        function pwLinearHumidity(tc)
            % q = 1e-7 * p  ->  integral = 1e-7 * p^2 / 2 (trapezoid rule is exact for linear)
            p  = reshape(linspace(0, 1e5, 11), 1, 1, 11, 1);
            PW = precipitable_water(1e-7 * p, p, 1e5);
            tc.verifyEqual(PW, 1e-7 * 1e10 / 2 / 9.80665, 'AbsTol', 1e-9);
        end

        function pwIncludesSurfaceLayer(tc)
            % lowest mid-level at 900 hPa, surface at 1000 hPa: the bottom layer must be added
            p  = reshape(linspace(0, 9e4, 10), 1, 1, 10, 1);
            PW = precipitable_water(0.01 * ones(size(p)), p, 1e5);
            tc.verifyEqual(PW, 0.01 * 1e5 / 9.80665, 'AbsTol', 1e-9);
        end

        function pwRealDataPlausible(tc)
            tc.verifySize(tc.ds.PW, [17 21 56]);
            tc.verifyFalse(any(isnan(tc.ds.PW), 'all'));
            tc.verifyGreaterThanOrEqual(min(tc.ds.PW, [], 'all'), 0);
            tc.verifyLessThanOrEqual(max(tc.ds.PW, [], 'all'), 80, 'PW above 80 mm is implausible here.');
        end
    end

    %% DR-05: daily cycle and point lookup
    methods (Test, TestTags = {'DR-05'})
        function diurnalKnownValues(tc)
            d0 = datetime(2026, 7, 8, 'TimeZone', 'America/Phoenix');
            hrs = [2 5 8 11 14 17 20 23];
            t = [d0 + hours(hrs), d0 + days(1) + hours(hrs)]';
            D = diurnal_cycle(t, hour(t));               % value = hour, so mean = hour
            tc.verifyEqual(height(D), 8);
            tc.verifyEqual(D.Mean, D.Hour, 'AbsTol', 1e-12);
            tc.verifyEqual(D.N, 2 * ones(8, 1));
        end

        function diurnalIgnoresNaN(tc)
            d0 = datetime(2026, 7, 8, 'TimeZone', 'America/Phoenix');
            t  = [d0 + hours(14); d0 + days(1) + hours(14); d0 + days(2) + hours(14)];
            D  = diurnal_cycle(t, [30; NaN; 40]);
            tc.verifyEqual(D.N, 2);
            tc.verifyEqual(D.Mean, 35, 'AbsTol', 1e-12);
        end

        function diurnalRealDataHours(tc)
            [iLon, iLat] = nearest_point(tc.ds, 33.45, -112.07);
            D = diurnal_cycle(tc.ds.timeLocal, squeeze(tc.ds.T_C(iLon, iLat, 72, :)));
            tc.verifyEqual(D.Hour', [2 5 8 11 14 17 20 23]);
            tc.verifyEqual(D.N, 7 * ones(8, 1), 'Each hour should appear once per day for 7 days.');
        end

        function nearestPointPhoenix(tc)
            [~, ~, lonP, latP] = nearest_point(tc.ds, 33.45, -112.07);
            tc.verifyEqual(latP, 33.5,     'AbsTol', 1e-6);
            tc.verifyEqual(lonP, -111.875, 'AbsTol', 1e-6);
        end
    end

    %% DR-02: precipitable water subsets like other time fields
    methods (Test, TestTags = {'DR-02'})
        function pwSubsetsAsTimeField(tc)
            d = datetime(2026, 7, 13, 'TimeZone', 'America/Phoenix');
            s = subset_merra2(tc.ds, 'LatRange', [33 34], 'TimeRange', [d, d + days(1) - seconds(1)]);
            tc.verifySize(s.PW, [17 3 8]);
        end
    end
end
