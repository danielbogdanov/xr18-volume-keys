-- Volume keys drive the Behringer XR18 Main LR fader over OSC.
-- Only active while the XR18 is the Mac's default output; otherwise the keys behave normally.

local MIXER_IP = "192.168.10.249"
local MIXER_PORT = 10024
local OUTPUT_NAME = "XR18" -- matched against the default output device name
local STEP = 0.02 -- fader travel per key press (0..1, where 0.75 is 0 dB)
local FINE_STEP = 0.005 -- with Shift held

local M = { fader = nil, on = true }

local function pad(s)
  return s .. string.rep("\0", 4 - (#s % 4))
end

local function osc(address, typetag, value)
  if not typetag then
    return pad(address)
  end
  local packed
  if typetag == "f" then
    packed = string.pack(">f", value)
  elseif typetag == "i" then
    packed = string.pack(">i4", value)
  else
    packed = pad(value)
  end
  return pad(address) .. pad("," .. typetag) .. packed
end

local function faderToDb(f)
  if f <= 0 then
    return "-∞ dB"
  end
  local db
  if f >= 0.5 then
    db = f * 40 - 30
  elseif f >= 0.25 then
    db = f * 80 - 50
  elseif f >= 0.0625 then
    db = f * 160 - 70
  else
    db = f * 480 - 90
  end
  return string.format("%+.1f dB", db)
end

local function dbToFader(db)
  if db >= -10 then
    return (db + 30) / 40
  elseif db >= -30 then
    return (db + 50) / 80
  elseif db >= -60 then
    return (db + 70) / 160
  end
  return math.max(0, (db + 90) / 480)
end

local lastKeyAt = 0

-- hs.socket.udp hands the callback nil for packets that are not valid UTF-8, which is what the
-- mixer's binary float replies are. So state is read with /node, which answers in plain text,
-- e.g. "/lr/mix ON -16.3 +0".
local function onPacket(data)
  if not data then
    return
  end
  local on, level = data:match("/lr/mix (%u+) (%S+)")
  if not on or hs.timer.secondsSinceEpoch() - lastKeyAt < 1.5 then
    return
  end
  M.on = on == "ON"
  M.fader = level == "-oo" and 0 or dbToFader(tonumber(level) or -90)
end

local function openSocket()
  M.socket = hs.socket.udp.new(onPacket):listen(0)
  M.socket:receive()
end
openSocket()

local function send(address, typetag, value)
  -- The socket can end up closed (first launch, network change, sleep); reopen it.
  if M.socket:info().isClosed then
    openSocket()
  end
  M.socket:send(osc(address, typetag, value), MIXER_IP, MIXER_PORT)
end

-- Polling keeps the cached level in step with changes made elsewhere (X AIR Edit, tablet).
local function sync()
  send("/node", "s", "lr/mix")
end

M.timer = hs.timer.doEvery(3, sync)
sync()

local alertId
local function show(text)
  if alertId then
    hs.alert.closeSpecific(alertId, 0)
  end
  alertId = hs.alert.show(text, 0.8)
end

local function xr18IsOutput()
  local device = hs.audiodevice.defaultOutputDevice()
  return device ~= nil and device:name():find(OUTPUT_NAME, 1, true) ~= nil
end

local function nudge(delta)
  if not M.fader then
    sync()
    show("XR18 not responding")
    return
  end
  lastKeyAt = hs.timer.secondsSinceEpoch()
  M.fader = math.max(0, math.min(1, M.fader + delta))
  send("/lr/mix/fader", "f", M.fader)
  show("XR18 Main  " .. faderToDb(M.fader))
end

local function toggleMute()
  lastKeyAt = hs.timer.secondsSinceEpoch()
  M.on = not M.on
  send("/lr/mix/on", "i", M.on and 1 or 0)
  show(M.on and "XR18 Main  unmuted" or "XR18 Main  muted")
end

M.tap = hs.eventtap.new({ hs.eventtap.event.types.systemDefined }, function(event)
  local key = event:systemKey()
  if not key.key or not xr18IsOutput() then
    return false
  end
  if key.key ~= "SOUND_UP" and key.key ~= "SOUND_DOWN" and key.key ~= "MUTE" then
    return false
  end
  if key.down then
    local step = event:getFlags().shift and FINE_STEP or STEP
    if key.key == "SOUND_UP" then
      nudge(step)
    elseif key.key == "SOUND_DOWN" then
      nudge(-step)
    elseif not key["repeat"] then
      toggleMute()
    end
  end
  return true
end)
M.tap:start()

return M
