"""
    meshgrid(vx, vy[, vz])

Return arrays with the coordinates of the points in the grid defined by the
given vectors.
"""
meshgrid(vx, vy) = [x for x in vx, y in vy], [y for x in vx, y in vy]
meshgrid(vx, vy, vz) = [x for x in vx, y in vy, z in vz], [y for x in vx, y in vy, z in vz], [z for x in vx, y in vy, z in vz]

"""
    peaks([n=49])

Return a matrix of `n` x `n` values of a function with several peaks, which can be
used as example data.
"""
function peaks(n=49)
    x = LinRange(-3, 3, n)
    y = LinRange(-3, 3, n)'
    3 * (1 .- x).^2 .* exp.(-(x.^2) .- (y.+1).^2) .- 10*(x/5 .- x.^3 .- y.^5) .* exp.(-x.^2 .- y.^2) .- 1/3 * exp.(-(x.+1).^2 .- y.^2)
end

"""
    cart2sph(x, y, z)

Convert Cartesian coordinates to spherical ones (azimuth, elevation and radius).
"""
function cart2sph(x, y, z)
    azimuth = atan.(y, x)
    elevation = atan.(z, sqrt.(x.^2 + y.^2))
    r = sqrt.(x.^2 + y.^2 + z.^2)
    azimuth, elevation, r
end

"""
    sph2cart(azimuth, elevation, r)

Convert spherical coordinates to Cartesian ones.
"""
function sph2cart(azimuth, elevation, r)
    x = r .* cos.(elevation) .* cos.(azimuth)
    y = r .* cos.(elevation) .* sin.(azimuth)
    z = r .* sin.(elevation)
    x, y, z
end

linspace(start, stop, length) = range(start, stop=stop, length=length)
