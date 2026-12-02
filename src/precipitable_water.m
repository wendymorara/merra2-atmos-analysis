function PW = precipitable_water(QV, PL, PS)
%PRECIPITABLE_WATER  Column-integrated water vapor in mm (DR-05).
%
%   PW = precipitable_water(QV, PL, PS)
%
%   QV  specific humidity (kg/kg), lon x lat x lev x time, level 1 = top
%   PL  mid-level pressure (Pa), same size as QV
%   PS  surface pressure (Pa), lon x lat x time
%
%   PW = (1/g) * integral of q dp from the model top to the surface:
%   trapezoid rule between mid-levels, plus the layer from the lowest
%   mid-level down to the surface (using the lowest-level humidity).
%   Result is kg/m^2, numerically equal to mm of liquid water, size lon x lat x time.
%
%   Precipitable water is the standard monsoon moisture measure: roughly,
%   above ~25 mm (1 inch) is monsoon-moist for Phoenix.

g = 9.80665;
QV = double(QV); PL = double(PL); PS = double(PS);

sz = size(QV); sz(end+1:4) = 1;
assert(isequal(size(PL, 1:4), sz(1:4)), 'precipitable_water: QV and PL must be the same size.');
assert(numel(PS) == sz(1)*sz(2)*sz(4), 'precipitable_water: PS must be lon x lat x time.');

dp = diff(PL, 1, 3);                                       % Pa, positive downward
assert(all(dp > 0, 'all'), 'precipitable_water: PL must increase from level 1 (top) downward.');

qmid   = (QV(:,:,1:end-1,:) + QV(:,:,2:end,:)) / 2;
column = sum(qmid .* dp, 3);                               % top mid-level to lowest mid-level

PSr    = reshape(PS, sz(1), sz(2), 1, sz(4));
bottom = QV(:,:,end,:) .* max(PSr - PL(:,:,end,:), 0);     % lowest mid-level to surface

PW = reshape((column + bottom) / g, sz(1), sz(2), sz(4));
end
