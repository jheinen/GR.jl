using GR
using DelimitedFiles

const grm = GR.grm

data = readdlm(joinpath(@__DIR__, "smooth_xraydata.dat"), skipstart=10)

x  = data[:, 1]
y1 = data[:, 2]
y2 = data[:, 3]
y3 = data[:, 4]

# Each series has its own kind and attributes. The measured data are `scatter` series, because the markers of
# `line` series are always drawn on top of all lines, which would hide the spline.
markers = ("series_kind" => "scatter", "marker_size" => 0.5, "border_width" => 0.1)

series = [
    grm.args_new("x" => x, "y" => y2, "label" => "2 mg/ml", "marker_type" => GR.MARKERTYPE_SOLID_SQUARE,
                 "marker_color" => 984, markers...),
    grm.args_new("x" => x, "y" => y1, "label" => "50 mg/ml", "marker_type" => GR.MARKERTYPE_SOLID_DIAMOND,
                 "marker_color" => 989, markers...),
    grm.args_new("x" => x, "y" => y3, "label" => "2 mg/ml spline", "series_kind" => "line", "line_spec" => "y-"),
]

grm.plot("series" => series, "kind" => "line", "y_log" => 1, "x_lim" => (0.0, 6.0), "y_lim" => (0.05, 200.0),
         "title" => "smoothed X-ray data", "x_label" => raw"$Q / nm^{-1}$", "y_label" => raw"$I(Q) / a.u.$",
         "location" => 1)

file = tempname() * ".xml"
write(file, grm.dump_graphics_tree_str())
GR.grplot(file)                                     # waits until the window is closed
