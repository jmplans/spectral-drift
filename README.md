# Spectral Drift

Spectral Drift is a music visualizer for the Omarchy top bar. Open the record icon to watch your desktop audio turn into expanding rings, sunset waves, or drifting particles. Each effect leaves trails that soften and fade as new sounds come in.

![Spectral Drift running on Omarchy](preview.png)

## Install

Spectral Drift runs in Omarchy Shell. Desktop audio capture needs `python3`, `pactl`, and `parec`, and a PulseAudio-compatible playback server such as PipeWire with `pipewire-pulse`. On Arch, the `libpulse` package provides `pactl` and `parec`.

Install and enable Spectral Drift directly from GitHub:

```bash
omarchy plugin add https://github.com/jmplans/spectral-drift.git --enable
```

### Install from a local clone

From the repository directory, run:

```bash
plugin_dir="$HOME/.config/omarchy/plugins/jmplans.spectral-drift"
install -d "$plugin_dir/i18n"
install -m 644 BarWidget.qml Tunnel.qml manifest.json spectrum.py LICENSE "$plugin_dir/"
install -m 644 i18n/en.json "$plugin_dir/i18n/"
omarchy plugin validate "$plugin_dir"
omarchy-shell shell reloadPlugins
omarchy bar put jmplans.spectral-drift --section right
```

## Uninstall

To disable Spectral Drift:

    omarchy plugin disable jmplans.spectral-drift

To remove it completely:

    omarchy plugin remove jmplans.spectral-drift

## Controls

| Action | Control |
| --- | --- |
| Open the applet | Left-click the record icon on the right side of the bar |
| Change effects | Click **Effect cycle** or press **Space** |
| Detach into a tiled window | Click **Detach window** or press **D** in the applet |
| Reattach to the bar | Click **Return to bar** or press **D** in the tiled window |
| Enter full screen | Click **Fullscreen**, press **F** in the applet, or right-click the record icon |
| Exit full screen | Press **Esc** or click **Exit fullscreen** |

Detaching and reattaching preserve your selected effect. Full screen returns to whichever view you opened it from. Full screen keeps the display awake and pauses automatic locking while it is visible. Exiting full screen releases the idle inhibitor, and manual locking works as usual.

## Effects

| Effect | What you’ll see |
| --- | --- |
| **Tunnel** | Fresh spectrum rings appear at the center. Older rings expand, blur, and fade as bass hits send shockwaves outward. |
| **Clouds** | Two spectrum waves drift up and down from the horizon, blending into layers of gold, coral, and violet. |
| **Aurora** | Bass lifts the curtains, mids shape the folds, and highs send thin streaks through the glow. |
| **Bioluminescence** | Bass ripples through a field of drifting particles. Mids light up clusters, and highs leave short blue tails. |
| **Gravity Well** | Bass stretches the orbits around a dark core. Particles spiral back inward as the hit fades, and treble throws off sparks. |
| **Christmas Snow** | Snow falls past moonlit pines and reflects their warm lights. Strong beats send in gusts, and louder passages drive the snow faster and farther sideways. |
| **Rain on Glass** | Droplets gather and slide down the pane, leaving fading trails and bending blurred patches of color. Changes across bass, mids, and treble send more drops down the pane. |

## Audio and rendering

Spectral Drift starts listening to desktop audio when you open it. It reads the monitor of the default playback output and waits for sound. The local Python helper converts playback into 48 frequency bands and passes those levels to the visualizer. It uses your playback stream and makes no network requests. If you change your default output, close and reopen Spectral Drift to reconnect.

Full screen renders at 45% of the viewport width and height, with a maximum canvas size of 800 × 450, then scales up to fill the display. The applet renders at its own size.

## License

Spectral Drift is available under the [MIT License](LICENSE).
