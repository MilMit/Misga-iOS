# Security

Rules are verified using Security.framework ECDSA with SHA-256 and a public key pinned in the app. The signed manifest binds the complete rule file digest and compatibility information. Update downloads use an ephemeral HTTPS session, size limits and schema validation. A failed check leaves the current snapshot intact.

New reports should include sanitized examples, OS version and rule IDs. Avoid sharing OTPs, personal messages or credentials. Store signing keys in a protected environment separate from source control.
