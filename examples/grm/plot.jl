include("common.jl")

function test_consecutive_plots()
    println("filling argument container...")
    x = circle(1000)
    plots = [(x, 2 .* sin.(x)), (x, sin.(x))]

    args = grm.args_new()
    for (x, y) in plots
        args["x"] = x
        args["y"] = y
        grm.plot(args)
        wait_for_key()
    end
end

function test_line()
    println("filling argument container...")
    x = circle(1000)
    series = [grm.args_new("x" => x, "y" => f.(x)) for f in (sin, cos)]
    args = grm.args_new("series" => series, "labels" => ["sin", "cos"], "kind" => "line")

    println("plotting data...")
    grm.plot(args)
    wait_for_key()
end

function test_line3d()
    println("filling argument container...")
    x = [i * 30.0 / 1000 for i in 0:999]
    args = grm.args_new("kind" => "line3", "x" => x, "y" => cos.(x) .* x, "z" => sin.(x) .* x)

    println("plotting data...")
    grm.plot(args)
    wait_for_key()
end

function test_contourf()
    c_srand(1)  # the state at the start of a C program
    x, y = zeros(100), zeros(100)
    for i in 1:100
        x[i] = c_rand() * 8.0 - 4.0
        y[i] = c_rand() * 8.0 - 4.0
    end

    println("filling argument container...")
    series = grm.args_new("x" => x, "y" => y, "z" => sin.(x) .+ cos.(y))
    subplot = grm.args_new()
    grm.args_push(subplot, "series", "A(1)", [series])
    subplot["kind"] = "contourf"
    args = grm.args_new()
    grm.args_push(args, "subplots", "A(1)", [subplot])

    println("plotting data...")
    grm.plot(args)
    wait_for_key()
end

test_line()
test_line3d()
test_consecutive_plots()
test_contourf()
grm.finalize()
