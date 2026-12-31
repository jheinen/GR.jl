include("common.jl")

function test_plot()
    println("filling argument container...")
    c_srand(151515)
    x, y, errors = zeros(200), zeros(200), (zeros(200), zeros(200))
    for i in 0:199
        x[i+1] = i / 200.0 * π * 3
        y[i+1] = cos(x[i+1]) + c_rand()
        errors[1][i+1] = c_rand() * (0.5 + cos(i / 200.0 * π)) / 5
        errors[2][i+1] = c_rand() * (0.5 + cos(i / 200.0 * π)) / 5
    end

    error = grm.args_new()
    grm.args_push(error, "absolute", "nDD", length(x), errors...)
    error["upwards_cap_color"] = -1
    error["downwards_cap_color"] = -1
    error["error_bar_color"] = 4

    args = grm.args_new("x" => x, "y" => y, "error" => error, "kind" => "scatter", "size" => (1000.0, 1000.0))

    println("plotting data...")
    grm.plot(args)
    wait_for_key()
end

test_plot()
grm.finalize()
