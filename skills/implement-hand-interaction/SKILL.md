---
name: implement-hand-interaction
description: Use when implementing hand- or finger-based interaction for an Untold Engine spatial game on visionOS — placing/rotating content with pinch and two-hand gestures, or driving continuous gameplay (a tracked hand, a flicking fingertip) from ARKit hand tracking. Not for the overall app lifecycle (see create-spatial-game), physics body configuration (see implement-spatial-physics), or anchoring content to real surfaces (see detect-spatial-surfaces) — this skill owns turning a hand/finger into input, not what that input then does physically or where it's anchored.
version: 0.1.0
---

# Hand and Finger Interaction for Spatial Games

**Read this before writing any interaction code**: Untold Engine exposes exactly two kinds of hand-related input as real, documented engine API — discrete gestures (pinch, tap, two-hand rotate/zoom) for placement and manipulation, and nothing else. There is **no engine API for continuous hand or finger tracking** (no `getHandPose()`, no per-joint query, nothing). Every reference spatial game that needs continuous tracking for actual gameplay (a goalie's gloves, a flicking fingertip) implements it itself, directly against Apple's ARKit, completely separately from the engine's own XR session. Teaching these as the same thing is the most likely way this skill could mislead a developer — keep them clearly separated below.

## Part 1 — Engine-native gestures (real engine API)

Read once per frame, inside `handleInput()` (see `create-spatial-game`):

```swift
let state = InputSystem.shared.xrSpatialInputState   // XRSpatialInputState, real engine type
```

Confirmed fields (`Sources/UntoldEngine/Systems/InputSystem+XR.swift`):

| Field | Meaning |
|---|---|
| `spatialTapActive` | A tap gesture is active this frame. |
| `spatialPinchActive` | A pinch gesture is active this frame. |
| `spatialDragActive` | A pinch-and-drag is active this frame. |
| `spatialPinchDragDelta` | World-space delta for the active pinch-drag. |
| `spatialZoomActive` / `spatialZoomDelta` | Two-hand pinch-zoom gesture and its delta. |
| `spatialRotateActive` / `spatialRotateDeltaRadians` / `spatialRotateAxisWorld` | Two-hand rotate gesture and its delta/axis. |
| `rayOriginWorld` / `rayDirectionWorld` | World-space ray for the active gesture — only valid while a gesture is active; the engine does not provide a continuous gaze/aim ray outside of one. |

Edge-detect a gesture (e.g. "pinch just began") the same way every reference app does — track the previous frame's state yourself:

```swift
let pinchBegan = state.spatialPinchActive && !wasPinching
wasPinching = state.spatialPinchActive
```

For whole-scene two-hand rotate (e.g. letting the player spin a placed board/field), don't hand-roll the math — the engine already has it:

```swift
SpatialManipulationSystem.shared.processAnchoredSceneRotateLifecycle(from: state, sensitivity: 1.0)
// ... and when the gesture ends:
SpatialManipulationSystem.shared.endAnchoredSceneRotate()
```

This is the entire engine-native surface. If what you need is "detect a pinch to confirm placement" or "let the user spin the whole scene with two hands," this is real, documented, and reliable — use it as-is.

## Part 2 — Continuous hand/finger tracking (app-level pattern, not engine API)

If the gameplay needs a hand or finger tracked continuously — not as a discrete gesture, but as a live position driving something every frame (a glove that blocks a ball, a fingertip that flicks one) — this is **application code against raw ARKit**, verified identically in two different reference spatial games (one tracking a whole hand's palm, one tracking a single fingertip). The shape is the same regardless of which joint you track:

1. Run your own `ARKitSession` with a `HandTrackingProvider`, independent of whatever ARKit session the engine's `UntoldEngineXR` is running internally.
2. Each frame, query the latest hand anchor with a small forward prediction (both reference apps use **50ms**) to compensate for the one-frame-old nature of the last anchor update.
3. Keep a short-lived fallback sample (both reference apps use a **150ms** window) from the provider's `anchorUpdates` stream, so a single missed predictive query doesn't make the tracked point vanish for one frame.
4. Read the specific joint you need from `HandAnchor.handSkeleton` (e.g. `.wrist`, `.indexFingerKnuckle`, `.littleFingerKnuckle` for a palm pose; `.indexFingerTip` for a fingertip) and combine `anchor.originFromAnchorTransform * joint.anchorFromJointTransform` to get its ARKit-world-space position.
5. Convert that ARKit-world position into the engine's scene-local space with `SceneRootTransform.shared.visualWorldToSceneLocal(_:)` (real engine API) — ARKit world space and the engine's scene space are not the same thing once the scene has been placed/scaled (see `detect-spatial-surfaces`).
6. Drive a **kinematic** physics proxy entity (or any entity) to that position every frame with ordinary `translateTo`/`rotateTo` — don't try to make ARKit write directly into the engine; always go through an entity.

A complete, verified, self-contained implementation of steps 1–4 (fingertip tracking) is in `references/finger-tracking.swift` — read it before writing your own; it already handles session lifecycle, prediction, and dropout fallback correctly, including the subtle parts (one-shot `HandTrackingProvider` per session start, thread-safety via a lock since ARKit's update stream and the engine's render thread query it from different threads).

### Whole-hand vs. single-finger: the same pattern, different joints

- **Whole-hand** (e.g. a blocking glove): read `.wrist` + two knuckle joints and derive a palm position/orientation from them, rather than a single joint — a single joint doesn't carry useful orientation.
- **Single-finger** (e.g. a flicking fingertip): read `.indexFingerTip` directly — position only, no orientation needed for a point-contact interaction.

Pick based on what the interaction actually needs; don't track more joints than the gameplay uses.

### Feeding tracked input into physics

The standard handoff: the tracked position drives a **kinematic** `RigidBodyComponent` (motion type `.kinematic`), which the physics engine then treats as an unstoppable mover that *can* push dynamic bodies (a ball) but is never itself pushed by them. See `implement-spatial-physics` for how to configure that component, and specifically its note on `JoltWorldSettings.maxKinematicStep`/`.maxKinematicSpeed` — both reference apps using this pattern tune those settings specifically because a tracking dropout-then-recovery can otherwise look like the hand teleported at an unrealistic speed, which a naive kinematic-vs-dynamic collision would read as a huge impact.

## Common mistakes

- **Assuming an engine call exists for continuous tracking.** It doesn't — if you catch yourself searching engine source for `getPalmPose` or similar, stop; go implement Part 2 instead.
- **Mixing ARKit-world and scene-local coordinates.** Always convert through `SceneRootTransform.shared.visualWorldToSceneLocal(_:)` before using a tracked position anywhere the engine expects scene-local coordinates (entity transforms, physics positions).
- **Not handling tracking loss.** A hand leaving the camera's view, or `HandAnchor.isTracked == false`, is normal and frequent — code that assumes a joint position is always available will crash or jitter. Use the fallback-sample pattern, and have a clear "this hand currently has no position" state rather than silently reusing stale data indefinitely.
- **Driving a dynamic (not kinematic) body from tracked input.** A dynamic body is pushed around by physics; a tracked hand should push, not be pushed — use `.kinematic`.
- **Re-deriving the pinch/tap edge-detection or two-hand-rotate math** instead of using `spatialPinchActive`/`SpatialManipulationSystem` — both are already correct and tested; don't reimplement them against raw ARKit gesture data.

## Platform requirement

Hand tracking requires visionOS and a capable ARKit session; this entire skill is visionOS-only (gated the same way the rest of the engine's XR-specific code is — see `CLAUDE.md` §5). Whether your `Info.plist` needs an explicit hand-tracking usage-description entry should be confirmed directly against Apple's current ARKit documentation and your Xcode-generated project's entitlements — this was not independently re-verified against the reference apps' `Info.plist` files as part of this kit, so treat it as something to check, not an assumption this skill vouches for.

## Validate

1. Build and run on an Apple Vision Pro device or simulator with hand tracking available.
2. Confirm discrete gestures (pinch/tap) register reliably and only on the intended transition (not re-firing every frame a pinch is held, unless that's intentional).
3. If using continuous tracking, confirm the tracked point visibly follows the real hand/finger with no perceptible snapping on a brief occlusion, and recovers cleanly when tracking resumes.
4. This pattern is verified against two shipped, Vision-Pro-tested apps; any new combination of joints/gestures you build on top of it has not itself been hardware-tested by this kit — say so if you're unsure rather than imply it inherits that validation automatically.

## Further reading

- `references/finger-tracking.swift` — complete, verified single-finger tracking implementation.
- `docs/API/UsingSpatialInput.md` in the engine repo for the full `XRSpatialInputState`/gesture reference.
