# Verification for iOS 1.0.2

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

## iOS 12 launch crash and correction

The iPhone 5s crash report showed DYLD, missing LC_DYLD_INFO load command. The Legacy build now passes -Wl,-no_fixup_chains. The rebuilt host and extension both contain LC_DYLD_INFO_ONLY, target iOS 12.0 and use ARM64. The revised IPA ZIP and bundle validation passed. A rootful package has been rebuilt. Confirming that the corrected app opens on the phone is the remaining device step.
