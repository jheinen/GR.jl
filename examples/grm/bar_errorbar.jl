include("common.jl")

function test_plot()
    println("filling argument container...")
    x = [i / 49.0 for i in 0:49]
    y = sin.(x)
    errors = (x .* y ./ 5, x .* y ./ 5)

    error = grm.args_new()
    grm.args_push(error, "absolute", "nDD", length(x), errors...)
    error["upwards_cap_color"] = 2
    error["downwards_cap_color"] = 3
    error["error_bar_color"] = 4

    args = grm.args_new("x" => x, "y" => y, "error" => error, "kind" => "barplot")

    println("plotting data...")
    grm.plot(args)
    wait_for_key()
end

test_plot()
grm.finalize()
