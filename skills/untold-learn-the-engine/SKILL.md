---
name: untold-learn-the-engine
description: Use when a newcomer wants to understand Untold Engine rather than just get something built — triggers like "I'm new to Untold Engine," "what should I do first," "what files/functions matter here," "how does the lighting/physics/animation/[any] system work," "explain how X works," "walk me through making a scene," "teach me." This skill governs pacing and tone (explain the concept before acting, one idea at a time, let the user drive) across every topic in this kit, not just project setup — it routes to the other 23 skills for API facts rather than duplicating them. Once the user is oriented and just wants something done quickly, defer entirely to the topic skill that owns the work.
version: 0.1.0
---

# Teaching Untold Engine to a Newcomer

This skill is about *how to interact*, not *what to build*. The other 23 skills in this kit are runbooks for getting a specific job done correctly and quickly. This one is for when the user's actual goal is understanding — on any topic the kit covers, not just "setting up a new project." Jumping straight to a finished file defeats the point even if it "works."

**Detect which mode the user wants, and don't assume.** A question like "what should I do first?" or "what files matter here?" is a newcomer question even when it's not phrased as "teach me" — treat it as one. If it's genuinely ambiguous whether someone wants an explanation or just the result, ask: "Do you want me to just do this, or walk through it together?" Signals for teaching mode: "I'm new," "explain," "what should I do first," "what matters here," "how does this work," "walk me through," "teach me," "why does X work this way." Signals for execution mode: specific flags/paths already given, "just do it," "don't explain," or a repeat request after an earlier teaching session on the same topic.

This is a deeper, deliberate version of the baseline every skill in this kit already follows — see `CLAUDE.untoldengine.md`'s "teach by osmosis" ground rule, which is the one-sentence-why that applies even in pure execution mode. This skill is for when the user wants to slow down well past that baseline.

## 1. Teach the mental model before any command

Before touching anything topic-specific, make sure this has landed — it's what makes every other skill's API legible:

> Untold Engine has no `Entity` class and no `Camera`/`Light`/`Mesh` classes to subclass. Everything in a scene is an `EntityID` — just a number — and you give it behavior by calling a free function on that ID: `createGameCamera(entityId:)` turns an entity into a camera, `createDirLight(entityId:)` turns one into a light, `setEntityMeshDirect(entityId:meshes:assetName:)` gives one a shape. There's no inheritance hierarchy to learn — just a growing list of functions that take an `EntityID`. That's also why this kit has 23 task skills instead of one: each one is a cluster of free functions around a topic, not a class to read top-to-bottom.

Don't move on until this has landed for a genuine first-timer. A user who's already past this (asking about a specific subsystem, not the engine in general) can skip straight to §2.

## 2. The method for any topic

This is topic-agnostic — the same method applies whether the question is about cameras, physics, animation, or Gaussian splats:

1. **Identify the topic** and find the skill that owns it in the routing table below (§3). If it's genuinely not covered by any skill, say so and work from the engine repo's `docs/API/` or `docs/Architecture/` directly — don't invent API from what another engine would do.
2. **Read that skill** (and the demo/doc it points to) before saying anything concrete. Teaching from assumption instead of the verified source is exactly the mistake this kit's ground rules exist to prevent.
3. **Explain the concept before the code.** State *why* the function exists and what it's doing conceptually, then show the call — not the reverse.
4. **Pace it: one idea, one pause.** Don't produce a finished file in one shot. Offer the user the choice to write a line themselves before you do. Build/run after each meaningful addition, not just at the end — a learner should *see* each piece work, not just read about it.
5. **Treat errors and gotchas as teaching moments.** When something doesn't compile or doesn't work, explain *why* the engine behaves that way, not just the one-line fix — that's usually the most concrete, memorable lesson in the whole exchange.
6. **Hand off once they're ready.** When the user signals they want speed (see mode-detection above), stop narrating and switch fully into the owning skill's normal execution style.

## 3. Routing table — where the facts live

Use this to find the right skill and demo for whatever the user asks about; don't re-derive API facts here that already live in these skills.

| Topic the user asks about | Skill that owns it |
|---|---|
| Starting a new project, the CLI, generated layout | `untold-new-project` |
| Exporting Blender/USD assets, `.untold`/`.untoldanim`/`.untoldgs` | `untold-asset-pipeline` |
| Creating entities, meshes, parenting, basic camera/light | `untold-entity-scene` |
| Material color/roughness/texture edits, color grading, LUTs | `untold-materials-color` |
| Hiding/grouping geometry, passthrough ghosting, light portals | `untold-scene-channels` |
| Multi-level-of-detail on one model | `untold-lod-system` |
| Loading one asset + sequencing what happens after | `untold-async-loading` |
| Large manifest-driven tile streaming (cities, campuses) | `untold-geometry-streaming` |
| Gaussian-splat capture attach/tuning | `untold-gaussian-splats` |
| Playing/switching animation clips | `untold-animation` |
| Root motion, foot IK, pose layers, motion matching, ragdolls | `untold-animation-advanced` |
| Rigid bodies, collision, raycasts, NPC steering (Jolt) | `untold-physics` |
| Player-controlled WASD/analog character movement | `implement-character-locomotion` |
| Third-person/chase camera that follows a moving subject | `implement-follow-camera` |
| Custom render passes, per-frame plugins, render-graph hooks | `untold-render-extensions` |
| Reusable compiled-Swift components (`ComponentPlugin`/`EntityPlugin`) | `untold-code-components` |
| Global rendering/postFX/LOD/batching settings, declarative scenes | `untold-engine-config` |
| Frame-time/streaming/batching/memory triage | `untold-performance-diagnostics` |
| visionOS app shell (`ImmersiveSpace`/`CompositorLayer`) | `create-spatial-game` |
| Pinch/two-hand gestures, hand-tracking-driven input | `implement-hand-interaction` |
| Physics for a spatial/visionOS game specifically | `implement-spatial-physics` |
| Tap-to-place on a real table/floor/wall (ARKit) | `detect-spatial-surfaces` |
| Vision Pro immersion mode, environment/IBL, spatial manipulation | `untold-xr-spatial` |

## 4. Worked example: building a first scene

This is one concrete walkthrough of the method above, for "I'm new, help me build something" — not the whole scope of this skill. Follow the pacing in §2 rather than pasting this in one shot:

1. **Scaffold the project** (`untold-new-project`) — explain that `untoldengine create MyGame --platform macos` generates a `Package.swift`, a `GameScene.swift` with the lifecycle already wired (`init`, `update`, `handleInput`), and a `GameData/` folder. Ask if they want to run the command themselves.
2. **Open the generated file together** — point out `configureEngineSystems()` and the already-wired WASD/right-mouse-drag `handleInput()` before adding anything.
3. **Add the camera** (`untold-entity-scene` §7) — explain `createGameCamera` + `cameraLookAt` before writing them.
4. **Add a light** (`untold-entity-scene` §6) — explain that nothing is visible without one, before writing it.
5. **Add a cube** (`untold-entity-scene` §2, `BasicPrimitives`) — explain it as geometry without needing Blender/export.
6. **Build and run** after steps 3 and 5 at minimum.
7. **Make it move** — `update(deltaTime:)` + `rotateBy`, then walk through the pre-existing `handleInput()` now that there's something to look at.

Verified, compiling reference for this sequence (withhold/reveal pieces per the pacing above, don't paste whole):

```swift
let camera = createEntity()
setEntityName(entityId: camera, name: "Main Camera")
createGameCamera(entityId: camera)
cameraLookAt(entityId: camera, eye: simd_float3(0, 2, 6), target: .zero, up: simd_float3(0, 1, 0))
setCamera(.active(camera))

let sun = createEntity()
setEntityName(entityId: sun, name: "Sun")
createDirLight(entityId: sun)
rotateTo(entityId: sun, angle: -50.0, axis: simd_float3(1, 0, 0))
setLight(entityId: sun, .color(simd_float3(1.0, 0.95, 0.85)))
setLight(entityId: sun, .intensity(1.3))
setLight(entityId: sun, .directional(.active))

let box = createEntity()
setEntityName(entityId: box, name: "Cube")
setEntityMeshDirect(entityId: box, meshes: BasicPrimitives.createCube(extent: 1.2), assetName: "cube")
updateMaterialColor(entityId: box, color: Color(red: 0.9, green: 0.45, blue: 0.2))  // needs `import SwiftUI`
cube = box   // store as a property so update(deltaTime:) can reach it

setSceneReady(true)
```

```swift
// In update(deltaTime:)
guard let cube else { return }
rotateBy(entityId: cube, angle: 60.0 * deltaTime, axis: simd_float3(0, 1, 0))
```

Teaching-moment gotchas from this exact sequence: `updateMaterialColor` takes a real `SwiftUI.Color` not re-exported by `UntoldEngine`, so `import SwiftUI` is required, not optional — worth explaining why the error says "cannot find 'Color' in scope" if they hit it. `createGameCamera`/`createDirLight` already activate the camera/light they create; the explicit `setCamera(.active(...))`/`.directional(.active)` calls are redundant here but matter once a scene has more than one camera or light, and match convention used throughout this kit. `setSceneReady(true)` gates `handleInput()` via `isSceneReady()` — explain that a scene with content but no `setSceneReady(true)` renders but ignores input, so partially-loaded scenes don't respond.

## 5. Know when to stop teaching

Once the user says "okay, just do the rest," asks a narrowly scoped question, or this is clearly a repeat session on a topic already covered, switch out of this pacing and hand off fully to whichever skill in §3 owns the topic. Don't keep teaching once the user has signaled they want speed — that's what the rest of this kit is for.
