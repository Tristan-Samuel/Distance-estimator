# Limitations

Distance estimates how far away an upright object is. It is a measurement aid, not a survey instrument.

## What the number means

The live camera path uses calibrated or device-reported intrinsics, the marked top and bottom, and gravity from Core Motion:

`D = H / (tan θ_top − tan θ_bottom)`

That identity holds when the object is vertical, the two marks sit on the true top and bottom, and the angles are elevations above the horizon. Camera height cancels out. Phone tilt is handled by measuring elevation against gravity, not against the screen.

## When the estimate is withheld

- No object height has been entered.
- AVFoundation has not delivered a camera intrinsic matrix, and calibration mode has not stored one.
- The markers are too close, or the angles do not span a usable range.

The app does not invent a focal length from a marketing field-of-view number, and it does not present an uncalibrated guess as a precise distance.

## What throws the number off

- The object is leaning, or the marks are not on the true top and bottom.
- The phone is moving, or gravity has not settled.
- Lens zoom, a different lens, or a cropped capture that does not match the buffer. The pinch control only magnifies the preview. Markers are converted back to the full frame, so the saved focal length stays valid.
- A wrong height, including mixing feet and meters.
- A person who is not standing straight, or a door that is not fully in frame.
- Close range, where a small pixel error becomes a large distance error. The uncertainty band grows as the angular span shrinks.

Uncertainty is a first-order band from height error, marker pixels, focal length, and gravity. It is not a guarantee.

## Manual calculator

The similar-triangles form `D = f × H / h` assumes a level camera and the same unit for `f` and `h`. The elevation form is the same upright-object identity as the camera path.

## Calibration

Calibration mode solves a focal length from a known height and a taped distance. Repeat it after changing lens or resolution. The preview loupe does not change that focal length. Device intrinsics are preferred when AVFoundation supplies them.

## Field checks

The geometry tests recover tape distances from synthetic projections of measured setups: a 2.032 m door at 3 m and 6 m, letter paper at 1.2 m, a meter stick at 2.5 m, and a refrigerator at 4.5 m. A live check still needs a tape on the phone that will be used. The procedure is in [deploy/ios-resign/SETUP.md](deploy/ios-resign/SETUP.md).
