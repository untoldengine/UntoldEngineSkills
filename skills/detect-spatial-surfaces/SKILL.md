---
name: detect-spatial-surfaces
description: Use when a spatial game needs to place or spawn content on a real-world surface — the player looks at their table or floor and taps to make something appear there, a game board/field snaps to a tabletop, or content anchors to the floor. Covers Untold Engine's ARKit-based real-world surface detection (table, floor, or wall) through pickRealSurfacePosition. Trigger phrases include "tap to place," "look at my table/floor and tap to spawn," "appear where I'm looking/pointing," "put the game on a surface," "anchor to the floor/table," and "detect a table/floor/wall." Not for the app lifecycle (see create-spatial-game), how a hand/finger gesture itself is read (see implement-hand-interaction), or physics body setup (see implement-spatial-physics) — this skill owns finding and anchoring to a real surface, not what gesture confirmed it or what collides with it afterward.
version: 0.1.0
---

# Real-World Surface Detection

Untold Engine wraps ARKit plane detection as a first-class system — you call one function, you don't talk to `ARPlaneAnchor`/`PlaneDetectionProvider` directly for this. Every reference spatial game analyzed for this kit uses exactly the same function, with the same fallback-chain shape, to place its content on a real table or floor.

## The core function

```swift
public func pickRealSurfacePosition(
    rayOrigin: simd_float3,
    rayDirection: simd_float3,
    filter: RealSurfaceFilter = .any,
    hitYRange: ClosedRange<Float>? = nil,
    maxDistance: Float = .greatestFiniteMagnitude
) -> RealSurfaceHit?
```

Real, current (`Sources/UntoldEngine/Systems/RealSurfacePickingSystem.swift`). Cast a ray against ARKit-detected real-world planes; get back the closest matching hit, or `nil`.

- `rayOrigin`/`rayDirection` — almost always `state.rayOriginWorld`/`state.rayDirectionWorld` from `XRSpatialInputState` during an active pinch or tap (see `implement-hand-interaction`) — the engine only provides this ray while a gesture is active, not as a continuous gaze ray.
- `filter: RealSurfaceFilter` — which plane alignments/classifications to consider. Real statics: `.floorOnly`, `.tableOnly`, `.wallOnly`, `.horizontalAny`, `.verticalAny`, `.any`.
- `hitYRange` — optional world-space Y bracket. Useful when ARKit hasn't classified a surface yet (a desk can read as `.unknown` instead of `.table`) — bracket by physical height instead of relying on classification, e.g. `0.5...1.2` for desk height, `(-0.2)...0.2` for the floor.
- `maxDistance` — **read the pitfall below before setting this to anything other than the default.**
- Returns `RealSurfaceHit`: `worldPosition`, `surfaceKind` (`RealSurfaceKind`: `.floor`/`.table`/`.wall`), `distance`, `planeNormal`/`surfaceNormal`.

## The fallback-chain pattern

Every reference app tries a specific surface kind first, then broadens if nothing matched — this is the idiomatic way to call this function, not a one-off technique:

```swift
let hit = pickRealSurfacePosition(
    rayOrigin: state.rayOriginWorld,
    rayDirection: state.rayDirectionWorld,
    filter: .tableOnly
) ?? pickRealSurfacePosition(
    rayOrigin: state.rayOriginWorld,
    rayDirection: state.rayDirectionWorld,
    filter: .horizontalAny
) ?? pickRealSurfacePosition(
    rayOrigin: state.rayOriginWorld,
    rayDirection: state.rayDirectionWorld,
    filter: .any
)

guard let hit else {
    // Tell the player what to do, don't fail silently.
    setGuidance("No surface detected there — look directly at your table and pinch again.")
    return
}
```

Use `.floorOnly` as the first/only filter for a floor-anchored game; use `.tableOnly → .horizontalAny → .any` for a tabletop game. **Wall detection (`.wallOnly`/`.verticalAny`) is real, current engine API** — confirmed directly against source — but no reference app in this kit actually uses it for gameplay. Treat it as supported-but-not-battle-tested-in-a-shipped-app, and say so if you use it, rather than implying it carries the same verified confidence as floor/table detection.

## Anchoring content to the hit

```swift
SceneRootTransform.shared.position = hit.worldPosition
```

`SceneRootTransform.shared` (real, `Sources/UntoldEngine/Systems/SceneRootTransform.swift`) repositions the whole scene's visual root to the detected surface — this is how every reference app anchors a field/stadium/board to a real table or floor. `SceneRootTransform.shared.reset()` clears it back to identity (e.g. when restarting placement). This is a one-shot anchor in every reference app — see "What's not demonstrated" below for what that means for ongoing tracking.

## The `maxDistance` pitfall — read this before touching that parameter

`pickRealSurfacePosition` compares `maxDistance` against an **internal local-space distance**, which is scaled by the inverse of `SceneRootTransform.scale`. If your scene root is scaled down for tabletop placement (e.g. `0.01`), that internal distance ends up roughly 100x the real-world distance in meters — so any finite `maxDistance` you pass will reject every real hit. One reference app's own code comment, verified directly:

> `maxDistance` is intentionally omitted (defaults to unlimited). `pickRealSurfacePosition` compares its internal local-space distance (scaled by the inverse of `SceneRootTransform.scale`) directly against `maxDistance`, which the API documents as real-world meters. With a scene root scaled to 0.01, that local-space distance is ~100x real meters, so any finite `maxDistance` passed rejects every real hit. Omitting it sidesteps the mismatched comparison; closest-hit selection is unaffected since both sides of that comparison are consistently in local space.

**Just omit `maxDistance` entirely unless your scene root stays at scale `1.0`.** If you do need a distance cap at non-unit scale, you'd need to pre-scale it yourself by `1 / SceneRootTransform.shared.scale` — not verified in any reference app, so treat that workaround as unverified if you go that route.

## What's demonstrated vs. what's supported-but-unverified

Be explicit about this distinction when writing code or explaining it to a developer — don't blur the two:

| Capability | Status |
|---|---|
| Floor detection, one-shot placement | **Demonstrated** (ImmersiveGol) |
| Table detection with fallback chain, one-shot placement | **Demonstrated** (CoolFutbol, coolfingersoccer) |
| Wall detection (`.wallOnly`) | Real engine API, **not used by any reference app** |
| Using walls as gameplay boundaries | Not demonstrated by any reference app — would need to be built from `.wallOnly` picking plus your own boundary logic |
| Collision geometry matching real surface geometry (true scene reconstruction) | **Not demonstrated.** No reference app creates a collider matching the actual detected plane mesh — they only use the pick's `worldPosition` to anchor `SceneRootTransform`, then place their own (flat, hand-authored) static collider at that height. If you need a surface to actually collide correctly, place a `.box`/plane `ColliderComponent` (see `implement-spatial-physics`) sized and oriented from the hit's `worldPosition`/`planeNormal` — a reasonable extrapolation of verified primitives, not a demonstrated pattern itself. |
| Reacting to surface updates/removals after initial placement | **Not demonstrated.** Every reference app picks once, at placement time, and never re-queries. The engine *does* maintain a live, continuously-updated plane set internally (`RealSurfacePlaneStore.shared`, fed by ARKit anchor updates inside `UntoldEngineXR`) — `pickRealSurfacePosition` always reads current data if you call it again. Re-picking periodically (e.g. once per second, or on a user-triggered "recalibrate" action) is a reasonable, primitive-backed extension — but has no working-app precedent to point to. |

## Common mistakes

- **Setting `maxDistance` while the scene is scaled down.** See the pitfall above — this silently rejects every hit, with no error, which is a confusing failure mode to debug blind.
- **Not providing a fallback chain.** A single `filter` with no broadening fails whenever ARKit hasn't classified the surface the way you expected.
- **Assuming a continuous aim ray.** `rayOriginWorld`/`rayDirectionWorld` are only valid during an active gesture — don't call this outside a pinch/tap handler expecting a live ray.
- **Presenting wall detection or reconstruction-based collision as tested patterns.** They're real primitives; say so plainly, don't imply hardware validation that doesn't exist.
- **Silent failure on no hit.** Always give the player feedback ("look at your table and try again") — a `nil` result is routine (not an error), and silently doing nothing reads as a bug.

## Validate

1. Build and run on an Apple Vision Pro device or simulator in a room with a real table (or floor) with reasonable ARKit plane detection conditions (adequate lighting, textured surface — a glass or uniformly dark table detects poorly, which is an ARKit/hardware limitation, not an engine bug).
2. Confirm the fallback chain actually broadens correctly — test on a surface ARKit might classify as `.unknown` to confirm `.horizontalAny`/`.any` still succeeds.
3. Confirm placement doesn't silently fail at non-default scene scale (the `maxDistance` pitfall).
4. The floor/table detection pattern itself is verified against three shipped, Vision-Pro-tested apps. Wall detection and anything built on the "not demonstrated" row above has not been hardware-tested by this kit — say so rather than imply otherwise.

## Further reading

- `references/surface-picking.md` — the full fallback-chain pattern with the `maxDistance` comment preserved verbatim.
- Engine `docs/API/UsingSpatialInput.md`, `CLAUDE.md` §5 in the engine repo.
