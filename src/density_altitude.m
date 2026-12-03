function DA = density_altitude(P, T, QV)
%DENSITY_ALTITUDE  Density altitude in meters (input to the go/no-go advisor).
%
%   DA = density_altitude(P, T)        % dry air
%   DA = density_altitude(P, T, QV)    % include humidity
%
%   P   pressure (Pa)
%   T   air temperature (K)
%   QV  specific humidity (kg/kg), optional; default 0
%
%   Density altitude is the height in the International Standard Atmosphere
%   (ISA) where the air would have the same density. Hot, high or humid air is
%   thinner, so it "feels" higher to an aircraft and rotors produce less lift.
%
%   Method:
%     virtual temperature  Tv  = T * (1 + 0.608 * QV)   (moist air is lighter)
%     air density          rho = P / (Rd * Tv)
%     ISA troposphere:     rho/rho0 = (1 - L*h/T0)^(g/(Rd*L) - 1)  ->  solve for h

arguments
    P  double
    T  double
    QV double = 0
end

Rd = 287.05;          % J/(kg K), dry air
g  = 9.80665;         % m/s^2
T0 = 288.15;          % K, ISA sea-level temperature
P0 = 101325;          % Pa, ISA sea-level pressure
L  = 0.0065;          % K/m, ISA lapse rate
rho0 = P0 / (Rd * T0);                 % ISA sea-level density (consistent with Rd)

Tv  = T .* (1 + 0.608 * QV);
rho = P ./ (Rd * Tv);

n  = g / (Rd * L) - 1;                 % ~4.256
DA = (T0 / L) * (1 - (rho / rho0).^(1 / n));
end
