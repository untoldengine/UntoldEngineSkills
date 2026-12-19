---
name: implement-follow-camera
description: Use when a camera needs to follow a moving subject every frame — a third-person chase camera, or one that follows a primary subject while keeping a secondary object of interest (a thrown ball, a tracked target) in frame by pulling back as they separate. Triggers on "follow camera", "third-person camera", "camera that tracks the player", "keep the ball in frame", "camera flies away" / "camera clips through the player". Not for the raw camera API itself (see untold-entity-scene §7 for createGameCamera/cameraLookAt/cameraFollow), one-shot camera placement, or scripted cinematic paths (see untold-entity-scene's startCameraPath) — this skill owns the per-frame follow pattern built on top of that API, not the API itself.
version: 0.1.0
---

# Follow Camera (Single or Dual Subject)

**`cameraFollow`/`cameraFollowLocal` reposition the camera but do not reorient it.** Both are real engine API (`Sources/UntoldEngine/Systems/CameraSystem.swift`) and move the camera's position to track a target plus an offset — but neither one calls `cameraLookAt` internally, so the camera keeps whatever rotation it already had. If you need the camera to also keep *looking at* something while it follows (almost always true for a chase camera), call `cameraLookAt` yourself every frame instead of expecting `cameraFollow` to handle both — this is the single most common point of confusion building this pattern.

## 1. The basic single-subject follow

Every frame (in `handleInput()` or your per-frame update):

```swift
let camera = findGameCamera()
let eye = subjectPosition + followDirection * followDistance   // followDirection: a fixed, normalized back-and-up vector
cameraLookAt(entityId: camera, eye: eye, target: subjectPosition + simd_float3(0, 1, 0), up: simd_float3(0, 1, 0))
```

`followDirection` fixed in world space (not derived from the subject's own facing) reads as a standard trailing third-person camera — it doesn't spin around behind the subject as they turn, which is usually the desired feel for this kind of camera. If you want the camera to orbit to stay behind a turning subject instead, see `cameraOrbitTarget`/`orbitCameraAround` in `untold-entity-scene` §7 — that's a different, already-documented pattern, not something to hand-roll here.

## 2. Two subjects — a primary to follow, a secondary to keep in frame

This is the harder, more useful version: a primary subject the camera should center on, and a secondary object of interest (something thrown, kicked, chased) that should stay visible even as it moves away from the primary. Scale the follow distance by how far apart they are, and bias the look-at point toward the primary without ignoring the secondary entirely:

```swift
let separation = simd_length(simd_float3(secondaryPosition.x - primaryPosition.x, 0, secondaryPosition.z - primaryPosition.z))
let distance = min(maxDistance, minDistance + separation * distanceGrowthRate)   // e.g. min 8, max 16, rate 0.6

let eye = primaryPosition + followDirection * distance
let lookAtTarget = (primaryPosition * 0.7 + secondaryPosition * 0.3) + simd_float3(0, 1, 0)

cameraLookAt(entityId: camera, eye: eye, target: lookAtTarget, up: simd_float3(0, 1, 0))
```

Three deliberate choices here, each fixing a specific bad camera behavior if omitted:

- **`distance` scales continuously with `separation`**, not a hard switch at some threshold — a hard switch produces a visible pop the instant the secondary object crosses whatever radius you picked. A continuous function (even a simple linear one, clamped) reads as the camera smoothly pulling back, not jumping.
- **`distance` is clamped at both ends** (`min`/`maxDistance`). Without the upper clamp, a fast-moving secondary object (something sprinted or thrown far) pulls the camera arbitrarily far away as separation grows unbounded — "the camera flew away" is almost always a missing `min(maxDistance, ...)`.
- **The look-at target is a weighted blend, not either position alone.** Weighting toward the primary (e.g. 70/30) keeps it the clear visual subject while still nudging the frame toward the secondary — using the primary's position alone ignores the secondary entirely (defeating the point); using the secondary's alone makes the primary feel like it's not actually what the camera is following.

## Common mistakes

- **Expecting `cameraFollow`/`cameraFollowLocal` to also reorient the camera.** They only reposition it — call `cameraLookAt` yourself every frame if the camera needs to keep looking at something while following.
- **Snapping `distance` at a radius boundary instead of scaling continuously.** Produces a visible pop/jump cut exactly when the secondary object crosses that radius.
- **No upper clamp on follow distance.** A fast-moving tracked object pulls the camera arbitrarily far away — always clamp with `min(maxDistance, ...)`.
- **Using the raw, unclamped separation distance directly as the follow distance** instead of `minDistance + separation * rate` — the camera ends up uncomfortably close when the two subjects are near each other, with no base distance.
- **Looking at only one of the two subjects instead of a blend.** Either makes the "kept in frame" object not actually framed well, or makes the primary subject feel secondary.

## Validate

1. `swift build`, then run.
2. Move the primary subject around and confirm the camera tracks it smoothly from a consistent trailing angle.
3. If using the dual-subject pattern, move the secondary object away from the primary and confirm the camera smoothly pulls back (no visible pop) and both stay in frame up to the configured max distance.
4. Confirm the camera never flies off to an extreme distance regardless of how far the secondary object travels — if it does, check for a missing `min(maxDistance, ...)` clamp.
5. Confirm the primary subject stays visually central/dominant in frame even while the camera is adjusting for the secondary.

## Further reading

- `references/follow-camera.swift` — complete, generalized implementation of both the single- and dual-subject patterns above.
- `untold-entity-scene` §7 for the raw camera API this pattern is built on (`cameraLookAt`, `cameraFollow`, `cameraOrbitTarget`, `startCameraPath`), and for one-shot/scripted camera work this skill doesn't cover.
