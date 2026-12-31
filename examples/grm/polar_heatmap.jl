include("common.jl")

# theta is the angle and r is the radius
function test_r_z()
    cols, rows = 360, 200
    r = [i * 12.0 / (rows - 1) for i in 0:rows-1]
    z = [(i + j) * 1.0 / (cols * rows) for i in 0:cols-1, j in 0:rows-1]

    println("plot a polar_heatmap with r and z")
    grm.plot("r" => r, "z" => vec(z), "kind" => "polar_heatmap")
    wait_for_key()
end

function test_polar_heatmap(kind, theta)
    r = [i * 7.0 / 199 for i in 0:199]
    z = [sin(r * 2.0) * cos(theta) for theta in theta, r in r]

    println("plot a $kind with theta, r and z")
    grm.plot("theta" => theta, "r" => r, "z" => vec(z), "kind" => kind)
    wait_for_key()
end

test_r_z()
test_polar_heatmap("polar_heatmap", [i * π * 2 / 359 for i in 0:359])
test_polar_heatmap("nonuniform_polar_heatmap", [i^2 * π * 2 / 359^2 for i in 0:359])
grm.finalize()
