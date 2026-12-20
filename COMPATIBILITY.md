# Compatibility

| Platform or scenario | Evidence |
| --- | --- |
| Legacy iOS 12.0 target, ARM64 | Device SDK build, Mach-O and IPA inspection |
| Modern iOS 15.0 target, ARM64 | Device SDK build, Mach-O and IPA inspection |
| iOS 26.5, iPhone 17 Pro simulator | App launch, Test Lab and persistence UI tests |
| iPhone 5s / iOS 12.5.8 / Chimera | Physical acceptance pending |
| iOS 13–18 and other iOS 26 hardware | No device runs recorded |
| checkra1n, unc0ver, Odyssey, Taurine, palera1n, Dopamine | Package layout and runtime behavior need verification per firmware and bootstrap |
| iPad and forwarded SMS | Device eligibility and routing need verification |

Deployment targets describe the compiled binaries. For system filtering, Messages must invoke the enabled extension for an eligible SMS/MMS. Device validation should cover a new unknown sender, an existing thread, locked and offline operation, low power, memory pressure, restart, custom rules, updating, rollback and removal.
