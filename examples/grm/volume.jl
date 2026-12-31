include("common.jl")

function volume_data(n)
    # The last index is the fastest one in C, but the first one in Julia
    [1.0 - sqrt((i / (n / 2.0) - 1)^2 + (j / (n / 2.0) - 1)^2 + (k / (n / 2.0) - 1)^2)
     for k in 0:n-1, j in 0:n-1, i in 0:n-1]
end

function test_plot()
    println("filling argument container...")
    data = volume_data(50)
    args = grm.args_new("kind" => "volume", "c" => vec(data), "c_dims" => size(data))

    for algorithm in ("emission", "absorption", "maximum")
        args["algorithm"] = algorithm
        println("Plot volume with algorithm \"$algorithm\"...")
        grm.plot(args)
        wait_for_key()
    end
end

test_plot()
grm.finalize()
