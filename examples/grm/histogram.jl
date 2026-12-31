include("common.jl")

function test_plot()
    println("filling argument container...")
    n, num_bins = 2000, 20
    x = [sin(2 * π * i / n) for i in 0:n-1]
    errors = [abs(sin(π * i / (num_bins - 1))) for i in 0:num_bins-1]

    error = grm.args_new()
    grm.args_push(error, "relative", "nDD", num_bins, errors, errors)
    error["upwards_cap_color"] = 2
    error["downwards_cap_color"] = 3
    error["error_bar_color"] = 4

    args = grm.args_new("x" => x, "weights" => fill(-1.0, n), "error" => error, "kind" => "histogram",
                        "num_bins" => num_bins)
    # Color as a RGB-list
    args["bar_color"] = (0.0, 0.0, 1.0)
    args["edge_color"] = (1.0, 0.0, 0.0)
    # Color as an index
    # args["bar_color"] = 989
    # args["edge_color"] = 1
    args["title"] = "Histogram of a sine wave [0; 2pi] with 20 bins and negative weights"

    println("plotting data...")
    grm.plot(args)
    wait_for_key()
end

test_plot()
grm.finalize()
