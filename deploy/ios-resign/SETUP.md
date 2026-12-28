# Put Distance on the iPhone

The Mac can install Distance over the cable. The Pi later re-signs it before the free 7-day profile expires. You plug the iPhone into the Mac once. You never plug it into the Pi.

## Already on this phone

Distance `1.0 (1)` is installed as `com.tristansamuel.distance` on the iPhone named tristan. Open the **Distance** icon. Allow Camera and Motion when iOS asks. The first screen is the live camera with yellow Top and Bottom markers.

## 1. Put the app on the phone

Skip this if the Distance icon is already on the home screen and it opens.

1. In Xcode, add your Apple ID under **Xcode → Settings → Accounts**.
2. On the DistanceEstimator target, turn on **Automatically manage signing**, choose team `H37YJZ72LS`, and keep the bundle id `com.tristansamuel.distance`.
3. Unlock the iPhone, plug it into the Mac, and tap **Trust** if the phone asks.
4. On the iPhone, turn on **Settings → Privacy & Security → Developer Mode**. The phone restarts. Confirm it and enter your passcode.
5. In Xcode, select that iPhone (not a simulator) and press Run. From this repo you can also run:

```bash
xcodegen generate
xcodebuild -project DistanceEstimator.xcodeproj -scheme DistanceEstimator -configuration Debug -destination 'id=00008140-001A04100178801C' -allowProvisioningUpdates -derivedDataPath build/DerivedData
xcrun devicectl device install app --device 00008140-001A04100178801C build/DerivedData/Build/Products/Debug-iphoneos/DistanceEstimator.app
xcrun devicectl device process launch --device 00008140-001A04100178801C com.tristansamuel.distance
```

6. If the app will not open, go to **Settings → General → VPN & Device Management**, tap the certificate, and trust it.
7. In Finder, select the iPhone and turn on **Show this iPhone when on Wi-Fi**. Unplug the cable. The phone should still show up in Xcode while it is unlocked on the Mac's Wi-Fi.

Leave the Distance icon in place. Deleting it deletes the measurements.

## First measurement

1. Tap **Set height** and enter the object's real height. A typical interior door is `2.032` m or `6.67` ft.
2. Stand so the whole object is in frame. Hold still.
3. Drag the yellow **Top** marker onto the top edge and **Bottom** onto the floor contact.
4. Read the live distance. The line under it says **Using camera intrinsics** or **Using saved calibration**. If it says the estimate is withheld, the camera has not delivered a focal length yet. Open **Calibrate**, or wait for the next frames.
5. Tap **Save** to keep that reading.

Uncalibrated frames stay unlabeled as precise. Limits are in [LIMITATIONS.md](../../LIMITATIONS.md).

## Live tape check

This check needs a tape and the phone in your hand.

1. Pick an upright object with a known height. A closed interior door is enough.
2. Measure a stand-off with the tape: 3 m from the door, then 6 m.
3. Enter the door height, mark top and bottom, and write down the live estimate and the uncertainty band.
4. The estimate should land near the tape, inside that band. If it is far off, confirm the height unit, keep the markers on the true top and bottom, and repeat **Calibrate** at the taped 3 m stand-off.
5. Geometry tests already recover the same door, paper, meter stick, and refrigerator setups from synthetic projections. The live check is the one that uses this phone's camera.

## 2. Give the Pi the app

Unlock the iPhone on the same Wi-Fi as the Mac. From this repo:

```bash
bash scripts/setup-resign.sh
```

The Mac reaches the Pi over SSH. A Pi sudo dialog appears once. If Distance is not yet configured, the script also asks for the Apple ID used by the free developer team. If Momentum is already resigning on that Pi, this installer reuses the existing anisette and netmuxd units.

The sync site is already on the Pi at `127.0.0.1:5151`. `https://distance.tssamuel.com` still needs a Cloudflare public hostname pointing at `http://127.0.0.1:80` if the hub tile does not open.

## 3. Let the Pi install it

Unlock the iPhone on the Pi's home Wi-Fi and leave it unlocked. The Pi is on `192.168.7.x`. The phone has to be on that network. Tailscale does not count.

The Pi checks every 30 minutes. **Update now** in Settings starts the same install. Keep the phone unlocked. Distance closes when the new version is ready. If iOS asks to find devices on the local network, allow it and tap **Update now** again.

The Tailscale admin page can check the phone, install the stored build, and renew the signature.

## After you change the app

```bash
bash scripts/setup-resign.sh
```

Then leave the phone unlocked on the Pi's home Wi-Fi, or tap **Update now**.

## See the last attempt

On the Pi:

```bash
journalctl -u distance-resign -n 40 --no-pager
```

`installed` means it worked. `not visible` means the phone is not on the Pi's Wi-Fi, or it is asleep. `locked` means unlock it and wait for the next check.
