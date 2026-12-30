# Launcher for the `grplot` application that comes with the GR run-time. The methods for
# Plots.jl figures are added by the package extension in ext/PlotsExt.jl.

function _grplot_cmd(args; output=nothing)
    exe = GRPreferences.grplot[]
    exe !== nothing && isfile(exe) ||
        error("grplot not found at $(repr(exe)). Set ENV[\"GRDIR\"] to a GR installation that " *
              "includes grplot (e.g. \"/usr/local/gr\") before loading GR.")
    key = Sys.iswindows() ? "PATH" : Sys.isapple() ? "DYLD_FALLBACK_LIBRARY_PATH" : "LD_LIBRARY_PATH"
    # The workstation type chosen for this Julia session (e.g. by Plots or IJulia) must not
    # leak into grplot, which would then not open its window.
    env = Pair{String,Any}["GRDIR" => GRPreferences.grdir[], key => GRPreferences.libpath[], "GKSwstype" => nothing]
    if output !== nothing
        type = lowercase(lstrip(last(splitext(output)), '.'))
        isempty(type) && throw(ArgumentError("The output file needs an extension, e.g. .png or .pdf"))
        push!(env, "GKS_WSTYPE" => type, "GKS_FILEPATH" => abspath(output))
    elseif get(ENV, "GKS_WSTYPE", "") == "nul"  # set by GR.init for GRDISPLAY=plot
        push!(env, "GKS_WSTYPE" => nothing)
    end
    return addenv(Cmd(String[exe; args]), env...)
end

function _grplot_run(args; output=nothing)
    isfile(first(args)) || throw(ArgumentError("No such data file: $(first(args))"))
    cmd = _grplot_cmd(args; output)
    before = output === nothing ? 0.0 : mtime(output)
    # The exception thrown by run(cmd) would print all environment variables, including secrets.
    process = run(ignorestatus(cmd))
    success(process) ||
        error("grplot failed (exit code $(process.exitcode), signal $(process.termsignal)); see its messages above")
    output === nothing && return nothing
    # grplot may exit normally without having drawn anything.
    isfile(output) && mtime(output) != before || error("grplot did not create $output")
    return output
end

"""
    grplot(datafile, args...; output=nothing)

Open a data file in GRPlot, the interactive plotting application of the GR framework, and wait
until its window is closed. Further arguments are passed on, such as `"kind:scatter"`.

    grplot(fig; subplot=1, cmap=nothing, args=String[], output=nothing)
    grplot(fig, filename; subplot=1, cmap=nothing)
    grplot(io, fig; subplot=1, cmap=nothing)

With Plots.jl loaded (Julia 1.9 or later), show one subplot of a Plots figure in GRPlot, or write
it as a GRPlot data file. `cmap` is the number of a GR colormap for matrix, image, volume and
surface plots.

With `output`, GRPlot does not open a window but renders into that file, e.g. `"plot.png"`; the
filename is returned.

The application belongs to the GR run-time in use: set the environment variable `GRDIR` before
loading GR to select an installation.

# Examples

```julia
ENV["GRDIR"] = "/usr/local/gr"
using Plots
import GR

fig = plot(0:0.1:10, sin, label="sin")
GR.grplot(fig)
```
"""
grplot(datafile::AbstractString, args::AbstractString...; output::Union{Nothing,AbstractString}=nothing) =
    _grplot_run(String[datafile, args...]; output)
