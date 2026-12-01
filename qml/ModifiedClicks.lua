-- Invoked through hyprctl eval. Non-consuming binds report the modifier at the
-- compositor's button press, before Qt receives the same pointer event.
local owner, enabled = ...
local previous = _G.elmegga_omadock_clicks
if previous and (enabled or previous.owner == owner) then
  for _, bind in ipairs(previous.binds) do
    bind:remove()
  end
  _G.elmegga_omadock_clicks = nil
end
if not enabled then
  return
end

local function cursorPosition()
  local point, y = hl.get_cursor_pos()
  if type(point) == "number" then
    return point, y
  end
  return point.x, point.y
end

local x, y = cursorPosition()
assert(type(x) == "number" and type(y) == "number", "OmaDock: cursor coordinates unavailable")
local bridge = { owner = owner, binds = {} }
_G.elmegga_omadock_clicks = bridge
for _, modifier in ipairs({ "CTRL", "SHIFT", "ALT" }) do
  bridge.binds[#bridge.binds + 1] = hl.bind(modifier .. " + mouse:272", function()
    local cursorX, cursorY = cursorPosition()
    local event = string.format("omadock-click:%s:%s:%.2f:%.2f", owner, modifier, cursorX, cursorY)
    hl.dispatch(hl.dsp.event(event))
  end, { non_consuming = true })
end
hl.dispatch(hl.dsp.event("omadock-ready:" .. owner))
