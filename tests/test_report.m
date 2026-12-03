classdef test_report < matlab.unittest.TestCase
    % TEST_REPORT  Tests for export_report (DR-08: export results to Excel and CSV).
    %
    % The report is written to a temporary folder and read back, so the tests
    % check what is actually in the workbook, not just that a file exists.

    properties
        ds
        report
        outDir
        xlsx
    end

    methods (TestClassSetup)
        function buildReport(tc)
            root = fileparts(fileparts(mfilename('fullpath')));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, 'src')));
            tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            tc.outDir = string(tmp.Folder);
            tc.ds = load_merra2();
            tc.report = export_report('ds', tc.ds, 'OutDir', tc.outDir);
            tc.xlsx = fullfile(tc.outDir, "NASA_MERRA2_Analysis_Report.xlsx");
        end
    end

    methods (Test, TestTags = {'DR-08'})
        function workbookHasAllSheets(tc)
            tc.verifyTrue(isfile(tc.xlsx));
            expected = ["Dataset_Info", "Data_Quality", "Descriptive_Stats", "Phoenix_Timeseries", ...
                        "Phoenix_Daily", "Vertical_Profiles", "PW_Maps", "Anomaly_Summary", ...
                        "Advisor_By_Day", "Advisor_Limiting", "SIL_Scenarios", "Validation", ...
                        "Requirements", "Key_Findings"];
            tc.verifyTrue(all(ismember(expected, sheetnames(tc.xlsx))), 'A sheet is missing.');
        end

        function phoenixTimeseriesMatchesData(tc)
            T = readtable(tc.xlsx, 'Sheet', 'Phoenix_Timeseries', 'TextType', 'string');
            tc.verifyEqual(height(T), 56);
            [iLon, iLat] = nearest_point(tc.ds, 33.45, -112.07);
            expected = double(squeeze(tc.ds.T(iLon, iLat, 72, :))) - 273.15;
            tc.verifyEqual(T.T_C, expected, 'AbsTol', 1e-3, ...   % data are single precision
                'Temperatures in the workbook must match the data.');
            tc.verifyTrue(all(ismember(T.Decision, ["GO", "CAUTION", "NO-GO"])));
        end

        function dataQualityShowsNoFlags(tc)
            T = readtable(tc.xlsx, 'Sheet', 'Data_Quality');
            tc.verifyEqual(sum(T.NumFlagged), 0);
        end

        function silScenariosAllPass(tc)
            T = readtable(tc.xlsx, 'Sheet', 'SIL_Scenarios', 'TextType', 'string');
            tc.verifyEqual(height(T), 16);
            tc.verifyTrue(all(toLogical(T.Pass)), 'Every scenario should be recorded as passing.');
        end

        function mapSheetCoversGrid(tc)
            T = readtable(tc.xlsx, 'Sheet', 'PW_Maps');
            tc.verifyEqual(height(T), 17 * 21);
            tc.verifyEqual(T.PW_change_mm, T.PW_after_mm - T.PW_before_mm, 'AbsTol', 1e-9);
        end

        function validationRecordsFail(tc)
            T = readtable(tc.xlsx, 'Sheet', 'Validation', 'TextType', 'string');
            tc.verifyEqual(T.Result, "FAIL", 'T-11 result must be reported as it is (see AR-01).');
            tc.verifyEqual(T.AnomalyReport, "AR-01");
        end

        function keyFindingsFilledIn(tc)
            T = readtable(tc.xlsx, 'Sheet', 'Key_Findings', 'TextType', 'string');
            tc.verifyEqual(height(T), 8);
            tc.verifyFalse(any(contains(T.Finding, "NaN")), 'A finding contains a missing number.');
        end

        function csvWrittenForEverySheet(tc)
            tc.verifyEqual(numel(dir(fullfile(tc.outDir, 'report', '*.csv'))), height(tc.report));
            T = readtable(fullfile(tc.outDir, 'report', 'Phoenix_Timeseries.csv'), 'TextType', 'string');
            tc.verifyEqual(height(T), 56);
        end

        function rerunReplacesWorkbook(tc)
            export_report('ds', tc.ds, 'OutDir', tc.outDir);
            T = readtable(tc.xlsx, 'Sheet', 'Phoenix_Timeseries');
            tc.verifyEqual(height(T), 56, 'A second run must not append duplicate rows.');
        end
    end
end

%% --- helper ---
function b = toLogical(x)
    % Spreadsheets may store logicals as TRUE/FALSE text or 1/0 numbers.
    if islogical(x), b = x;
    elseif isnumeric(x), b = x == 1;
    else, b = upper(string(x)) == "TRUE" | string(x) == "1";
    end
end
