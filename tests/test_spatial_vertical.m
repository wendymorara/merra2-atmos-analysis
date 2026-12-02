classdef test_spatial_vertical < matlab.unittest.TestCase
    % TEST_SPATIAL_VERTICAL  Tests for time_mean_map and vertical_profile (DR-05).
    %
    % Known-answer tests use a tiny synthetic dataset (2 x 2 grid, 3 levels,
    % 3 times) whose averages can be checked by hand.

    properties
        ds      % real dataset
        syn     % synthetic dataset
    end

    methods (TestClassSetup)
        function loadData(tc)
            root = fileparts(fileparts(mfilename('fullpath')));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, 'src')));
            tc.ds = add_derived(load_merra2());
            tc.ds.PW = precipitable_water(tc.ds.QV, tc.ds.PL, tc.ds.PS);
            tc.syn = makeSynthetic();
        end
    end

    %% Maps
    methods (Test, TestTags = {'DR-05'})
        function mapAveragesOverTime(tc)
            M = time_mean_map(tc.syn, "T", 'Level', 2);      % values 1, 2, 3 over time
            tc.verifySize(M, [2 2]);
            tc.verifyEqual(M, 2 * ones(2, 2), 'AbsTol', 1e-12);
        end

        function mapRespectsTimeRange(tc)
            d0 = tc.syn.timeLocal(1) - hours(2);
            M = time_mean_map(tc.syn, "T", 'Level', 2, 'TimeRange', [d0 + hours(4), d0 + hours(9)]);
            tc.verifyEqual(M, 2.5 * ones(2, 2), 'AbsTol', 1e-12);   % only times 2 and 3
        end

        function mapOfTimeField(tc)
            M = time_mean_map(tc.syn, "PW");                 % values 10, 20, 30
            tc.verifyEqual(M, 20 * ones(2, 2), 'AbsTol', 1e-12);
        end

        function mapNeedsLevelFor4D(tc)
            tc.verifyError(@() time_mean_map(tc.syn, "T"), ?MException);
        end

        function mapCircularDirection(tc)
            M = time_mean_map(tc.syn, "windDirFrom", 'Level', 1);   % 350, 10, 0 -> 0
            tc.verifyLessThan(max(min(abs(M), abs(360 - M)), [], 'all'), 1e-6);
        end

        function realMapsComplete(tc)
            M = time_mean_map(tc.ds, "PW");
            tc.verifySize(M, [17 21]);
            tc.verifyFalse(any(isnan(M), 'all'));
        end
    end

    %% Profiles
    methods (Test, TestTags = {'DR-05'})
        function profileSortedFromGroundUp(tc)
            P = vertical_profile(tc.syn, 1, 1, "T");
            tc.verifyEqual(P.HeightAGL_m', [100 1000 3000], 'AbsTol', 1e-9);
            tc.verifyEqual(P.Level', [3 2 1]);
            tc.verifyEqual(P.T', [2 2 2], 'AbsTol', 1e-12);
        end

        function profileCircularDirection(tc)
            P = vertical_profile(tc.syn, 1, 1, "windDirFrom");
            tc.verifyLessThan(max(min(abs(P.windDirFrom), abs(360 - P.windDirFrom))), 1e-6);
        end

        function realProfileShape(tc)
            [iLon, iLat] = nearest_point(tc.ds, 33.45, -112.07);
            P = vertical_profile(tc.ds, iLon, iLat, ["QV_gkg", "T_C"]);
            tc.verifyEqual(height(P), 72);
            tc.verifyTrue(all(diff(P.HeightAGL_m) > 0), 'Heights should increase from the ground up.');
            tc.verifyGreaterThan(P.HeightAGL_m(1), 40);
            tc.verifyLessThan(P.HeightAGL_m(1), 100);
        end
    end
end

%% --- helper: tiny synthetic dataset ---
function s = makeSynthetic()
    s.lon = [1; 2];  s.lat = [1; 2];  s.lev = [1; 2; 3];
    d0 = datetime(2026, 7, 8, 'TimeZone', 'America/Phoenix');
    s.timeLocal = d0 + hours([2; 5; 8]);

    T = zeros(2, 2, 3, 3);
    for t = 1:3, T(:, :, :, t) = t; end
    s.T = T;

    h = zeros(2, 2, 3, 3);
    h(:, :, 1, :) = 3000;  h(:, :, 2, :) = 1000;  h(:, :, 3, :) = 100;   % level 1 = top
    s.heightAGL = h;

    s.PW = cat(3, 10 * ones(2, 2), 20 * ones(2, 2), 30 * ones(2, 2));

    wd = zeros(2, 2, 3, 3);
    wd(:, :, :, 1) = 350;  wd(:, :, :, 2) = 10;  wd(:, :, :, 3) = 0;
    s.windDirFrom = wd;
end
