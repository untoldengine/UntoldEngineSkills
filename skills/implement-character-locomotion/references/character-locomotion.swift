//
//  character-locomotion.swift
//
//  Reference implementation for implement-character-locomotion.
//  Ball-agnostic: this is pure WASD -> JoltCharacter movement with
//  turn-rate-limited facing and sprint. Strip whatever you don't need;
//  it's deliberately self-contained rather than split into a dozen
//  reusable fragments, so you can read it top to bottom once.
//
//  Verified against UntoldEngine (develop branch) and UntoldJoltPhysics
//  (develop branch) during the session that produced this skill.
//

import Foundation
import simd
import UntoldEngine
import UntoldJoltPhysics

final class CharacterLocomotionExample {

    private var playerEntity: EntityID = .invalid
    private var playerCharacter: JoltCharacter?
    private var lastDeltaTime: Float = 1.0 / 60.0

    // Turn-rate limiting: see SKILL.md §3. Without this, any noisy or
    // moving target direction (an assist system, a chased object) makes
    // the character visibly spin/oscillate trying to track it exactly.
    private var facingDirection: simd_float3 = simd_float3(0, 0, 1)
    private let turnRateRadiansPerSecond: Float = 720 * Float.pi / 180

    private let baseMoveSpeed: Float = 2.0
    private let sprintMultiplier: Float = 1.8

    /// Call once, after the mesh has finished loading (sync or async) and
    /// the Jolt backend is registered.
    func setupCharacter(entity: EntityID, startPosition: simd_float3) {
        playerEntity = entity

        var descriptor = JoltCharacterDescriptor(radius: 0.45, height: 1.7)
        descriptor.position = startPosition   // the capsule's BASE (feet), not its center
        descriptor.entity = entity
        // Tune down from the 100 N default if this character needs to push
        // something light (a ball, a prop) gently rather than launch it.
        descriptor.maxStrength = 10

        let backend = PhysicsBackendRegistry.shared.activeBackend() as? JoltPhysicsBackend
        playerCharacter = backend?.addCharacter(descriptor)
    }

    /// Call every frame from your game's update(deltaTime:) to track real
    /// frame time for the turn-rate limiter and character.move's own
    /// deltaTime parameter.
    func update(deltaTime: Float) {
        lastDeltaTime = deltaTime
    }

    /// Call every frame from handleInput() (or equivalent).
    func handleInput(_ input: InputSystem) {
        guard let character = playerCharacter else { return }

        let moveSpeed = input.keyState.shiftPressed ? baseMoveSpeed * sprintMultiplier : baseMoveSpeed

        var inputDirection = simd_float3(0, 0, 0)
        if input.keyState.wPressed { inputDirection.z -= 1 }
        if input.keyState.sPressed { inputDirection.z += 1 }
        if input.keyState.aPressed { inputDirection.x -= 1 }
        if input.keyState.dPressed { inputDirection.x += 1 }

        // Clamp, don't just leave it — a diagonal combination has length
        // sqrt(2) unless normalized, making diagonal movement faster.
        let inputLength = min(simd_length(inputDirection), 1.0)
        let isMoving = inputLength > 0.0001

        if isMoving {
            let desiredDirection = simd_normalize(inputDirection)
            let maxStep = turnRateRadiansPerSecond * lastDeltaTime
            facingDirection = stepDirectionToward(current: facingDirection, target: desiredDirection, maxStepRadians: maxStep)
        }

        // --- Step 1: move the physics capsule ---
        let velocity = facingDirection * moveSpeed * inputLength
        character.move(velocity: velocity, deltaTime: lastDeltaTime)
        // gravity: .zero (the default) — this character never falls. Pass
        // a real gravity vector here if your game needs the character to
        // fall off ledges; it is NOT applied automatically otherwise.

        // --- Step 2: sync the visual entity to match (the easy-to-forget half) ---
        let newPosition = character.position
        translateTo(entityId: playerEntity, position: newPosition)

        // --- Facing: offset the target so eye != target, never NaNs ---
        if isMoving {
            lookAt(entityId: playerEntity, targetPosition: newPosition + facingDirection, eyePositionOverride: newPosition)
        }

        changeAnimation(entityId: playerEntity, name: isMoving ? "running" : "idle")
        setAnimationPlaybackSpeed(entityId: playerEntity, speed: input.keyState.shiftPressed ? sprintMultiplier : 1.0)
    }

    /// Turns `current` towards `target` by at most `maxStepRadians` (both
    /// normalized XZ directions, Y ignored/zeroed).
    private func stepDirectionToward(current: simd_float3, target: simd_float3, maxStepRadians: Float) -> simd_float3 {
        guard simd_length(target) > 0.0001 else { return current }
        guard simd_length(current) > 0.0001 else { return target }

        let currentAngle = atan2(current.x, current.z)
        let targetAngle = atan2(target.x, target.z)
        var delta = targetAngle - currentAngle

        while delta > .pi { delta -= 2 * .pi }
        while delta < -.pi { delta += 2 * .pi }

        if abs(delta) <= maxStepRadians {
            return target
        }

        let step = delta > 0 ? maxStepRadians : -maxStepRadians
        let steppedAngle = currentAngle + step
        return simd_float3(sin(steppedAngle), 0, cos(steppedAngle))
    }
}
