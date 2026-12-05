---
tags: [tanks, visuals]
updated: 2026-12-02
---
# Running Gear

Wheels, suspension and tracks.

- **`Combat.WheelRig` (server):** finds each separate wheel part (named wheel, sprocket, idler, roller or bogie, or shaped like one) and hangs it on a `WheelMotor` Motor6D to Root. It also rigs antennas (`AntennaJoint`) and recoil (`RecoilJoint`).
- **`SPS.TankFX` (client):**
  - Spins wheels from the `Speed` attribute, with working suspension.
  - Link-by-link tracks that follow `TrackProfile` (the side-on track shape recorded by `Tools.TrackProfile`).
  - Exhaust.
- **`Squads.GearKit` + `Tools.GearScan` / `Tools.GearBuild`:** for models whose wheels are baked into one solid mesh. The scan measures every wheel (`Gear` spec on each Track box), and part wheels are built in its place.
- **`Combat.HullRide`:** the hull rides on its tracks. It pitches over crests and rolls, and the wheels swallow small bumps.
- **`Tools.RunningGearBuild`:** film-only running gear. Parts tagged `CutShow` appear and `CutHide` meshes hide in films only. Attributes `WheelC` / `WheelR` mark a spinning wheel.
- **`SPS.TrackMarks`:** track prints and flattened grass.

## Known issue
- **Tanks on `KeepTrack`** (Dec 2026, their link chains came out wrong): Black Prince, Churchill VII, Crocodile, TOG II (track wraps round the hull side), Comet (profile sagged under the wheels). Their own modelled tracks show; they don't animate.
Some non-wheel parts are picked up as wheels and spin, for example on the Sherman TRV ([[Open Work]]). The likely cause is `WheelRig`'s name or shape guess matching hubs, crane drums or spare wheels.

Related: [[Turret and Gun Rig]], [[Recovery ARV]].

[[Home]]
