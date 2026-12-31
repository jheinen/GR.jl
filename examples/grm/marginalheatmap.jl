include("common.jl")

function test_marginalheatmap()
    x = y = [4 * (i / 3) for i in 0:3]
    z = Float64[1, 2, 3, 4, 2, 8, 4, 5, 3, 4, 5, 6, 4, 5, 6, 7]

    println("plot a marginalheatmap with x, y and z")
    grm.plot(grm.args_new("x" => x, "y" => y, "z" => z, "kind" => "marginal_heatmap",
                          "marginal_heatmap_kind" => "all", "algorithm" => "sum"))
    wait_for_key()

    println("plot a special type of marginalheatmap where only one line and column is shown")
    grm.plot(grm.args_new("x" => x, "y" => y, "z" => z, "kind" => "marginal_heatmap",
                          "marginal_heatmap_kind" => "line", "algorithm" => "sum", "x_ind" => 1, "y_ind" => 2))
    wait_for_key()
end

test_marginalheatmap()
grm.finalize()
