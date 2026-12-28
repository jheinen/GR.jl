const FONTS = Dict(
    "Times_Roman" => 101, "Times_Italic" => 102, "Times_Bold" => 103, "Times_BoldItalic" => 104,
    "Helvetica_Regular" => 105, "Helvetica_Oblique" => 106, "Helvetica_Bold" => 107, "Helvetica_BoldOblique" => 108,
    "Courier_Regular" => 109, "Courier_Oblique" => 110, "Courier_Bold" => 111, "Courier_BoldOblique" => 112,
    "Symbol" => 113,
    "Bookman_Light" => 114, "Bookman_LightItalic" => 115, "Bookman_Demi" => 116, "Bookman_DemiItalic" => 117,
    "NewCenturySchlbk_Roman" => 118, "NewCenturySchlbk_Italic" => 119, "NewCenturySchlbk_Bold" => 120, "NewCenturySchlbk_BoldItalic" => 121,
    "AvantGarde_Book" => 122, "AvantGarde_BookOblique" => 123, "AvantGarde_Demi" => 124, "AvantGarde_DemiOblique" => 125,
    "Palatino_Roman" => 126, "Palatino_Italic" => 127, "Palatino_Bold" => 128, "Palatino_BoldItalic" => 129,
    "ZapfChancery_MediumItalic" => 130,
    "ZapfDingbats" => 131,
    "CMUSerif-Math" => 232,
    "DejaVuSans" => 233,
    "STIXTwoMath" => 234
)
const DEFAULTFONT = FONTS["CMUSerif-Math"]

# Set the font of the current context, given by its number, its name in `FONTS`,
# or the name of a font file
setfont() = setfont(CONTEXT[].font)
setfont(::Nothing) = setfont(DEFAULTFONT)
setfont(font::Integer) = GR.settextfontprec(Int(font), font > 200 ? 3 : 0)
function setfont(name::AbstractString)
    haskey(FONTS, name) && return setfont(FONTS[name])
    font = GR.loadfont(String(name))
    font >= 0 ? GR.settextfontprec(font, 3) : setfont(DEFAULTFONT)
end

# Texts that combine normal text and formulas are managed by `GR.text`
hasmath(s) = occursin(r"\$[^\$]+?\$", s)

function search(s::AbstractString, c::Char)
    result = findfirst(isequal(c), s)
    result != nothing ? result : 0
end

function inqtext(x, y, s)
    if occursin(r"^\$[^\$]*\$$", s)
        tbx, tby = GR.inqmathtex(x, y, s[2:end-1])
    elseif hasmath(s)
        tbx, tby = GR.inqtext(x, y, s)
    elseif search(s, '\\') != 0 || search(s, '_') != 0 || search(s, '^') != 0
        tbx, tby = GR.inqtextext(x, y, s)
    else
        tbx, tby = GR.inqtext(x, y, s)
    end
    tbx, tby
end

"""
    stringsize(s, charsize [, wc=false])

Return the width and height of the string `s`, written with characters
with height equal to `charsize`.

By default, the dimensions are returned in NDC;
use `wc=true` to return them in world coordinates.
"""
function stringsize(s, charsize, wc=false)
    GR.savestate()
    wc ? GR.selntran(1) : GR.selntran(0)
    setfont() # needed for GR.inqmathtex
    GR.setcharheight(charsize)
    tbx, tby = inqtext(0, 0, s)
    GR.restorestate()
    w = tbx[2] - tbx[1]
    h = tby[4] - tby[1]
    w, h
end

"""
    text(x, y, s [, wc=false])

Write the string `s` at the coordinates `x`, `y`.
NDC coordinates are assumed by default.
use `wc=true` to use world coordinates.
"""
function text(x, y, s, wc = false)
    if wc
        win = GR.inqwindow()
        vp = GR.inqviewport()
        x = (vp[2] - vp[1]) / (win[2] - win[1]) * x + (vp[1] * win[2] - vp[2] * win[1]) / (win[2] - win[1])
        y = (vp[4] - vp[3]) / (win[4] - win[3]) * y + (vp[3] * win[4] - vp[4] * win[3]) / (win[4] - win[3])
    end
    GR.savestate() # to avoid side-effect of GR.mathtex
    # setfont() # needed for GR.mathtex
    if occursin(r"^\$[^\$]*\$$", s)
        GR.mathtex(x, y, s[2:end-1])
    elseif hasmath(s)
        GR.text(x, y, s)
    elseif search(s, '\\') != 0 || search(s, '_') != 0 || search(s, '^') != 0
        GR.textext(x, y, s)
    else
        GR.text(x, y, s)
    end
    GR.restorestate()
end
