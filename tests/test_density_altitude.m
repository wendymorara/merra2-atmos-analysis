classdef test_density_altitude < matlab.unittest.TestCase
    % TEST_DENSITY_ALTITUDE  Tests for density_altitude and advisor_settings.
    %
    %   DR-10  Produce a go/caution/no-go decision from wind, temperature and
    %          density altitude (these tests verify the inputs and limits).
    %
    % Known answers come from the International Standard Atmosphere (ISA):
    % in ISA conditions, density altitude must equal the true altitude.

    methods (TestClassSetup)
        function addSrc(tc)
            root = fileparts(fileparts(mfilename('fullpath')));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, 'src')));
        end
    end

    methods (Test, TestTags = {'DR-10'})
        function isaSeaLevelIsZero(tc)
            tc.verifyEqual(density_altitude(101325, 288.15), 0, 'AbsTol', 1e-6);
        end

        function isaAltitudesRecovered(tc)
            % Build ISA pressure and temperature at 1000 m and 3000 m; DA must equal them.
            h  = [1000 3000];
            T  = 288.15 - 0.0065 * h;
            P  = 101325 * (1 - 0.0065 * h / 288.15) .^ (9.80665 / (287.05 * 0.0065));
            tc.verifyEqual(density_altitude(P, T), h, 'AbsTol', 0.01);
        end

        function hotterAirIsHigher(tc)
            da = density_altitude(97000 * [1 1 1], 273.15 + [25 35 45]);
            tc.verifyTrue(all(diff(da) > 0), 'Density altitude should rise with temperature.');
        end

        function humidAirIsHigher(tc)
            dry   = density_altitude(97000, 273.15 + 40, 0);
            humid = density_altitude(97000, 273.15 + 40, 0.015);
            tc.verifyGreaterThan(humid, dry, 'Moist air is less dense, so density altitude is higher.');
        end

        function hotPhoenixDayPlausible(tc)
            % ~340 m elevation (P ~ 970 hPa), 43 C, dry: expect roughly 1.3-1.5 km
            da = density_altitude(97000, 273.15 + 43);
            tc.verifyGreaterThan(da, 1300);
            tc.verifyLessThan(da, 1500);
        end

        function worksOnArrays(tc)
            P = 97000 * ones(2, 3, 4);  T = 310 * ones(2, 3, 4);  q = 0.01 * ones(2, 3, 4);
            tc.verifySize(density_altitude(P, T, q), [2 3 4]);
        end

        function settingsLimitsOrdered(tc)
            s = advisor_settings();
            tc.verifyLessThan(s.wind.caution, s.wind.nogo);
            tc.verifyLessThan(s.temp.caution, s.temp.nogo);
            tc.verifyLessThan(s.da.caution,   s.da.nogo);
            tc.verifyEqual(s.labels, ["GO", "CAUTION", "NO-GO"]);
        end

        function settingsMatchSpecification(tc)
            % Values agreed in the project specification
            s = advisor_settings();
            tc.verifyEqual([s.wind.caution s.wind.nogo], [8 12]);
            tc.verifyEqual([s.temp.caution s.temp.nogo], [35 40]);
            tc.verifyEqual([s.da.caution   s.da.nogo],   [2000 3000]);
            tc.verifyEqual(s.level, 72);
        end
    end
end
