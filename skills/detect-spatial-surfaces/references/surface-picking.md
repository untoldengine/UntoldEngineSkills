# Surface Picking: Full Verified Pattern

Adapted from a shipped, Vision-Pro-tested Untold Engine spatial game's placement-input handler, trimmed to the surface-picking logic itself.

```swift
private func handleLocatingInput(_ state: XRSpatialInputState) {
    let pinchBegan = state.spatialPinchActive && !wasPinching
    wasPinching = state.spatialPinchActive
    guard pinchBegan else { return }

    guard isFiniteVector(state.rayOriginWorld),
          isFiniteVector(state.rayDirectionWorld),
          simd_length_squared(state.rayDirectionWorld) > 0.0001
    else {
        setGuidance("No aim direction available — try pinching again.")
        return
    }

    // NOTE: maxDistance is intentionally omitted (defaults to unlimited).
    // pickRealSurfacePosition compares its internal local-space distance
    // (scaled by the inverse of SceneRootTransform.scale) directly against
    // maxDistance, which the API documents as real-world meters. With our
    // scene root scaled to 0.01, that local-space distance is ~100x real
    // meters, so any finite maxDistance we pass rejects every real hit.
    // Passing no maxDistance sidesteps the mismatched comparison; the
    // closest-hit selection (distance < bestDistance) is unaffected since
    // both sides of that comparison are consistently in local space.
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
        setGuidance("No surface detected there — look directly at your table and pinch again.")
        return
    }

    SceneRootTransform.shared.position = hit.worldPosition
    phase = .placing
    // The pinch that just confirmed the surface hit often also reads as a
    // tap on the same frame — guard downstream tap handling against
    // double-firing if your state machine advances on tap too.
}
```

## Floor-only variant (no fallback needed — floor is unambiguous)

```swift
private func handleFloorTap(_ state: XRSpatialInputState) {
    guard let hit = pickRealSurfacePosition(
        rayOrigin: state.rayOriginWorld,
        rayDirection: state.rayDirectionWorld,
        filter: .floorOnly
    ) else {
        setGuidance("Look down at the floor and pinch to place.")
        return
    }

    floorY = hit.worldPosition.y
    // Position floor-relative content (e.g. a static floor collider — see
    // implement-spatial-physics) using floorY, rather than moving the whole
    // SceneRootTransform, if only the height matters for this game.
}
```

## Disambiguating an unclassified surface by height

```swift
let hit = pickRealSurfacePosition(
    rayOrigin: state.rayOriginWorld,
    rayDirection: state.rayDirectionWorld,
    filter: .horizontalAny,
    hitYRange: 0.5...1.2   // desk/table height band; ARKit sometimes classifies a desk as .unknown
)
```
