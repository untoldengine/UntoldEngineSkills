# Jolt Physics: Full Verified Sequence

Lifted and genericized from two shipped, Vision-Pro-tested Untold Engine spatial games. Both independently arrived at the same install sequence and the same two tuning fields — treat this as the canonical shape, not one app's preference.

## Install (inside the `CompositorLayer` renderer closure, before `UntoldEngineXR`)

```swift
extension GameScene {
    static func installPhysics() -> JoltPhysicsBackend? {
        if let active = PhysicsBackendRegistry.shared.activeBackend() as? JoltPhysicsBackend {
            return active
        }

        var world = PhysicsWorldConfiguration()
        world.gravity = SIMD3<Float>(0, -9.8, 0)
        PhysicsCoordinator.shared.setWorldConfiguration(world)

        var settings = JoltWorldSettings()
        settings.continuousCollision = true
        // Tune to the fastest legitimate motion a tracked kinematic collider
        // in this game can produce (see implement-hand-interaction) — too low
        // caps real fast motion, too high lets a tracking-dropout "teleport"
        // read as a huge impact.
        settings.maxKinematicStep = 1.0
        settings.maxKinematicSpeed = 6.0

        return registerJoltPhysics(settings: settings)
    }
}
```

## Configure a dynamic body (e.g. a ball)

```swift
func setupBall(_ entity: EntityID, radius: Float, mass: Float) {
    registerComponent(entityId: entity, componentType: ColliderComponent.self)
    registerComponent(entityId: entity, componentType: RigidBodyComponent.self)

    if let collider = scene.get(component: ColliderComponent.self, for: entity) {
        collider.shape = .sphere(radius: radius)
        collider.friction = 0.3
        collider.restitution = 0.6
    }
    if let body = scene.get(component: RigidBodyComponent.self, for: entity) {
        body.motionType = .dynamic
        body.mass = mass
        body.initialLinearVelocity = .zero
    }
}
```

## Configure a static body (e.g. a floor)

```swift
func setupFloor(_ entity: EntityID, halfExtents: SIMD3<Float>) {
    registerComponent(entityId: entity, componentType: ColliderComponent.self)
    registerComponent(entityId: entity, componentType: RigidBodyComponent.self)

    if let collider = scene.get(component: ColliderComponent.self, for: entity) {
        collider.shape = .box(halfExtents: halfExtents)
        collider.friction = 0.6
        collider.restitution = 0.1
    }
    scene.get(component: RigidBodyComponent.self, for: entity)?.motionType = .static
}
```

## Configure a kinematic body (e.g. a tracked-hand proxy)

```swift
func setupTrackedCollider(_ entity: EntityID, radius: Float) {
    registerComponent(entityId: entity, componentType: ColliderComponent.self)
    registerComponent(entityId: entity, componentType: RigidBodyComponent.self)

    if let collider = scene.get(component: ColliderComponent.self, for: entity) {
        collider.shape = .sphere(radius: radius)
        collider.friction = 0.4
        collider.restitution = 0.5
    }
    scene.get(component: RigidBodyComponent.self, for: entity)?.motionType = .kinematic
}

// Every frame, drive it from tracked input (see implement-hand-interaction):
//   translateTo(entityId: trackedEntity, position: scenePosition)
```

## Configure a trigger volume (e.g. a goal)

```swift
func setupGoalTrigger(_ entity: EntityID, innerWidth: Float, height: Float, depth: Float) {
    registerComponent(entityId: entity, componentType: ColliderComponent.self)
    registerComponent(entityId: entity, componentType: RigidBodyComponent.self)

    if let collider = scene.get(component: ColliderComponent.self, for: entity) {
        collider.shape = .box(halfExtents: SIMD3<Float>(innerWidth * 0.5, height * 0.5, depth * 0.5))
        collider.isTrigger = true
    }
    scene.get(component: RigidBodyComponent.self, for: entity)?.motionType = .static
}

func subscribeGoalEvents(goalTrigger: EntityID, ball: EntityID) -> EventSubscription {
    PhysicsEvents.shared.onTrigger { event in
        guard event.phase == .entered,
              event.triggerEntity == goalTrigger,
              event.otherEntity == ball
        else { return }
        // scored
    }
}
```

## Resetting a body (teleport + velocity, atomically)

```swift
// Hold the ball at rest:
_ = physics.resetBody(entity: ball, position: SIMD3<Float>(0, ballRadius, 0), velocity: .zero)

// Launch it:
_ = physics.resetBody(entity: ball, position: launchOrigin, velocity: launchVelocity)
```

## Teardown — always paired

```swift
func removePhysicsEntity(_ entity: EntityID) {
    destroyEntity(entityId: entity)
    physics.didRemoveBody(entity: entity)   // the backend's body is NOT freed by destroyEntity alone
}
```
