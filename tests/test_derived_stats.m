classdef test_derived_stats < matlab.unittest.TestCase
    % TEST_DERIVED_STATS  Tests for add_derived, describe_stats and subset_merra2.
    %
    %   DR-02  Filter data by time, latitude/longitude and vertical level
    %   DR-04  Compute descriptive statistics and derived variables
    %
    % Known-answer tests use small synthetic inputs with hand-checkable results.

    properties
        ds      % real dataset with derived variables, loaded once
    end

    methods (TestClassSetup)
        function loadData(tc)
            root = fileparts(fileparts(mfilename('fullpath')));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, 'src')));
            tc.ds = add_derived(load_merra2());
        end
    end

    %% DR-04: derived variables
    methods (Test, TestTags = {'DR-04'})
        function windSpeedKnownValues(tc)
            s = windCase([0 -1 0 1 3], [-1 0 1 0 4]);
            tc.verifyEqual(s.windSpeed(:)', [1 1 1 1 5], 'AbsTol', 1e-12);   % includes a 3-4-5 case
        end

        function windDirectionConvention(tc)
            % from N, from E, from S, from W, from SW (blowing toward NE)
            s = windCase([0 -1 0 1 3], [-1 0 1 0 4]);
            tc.verifyEqual(s.windDirFrom(:)', [0 90 180 270 216.8699], 'AbsTol', 1e-3);
        end

        function calmWindHasNoDirection(tc)
            s = windCase(0, 0);
            tc.verifyTrue(isnan(s.windDirFrom));
        end

        function unitConversions(tc)
            s = windCase(0, -1);     % T=273.15 K, QV=0.01, RH=0.5, PL=PS=100000 Pa
            tc.verifyEqual(s.T_C,    0,    'AbsTol', 1e-9);
            tc.verifyEqual(s.QV_gkg, 10,   'AbsTol', 1e-9);
            tc.verifyEqual(s.RH_pct, 50,   'AbsTol', 1e-9);
            tc.verifyEqual(s.PL_hPa, 1000, 'AbsTol', 1e-9);
            tc.verifyEqual(s.PS_hPa, 1000, 'AbsTol', 1e-9);
        end

        function derivedRealDataInRange(tc)
            tc.verifySize(tc.ds.windSpeed, size(tc.ds.U));
            tc.verifyGreaterThanOrEqual(min(tc.ds.windSpeed, [], 'all'), 0);
            d = tc.ds.windDirFrom(~isnan(tc.ds.windDirFrom));
            tc.verifyGreaterThanOrEqual(min(d), 0);
            tc.verifyLessThan(max(d), 360);
        end
    end

    %% DR-04: descriptive statistics
    methods (Test, TestTags = {'DR-04'})
        function statsKnownValues(tc)
            S = describe_stats(gridCase(1:10), "T");
            tc.verifyEqual(S.N, 10);
            tc.verifyEqual(S.Mean,   5.5, 'AbsTol', 1e-12);
            tc.verifyEqual(S.Median, 5.5, 'AbsTol', 1e-12);
            tc.verifyEqual(S.Min, 1);
            tc.verifyEqual(S.Max, 10);
            tc.verifyEqual(S.Std, std(1:10), 'AbsTol', 1e-12);
        end

        function statsIgnoreNaN(tc)
            v = 1:10; v(3) = NaN;
            S = describe_stats(gridCase(v), "T");
            tc.verifyEqual(S.N, 9);
            tc.verifyEqual(S.NumNaN, 1);
            tc.verifyEqual(S.PctMissing, 10, 'AbsTol', 1e-12);
            tc.verifyEqual(S.Mean, 52/9, 'AbsTol', 1e-12);
        end

        function circularMeanForDirection(tc)
            S = describe_stats(gridCase([350 10], "windDirFrom"), "windDirFrom");
            m = S.Mean;
            tc.verifyLessThan(min(abs(m), abs(360 - m)), 1e-6, ...
                'Mean of 350 and 10 degrees should be 0 degrees, not 180.');
        end

        function statsMatchManualOnRealData(tc)
            S = describe_stats(tc.ds, "T_C", 'Levels', 72);
            x = double(tc.ds.T_C(:, :, 72, :));
            tc.verifyEqual(S.N, numel(x));
            tc.verifyEqual(S.Mean, mean(x(:)), 'RelTol', 1e-9);
            tc.verifyEqual(S.Max,  max(x(:)),  'RelTol', 1e-9);
        end
    end

    %% DR-02: spatial, level and time subsetting
    methods (Test, TestTags = {'DR-02'})
        function latRangeSubset(tc)
            s = subset_merra2(tc.ds, 'LatRange', [33 34]);
            tc.verifyEqual(s.lat(:)', [33 33.5 34], 'AbsTol', 1e-6);
            tc.verifySize(s.T, [17 3 72 56]);
        end

        function lonRangeSubset(tc)
            s = subset_merra2(tc.ds, 'LonRange', [-112.5 -111.25]);
            tc.verifyEqual(s.lon(:)', [-112.5 -111.875 -111.25], 'AbsTol', 1e-6);
        end

        function levelSubset(tc)
            s = subset_merra2(tc.ds, 'Levels', 70:72);
            tc.verifyEqual(s.lev(:)', 70:72);
            tc.verifySize(s.T, [17 21 3 56]);
            tc.verifyEqual(s.T, tc.ds.T(:, :, 70:72, :));
        end

        function timeSubset(tc)
            d = datetime(2026, 7, 13, 'TimeZone', 'America/Phoenix');
            s = subset_merra2(tc.ds, 'TimeRange', [d, d + days(1) - seconds(1)]);
            tc.verifyEqual(numel(s.timeLocal), 8);
            tc.verifySize(s.PS, [17 21 8]);
        end

        function allFieldsSubsetConsistently(tc)
            s = subset_merra2(tc.ds, 'LatRange', [33 34], 'LonRange', [-112.5 -111.25], 'Levels', 72);
            tc.verifySize(s.heightAGL, [3 3 1 56]);
            tc.verifySize(s.windSpeed, [3 3 1 56]);
            tc.verifySize(s.elevation, [3 3]);
            tc.verifySize(s.PS_hPa,    [3 3 56]);
        end

        function emptySelectionErrors(tc)
            tc.verifyError(@() subset_merra2(tc.ds, 'LatRange', [50 60]), ?MException);
        end
    end
end

%% --- helpers: small synthetic datasets ---
function s = windCase(u, v)
    s.U  = u;  s.V = v;
    s.T  = 273.15 + 0*u;  s.QV = 0.01 + 0*u;  s.RH = 0.5 + 0*u;
    s.PL = 1e5 + 0*u;     s.PS = 1e5 + 0*u;
    s = add_derived(s);
end

function s = gridCase(values, name)
    if nargin < 2, name = "T"; end
    n = numel(values);
    s.lon = (1:n)';  s.lat = 1;  s.lev = 1;
    s.timeLocal = datetime(2026, 7, 8, 'TimeZone', 'America/Phoenix');
    s.(name) = reshape(values, n, 1, 1, 1);
end
