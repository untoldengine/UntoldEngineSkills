---
name: create-spatial-game
description: Use when bootstrapping a new visionOS spatial game with Untold Engine, or when adding the immersive-space entry point to an existing Untold Engine project — setting up the App/ImmersiveSpace/CompositorLayer scaffolding, constructing UntoldEngineXR, wiring the per-frame update/input callbacks, and establishing the baseline engine configuration a spatial game needs before any gameplay code runs. Not for hand/finger interaction logic (see implement-hand-interaction), physics setup (see implement-spatial-physics), or real-world surface placement (see detect-spatial-surfaces) — this skill owns the shell those plug into.
version: 0.1.0
---

# Bootstrapping a Spatial Game on visionOS

This is the one piece of a spatial game that is **not** optional boilerplate — get it wrong and the app never renders, or renders once and freezes. visionOS spatial games do not use `MTKView` or `NSApplication`/`UIApplication` the way macOS/iOS Untold Engine apps do (see `CLAUDE.md` §5 in the engine repo for why). They drive a SwiftUI `ImmersiveSpace` containing a `CompositorLayer`, and hand that layer to `UntoldEngineXR`, which then owns its own frame loop on a dedicated thread.

This pattern was verified identically across three working, Vision-Pro-tested Untold Engine spatial games (`CoolFutbol`, `ImmersiveGol`, `coolfingersoccer`) — it is not one app's convention, it is *the* pattern. Follow it exactly; don't improvise a different lifecycle shape.

## Prerequisite: start from an Untold Engine visionOS project

If there's no project yet, use the engine's own `untold-new-project` skill (`untoldengine create <Name> --platform visionos`) first. This skill picks up from there — it's what goes inside the generated `App.swift`/`GameScene.swift`, which the base scaffolding leaves mostly empty for visionOS.

## The lifecycle, in order

```
App (SwiftUI)
 └─ WindowGroup              — ordinary 2D window(s): a launcher, debug panels, etc.
 └─ ImmersiveSpace(id:)
     └─ CompositorLayer(configuration: <your CompositorLayerConfiguration>, renderer:)
         inside the renderer closure, in this exact order:
           1. (if using physics) install the physics backend — see implement-spatial-physics.
              Must happen before step 2: the physics registry locks on the first simulated
              substep, which can be driven by the XR system as soon as it exists.
           2. UntoldEngineXR(layerRenderer:) — construct once, guard against double-init.
           3. xr.setImmersionMode(xrImmersionMode: .mixed)  — or .full / .none
           4. construct your GameScene (or equivalent) — do per-entity/scene setup here.
           5. xr.setupCallbacks(gameUpdate:handleInput:) — wire your per-frame hooks.
           6. start a dedicated Thread (qos: .userInteractive) that calls xr.start() then
              the blocking xr.runLoop(). This thread is NOT MainActor — see "Concurrency"
              below before touching engine/game state from inside these callbacks.
     retain the UntoldEngineXR instance, the GameScene, and the Thread somewhere that
     outlives the renderer closure (a small holder singleton is the simplest way) — if any
     of the three deallocates, the app goes black or the frame loop stops silently.
```

Reference the full, verified pattern in `references/lifecycle-pattern.md` — it's lifted from a working app's actual bootstrap code with only app-specific UI trimmed out, not reconstructed from memory.

### `CompositorLayerConfiguration`

A minimal, working configuration (used identically across all three reference apps):

```swift
struct UntoldEngineConfiguration: CompositorLayerConfiguration {
    func makeConfiguration(capabilities: LayerRenderer.Capabilities,
                           configuration: inout LayerRenderer.Configuration) {
        configuration.layout = .dedicated
        configuration.isFoveationEnabled = false
        configuration.colorFormat = .bgra8Unorm_srgb
    }
}
```

Don't invent other `LayerRenderer.Configuration` fields without checking Apple's `CompositorServices` documentation directly — this skill only vouches for the fields shown above, which is what every verified reference app actually sets.

## Baseline engine configuration

Once `GameScene` exists (construction happens on the main actor, inside the `CompositorLayer` renderer closure — see Concurrency below), set up the engine-wide switches a spatial game needs before loading any content:

```swift
gameMode = true
InputSystem.shared.registerXREvents()
InputSystem.shared.setXRSpatialPickingBackendPreference(.octreeGPUPreferred)
InputSystem.shared.setXRTwoHandRotateAxisMode(.dynamicSnapped)
setRendering(.antiAliasing(.msaa))               // other .setRendering(...) calls as needed
AnimationSystem.shared.isEnabled = true          // only if the game uses animated characters
ScenePluginSystem.discoverInApp()                // only if the project uses code components
ScenePluginSystem.install()
ScenePluginSystem.startPlayMode()
setSceneReady(false)                             // gate rendering/physics until content is in
```

All of these are real, current engine functions (`Sources/UntoldEngine/Systems/InputSystem.swift`, `RegistrationSystem.swift`, `Animation/AnimationSystem.swift`) — verified against source, not assumed. Omit `ScenePluginSystem`/`AnimationSystem` lines your game doesn't need; don't call them speculatively.

## Loading scene content

Spatial games built this way load an authored `.untoldscene` asynchronously, then look up the entities they need to drive by name — they do not hand-build the whole scene graph in Swift:

```swift
loadUntoldScene(named: "MyScene") { success in
    guard success else { setSceneReady(false); return }
    let ball = findEntity(name: "Ball")
    // attach gameplay components, read starting transforms, etc.
    setSceneReady(true)
}
```

`findEntity(name:)` and `loadUntoldScene(named:completion:)` are real, current `RegistrationSystem.swift` functions. For how to author and export that `.untoldscene`/`.untold` content in the first place, see the engine's own `untold-asset-pipeline` skill — this skill doesn't duplicate that.

## Concurrency: a real constraint, not a style choice

`GameScene` (or whatever type owns your runtime state) is constructed on the main actor — the `CompositorLayer` renderer closure runs there. But `xr.runLoop()` drives `gameUpdate`/`handleInput` from the **dedicated render thread**, not the main actor. Every working reference app marks its scene type `@unchecked Sendable` and guards any state shared between SwiftUI-side code (buttons, window UI) and the frame-thread callbacks with an explicit lock (`NSLock`/`OSAllocatedUnfairLock`), not Swift structured concurrency. If you need the UI to affect gameplay (a "Start" button, a settings toggle), write to a lock-protected field and have `update(deltaTime:)` read it — don't call into `GameScene` directly from a SwiftUI action without synchronization.

## Per-frame structure

Two callbacks, both invoked from the render thread every frame:

- `handleInput()` — read `InputSystem.shared.xrSpatialInputState` and dispatch placement/gesture/UI-adjacent logic. (Full detail: `implement-hand-interaction`.)
- `update(deltaTime:)` — advance gameplay/animation/physics-adjacent state. For state-machine timers (e.g. a shot clock), reference apps sometimes use `ProcessInfo.processInfo.systemUptime` instead of accumulating `deltaTime`, specifically to stay correct across frame hitches — consider this if a timer needs wall-clock accuracy rather than frame-accumulated time.

For complex gameplay, consider `registerCustomSystem(_:)` (`Sources/UntoldEngine/ECS/Scenes.swift`) to split logic into independent per-frame systems rather than growing one giant `update(deltaTime:)` — one reference app runs nine such systems (team AI, ball physics assist, match state, etc.) registered this way instead of inline in `update`.

## Common mistakes

- **Constructing `UntoldEngineXR` before installing the physics backend.** Install physics first if the game uses it — see `implement-spatial-physics`.
- **Not retaining the XR object/thread/scene.** If nothing holds a strong reference once the renderer closure returns, ARC frees them and the app silently stops rendering or crashes. Use a holder singleton (shown in `references/lifecycle-pattern.md`).
- **Double-constructing `UntoldEngineXR`.** The renderer closure can run more than once; guard with a nil-check on your holder before constructing again.
- **Touching `GameScene` state from SwiftUI code without the lock** used by the render-thread callbacks — a data race that may work in testing and fail under load.
- **Calling `setSceneReady(true)` before content actually exists.** Every reference app starts `false` and only flips it true inside the scene-load completion handler (or, for placement-gated games, after the user has placed the content — see `detect-spatial-surfaces`).

## Validate

1. `swift build` the project.
2. Run on an Apple Vision Pro device or simulator; confirm the immersive space opens without a black screen or crash, and that moving/looking around doesn't freeze the frame loop.
3. If you added a "Start"-style button, confirm it actually reaches the running `GameScene` (no silent no-op from a missed lock or a nil holder reference).

This skill's lifecycle pattern is verified against three shipped, Vision-Pro-tested apps. It has **not** been independently re-tested on hardware by this kit — treat "builds and runs in the simulator" as the bar this skill itself can validate, and hardware behavior as inherited confidence from the reference apps, not a fresh guarantee.

## Further reading

- `references/lifecycle-pattern.md` — the full verified bootstrap, lightly trimmed of app-specific UI.
- Engine `CLAUDE.md` §5 (Platform-Specific Considerations) and §7 (Common Pitfalls) for how this fits the rest of the engine's visionOS story.
- `docs/API/UsingXRImmersionMode.md`, `docs/Onboarding/BuildingYourFirstVisionProScene.md` in the engine repo.
