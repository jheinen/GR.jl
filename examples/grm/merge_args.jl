include("common.jl")

function test_merge()
    plots = [[Float64[i * 3 * 2 + j * 3 + k for k in 0:2] for j in 0:1] for i in 0:3]

    grm.merge(grm.args_new("x" => plots[2][1], "y" => plots[2][2]))
    grm.merge(grm.args_new("x" => plots[1][1], "y" => plots[1][2]))
    grm.merge(grm.args_new("x" => plots[2][1], "y" => plots[2][2], "series_id" => 2))
    grm.merge(grm.args_new("x" => plots[4][1], "y" => plots[4][2], "id" => "2.2"))

    series = grm.args_new("x" => plots[3][1], "y" => plots[3][2])
    grm.merge(grm.args_new("series" => series, "subplot_id" => 2))

    grm.merge(grm.args_new("x" => plots[4][2], "id" => "2.1"))
    grm.merge(grm.args_new("x" => plots[3][1], "y" => plots[3][2], "id" => "2.1"))

    println(grm.dump_json_str())  # not in the C program
end

test_merge()
grm.finalize()
