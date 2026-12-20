# Misga for iOS 1.0.0 (build 1)

این نسخهٔ بومی، ۳۴ قانون پروژهٔ اصلی Misga و ۹ قانون تکمیلی را برای بررسی آفلاین پیامک از طریق IdentityLookup دارد. برای به‌روزرسانی بانک قوانین، در خود برنامه «به‌روزرسانی قوانین» و سپس «بررسی به‌روزرسانی» را انتخاب کنید.

| Download | Use |
| --- | --- |
| Misga-iOS-Legacy-Unsigned.ipa | ARM64, iOS 12.0 deployment target. Misga-iOS-Unsigned.ipa is identical. |
| Misga-iOS-Modern-Unsigned.ipa | ARM64, iOS 15.0 deployment target. |
| Misga-iOS-12-ARM64-Rootful.deb | Legacy rootful package, including the iPhone 5s hardware acceptance candidate. |
| Misga-iOS-Rootful.deb | Rootful layout, firmware 15.0 or later. |
| Misga-iOS-Rootless.deb | Rootless layout under /var/jb, firmware 15.0 or later. |
| Misga-Rules.json and Misga-Rules-Manifest.json | Signed rule feed, version 1.0.0, schema 1. |
| Misga-Sileo.zip | Three flat APT repository directories prepared for static hosting. |
| SHA256SUMS.txt and SBOM.json | Asset checksums and a CycloneDX software inventory. |

Both IPAs require signing and provisioning for the host and extension on standard iOS. The app and extension must share the provisioned App Group. After installation, select Misga in the Messages filtering settings.

Both device builds and their embedded extension binaries passed ARM64 and minimum-OS checks. On the development Mac, 13 core tests and two iOS 26.5 simulator UI tests passed. Kotlin and Swift agreed on 25 differential fixtures in compatibility mode and on 195 replayed calls from 19 original engine tests.

**Physical-device verification is pending.** The simulator checks cover local decisions and persistence. Carrier SMS routing, Messages classification while locked or offline, shared-container access by a provisioned extension, iPhone 5s performance, and Chimera/Sileo installation and removal require a real device.
