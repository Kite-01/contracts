# @kite-01/contracts

## 3.0.0

### Major Changes

- 4da6b84: `Transfer` gains a `cctp` leg: `settle` burns the net amount through CCTP V2 after fees, falling back to `settlementRecipient` if the burn fails. New events `CctpBurned` and `CctpFailed`. The struct change changes every predicted address, so the server must pass the new field.

## 2.0.0

### Major Changes

- b3686a1: `KiteFactory` is now upgradeable behind a transparent proxy and remembers every `Kite` implementation it has used, so each transfer keeps running the code it was created with. `Transfer` gains an `implementation` field, and a `poolFeeTier` of 0 now swaps through a Uniswap V2 router.
