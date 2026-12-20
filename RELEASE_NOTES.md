# Misga for iOS 1.0.1 (build 2)

This release fixes launch failure on iOS 12.5.8. The Legacy app and extension are linked with the classic dyld information load command required by the iOS 12 loader. The prior build terminated before Swift code ran with DYLD, missing LC_DYLD_INFO load command.

The 12.0 ARM64 Legacy IPA and iPhone 5s Rootful DEB have been rebuilt. Modern remains an ARM64 iOS 15.0 build. The signed rule feed is unchanged and remains version 1.0.0, schema 1. It is included here so the new latest release continues to support in-app rule updates.

The crash was captured from iPhone6,2 running iOS 12.5.8. The corrected binary has LC_DYLD_INFO_ONLY. Reinstall the updated Legacy package, then open Misga. Existing user settings use App Group storage.

The IPA requires signing when installed through standard iOS. Physical launch verification of this corrected build remains pending until it is installed on the phone.
