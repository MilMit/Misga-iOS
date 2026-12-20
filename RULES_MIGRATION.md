# Migration from Android

The baseline source is PredefinedRules.kt at 3b7cbe95f3413026fb8ccd15d28f548cf15cab19. All 34 IDs and pattern strings are retained, with Persian names and provenance in schema 1. Scripts/migrate_rules.py reconstructs the baseline. Nine iOS-specific compound signals cover housing, education, insurance, betting, subscriptions, parcel demands, banking demands, government benefit demands and Latin-script Persian campaigns.

Default decision handling changed for all 28 upstream block presets. They contribute evidence instead of independently forcing a block. The 12 weak signals at IDs -1, -2, -9, -12, -18 through -22, -24, -25 and -28 contribute 15 points each. A landline, shortcode, honorific or short link alone stays below the Balanced threshold. OTP presets -101 through -103 use structural checks in default mode. The parcel preset -106 adds safeguards when a payment demand or suspicious link is present. The service allows -104 and -105 retain their allow behavior. No upstream regex was edited.

Android's SILENT notification action imports conservatively as allow. Android inbox, SIM selection, sending, per-sender sounds and notification control belong to the SMS client and are unavailable through IdentityLookup. Alphanumeric IDs remain distinct from numeric shortcodes. The retained Kotlin engine supplies the differential oracle.
