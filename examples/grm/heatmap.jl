include("common.jl")

function test_heatmap()
    x = [-2.0 + 4.0 * (i / 39) for i in 0:39]
    y = [π * (i / 19) for i in 0:19]
    z = vec([sin(x) + cos(y) for x in x, y in reverse(y)])
    dims = (length(x), length(y))

    println("plot a heatmap with x, y and z")
    grm.plot("x" => x, "y" => y, "z" => z, "kind" => "heatmap")
    wait_for_key()

    println("plot a heatmap with y and z")
    grm.plot("y" => y, "z" => z, "kind" => "heatmap")
    wait_for_key()

    println("plot a heatmap with z only")
    grm.plot("z" => z, "z_dims" => dims, "kind" => "heatmap")
    wait_for_key()

    println("plot a heatmap with z only (but with limits)")
    grm.plot("z" => z, "z_dims" => dims, "kind" => "heatmap", "x_range" => (-2.0, 2.0), "y_range" => (0.0, π))
    wait_for_key()

    println("plot a heatmap with x, y, z and with (larger) limits")
    grm.plot("x" => x, "y" => y, "z" => z, "z_dims" => dims, "kind" => "heatmap",
             "x_range" => (-3.0, 3.0), "y_range" => (-1.0, π + 1.0))
    wait_for_key()

    println("plot two heatmaps")
    series = [grm.args_new("z" => z, "z_dims" => dims, "x_range" => x_range, "y_range" => (0.0, π))
              for x_range in ((-4.25, -0.25), (0.25, 4.25))]
    grm.plot("kind" => "heatmap", "series" => series)
    wait_for_key()

    # GKS_K_DOWNSAMPLE_HORIZONTAL_NEAREST | GKS_K_DOWNSAMPLE_VERTICAL_LINEAR |
    #     GKS_K_UPSAMPLE_HORIZONTAL_LANCZOS | GKS_K_UPSAMPLE_VERTICAL_NEAREST
    custom = 0x01000000 | 0x00020000 | 0x00000300 | 0x00000001
    for (name, method) in (("nearest", "nearest"), ("linear", "linear"), ("lanczos", "lanczos"), ("custom", custom))
        println("plot a heatmap with x, y z and resample method ($name)")
        grm.plot("x" => x, "y" => y, "z" => z, "kind" => "heatmap", "resample_method" => method)
        wait_for_key()
    end

    println("plot two non-uniform heatmaps")
    x = [-3.25, -1.25, -0.25, 0.25, 1.25, 3.25]
    y = [0.0, 2.0, 3.0]
    series = [grm.args_new("x" => x, "y" => y, "z" => z[1:9], "z_dims" => (3, 3)) for x in (x[1:3], x[4:6])]
    grm.plot("kind" => "heatmap", "series" => series)
    wait_for_key()
end

test_heatmap()
grm.finalize()
