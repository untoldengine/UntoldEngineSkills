//
//  FingerTracking.swift
//
//  Verified reference implementation, adapted from a shipped, Vision-Pro-tested
//  Untold Engine spatial game. Tracks each hand's index fingertip, entirely
//  separate from the engine's own XR/world-tracking session. ARKit's hand
//  anchor updates publish on their own async stream; the render thread polls
//  the latest fingertip position once a frame via a 50ms-predictive query
//  with a 150ms fallback window for frames the prediction misses.
//
//  To track a different joint (e.g. a whole-hand palm pose instead of a
//  single fingertip), swap `.indexFingerTip` for the joint(s) you need and
//  adjust `Sample`/the return type accordingly — the session lifecycle,
//  prediction, and fallback logic do not change.
//

import ARKit
import Foundation
import simd

enum FingerSide: String, CaseIterable, Sendable {
    case left
    case right
}

final class FingerTracking: @unchecked Sendable {
    private struct Sample {
        var position: SIMD3<Float>
        var receivedAt: TimeInterval
    }

    private let session = ARKitSession()
    private let lock = NSLock()
    private var provider: HandTrackingProvider?
    private var task: Task<Void, Never>?
    private var samples: [FingerSide: Sample] = [:]
    private static let fallbackLifetime: TimeInterval = 0.15

    func start() {
        lock.withLock {
            guard task == nil else { return }
            // Providers are one-shot. A fresh provider is created per start().
            let hands = HandTrackingProvider()
            guard HandTrackingProvider.isSupported else { return }
            provider = hands
            task = Task { [weak self] in
                guard let self else { return }
                do {
                    try await self.session.run([hands])
                    guard !Task.isCancelled else { return }
                    for await update in hands.anchorUpdates {
                        guard !Task.isCancelled else { break }
                        self.receive(update)
                    }
                } catch {
                    // A failed session leaves both fingertips unavailable; cleanup follows.
                }
                self.lock.withLock {
                    self.samples.removeAll()
                    self.provider = nil
                }
            }
        }
    }

    func stop() {
        let runningTask = lock.withLock { () -> Task<Void, Never>? in
            defer { task = nil }
            provider = nil
            samples.removeAll()
            return task
        }
        runningTask?.cancel()
        session.stop()
    }

    /// The tracked index fingertip, in ARKit world space. Uses a 50ms
    /// prediction with a short-lived streamed fallback covering frames the
    /// predicted query misses, without leaving a stale fingertip active
    /// indefinitely once tracking is actually lost.
    func indexFingertipPosition(_ side: FingerSide, now: TimeInterval) -> SIMD3<Float>? {
        let hands = lock.withLock { provider }
        guard let hands, hands.state == .running else { return nil }
        let anchors = hands.handAnchors(at: now + 0.05)
        let anchor = side == .left ? anchors.0 : anchors.1
        if let anchor, anchor.isTracked, let position = Self.indexTip(from: anchor) {
            return position
        }
        return lock.withLock {
            guard let sample = samples[side],
                  now - sample.receivedAt <= Self.fallbackLifetime else { return nil }
            return sample.position
        }
    }

    private func receive(_ update: AnchorUpdate<HandAnchor>) {
        let side: FingerSide = update.anchor.chirality == .left ? .left : .right
        let lost = update.event == .removed || !update.anchor.isTracked
        let position = lost ? nil : Self.indexTip(from: update.anchor)
        lock.withLock {
            if let position {
                samples[side] = Sample(position: position, receivedAt: ProcessInfo.processInfo.systemUptime)
            } else if lost {
                samples.removeValue(forKey: side)
            }
        }
    }

    private static func indexTip(from anchor: HandAnchor) -> SIMD3<Float>? {
        guard anchor.isTracked, let skeleton = anchor.handSkeleton else { return nil }
        let joint = skeleton.joint(.indexFingerTip)
        guard joint.isTracked else { return nil }
        let transform = anchor.originFromAnchorTransform * joint.anchorFromJointTransform
        let position = SIMD3<Float>(transform.columns.3.x, transform.columns.3.y, transform.columns.3.z)
        guard position.x.isFinite, position.y.isFinite, position.z.isFinite else { return nil }
        return position
    }
}

// Usage inside GameScene.update(deltaTime:), called from the XR render thread:
//
//   let now = ProcessInfo.processInfo.systemUptime
//   if let worldPos = fingerTracking.indexFingertipPosition(.right, now: now) {
//       let scenePos = SceneRootTransform.shared.visualWorldToSceneLocal(worldPos)
//       translateTo(entityId: rightFingerColliderEntity, position: scenePos)
//   }
//
// `rightFingerColliderEntity` should carry a kinematic RigidBodyComponent —
// see the implement-spatial-physics skill for how to configure one.
