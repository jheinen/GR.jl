include("common.jl")

const theta = [0.1, 1.1, 5.4, 3.4, 2.3, 4.5, 3.2, 3.4, 5.6, 2.3, 2.1, 3.5, 0.6, 6.1]

function polar_histogram(description, options::Pair...; theta=theta)
    println("Polar histogram with ", description, "...")
    grm.plot("kind" => "polar_histogram", "theta" => theta, options...)
    wait_for_key()
end

polar_histogram("minimal input")
polar_histogram("theta_flip", "theta_flip" => 1)
polar_histogram("num_bins = 3", "num_bins" => 3)
polar_histogram("bin_counts instead of theta values", "bin_counts" => 1; theta=[4, 2, 5, 1])
polar_histogram("a colormap", "colormap" => 44, "draw_edges" => 1)  # VIRIDIS
polar_histogram("bin_edges", "bin_edges" => [0.0, π / 2, π * 1.0, π * 1.33, 2 * π])
polar_histogram("stairs", "stairs" => 1)
polar_histogram("r_lim", "r_lim" => (0.25, 0.5))
polar_histogram("theta_lim", "theta_lim" => (π / 4.0, 1.5 * π))
for norm in ("count", "probability", "countdensity", "pdf", "cumcount", "cdf")
    polar_histogram("normalization \"$norm\"", "normalization" => norm)
end
polar_histogram("bin_width", "bin_width" => π / 2.0)
polar_histogram("a title", "title" => "testing the polar histogram")
grm.finalize()
