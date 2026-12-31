include("common.jl")

function test_surface()
    x = [-2.0 + 4.0 * (i / 39) for i in 0:39]
    y = [π * (i / 19) for i in 0:19]
    z = vec([sin(x) + cos(y) for x in x, y in reverse(y)])
    dims = (length(x), length(y))

    println("plot a surface with x, y and z")
    grm.plot("x" => x, "y" => y, "z" => z, "kind" => "surface")
    wait_for_key()

    println("plot a surface with y and z")
    grm.plot("y" => y, "z" => z, "kind" => "surface")
    wait_for_key()

    println("plot a surface with z only")
    grm.plot("z" => z, "z_dims" => dims, "kind" => "surface")
    wait_for_key()

    println("plot a surface with z only (but with limits)")
    grm.plot("z" => z, "z_dims" => dims, "kind" => "surface", "x_range" => (-2.0, 2.0), "y_range" => (0.0, π))
    wait_for_key()

    println("plot a surface with x, y, z and with (larger) limits")
    grm.plot("x" => x, "y" => y, "z" => z, "z_dims" => dims, "kind" => "surface",
             "x_range" => (-3.0, 3.0), "y_range" => (-1.0, π + 1.0))
    wait_for_key()

    println("plot two surfaces")
    series = [grm.args_new("z" => z, "z_dims" => dims, "x_range" => x_range, "y_range" => (0.0, π))
              for x_range in ((-4.25, -0.25), (0.25, 4.25))]
    grm.plot("kind" => "surface", "series" => series)
    wait_for_key()
end

test_surface()
grm.finalize()
