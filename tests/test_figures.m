classdef test_figures < matlab.unittest.TestCase
    % TEST_FIGURES  Tests for make_figures (DR-07: generate figures automatically).
    %
    % Figures are drawn invisibly into a temporary folder at low resolution,
    % so the tests never touch outputs/figures.

    properties
        ds
        files       % result of drawing every figure once
        outDir
    end

    methods (TestClassSetup)
        function drawAll(tc)
            root = fileparts(fileparts(mfilename('fullpath')));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, 'src')));
            tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            tc.outDir = string(tmp.Folder);
            tc.ds = load_merra2();
            tc.files = make_figures('ds', tc.ds, 'OutDir', tc.outDir, 'Resolution', 60, 'Visible', false);
        end
    end

    methods (Test, TestTags = {'DR-07'})
        function allEightFiguresCreated(tc)
            tc.verifyEqual(height(tc.files), 8);
            for i = 1:height(tc.files)
                tc.verifyTrue(tc.files.Created(i), ...
                    sprintf('%s failed: %s', tc.files.Name(i), tc.files.Message(i)));
            end
        end

        function filesExistAndAreNotEmpty(tc)
            for i = 1:height(tc.files)
                tc.verifyTrue(isfile(tc.files.File(i)), tc.files.Name(i) + " file missing");
                tc.verifyGreaterThan(tc.files.SizeKB(i), 5, tc.files.Name(i) + " file suspiciously small");
            end
        end

        function expectedFileNames(tc)
            [~, nm, ext] = fileparts(tc.files.File);
            tc.verifyEqual(sort(nm + ext), sort(["phx_timeseries.png"; "phx_diurnal_T.png"; ...
                "pw_maps_early_late.png"; "phx_profiles_early_late.png"; "anomalies_per_day.png"; ...
                "density_altitude.png"; "advisor_decision_map.png"; "advisor_phoenix_timeline.png"]));
        end

        function selectSubsetOfFigures(tc)
            out = fullfile(tc.outDir, "subset");
            f = make_figures('ds', tc.ds, 'OutDir', out, 'Figures', "phx_diurnal_T", 'Resolution', 60);
            tc.verifyEqual(height(f), 1);
            tc.verifyTrue(f.Created);
            tc.verifyEqual(numel(dir(fullfile(out, '*.png'))), 1, 'Only the requested figure should be written.');
        end

        function unknownFigureNameErrors(tc)
            tc.verifyError(@() make_figures('ds', tc.ds, 'OutDir', tc.outDir, 'Figures', "not_a_figure"), ...
                           ?MException);
        end

        function noFigureWindowsLeftOpen(tc)
            before = numel(findall(groot, 'Type', 'figure'));
            make_figures('ds', tc.ds, 'OutDir', fullfile(tc.outDir, "leak"), 'Figures', "decision_map", 'Resolution', 60);
            tc.verifyEqual(numel(findall(groot, 'Type', 'figure')), before, 'make_figures must close its figures.');
        end
    end
end
