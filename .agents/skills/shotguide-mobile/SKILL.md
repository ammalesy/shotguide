---
name: shotguide-mobile
description: Build, debug, review and test ShotGuide iOS and Android applications, including mobile UI, camera previews, live guidance overlays, permissions and photo storage. Use for app engineering (พัฒนาแอปมือถือ), including native and cross-platform work.
---

# ShotGuide mobile development

## Establish the platform contract

Inspect the project manifests, build targets, supported OS versions, local instructions and tests before choosing APIs. Follow the existing stack. For a new project, use the requested stack or explain the choice in terms of camera access, shared UI and device requirements. Keep a single-platform change scoped to that target.

Describe the observable behavior, including what happens when a capability is missing. Share guidance rules and test cases where practical. Keep lifecycle, permissions and device capabilities behind platform adapters. Use the existing camera layer when adequate. For native camera work consider AVFoundation on iOS and CameraX on Android.

## Implement the relevant path

- For screens, account for safe areas, large text, screen readers, dark scenes and Thai line wrapping. Keep capture controls reachable while guidance changes. Pair color signals with text or shape.
- For camera access, request only what the action needs. Check iOS usage descriptions and Android manifest and runtime permissions. Distinguish first request, denial, restricted access and return from Settings. Prefer a system picker for selecting individual photos.
- Tie camera ownership to the active screen. Serialize setup and teardown, handle interruptions and ignore stale callbacks after a lens switch. Keep analysis off the UI thread, bound queued frames and release every frame even on failure.
- Map detection coordinates through sensor rotation, crop, preview scaling and front-camera mirroring. Use the actual preview bounds. Test center and corner landmarks in portrait and landscape. Verify the saved image independently because its crop and mirroring may differ.
- For live advice, stabilize noisy measurements across frames and clear stale hints when confidence drops. Query lens and exposure capabilities before exposing controls. Offer a usable fallback when unsupported.
- For saving, handle failed writes and retries without duplicate captures. Keep images and location metadata out of diagnostic logs. Preserve the user's originals when editing.

## Verify the change

Run the relevant project tests and builds for each affected platform using its configured schemes or variants. For a camera change, exercise denial, resume, rotation, rapid capture and save failure as applicable. Use synthetic frames for deterministic geometry tests. Distinguish simulator checks from physical-device evidence for focus, latency, thermal behavior and image quality. Report what passed, what could not run and the specific remaining device check.
