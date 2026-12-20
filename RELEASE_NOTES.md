# Misga for iOS 1.0.2 (build 3)

Fixes launch failure on iOS 12.5.8. The Legacy host and extension disable chained fixups and contain LC_DYLD_INFO_ONLY, required by the iOS 12 dyld loader.

The previous build on iPhone6,2 / iOS 12.5.8 exited before Swift startup with DYLD, missing LC_DYLD_INFO load command. The corrected ARM64 Legacy IPA and Rootful DEB were rebuilt and validated. Modern targets iOS 15.0. The signed rule feed remains 1.0.0, schema 1, and is attached so in-app updates keep working.

The IPA requires signing for standard iOS. Physical launch of the corrected build is pending installation on the phone.
