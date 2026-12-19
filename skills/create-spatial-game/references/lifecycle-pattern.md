# Verified Spatial Game Lifecycle

This is the bootstrap pattern from a working, Vision-Pro-tested Untold Engine spatial game, with app-specific UI (stats panels, placement-guide windows, button labels) removed and identifiers genericized. The structural shape — the order of calls inside the `CompositorLayer` renderer closure, the holder singleton, the dedicated render thread — is unchanged from the source app. It matched, call-for-call, the same pattern in the two other reference apps analyzed for this kit.

```swift
import SwiftUI
import CompositorServices
import UntoldEngineXR

// Keeps the XR system, game scene, and render thread alive. Without this,
// nothing outside the renderer closure holds a strong reference, and ARC
// frees them as soon as the closure returns — the app goes black.
final class XRHolder {
    static let shared = XRHolder()
    var xr: UntoldEngineXR?
    var renderThread: Thread?
    var gameScene: GameScene?
}

struct UntoldEngineConfiguration: CompositorLayerConfiguration {
    func makeConfiguration(capabilities: LayerRenderer.Capabilities,
                           configuration: inout LayerRenderer.Configuration) {
        configuration.layout = .dedicated
        configuration.isFoveationEnabled = false
        configuration.colorFormat = .bgra8Unorm_srgb
    }
}

@main
struct MyGameApp: App {
    @State private var immersionStyle: ImmersionStyle = .mixed

    var body: some Scene {
        WindowGroup {
            // Your 2D launcher UI — a "Start Experience" button that calls
            // openImmersiveSpace(id: "ImmersiveSpace") is the minimum needed.
            ContentView()
        }

        ImmersiveSpace(id: "ImmersiveSpace") {
            CompositorLayer(configuration: UntoldEngineConfiguration(), renderer: { layerRenderer in

                guard XRHolder.shared.xr == nil else {
                    // The renderer closure can run again; don't double-construct.
                    print("⚠️ XR system already initialized")
                    return
                }

                // 1. Physics FIRST if this game uses it. installPhysics() is this
                //    game's own static helper — see the implement-spatial-physics
                //    skill for what it actually does. Must complete before step 2:
                //    the physics registry locks on the first simulated substep.
                guard let physics = GameScene.installPhysics() else {
                    print("❌ Failed to install physics backend!")
                    return
                }

                // 2. Construct the XR runtime from the layer renderer CompositorServices handed us.
                guard let xr = UntoldEngineXR(layerRenderer: layerRenderer) else {
                    print("❌ Failed to initialize UntoldEngineXR!")
                    return
                }
                XRHolder.shared.xr = xr

                // 3. Immersion mode: .mixed for passthrough-and-virtual-content games.
                xr.setImmersionMode(xrImmersionMode: .mixed)

                // 4. Construct the game scene — engine configuration, asset-path
                //    setup, and initial (usually empty, placement-gated) state.
                let gameScene = GameScene(physics: physics)
                XRHolder.shared.gameScene = gameScene

                // 5. Wire the per-frame callbacks the XR runtime will call from its
                //    own render thread, not the main actor.
                xr.setupCallbacks(
                    gameUpdate: { deltaTime in
                        gameScene.update(deltaTime: deltaTime)
                    },
                    handleInput: {
                        gameScene.handleInput()
                    }
                )

                // 6. Start the dedicated render thread. xr.runLoop() blocks for the
                //    life of the app — this must not run on the main actor.
                let renderThread = Thread {
                    xr.start()
                    xr.runLoop()
                }
                renderThread.name = "XR Render Thread"
                renderThread.qualityOfService = .userInteractive
                XRHolder.shared.renderThread = renderThread
                renderThread.start()
            })
        }
        .immersionStyle(selection: $immersionStyle, in: .mixed)
    }
}
```

## Why `@unchecked Sendable` and a lock, not actors

`GameScene` is constructed on the main actor (the renderer closure runs there), but `update`/`handleInput` run on `renderThread`, a plain `Thread`, not an actor-isolated context. Every reference app marks its scene type `@unchecked Sendable` and protects any state a SwiftUI action might touch (a pause/reset button, a settings change) with an explicit lock:

```swift
final class GameScene: @unchecked Sendable {
    private let stateLock = NSLock()
    private var pendingResetRequest = false

    // Called from a SwiftUI button action (main actor):
    func requestReset() {
        stateLock.withLock { pendingResetRequest = true }
    }

    // Called from the render thread inside update(deltaTime:):
    private func consumePendingReset() -> Bool {
        stateLock.withLock {
            defer { pendingResetRequest = false }
            return pendingResetRequest
        }
    }
}
```

This is the only cross-thread communication mechanism verified across the reference apps — don't substitute `@MainActor` isolation on `GameScene` itself (the render thread isn't the main actor, so that would just force a thread hop you don't want on your real-time path) or an `AsyncStream`/`actor` redesign unless you've verified it against the engine's actual threading model first.
