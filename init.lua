xr18 = require("xr18_volume")
hs.autoLaunch(true)
hs.accessibilityStateCallback = function()
  if hs.accessibilityState() then
    xr18.tap:start()
  end
end
