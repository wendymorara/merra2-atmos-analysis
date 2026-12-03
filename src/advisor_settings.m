function s = advisor_settings()
%ADVISOR_SETTINGS  Limits for the drone go/no-go advisor (single source of truth).
%
%   s = advisor_settings()
%
%   Change limits here only; the advisor, its tests and the figures all read
%   this file. Limits describe a GENERIC SMALL MULTIROTOR DRONE and are
%   illustrative: this is an educational model, not an operational flight tool.
%
%   Decision rule for each factor (x = value):
%       GO       x <  caution
%       CAUTION  caution <= x <= nogo
%       NO-GO    x >  nogo
%   Overall decision = worst of the three factors. Missing/invalid input -> NO-GO.

s.name        = "Generic small multirotor (illustrative limits)";
s.version     = "1.0";

% Flight layer: lowest MERRA-2 model layer, ~65 m above ground
% (inside the typical small-drone ceiling of 120 m / 400 ft)
s.level       = 72;

% Wind speed, m/s
s.wind.caution = 8;
s.wind.nogo    = 12;

% Air temperature, degC (battery and electronics limits)
s.temp.caution = 35;
s.temp.nogo    = 40;

% Density altitude, m (thinner air -> less rotor lift)
s.da.caution   = 2000;
s.da.nogo      = 3000;

s.labels = ["GO", "CAUTION", "NO-GO"];   % decision codes 0, 1, 2
end
