# Set up Pi re-signing

The Pi re-signs Distance before the free 7-day profile expires. You plug the iPhone into the Mac once. You never plug it into the Pi.

## 1. Put the app on the phone

1. In Xcode, add your Apple ID under **Xcode → Settings → Accounts**.
2. On the DistanceEstimator target, turn on **Automatically manage signing**, choose your Personal Team, and keep the bundle id `com.tristansamuel.distance`.
3. Unlock the iPhone, plug it into the Mac, and tap **Trust** if the phone asks.
4. On the iPhone, turn on **Settings → Privacy & Security → Developer Mode**.
5. In Xcode, select that iPhone and press Run.
6. If the app will not open, trust the developer certificate under **Settings → General → VPN & Device Management**.
7. In Finder, turn on **Show this iPhone when on Wi-Fi**.

Leave the Distance icon in place. Deleting it deletes the measurements.

## 2. Give the Pi the app

Unlock the iPhone on the same Wi-Fi as the Mac. From this repo:

```bash
bash scripts/setup-resign.sh
```

The Mac reaches the Pi over SSH. If Momentum is already resigning on that Pi, this installer reuses the existing anisette and netmuxd units.

## 3. Let the Pi install it

Unlock the iPhone on the Pi's home Wi-Fi. The Pi checks every 30 minutes. **Update now** in Settings starts the same install. The Tailscale admin page can check the phone, install the stored build, and renew the signature.

## After you change the app

```bash
bash scripts/setup-resign.sh
```

Then leave the phone unlocked on the Pi's home Wi-Fi, or tap **Update now**.
