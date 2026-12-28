# Originally developed by Helios De Rosario as the package GRUtils.jl
# (https://github.com/heliosdrm/GRUtils.jl), MIT License. See LICENSE.md.
module GRUtils

import GR
using LinearAlgebra
import Serialization
import Sockets

export Figure, gcf, subplot, currentplot, draw, savefig, video, videofile,
    plot, plot3, polar, quiver, quiver3, scatter, scatter3, stairs, stem, oplot,
    errorbar, barplot, histogram, polarhistogram,
    contour, contourf, shade, surface, tricont, trisurf, volume, wireframe,
    heatmap, polarheatmap, hexbin, imshow, isosurface, annotations,
    aspectratio, colorbar, geometrykinds, grid, hold, legend, radians,
    title, panzoom, zoom, viewpoint, rotate, tilt, movefocus, turncamera,
    xflip, xlabel, xlim, xlog, xticks, xticklabels,
    yflip, ylabel, ylim, ylog, yticks, yticklabels,
    zflip, zlabel, zlim, zlog, zticks,
    background, colormap, colorscheme,

    subplot!, plot!, plot3!, polar!, quiver!, quiver3!, scatter!, scatter3!, stairs!, stem!, oplot!,
    errorbar!, barplot!, histogram!, polarhistogram!,
    contour!, contourf!, shade!, surface!, tricont!, trisurf!, volume!, wireframe!,
    heatmap!, polarheatmap!, hexbin!, imshow!, isosurface!, annotations!,
    aspectratio!, colorbar!, grid!, hold!, legend!, title!,
    radians!, panzoom!, zoom!, viewpoint!, rotate!, tilt!, movefocus!, turncamera!,
    xflip!, xlabel!, xlim!, xlog!, xticks!, xticklabels!,
    yflip!, ylabel!, ylim!, ylog!, yticks!, yticklabels!,
    zflip!, zlabel!, zlim!, zlog!, zticks!,
    background!, colormap!, colorscheme!,

    cart2sph, meshgrid, peaks, sph2cart

include("general.jl")
include("coordinates.jl")
include("context.jl")
include("colors.jl")
include("geometries.jl")
include("axes.jl")
include("legends.jl")
include("colorbars.jl")
include("plotobjects.jl")
include("text.jl")
include("figures.jl")
include("frontend.jl")
include("attributes.jl")
include("animations.jl")
include("display.jl")

end # module
