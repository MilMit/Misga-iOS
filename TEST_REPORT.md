# Verification for iOS 1.0.0

| Check | Local result |
| --- | --- |
| Core XCTest | 13 passed |
| iPhone 17 Pro simulator, iOS 26.5 | 2 UI tests passed: local OTP classification and persistence of a sender setting across relaunch |
| Kotlin versus Swift | 25 common decision fixtures matched in compatibility mode |
| Upstream regression suite | 19 Kotlin engine tests executed and 195 calls replayed against Swift |
| Rule authenticity | Valid pair accepted, modified bytes, modified metadata and wrong public key rejected |
| Legacy and Modern release builds | Both built, device ARM64 host and embedded extension verified at 12.0 and 15.0 respectively |
| Physical hardware verification | Pending |

The compiled extension is bundled under Payload/Misga.app/PlugIns/MessageFilter.appex. Tests of the host on a simulator do not exercise a carrier SMS or prove that a provisioned device grants the extension access to the App Group. See COMPATIBILITY.md and CHIMERA.md for the remaining acceptance cases.
