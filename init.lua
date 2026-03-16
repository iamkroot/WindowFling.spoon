local WindowFling = {}

WindowFling.name = "WindowFling"
WindowFling.version = "1.0.0"
WindowFling.license = "MIT"

-- Defaults
local defaults = {
  modifiers = {"cmd"},
  overlayColor = { red = 0.3, green = 0.5, blue = 0.8, alpha = 0.3 },
  edgeThreshold = 10,
  dragThreshold = 20,
}

function WindowFling:new(options)
  options = options or {}
  local o = setmetatable({}, { __index = self })

  o.modifiers = options.modifiers or defaults.modifiers
  o.edgeThreshold = options.edgeThreshold or defaults.edgeThreshold
  o.dragThreshold = options.dragThreshold or defaults.dragThreshold

  o.canvas = hs.canvas.new{}
  o.canvas:insertElement({
    id = 'overlay',
    action = 'fill',
    type = 'rectangle',
    fillColor = options.overlayColor or defaults.overlayColor,
    roundedRectRadii = { xRadius = 5.0, yRadius = 5.0 },
  }, 1)
  o.canvas:level(hs.canvas.windowLevels.overlay)

  o.dragState = {}

  o.tap = hs.eventtap.new({
    hs.eventtap.event.types.leftMouseDown,
    hs.eventtap.event.types.leftMouseDragged,
    hs.eventtap.event.types.leftMouseUp,
  }, function(e) return o:handleEvent(e) end)

  o.watchdog = hs.timer.new(1, function()
    if not o.tap:isEnabled() then
      o.tap:start()
    end
  end)

  o.tap:start()
  o.watchdog:start()

  return o
end

function WindowFling:stop()
  self.tap:stop()
  self.watchdog:stop()
  self.canvas:hide()
end

function WindowFling:resetDrag()
  self.canvas:hide()
  self.dragState = {}
end

local function hasModifiers(flags, modifiers)
  local modMap = {}
  for _, m in ipairs(modifiers) do modMap[m] = true end
  return flags:containExactly(modMap)
end

local function getWindowUnderMouse()
  local _ = hs.application
  local pos = hs.mouse.absolutePosition()
  local pt = hs.geometry.new(pos)
  return hs.fnutils.find(hs.window.orderedWindows(), function(w)
    return pt:inside(w:frame())
  end)
end

local function screenAtPoint(point)
  local pt = hs.geometry.new(point.x, point.y)
  for _, s in ipairs(hs.screen.allScreens()) do
    if pt:inside(s:fullFrame()) then
      return s
    end
  end
  return nil
end

function WindowFling:handleEvent(e)
  local t = e:getType()
  local flags = e:getFlags()
  local ds = self.dragState

  if t == hs.eventtap.event.types.leftMouseDown then
    if not flags[self.modifiers[1]] then
      self:resetDrag()
      return false
    end
    local pos = hs.mouse.absolutePosition()
    local win = getWindowUnderMouse()
    if not win then return false end
    local f = win:frame()
    ds.window = win
    ds.startWindowPos = { x = f.x, y = f.y }
    ds.startWindowSize = { w = f.w, h = f.h }
    ds.startCursorPos = { x = pos.x, y = pos.y }
    ds.dx = 0
    ds.dy = 0
    ds.canvasShown = false
    win:raise()
    win:focus()
    return true

  elseif t == hs.eventtap.event.types.leftMouseDragged then
    if not ds.window then return false end
    if not flags[self.modifiers[1]] then
      self:resetDrag()
      return false
    end
    local ddx = e:getProperty(hs.eventtap.event.properties.mouseEventDeltaX)
    local ddy = e:getProperty(hs.eventtap.event.properties.mouseEventDeltaY)
    ds.dx = (ds.dx or 0) + ddx
    ds.dy = (ds.dy or 0) + ddy
    if not ds.canvasShown then
      if math.abs(ds.dx) + math.abs(ds.dy) < 5 then return true end
      self.canvas:topLeft({ x = ds.startWindowPos.x, y = ds.startWindowPos.y })
      self.canvas:size({ w = ds.startWindowSize.w, h = ds.startWindowSize.h })
      self.canvas:show()
      ds.canvasShown = true
    end
    self.canvas:topLeft({
      x = ds.startWindowPos.x + ds.dx,
      y = ds.startWindowPos.y + ds.dy,
    })
    return true

  elseif t == hs.eventtap.event.types.leftMouseUp then
    if ds.window and math.abs(ds.dx or 0) + math.abs(ds.dy or 0) > self.dragThreshold then
      local winPos = {
        x = ds.startWindowPos.x + (ds.dx or 0),
        y = ds.startWindowPos.y + (ds.dy or 0),
      }
      local cursorPos = {
        x = ds.startCursorPos.x + (ds.dx or 0),
        y = ds.startCursorPos.y + (ds.dy or 0),
      }
      local screen = screenAtPoint(cursorPos) or ds.window:screen()
      local sf = screen:frame()
      local fullFrame = screen:fullFrame()
      local edge = self.edgeThreshold
      local cx = winPos.x + ds.startWindowSize.w / 2
      local cy = winPos.y
      if cy <= fullFrame.y + edge then
        ds.window:setFrame(sf, 0)
      elseif cx <= sf.x + edge then
        ds.window:setFrame({ x = sf.x, y = sf.y, w = sf.w / 2, h = sf.h }, 0)
      elseif cx >= sf.x + sf.w - edge then
        ds.window:setFrame({ x = sf.x + sf.w / 2, y = sf.y, w = sf.w / 2, h = sf.h }, 0)
      else
        ds.window:setFrame({ x = winPos.x, y = winPos.y, w = ds.startWindowSize.w, h = ds.startWindowSize.h }, 0)
      end
      ds.window:raise()
      ds.window:focus()
    end
    self:resetDrag()
    return false
  end

  return false
end

return WindowFling
