include("common.jl")

function test_pie()
    x = [188.6, 107.8, 100.3, 99.0]
    c = [93, 57, 101, 175, 130, 185, 207, 180, 213, 223, 205, 227] ./ 255.0
    labels = ["Czech Republic", "Austria", "Romania", "Germany"]

    println("plot a pie chart with x")
    args = grm.args_new("x" => x, "kind" => "pie", "labels" => labels,
                        "title" => "Beer consumption per capita in 2018 (litres per year)")
    grm.plot(args)
    wait_for_key()

    println("plot a pie chart with x and custom colors")
    args["c"] = c
    grm.plot(args)
    wait_for_key()
end

test_pie()
grm.finalize()
