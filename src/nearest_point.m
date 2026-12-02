function [iLon, iLat, lonPt, latPt] = nearest_point(ds, lat, lon)
%NEAREST_POINT  Index of the grid point nearest to a location.
%
%   [iLon, iLat, lonPt, latPt] = nearest_point(ds, 33.45, -112.07)   % Phoenix
%
%   Returns the indices into ds.lon / ds.lat and the grid point's coordinates.

[~, iLat] = min(abs(ds.lat - lat));
[~, iLon] = min(abs(ds.lon - lon));
latPt = ds.lat(iLat);
lonPt = ds.lon(iLon);
end
