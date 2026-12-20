# Architecture

The UIKit host owns configuration, import/export, the Test Lab and HTTPS downloads. SharedCore compiles the catalogue into prepared rules, normalizes transient sender/body input and produces explained decisions. MessageFilterExtension maps those decisions to available ILMessageFilterAction values. The OS controls its lifecycle.

The app atomically replaces one versioned JSON snapshot in its App Group. The extension uses a locked in-process cache and reads the snapshot. A missing snapshot uses embedded defaults. Invalid data yields an allow decision. The extension writes no history and opens no network sessions. Native backups contain preferences and custom rules. Both targets include the default catalogue for offline startup.
