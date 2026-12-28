using Pkg
VERSION > v"1.10" && Pkg.status(; outdated = true, mode = Pkg.PKGMODE_MANIFEST)

ENV["JULIA_DEBUG"] = "GR"

using Libdl
using Random
using Test
using GR

rng = MersenneTwister(1234)

mutable struct Example
    title::AbstractString
    code::Expr
end

const _examples = Example[

Example("Simple line plot", quote
    x = 0:π/100:2π
    y = sin.(x)
    plot(x, y)
end),
Example("Scatter plot", quote
    x = LinRange(0, 1, 51)
    y = x .- x.^2
    scatter(x, y)
end),

Example("Colored scatter plot", quote
    sz = LinRange(0.5, 3, length(x))
    c = LinRange(0, 255, length(x))
    scatter(x, y, sz, c)
end),

Example("Stem plot", quote
    stem(x, y)
end),

Example("Histogram plot", quote
    histogram(randn(rng, 10000))
end),

Example("Multi-line plot", quote
    plot(randn(rng, 50))
end),

Example("Overlay plot", quote
    oplot(randn(rng, 50, 3))
end),

Example("3-d line plot", quote
    x = LinRange(0, 30, 1000)
    y = cos.(x) .* x
    z = sin.(x) .* x
    plot3(x, y, z)
end),

Example("Polar plot", quote
    angles = LinRange(0, 2pi, 40)
    radii = LinRange(0, 2, 40)
    polar(angles, radii)
end),

Example("3-d point plot", quote
    x = 2 .* rand(rng, 100) .- 1
    y = 2 .* rand(rng, 100) .- 1
    z = 2 .* rand(rng, 100) .- 1
    scatter3(x, y, z)
end),

Example("Colored 3-d point plot", quote
    c = 999 .* rand(rng, 100) .+ 1
    scatter3(x, y, z, c)
end),

Example("Hexbin plot", quote
    x = randn(rng, 100000)
    y = randn(rng, 100000)
    hexbin(x, y)
end),

Example("Contour plot", quote
    x = 8 .* rand(rng, 100) .- 4
    y = 8 .* rand(rng, 100) .- 4
    z = sin.(x) .+ cos.(y)
    contour(x, y, z)
end),

Example("Contour plot of matrix", quote
    x = LinRange(-2, 2, 40)
    y = LinRange(0, pi, 20)
    z = sin.(x') .+ cos.(y)
    contour(x, y, z)
end),

Example("Filled contour plot", quote
    x = 8 .* rand(rng, 100) .- 4
    y = 8 .* rand(rng, 100) .- 4
    z = sin.(x) .+ cos.(y)
    contourf(x, y, z)
end),

Example("Filled contour plot of matrix", quote
    x = LinRange(-2, 2, 40)
    y = LinRange(0, pi, 20)
    z = sin.(x') .+ cos.(y)
    contourf(x, y, z)
end),

Example("Filled contour plot on a triangular mesh", quote
    x = 8 .* rand(rng, 100) .- 4
    y = 8 .* rand(rng, 100) .- 4
    z = sin.(x) + cos.(y)
    tricont(x, y, z)
end),

Example("Surface plot", quote
    x = 8 .* rand(rng, 100) .- 4
    y = 8 .* rand(rng, 100) .- 4
    z = sin.(x) .+ cos.(y)
    surface(x, y, z)
end),

Example("Surface plot of matrix", quote
    x = LinRange(-2, 2, 40)
    y = LinRange(0, pi, 20)
    z = sin.(x') .+ cos.(y)
    surface(x, y, z)
end),

Example("Surface plot on a triangular mesh", quote
    x = 8 .* rand(rng, 100) .- 4
    y = 8 .* rand(rng, 100) .- 4
    z = sin.(x) .+ cos.(y)
    trisurf(x, y, z)
end),

Example("Simple surface plot", quote
    z = peaks()
    surface(z)
end),

Example("Wireframe plot", quote
    x = 8 .* rand(rng, 100) .- 4
    y = 8 .* rand(rng, 100) .- 4
    z = sin.(x) .+ cos.(y)
    wireframe(x, y, z)
end),

Example("Wireframe plot of matrix", quote
    x = LinRange(-2, 2, 40)
    y = LinRange(0, pi, 20)
    z = sin.(x') .+ cos.(y)
    wireframe(x, y, z)
end),

Example("Heatmap plot", quote
    x = LinRange(-2, 2, 40)
    y = LinRange(0, pi, 20)
    z = sin.(x') .+ cos.(y)
    heatmap(z)
end),

Example("Image plot", quote
    imshow(z)
end),

Example("Polar heatmap plot", quote
    ρ = LinRange(0, 7, 200)
    θ = LinRange(0, 2π, 360)
    polarheatmap(θ, ρ, sin.(2ρ) .* cos.(θ'))
end),

Example("Isosurface plot", quote
    s = LinRange(-1, 1, 40)
    v = 1 .- (s .^ 2 .+ (s .^ 2)' .+ reshape(s, 1, 1, :) .^ 2) .^ 0.5
    isosurface(v, isovalue=0.2)
end),

Example("Volume plot", quote
    GR.GR3.terminate()
    volume(randn(rng, 50, 50, 50))
end),

Example("Shade points", quote
    N = 1_000_000
    x = randn(rng, N)
    y = randn(rng, N)
    shade(x, y)
end),

Example("Discrete plot", quote
    xd = -2 .+ 4 * rand(rng, 100)
    yd = -2 .+ 4 * rand(rng, 100)
    zd = [xd[i] * exp(-xd[i]^2 - yd[i]^2) for i = 1:100]

    setprojectiontype(0)
    setwsviewport(0, 0.1, 0, 0.1)
    setwswindow(0, 1, 0, 1)
    setviewport(0.1, 0.95, 0.1, 0.95)
    setwindow(-2, 2, -2, 2)
    setspace(-0.5, 0.5, 0, 90)
    setcolormap(0)
    setlinecolorind(1)
    setmarkersize(1)
    setmarkertype(-1)
    setmarkercolorind(1)
    setcharheight(0.024)
    settextalign(2, 0)
    settextfontprec(3, 0)

    x, y, z = gridit(xd, yd, zd, 200, 200)
    h = -0.5:0.05:0.5
    surface(x, y, z, 5)
    contour(x, y, h, z, 0)
    polymarker(xd, yd)
    GR.axes(0.25, 0.25, -2, -2, 2, 2, 0.01)
end)
]

function basic_tests(title; wstype="nul", fig="")
    if wstype != "nul"
        file_path = tempname() * '.' * wstype
        ENV["GKS_WSTYPE"] = wstype
        ENV["GKS_FILEPATH"] = file_path
    elseif fig == ""
        delete!(ENV, "GKS_WSTYPE")
        delete!(ENV, "GKS_FILEPATH")
    end
    ENV["GR3_USE_SR"] = "true"

    @info("Testing $(title)")
    res = nothing
    ok = failed = 0
    for ex in _examples
        if fig != ""
            fn = tempname() * '.' * fig
        end
        try
            clearws()
            eval(ex.code)
            updatews()
            if fig != ""
                savefig(fn)
            end
            res = "\e[32mok\e[0m"
            ok += 1
        catch e
            res = "\e[31mfailed\e[0m"
            failed += 1
        end
        if fig != ""
            @test isfile(fn)
            @test filesize(fn) > 0
        end
        @info("Testing plot: $(ex.title) => $res")
    end
    @info("$ok tests passed. $failed tests failed.")

    emergencyclosegks()

    if wstype != "nul"
        @test isfile(file_path)
        @test filesize(file_path) > 0
    end
end

@timev basic_tests("interactive graphics")
@timev basic_tests("multi-page PDF", wstype="pdf")
@timev basic_tests("single-page PDF files", fig="pdf")
@timev basic_tests("SVG output", fig="svg")
@timev basic_tests("PNG images", fig="png")

@testset "custom tick labels" begin
    ENV["GKS_WSTYPE"] = "nul"
    labels = Float64[]
    record(x, y, svalue, value) = push!(labels, value)
    setviewport(0.1, 0.9, 0.1, 0.9)
    setwindow(0, 3, 0, 3)
    GR.axeslbl(1, 1, 0, 0, 1, 1, 0.01, record, record)
    @test sort(unique(labels)) ≈ 0:3
    @test GR._ticklabel_funs[] === (identity, identity)

    for kwargs in ((;), (horizontal = true,))
        fn = tempname() * ".svg"
        barplot(["a", "b", "c"], [1, 3, 2]; kwargs...)
        savefig(fn)
        @test filesize(fn) > 0
    end
    figure()
    delete!(ENV, "GKS_WSTYPE")
    emergencyclosegks()
end

@testset "GRUtils examples" begin
    ENV["GKS_WSTYPE"] = "nul"
    ENV["GR3_USE_SR"] = "true"
    examples = joinpath(pkgdir(GR), "examples", "docstrings")
    @testset "$name" for name in readdir(examples)
        sandbox = Module()
        Core.eval(sandbox, :(using GR.GRUtils, Printf, Random; Random.seed!(111)))
        fn = tempname() * ".png"
        GR.GRUtils.Figure()
        Base.include(sandbox, joinpath(examples, name))
        GR.GRUtils.savefig(fn)
        @test filesize(fn) > 0
    end
    delete!(ENV, "GKS_WSTYPE")
    emergencyclosegks()
end

@testset "GRUtils features from jlgr" begin
    ENV["GKS_WSTYPE"] = "nul"
    ENV["GR3_USE_SR"] = "true"
    U = GR.GRUtils
    function render(f)
        fn = tempname() * ".png"
        U.Figure()
        f()
        U.savefig(fn)
        read(fn)
    end
    lastplot() = U.gcf().plots[end]
    x, y = collect(0.1:0.1:2.0), sin.(1:20) .+ 1.2
    z = [i * j / 20 for j in 1:4, i in 1:5]

    @testset "call forms" begin
        render(() -> U.plot([y 2y], x))
        @test length(lastplot().geoms) == 2
        render(() -> U.plot(x, permutedims([y 2y])))
        @test [g.y for g in lastplot().geoms] == [y, 2y]
        render(() -> U.plot(x, y, y))
        @test lastplot().geoms[1].c == y
        render(() -> U.polar(y))
        @test lastplot().geoms[1].x == 1:20
        for f in (U.contour, U.contourf)
            render(() -> f(1:5, 1:4, z; levels=[0.2, 0.5]))
            @test lastplot().geoms[1].c == [0.2, 0.5]
        end
        volume = [i + j + k for i in 1:8, j in 1:8, k in 1:8] ./ 24
        @test render(() -> U.isosurface(volume; isovalue=0.4)) == render(() -> U.isosurface(volume, 0.4))
        # Cells given by their centers or edges
        @test render(() -> U.heatmap(1:5, 1:4, z)) == render(() -> U.heatmap(0.5:5.5, 0.5:4.5, z))
        render(() -> U.polarheatmap([0, 0.5, 1.5, 3, 6], 1:4, z)) # not more than a whole turn
        angles = lastplot().geoms[1].x
        @test maximum(angles) - minimum(angles) <= 2π + 1e-6
        @test U.meshgrid === GR.jlgr.meshgrid
    end

    @testset "parametric surface" begin
        θ, φ = [i for i in 0:0.5:3, j in 0:0.5:6], [j for i in 0:0.5:3, j in 0:0.5:6]
        @test !isempty(render(() -> U.surface(sin.(θ) .* cos.(φ), sin.(θ) .* sin.(φ), cos.(θ))))
        @test lastplot().geoms[1].attributes[:meshrows] == 7
    end

    @testset "mixed kinds of surfaces" begin # crashed with GR3 0.73.30
        u, v = LinRange(-2, 2, 40), LinRange(0, pi, 20)
        w = [sin(a) + cos(b) for b in v, a in u]
        gap = copy(w)
        gap[3, 4] = NaN
        ring = ([cos(a) * (2 + cos(b)) for a in u, b in v],
            [sin(a) * (2 + cos(b)) for a in u, b in v], [sin(b) for a in u, b in v])
        for args in (ring, (u, v, gap))
            pictures = map(1:5) do _
                picture = render(() -> U.surface(args...))
                render(() -> U.surface(u, v, w))
                render(() -> U.surface(u, v, w))
                picture
            end
            @test all(==(pictures[1]), pictures)
        end
    end

    @testset "missing values" begin
        withnan = copy(z)
        withnan[2, 2] = NaN
        @test render(() -> U.heatmap(withnan)) != render(() -> U.heatmap(z))
        @test U.colorindices([0.0, NaN, 1.0]) == [1000, -1, 1255]
        @test !isempty(render(() -> U.scatter3(x, y, x, [NaN; y[2:end]])))
    end

    @testset "$name" for (name, f, options) in (
        ("plot", kw -> U.plot(x, y; kw...), [(font="Helvetica_Bold",), (charheight=0.04,), (size=(900, 300),),
            (figsize=(0.1, 0.05),), (scale=GR.OPTION_X_LOG,)]),
        ("polar", kw -> U.polar(x, y; kw...), [(theta_direction=-1,), (theta_zero_location="N",), (ylim=(0, 4),)]),
        ("scatter", kw -> U.scatter(x, y; kw...), [(borderwidth=3,)]),
        ("contourf", kw -> U.contourf(1:5, 1:4, z; kw...), [(clines=false,)]),
        ("hexbin", kw -> U.hexbin(x, y; kw...), [(nbins=5,)]),
        ("heatmap", kw -> U.heatmap(z; kw...), [(levels=5,), (clim=(0, 0.5),), (xflip=true,), (yflip=true,)]))

        default = render(() -> f((;)))
        for kw in options
            @test render(() -> f(kw)) != default
        end
        @test render(() -> f((;))) == default # nothing is left from other plots
    end

    @testset "labels" begin
        render(() -> U.plot(x, [y 2y]; labels=["a", "b"]))
        @test [g.label for g in lastplot().geoms] == ["a", "b"]
        render(() -> U.plot(x, y, x, 2y; labels=["a", "b"]))
        @test [g.label for g in lastplot().geoms] == ["a", "b"]
    end

    @testset "isosurface after other 3-D plots" begin
        volume = [exp(-(i^2 + j^2 + k^2)) for i in -1:0.2:1, j in -1:0.2:1, k in -1:0.2:1]
        first = render(() -> U.isosurface(volume, 0.5))
        render(() -> U.surface(1:5, 1:4, z))
        @test render(() -> U.isosurface(volume, 0.5)) == first
    end

    @testset "display targets" begin
        U.Figure()
        U.subplot(1, 2, 1)
        U.plot(x, y; title="A", labels=["a"])
        U.subplot(1, 2, 2)
        U.histogram(y; nbins=4)
        fig = U.gcf()
        contents = U.grmfigure(fig)
        @test [p["kind"] for p in contents["subplots"]] == ["line", "histogram"]
        @test contents["subplots"][1]["series"][1]["y"] == y
        @test sum(contents["subplots"][2]["series"][1]["weights"]) == length(y)
        @test occursin("histogram", U.html(fig).s)
        keys = String[]
        U.sendfields((key, args...) -> push!(keys, key), contents)
        @test "subplots" in keys && "title" in keys
        io = IOBuffer()
        U.Serialization.serialize(io, fig)
        seekstart(io)
        @test length(U.Serialization.deserialize(io).plots) == 2
        U.Figure()
        U.errorbar(x, y, y)
        @test_logs (:warn,) (@test_throws ArgumentError U.grmfigure(U.gcf()))
    end
    delete!(ENV, "GKS_WSTYPE")
    emergencyclosegks()
end

@testset "jlgr drawn by GRUtils" begin
    ENV["GKS_WSTYPE"] = "nul"
    ENV["GR3_USE_SR"] = "true"
    U, J = GR.GRUtils, GR.jlgr
    x, y = collect(0.1:0.1:2.0), sin.(1:20) .+ 1.2
    z = [i * j / 20 for j in 1:4, i in 1:5]
    # Plot with a new context, and return the resulting picture (the last one, if there are more)
    function render(f; keep=false)
        base = tempname()
        keep || figure()
        beginprint(base * ".png")
        f()
        endprint()
        emergencyclosegks()
        pages = filter(isfile, [base * ".png"; ["$base-$i.png" for i in 2:9]])
        read(last(pages))
    end
    # The figure defined by a plotting function, whose settings are kept
    function converted(f; kwargs...)
        figure()
        merge!(J.kvs(), Dict(kwargs))
        render(f; keep=true)
        p = GR.gcf()
        p.kvs = merge(p.kvs, J.ctx)
        J.get_figure(p).plots[1]
    end

    @testset "$name" for (name, kind, f) in (
        ("plot", :line, () -> plot(x, y)), ("stairs", :stairs, () -> stairs(x, y)),
        ("stem", :stem, () -> stem(x, y)), ("scatter", :scatter, () -> scatter(x, y, 1 .+ y, y)),
        ("barplot", :bar, () -> barplot(["a", "b"], [1, 2])), ("histogram", :bar, () -> histogram(y)),
        ("polar", :polarline, () -> polar(x, y)), ("polarhistogram", :polarhist, () -> polarhistogram(x)),
        ("heatmap", :heatmap, () -> heatmap(z)), ("nonuniform heatmap", :heatmap, () -> heatmap([1, 2, 4, 5, 9], 1:4, z)),
        ("polarheatmap", :polarheatmap, () -> polarheatmap(z)),
        ("nonuniform polarheatmap", :polarheatmap, () -> polarheatmap([0, 1, 2, 4, 6], 1:4, z)),
        ("contour", :contour, () -> contour(z)), ("contourf", :contourf, () -> contourf(z)),
        ("tricont", :tricont, () -> tricont(x, y, x .* y)), ("hexbin", :hexbin, () -> hexbin(x, y)),
        ("wireframe", :wireframe, () -> wireframe(z)), ("surface", :surface, () -> surface(z)),
        ("trisurf", :trisurf, () -> trisurf(x, y, x .* y)), ("plot3", :line3d, () -> plot3(x, y, x)),
        ("scatter3", :scatter3, () -> scatter3(x, y, x, y)), ("shade", :shade, () -> shade(x, y)),
        ("volume", :volume, () -> volume([i + j + k for i in 1.0:8, j in 1:8, k in 1:8])),
        ("isosurface", :isosurface3d, () -> isosurface([i + j + k for i in 1:8, j in 1:8, k in 1:8] ./ 24)),
        ("imshow", :image, () -> imshow(z)))
        @test !isempty(render(f))
        @test converted(f).geoms[1].kind === kind
        @test render(f) == render(f)
    end

    @testset "settings" begin
        # Settings are used in one plot, and unknown ones are not accepted
        @test render(() -> plot(x, y; title="A", xlim=(0, 1))) == render(() -> (title("A"); xlim((0, 1)); plot(x, y)))
        @test render(() -> plot(x, y; title="A")) != render(() -> plot(x, y))
        figure()
        render(() -> plot(x, y; title="A"); keep=true)
        @test !haskey(J.kvs(), :title)
        @test_throws ErrorException plot(x, y; foo=1)
        for (kw, value) in (:alpha => 0.3, :backgroundcolor => 2, :charheight => 0.04, :font => "Helvetica_Bold",
            :grid => false, :linewidth => 4, :size => (300, 600), :xflip => true, :ylog => true,
            :xlabel => "x", :ylabel => "y", :labels => ("a",), :subplot => [0, 0.5, 0, 0.5])
            @test render(() -> plot(x, y; [kw => value]...)) != render(() -> plot(x, y))
        end
        @test J.auto_tick(0, 1) == 0.2
    end

    @testset "axes" begin
        axes = converted(() -> plot(1:10, 1:10; xlim=(0, nothing))).axes
        @test axes.ranges[:x] == (0, 10)
        @test converted(() -> heatmap(z)).axes.ranges[:x] == (0.5, 5.5)
        @test converted(() -> heatmap(z; clim=(0, 0.5))).colorbar.range == (0, 0.5)
        @test converted(() -> contour(z; zlim=(0, 0.5))).colorbar.range == (0, 0.5)
        @test converted(() -> surface(z; rotation=40.5)).axes.perspective == [40.5, 60]
        # Colorbars are inside the box of the plot
        for f in (surface, polarheatmap, heatmap), box in ([0.5, 1, 0.5, 1], [0, 1, 0, 1])
            p = converted(() -> f(z); subplot=box)
            @test p.viewport.inner[2] + p.colorbar.margin + 0.05 < p.viewport.outer[2]
        end
    end

    @testset "overlaid plots" begin
        once = render(() -> plot(x, y; title="A"))
        twice = render(() -> (plot(x, y; title="A"); hold(true); plot(x, y ./ 2); hold(false)))
        @test once != twice
        # The axes of the first plot are kept, although the title is not repeated
        render(() -> (plot(x, y; title="A"); hold(true); scatter(x, y ./ 2)))
        @test J.ctx[:viewport] ≈ J.ctx[:heldviewport][2]
        hold(false)
        @test render(() -> (plot(x, y); oplot(x, 2y))) != render(() -> plot(x, y))
        @test render(() -> (plot(x, y); setpanzoom(0.1, 0.1, 0.5))) != render(() -> plot(x, y))
        @test render(() -> (plot(x, y); redraw(title="A"))) != render(() -> plot(x, y))
    end

    figure()
    delete!(ENV, "GKS_WSTYPE")
    emergencyclosegks()
end

@testset "memory output" begin
    GR.version()  # makes sure the GR libraries are loaded
    has_wsmemory = all((:gr_inqwsmemory, :gr_freewsmemory)) do sym
        Libdl.dlsym(GR.libGR_handle[], sym; throw_error = false) !== nothing
    end

    if has_wsmemory
        ENV["GKS_WSTYPE"] = "nul"
        for (fmt, magic) in (("pdf", "%PDF"), ("svg", "<?xml"), ("png", "\x89PNG"))
            beginprint("!mem." * fmt)
            plot([0, 1], [0, 1])
            endprint()
            data = inqwsmemory()
            @test startswith(String(copy(data)), magic)
            saved = copy(data)
            freewsmemory()
            @test isempty(inqwsmemory())
            @test data == saved
        end
        delete!(ENV, "GKS_WSTYPE")
        emergencyclosegks()
    else
        @info "Skipping memory output tests: not supported by this GR runtime" GR.version()
        @test_skip has_wsmemory
    end
end

mktempdir() do path
    GR.GRPreferences.Downloader.download(path; force = true)
    gr_dir = joinpath(path, "gr")
    GR.GRPreferences.Downloader.download(gr_dir; force = true)
    readdir(gr_dir) .|> println
    GR.GRPreferences.Downloader.download(; force = true)
    GR.GRPreferences.use_upstream_binary(; force = true)
    GR.GRPreferences.diagnostics()
    GR.GRPreferences.use_jll_binary(; force = true)
    GR.GRPreferences.diagnostics()
end
