//
//  follow-camera.swift
//
//  Reference implementation for implement-follow-camera: a single-
//  subject trailing camera, and a dual-subject version that pulls back
//  to keep a secondary object of interest in frame.
//
//  Verified against UntoldEngine (develop branch) during the session
//  that produced this skill.
//

import Foundation
import simd
import UntoldEngine

final class FollowCameraExample {

    // Fixed world-space back-and-up direction — does NOT rotate with the
    // subject's own facing, which is what makes this read as a standard
    // trailing third-person camera rather than one that spins behind a
    // turning character. Swap for cameraOrbitTarget/orbitCameraAround
    // (see untold-entity-scene §7) if you want that instead.
    private let followDirection = simd_normalize(simd_float3(0.0, 4.0, 8.0))

    // --- Single-subject version ---

    private let singleSubjectDistance: Float = 10.0

    func updateSingleSubjectCamera(subjectPosition: simd_float3) {
        let camera = findGameCamera()
        let eye = subjectPosition + followDirection * singleSubjectDistance
        let lookAtTarget = subjectPosition + simd_float3(0, 1, 0)
        cameraLookAt(entityId: camera, eye: eye, target: lookAtTarget, up: simd_float3(0, 1, 0))
    }

    // --- Dual-subject version: primary to follow, secondary to keep in frame ---

    private let minDistance: Float = 8.0
    private let maxDistance: Float = 16.0
    private let distanceGrowthRate: Float = 0.6   // how fast distance grows per meter of separation
    private let primaryLookWeight: Float = 0.7    // how much the look-at target favors the primary subject

    func updateDualSubjectCamera(primaryPosition: simd_float3, secondaryPosition: simd_float3) {
        let camera = findGameCamera()

        let separation = simd_length(simd_float3(
            secondaryPosition.x - primaryPosition.x, 0,
            secondaryPosition.z - primaryPosition.z
        ))
        // Clamped on both ends: minDistance so the camera isn't
        // uncomfortably close when the two subjects are near each other,
        // maxDistance so a fast-moving secondary object can't pull the
        // camera arbitrarily far away ("the camera flew off" is almost
        // always a missing upper clamp).
        let distance = min(maxDistance, minDistance + separation * distanceGrowthRate)

        let eye = primaryPosition + followDirection * distance
        // A weighted blend, not either position alone — see SKILL.md §2
        // for why both extremes (primary-only, secondary-only) are worse.
        let lookAtTarget = (primaryPosition * primaryLookWeight + secondaryPosition * (1 - primaryLookWeight)) + simd_float3(0, 1, 0)

        cameraLookAt(entityId: camera, eye: eye, target: lookAtTarget, up: simd_float3(0, 1, 0))
    }
}
