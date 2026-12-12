# ADR-0022 — Terra reads documents before Astra or Sol

Accepted. This supersedes [ADR-0021](0021-verified-pdf-routing.md) for document intake in Astra and Sol sessions. Other sessions retain their existing policy.

The owner keeps the selected lead. Terra handles the first reading of task documents at high reasoning, including short documents and PDFs. Only a source-referenced brief passes to the lead for analysis. This avoids repeating the initial reading in multiple contexts. It requires a working Terra route. When that cannot be verified, defer the affected reading and continue independent work.

Use the native client and local extraction tools. No external service, usage database or fixed model version is required. This is a skill instruction. It cannot change which model the host uses to receive a message or process automatically attached content.
