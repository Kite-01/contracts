---
"@kite-01/contracts": major
---

`Transfer` gains a `cctp` leg: `settle` burns the net amount through CCTP V2 after fees, falling back to `settlementRecipient` if the burn fails. New events `CctpBurned` and `CctpFailed`. The struct change changes every predicted address, so the server must pass the new field.
