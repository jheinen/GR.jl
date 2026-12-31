include("common.jl")

function test_subplots()
    println("filling argument container...")
    n = 1000
    x = circle(n)
    plots = [(x, [f((j * i * 2) * π / n) for j in 0:n-1]) for f in (sin, cos) for i in 1:2]

    subplots = map(enumerate(plots)) do (i, (x, y))
        row, col = divrem(i - 1, 2)
        grm.args_new("x" => x, "y" => y, "subplot" => (0.5 * col, 0.5 * (col + 1), 0.5 * row, 0.5 * (row + 1)))
    end
    args = grm.args_new("subplots" => subplots)

    println("plotting data...")
    grm.plot(args)
    wait_for_key()

    grm.plot(args)
    wait_for_key()
end

test_subplots()
grm.finalize()
