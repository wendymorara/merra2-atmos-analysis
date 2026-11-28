classdef test_import < matlab.unittest.TestCase
    % TEST_IMPORT  Automated tests for load_merra2 and validate_merra2.
    %
    % Each test is tagged with the requirement it verifies:
    %   DR-01  Import MERRA-2 NetCDF files and display their metadata
    %   DR-02  Filter data by time, latitude/longitude and vertical level
    %   DR-03  Detect and handle missing or invalid values
    %   DR-04  Compute descriptive statistics and derived variables
    %
    % Run all tests:  runtests('tests')   or   run_tests.m

    properties
        ds      % dataset loaded once for all tests
    end

    methods (TestClassSetup)
        function loadData(tc)
            root = fileparts(fileparts(mfilename('fullpath')));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, 'src')));
            tc.ds = load_merra2();
        end
    end

    %% DR-01: import and metadata
    methods (Test, TestTags = {'DR-01'})
        function filesAndShape(tc)
            tc.verifyEqual(numel(tc.ds.meta.files), 8, 'Expected 8 daily files.');
            tc.verifySize(tc.ds.T, [17 21 72 56]);
        end

        function allVariablesSameShape(tc)
            for v = ["T","U","V","QV","RH","OMEGA","H","PL","heightAGL"]
                tc.verifySize(tc.ds.(v), [17 21 72 56], "Wrong size for " + v);
            end
            tc.verifySize(tc.ds.PS, [17 21 56]);
            tc.verifySize(tc.ds.PHIS, [17 21]);
        end

        function coordinatesMatchRegion(tc)
            tc.verifyEqual(tc.ds.lon([1 end])', [-115 -105], 'AbsTol', 1e-6);
            tc.verifyEqual(tc.ds.lat([1 end])', [30 40],     'AbsTol', 1e-6);
            tc.verifyEqual(numel(tc.ds.lon), 17);
            tc.verifyEqual(numel(tc.ds.lat), 21);
            tc.verifyEqual(tc.ds.lev(:)', 1:72);
        end

        function unitsAreCorrect(tc)
            tc.verifyEqual(tc.ds.units.T,  "K");
            tc.verifyEqual(tc.ds.units.U,  "m s-1");
            tc.verifyEqual(tc.ds.units.QV, "kg kg-1");
            tc.verifyEqual(tc.ds.units.PL, "Pa");
            tc.verifyEqual(tc.ds.units.PS, "Pa");
            tc.verifyEqual(tc.ds.units.H,  "m");
        end

        function levelOneIsTopOfAtmosphere(tc)
            pTop = mean(tc.ds.PL(:,:,1,:),   'all');
            pBot = mean(tc.ds.PL(:,:,end,:), 'all');
            tc.verifyLessThan(pTop, pBot, 'Level 1 should have the lowest pressure.');
        end
    end

    %% DR-02: time filtering
    methods (Test, TestTags = {'DR-02'})
        function fiftySixTimestamps(tc)
            tc.verifyEqual(numel(tc.ds.timeLocal), 56);
        end

        function completeLocalDays(tc)
            day = dateshift(tc.ds.timeLocal, 'start', 'day');
            [u, ~, j] = unique(day);
            tc.verifyEqual(numel(u), 7, 'Expected 7 local days.');
            tc.verifyEqual(accumarray(j, 1), 8 * ones(7,1), 'Each local day needs 8 timestamps.');
            tc.verifyEqual(string(tc.ds.timeLocal(1),   'yyyy-MM-dd HH:mm'), "2026-07-08 02:00");
            tc.verifyEqual(string(tc.ds.timeLocal(end), 'yyyy-MM-dd HH:mm'), "2026-07-14 23:00");
        end

        function threeHourSpacing(tc)
            tc.verifyTrue(all(diff(tc.ds.timeUTC) == hours(3)));
        end

        function phoenixIsUtcMinusSeven(tc)
            offset = mod(hour(tc.ds.timeUTC) - hour(tc.ds.timeLocal), 24);
            tc.verifyTrue(all(offset == 7), 'Phoenix local time should be UTC-7.');
        end

        function customDateRange(tc)
            d2 = load_merra2('StartLocal', datetime(2026,7,10), 'EndLocal', datetime(2026,7,11));
            tc.verifyEqual(numel(d2.timeLocal), 16);
            tc.verifyEqual(string(d2.timeLocal(1), 'yyyy-MM-dd HH:mm'), "2026-07-10 02:00");
        end

        function errorWhenFileMissing(tc)
            tc.verifyError(@() load_merra2('StartLocal', datetime(2026,7,20), ...
                                           'EndLocal',   datetime(2026,7,20)), ?MException);
        end
    end

    %% DR-03: missing and invalid values
    methods (Test, TestTags = {'DR-03'})
        function realDataHasNoFlags(tc)
            report = validate_merra2(tc.ds);
            tc.verifyEqual(sum(report.NumFlagged), 0, 'Real data should pass validation.');
        end

        function detectsInjectedNaN(tc)
            bad = tc.ds;
            bad.T(1,1,72,1)   = NaN;
            bad.T(5,5,10,10)  = NaN;
            report = validate_merra2(bad);
            tc.verifyEqual(report.NumMissing(report.Variable == "T"), 2);
            tc.verifyEqual(sum(report.NumFlagged), 2, 'Only the injected values should be flagged.');
        end

        function detectsFillValue(tc)
            bad = tc.ds;
            bad.QV(2,2,2,2) = 1e15;
            report = validate_merra2(bad);
            tc.verifyEqual(report.NumMissing(report.Variable == "QV"), 1);
        end

        function detectsOutOfRange(tc)
            bad = tc.ds;
            bad.RH(3,3,3,3) = 1.5;       % above 1.1
            bad.PS(1,1,1)   = 40000;     % below 50000 Pa
            report = validate_merra2(bad);
            tc.verifyEqual(report.NumAbove(report.Variable == "RH"), 1);
            tc.verifyEqual(report.NumBelow(report.Variable == "PS"), 1);
        end

        function boundaryValuesAccepted(tc)
            ok = tc.ds;
            ok.RH(4,4,4,4) = 1.1;        % exactly at the upper limit
            ok.T(4,4,4,4)  = 150;        % exactly at the lower limit
            report = validate_merra2(ok);
            tc.verifyEqual(sum(report.NumFlagged), 0, 'Limits are inclusive.');
        end

        function cleanCopyReplacesFlaggedWithNaN(tc)
            bad = tc.ds;
            bad.RH(3,3,3,3) = 1.5;
            [~, flags, clean] = validate_merra2(bad);
            tc.verifyTrue(flags.RH(3,3,3,3));
            tc.verifyTrue(isnan(clean.RH(3,3,3,3)));
            tc.verifyEqual(nnz(isnan(clean.RH)), 1, 'Only the flagged value should become NaN.');
        end
    end

    %% DR-04: derived variables produced at import
    methods (Test, TestTags = {'DR-04'})
        function lowestLayerHeightAboveGround(tc)
            low = tc.ds.heightAGL(:,:,end,:);
            tc.verifyGreaterThan(min(low, [], 'all'), 40);
            tc.verifyLessThan(max(low, [], 'all'), 100);
        end
    end
end
