# xr18-volume-keys

Make the Mac volume keys control a Behringer X AIR XR18 (X18/XR18) mixer.

macOS disables the volume keys for the XR18 because the mixer exposes no hardware volume
control over USB. This Hammerspoon script intercepts the keys and moves the mixer's Main LR
fader over the network with OSC instead, so you get a real fader move, not digital attenuation.

## What it does

| Key | Action |
| --- | --- |
| Volume up / down | Moves the Main LR fader (about 0.8 dB per press around -16 dB) |
| Shift + volume up / down | Fine steps |
| Mute | Toggles the Main LR mute |

- Shows an on-screen readout in dB on every press.
- Only active while the XR18 is the Mac's default output. On any other output the keys behave
  normally.
- Polls the mixer every 3 seconds, so changes made in X AIR Edit or on a tablet are picked up.

## Requirements

- macOS with [Hammerspoon](https://www.hammerspoon.org/)
- The XR18 connected over USB (audio) and reachable on the same network as the Mac (control).
  USB alone is not enough: OSC goes over the network, UDP port 10024.

## Setup

1. Install Hammerspoon:

   ```sh
   brew install --cask hammerspoon
   ```

2. Find the mixer's IP. It is shown in X AIR Edit's connection dialog, or run:

   ```sh
   python3 find_mixer.py
   ```

3. Copy the script into the Hammerspoon config folder:

   ```sh
   mkdir -p ~/.hammerspoon
   cp xr18_volume.lua ~/.hammerspoon/
   ```

   If you have no `~/.hammerspoon/init.lua` yet, copy `init.lua` too. Otherwise add its lines
   to your existing one.

4. Set `MIXER_IP` at the top of `~/.hammerspoon/xr18_volume.lua`.

5. Open Hammerspoon, then enable it under System Settings > Privacy & Security > Accessibility.
   Quit and reopen Hammerspoon after granting, since a running instance does not always pick
   the permission up.

6. Reserve the mixer's IP in your router's DHCP settings so the address does not change.

## Configuration

All settings are at the top of `xr18_volume.lua`:

| Setting | Default | Meaning |
| --- | --- | --- |
| `MIXER_IP` | `192.168.10.249` | Mixer address |
| `MIXER_PORT` | `10024` | X AIR OSC port |
| `OUTPUT_NAME` | `XR18` | Substring of the macOS output device name that enables the keys |
| `STEP` | `0.02` | Fader travel per press (0 to 1, where 0.75 is 0 dB) |
| `FINE_STEP` | `0.005` | Fader travel per press with Shift held |

To control something other than Main LR, change the `/lr/mix/...` addresses and the `lr/mix`
node path, for example `/ch/17/mix/fader` and `ch/17/mix` for the USB return on channel 17.

## Troubleshooting

- **"XR18 not responding" on key press:** the mixer is unreachable. Check it is on the network
  and that `MIXER_IP` is right (`python3 find_mixer.py`).
- **Keys do nothing at all:** Hammerspoon lacks Accessibility permission, or is not running.
  Restart it after granting the permission.
- **Keys change the normal Mac volume:** the XR18 is not the default output device, so the
  script is standing aside on purpose.
- **Errors:** open the Hammerspoon console from its menu bar icon.

## How it works

- Key presses are caught with an `hs.eventtap` on system-defined events and swallowed.
- Fader and mute changes are sent as standard OSC messages (`/lr/mix/fader ,f`, `/lr/mix/on ,i`).
- The current level is read with `/node lr/mix`, which answers in plain text
  (`/lr/mix ON -16.3 +0`). `hs.socket.udp` drops packets that are not valid UTF-8, which rules
  out reading the mixer's binary float replies directly.

## Security note

Hammerspoon needs Accessibility permission, which lets it see key presses and control other
apps, and it runs whatever is in `~/.hammerspoon/`. This script only intercepts the three
volume keys and only sends UDP packets to the mixer. Do not load `hs.ipc` unless you need it:
it lets any local process run code inside Hammerspoon.
