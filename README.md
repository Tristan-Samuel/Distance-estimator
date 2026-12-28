# Distance

Point the iPhone at an upright object of known height, drag the top and bottom markers, and read a live distance from calibrated camera intrinsics and the phone's orientation.

The camera path uses `D = H / (tan θ_top − tan θ_bottom)`. Uncalibrated frames stay unlabeled as precise. Limits are in [LIMITATIONS.md](LIMITATIONS.md).

## Run it

```bash
cd Packages/DistanceGeometry && swift test
python3 -m venv .venv
.venv/bin/pip install -r requirements.txt
cd server && ../.venv/bin/pytest
cd ..
xcodegen generate
open DistanceEstimator.xcodeproj
```

On the iPhone: enter the object height, allow Camera and Motion, then drag the yellow markers. Pinch, or tap the zoom chip, to place them. That zoom does not change the calibrated frame. Settings switches meters and feet, signs in, and runs **Update now**.

Distance is already on the paired iPhone as `com.tristansamuel.distance`. Open the **Distance** icon, allow Camera and Motion, tap **Set height**, and drag the markers. Cable install, first measurement, and the live tape check are in [deploy/ios-resign/SETUP.md](deploy/ios-resign/SETUP.md).

## What it does

- Live camera estimate with draggable markers and an uncertainty band.
- Pinch or tap the zoom chip to magnify the preview. The distance still uses the full camera frame.
- Uses AVFoundation camera intrinsics when the session delivers them.
- Calibration mode solves a focal length from a known height and a taped distance.
- Manual similar-triangles calculator, including the two-angle form.
- Metric and imperial units.
- Local-first storage. Signing in with tssamuel.com syncs measurements, calibrations, settings, and the event log. Newer `updatedAt` wins.

## Phone updates

Same path as Momentum. The Mac builds a signed IPA. The Pi re-signs and installs it over the existing `com.tristansamuel.distance` app. Settings → **Update now** asks `tristan-pi.local:8766`. The Tailscale admin page can check the phone, install that build, and renew the 7-day signature.

```bash
bash scripts/setup-resign.sh
```

The phone has to be unlocked on the home Wi-Fi. **Update now** only reaches the Pi. The install starts after `bash scripts/setup-resign.sh` has stored the IPA and the Apple ID. Details: [deploy/ios-resign/SETUP.md](deploy/ios-resign/SETUP.md).

## Server

Gunicorn binds `127.0.0.1:5151`. Sign-in goes through login.tssamuel.com. Production reads `/etc/distance.env`. pi-admin installs this app as the `distance` unit after **Update this page**.

```bash
cd server && ../.venv/bin/gunicorn -c gunicorn.conf.py wsgi:app
```

`https://distance.tssamuel.com` needs a Cloudflare hostname if the hub tile 530s. Set `DISTANCE_ADMIN_EMAILS` in `/etc/distance.env` before `/admin` will open.
