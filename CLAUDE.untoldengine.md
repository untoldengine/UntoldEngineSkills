# Untold Engine Skills (Free Foundational Kit)

This is the **free, foundational** Claude Code skills kit for Untold Engine. Copy the `skills/` directory into a project's `.claude/skills/` to teach Claude how to build with the engine — scene/entity work, assets, animation, physics, rendering extensions, and spatial (Vision Pro) development.

This file is shipped as `CLAUDE.untoldengine.md`, not `CLAUDE.md` — merge the relevant parts into your project's own `CLAUDE.md` (or `@import` this file from it) rather than overwrite it, since Claude Code treats a project-root `CLAUDE.md` as that project's own instructions.

## What this kit covers

24 skills, grouped by area:

| Area | Skills |
|---|---|
| Learning | `untold-learn-the-engine` (teaching mode — explains concepts before acting, for a newcomer) |
| Project setup | `untold-new-project`, `untold-asset-pipeline` |
| Scene/content | `untold-entity-scene`, `untold-materials-color`, `untold-scene-channels`, `untold-lod-system` |
| Loading | `untold-async-loading`, `untold-geometry-streaming`, `untold-gaussian-splats` |
| Animation | `untold-animation`, `untold-animation-advanced` |
| Physics | `untold-physics` |
| Character/Camera | `implement-character-locomotion` (player-input-driven `JoltCharacter` movement), `implement-follow-camera` (per-frame chase/dual-subject camera) |
| Rendering/extensibility | `untold-render-extensions`, `untold-code-components`, `untold-engine-config` |
| Diagnostics | `untold-performance-diagnostics` |
| Spatial / Vision Pro | `create-spatial-game`, `implement-hand-interaction`, `implement-spatial-physics`, `detect-spatial-surfaces`, `untold-xr-spatial` |

A spatial (visionOS) game typically needs the Spatial group together — `create-spatial-game` is the app-lifecycle shell the other three plug into — plus whichever general-purpose skills the game also needs (entity/scene, physics, assets, etc.).

`untold-learn-the-engine` is different in kind from the other 23: it owns *how* to teach any of this kit's topics (pacing, explaining concept before code, letting the user drive) rather than owning a topic itself. It routes to the other skills for API facts rather than duplicating them — it doesn't compete with the "each skill owns a distinct, non-overlapping piece of functionality" rule below, it's the one skill explicitly about crossing all of them.

## Ground rules this kit follows (and you should too, extending it)

- **Every API referenced by this kit's skills was verified directly against Untold Engine source** (and, for Jolt, the separate `UntoldJoltPhysics` package's own source) — nothing here was inferred from how another engine or framework does it. If you need an API a skill doesn't mention, verify it against the engine source yourself before using it; don't assume it exists because it would make sense elsewhere.
- **Jolt Physics is the default** for games needing real collision. Untold Engine's built-in kinetics system has no collision detection at all — it's documented only as a lighter, no-collision alternative.
- **Continuous hand/finger tracking is not an engine feature.** It's an app-level pattern against raw ARKit, documented in `implement-hand-interaction` because every reference app needing it implements the same technique — don't go looking for an engine call that provides this.
- **Not everything plausible is demonstrated.** Where a skill documents something as "real API, not used by any reference app" or "not demonstrated by any reference app," it says so explicitly. Preserve that distinction when you build on it.
- Each skill owns a distinct, non-overlapping piece of functionality — if you find yourself re-explaining one skill's territory inside another, stop and point to the right skill instead.
- **Teach by osmosis, every time, regardless of which skill is active.** Before executing a step from any skill in this kit, give one short sentence of *why* — the underlying concept, not a lecture (e.g. "entities are just IDs, so..." before calling `createEntity()`). Do this even for fast, simple, repeat requests; don't skip it to save time. This is separate from `untold-learn-the-engine`'s deeper teaching mode, which only engages when the user explicitly wants to slow down and learn — this rule is the minimum baseline for all 24 skills.

## Supported engine version

Verified against Untold Engine **v0.25.1** and its reference demos/apps current as of that version. The APIs referenced here are core, stable engine surface, not release-specific — but if you're on a materially different engine version and something doesn't match, trust the current engine source over this kit's text, and treat that mismatch as a signal the kit needs an update.
