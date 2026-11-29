-- Small UI helpers shared by the plugin's screen-sized widgets.

local Screen = require("device").screen
local Font = require("ui/font")
local TextWidget = require("ui/widget/textwidget")

local UI = {}

function UI.screenSize()
    return Screen:getWidth(), Screen:getHeight()
end

function UI.refreshDimensions(widget)
    widget.full_width, widget.full_height = UI.screenSize()
end

function UI.clamp(value, low, high)
    if value < low then return low end
    if value > high then return high end
    return value
end

-- This is deliberately based on the canvas width, rather than DPI. The
-- controls themselves already use scaleBySize; using a scaled threshold here
-- would make a high-DPI phone choose the compact layout despite having ample
-- pixel width.
function UI.isNarrow(width)
    return width < 480
end

-- Approximate inverse of Screen:scaleBySize() for values that are used as a
-- FONT or ICON size rather than as a layout dimension.
--
-- KOReader applies Screen:scaleBySize() itself inside Font:getFace() (and its
-- IconWidget defaults), while widget geometry is expressed in already-scaled
-- pixels. Deriving a font size from a layout dimension (e.g. "60% of this
-- button's height") must therefore divide the pixel value back out first, or
-- the size is scaled twice on high-DPI screens. scaleBySize() rounds up, so
-- use a large probe for a stable factor.
function UI.scaledToRaw(px)
    local probe = Screen:scaleBySize(100)
    if not probe or probe <= 0 then return math.max(1, math.floor(px or 1)) end
    return math.max(1, math.floor((px or 0) * 100 / probe))
end

-- A layout's display name: its catalog translation when one exists,
-- otherwise the layout's registered name. A third-party layout registered
-- without a translation must not render as "layout.<id>" (the picker, the win
-- summary and the stats card all use this).
function UI.layoutLabel(id)
    local key = "layout." .. tostring(id)
    local I18n = require("mahjongi18n")
    if I18n.has(key) then return I18n.translate(key) end
    return require("mahjonglogic").layoutName(id)
end

-- Pick the largest face that fits both dimensions of a bounded text slot.
-- `preferred_size` / `minimum_size` are RAW font sizes (Font:getFace applies
-- the screen's DPI scaling); `max_width` / `max_height` are SCALED pixels,
-- matching TextWidget geometry. TextWidget is single-line, so callers should
-- still provide max_width as a final ellipsis guard for translations or live
-- values that grow later. If even the minimum does not fit (a slot smaller than
-- the readability floor), the minimum face is returned so the caller keeps its
-- floor; the widget's own max_width/ellipsis still bounds the horizontal axis.
function UI.fitTextFace(text, face_name, preferred_size, minimum_size, max_width, max_height)
    local size = math.max(1, math.floor(preferred_size))
    local minimum = math.max(1, math.floor(minimum_size))
    while size >= minimum do
        local face = Font:getFace(face_name, size)
        local probe = TextWidget:new{ text = text, padding = 0, face = face }
        local dimen = probe:getSize()
        if probe.free then probe:free() end
        if (not max_width or dimen.w <= max_width)
                and (not max_height or dimen.h <= max_height) then
            return face, size
        end
        size = size - 1
    end
    return Font:getFace(face_name, minimum), minimum
end

return UI
