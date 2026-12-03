# Kite Contracts

The smart contracts behind [Kite](https://github.com/Kite-01/server), an open-source crypto payment processor. Each payment gets its own contract, deployed at an address known before anyone pays, which receives the customer's tokens, swaps them if needed, pays fees and settles to the merchant, or refunds the customer.

## How it works

A Kite server creates a transfer: who gets paid, in which token, the minimum to receive, fees, a refund address and an expiry.

1. **Before payment**: `KiteFactory.predictAddress(transfer)` gives the address the customer pays into. Nothing is deployed yet.
2. **Settling**: once funds arrive, the operator calls `KiteFactory.settle(transfer)`. That deploys a clone of `Kite` at the predicted address and settles it in one transaction: swap through Uniswap if the customer paid in another token (a V3 pool, or a V2 pair when `poolFeeTier` is 0), pay each fee, and send the rest to the merchant. Anything the customer overpaid goes back to them.
3. **Refunding**: `KiteFactory.refund(transfer)` returns whatever the contract holds to the refund address. Before expiry only the operator can call it; after expiry anyone can, so a customer is never stuck waiting on the server.
4. **Recovering**: `KiteFactory.recover(transfer, token, to)` lets the operator retrieve tokens left behind, such as ones sent after settlement or a refund the refund address couldn't accept.

**CCTP payouts**: a transfer can carry a `cctp` leg (`tokenMessenger` non-zero). After fees, `settle` burns the rest through Circle's `TokenMessengerV2` (`depositForBurnWithHook` when `hookData` is set) and emits `CCTPBurned`. If the burn reverts, the rest goes to `settlementRecipient` and `CCTPFailed` is emitted, so settlement never fails because of CCTP. The leg is part of the transfer, so it changes the predicted address.

`deploy`, `settle` and `recover` need the operator role, which the admin grants.

Details worth knowing:

- Native ETH and any ERC-20 can be paid in or settled.
- A refund the refund address can't accept, such as a contract that rejects ETH, never blocks settlement or leaves the transfer open. The amount stays in the clone for the operator to `recover`, and `Refunded` reports what was actually sent.
- `Recovered` reports the address the tokens were actually sent to.
- A clone can't be re-initialised or driven by anyone but the factory.

## Upgrades

`KiteFactory` sits behind a transparent proxy, so its address never changes. The proxy creates a `ProxyAdmin`, owned by the admin, which is the only way to upgrade it:

- **Factory code**: deploy a new `KiteFactory` and call `upgradeAndCall(proxy, newFactory, 0x)` on the `ProxyAdmin`.
- **`Kite` code**: deploy a `Kite` with the proxy's address and call `setImplementation(newKite)` on the factory as the admin. Only transfers created afterwards use it.

Each transfer names the `Kite` implementation it runs (`transfer.implementation`, read from `implementation()` when the transfer is created). The factory accepts any implementation it has ever used, so a transfer created before an upgrade still settles, refunds and recovers with the code it was created with, and no upgrade can change the code of a clone that already holds funds.

## Using the package

The server uses the published package for ABIs and typed bindings:

```sh
npm install @kite-01/contracts
```

```ts
import { Kite__factory } from "@kite-01/contracts/typechain/factories/contracts/Kite__factory.js";
```

It exports the Solidity sources (`@kite-01/contracts/contracts/*`), the compiled artifacts (`@kite-01/contracts/artifacts/*`) and the TypeChain bindings (`@kite-01/contracts/typechain/*`).

## Development

You need Node.js 22.13 or newer.

```sh
npm install

# compile the contracts and generate TypeChain bindings in typechain/ (not committed)
npm run compile

# run the Solidity tests in contracts/test/
npm test

# compile and build the package into dist/
npm run build

# start a local Hardhat node
npm run node

# remove build artifacts
npm run clean
```

The contracts compile with Solidity 0.8.34, optimizer on at 200 runs, targeting the Paris EVM.

## Deploying

The factory deploys with Hardhat Ignition, taking its admin and operator from `ignition/parameters/KiteFactory.json`:

```json
{
  "KiteFactoryModule": {
    "admin": "0x…",
    "operator": "0x…"
  }
}
```

The operator must be your Kite server's operator wallet, which settles and refunds transfers: the first account of its `KITE_OPERATOR_MNEMONIC` ([how to print its address](https://github.com/Kite-01/server#getting-started)). The server refuses a factory where that wallet isn't an operator.

Copy [`.env.example`](.env.example) to `.env` and fill it in. Every `:mainnet` script runs against the `mainnet` network, which is whichever RPC `FORK_URL` points at, so to deploy on another chain you only change `FORK_URL` (and `ETHERSCAN_API_KEY` if needed). You can also set these as Hardhat configuration variables.

```sh
# to the local in-process network
npm run deploy-factory

# to the chain at FORK_URL, through CreateX, verifying afterwards
npm run deploy-factory:mainnet:create2:verify
```

`deploy-factory:mainnet` signs with `PRIVATE_KEY` and deploys through [CreateX](https://github.com/pcaversaccio/createx) (Ignition's `create2` strategy), so the same salt, deployer and parameters give the same addresses on every chain. The salt is `IGNITION_SALT`, or `0x00…00` when it isn't set. It then verifies on Etherscan (`ETHERSCAN_API_KEY`), Blockscout and Sourcify.

Ignition files a deployment under `ignition/deployments/chain-<chain id>/` unless you name it. On a chain where we've deployed, that folder already holds our records, so give yours a name:

```sh
npm run deploy-factory:mainnet:create2:verify -- --deployment-id my-kite-base
```

Configure your Kite server with `KiteFactoryModule#KiteFactoryProxy` from that deployment's `deployed_addresses.json`. It's the factory's address, and upgrades don't change it.

To upgrade with Ignition, as the `ProxyAdmin` owner (factory code) or the admin (`Kite` code), pass the addresses in a parameters file:

```sh
# { "KiteFactoryUpgradeModule": { "proxyAdmin": "0x…", "factory": "0x…" } }
npm run upgrade-factory:mainnet:verify -- --parameters upgrade.json

# { "KiteImplementationModule": { "factory": "0x…" } }
npm run upgrade-kite:mainnet:verify -- --parameters kite.json
```

Both verify what they deploy. They use Ignition's default strategy; add `--strategy create2` to go through CreateX, but then deploying the same code with the same salt twice fails, so only upgrade once the code has changed, or set a new `IGNITION_SALT`.

### Deploying to several chains

Pass one RPC URL per chain, or list them in `FORK_URLS` (comma separated). Each chain runs in turn with that URL as `FORK_URL`; one that fails doesn't stop the others, and a summary lists each chain's `KiteFactoryProxy` at the end. RPC URLs are printed with only their host, so API keys stay out of logs.

````sh
# with Ignition (deploy-factory:mainnet); args after a second -- go to every Ignition run
npm run deploy-factory:multichain -- https://rpc-a… https://rpc-b… -- --strategy create2 --verify --deployment-id my-kite

Ignition gets `--strategy create2 --verify --deployment-id <id>-<chain id>`, so each chain keeps its own records. With the same EOA and `IGNITION_SALT`, both scripts give the same factory address on every chain, and running one where the other already deployed finds the factory in place. A chain is reported as `PARTIAL` when the factory deployed but a later step, such as Ignition's verification, failed.

## Project layout

```text
contracts/
  KiteFactory.sol    deploys, settles, refunds and recovers transfers
  Kite.sol           one transfer: settlement, fees, refunds
  interfaces/
  libraries/
  test/              Solidity tests (forge-std)
scripts_sh/          deploy to several chains in one go
ignition/
  modules/           deployment and upgrade modules
  parameters/        admin and operator for each deployment
typechain/           generated TypeScript bindings (not committed)
````

## Contributing

Contributions are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md) for setup, tests and how releases work.

To report a vulnerability, follow [SECURITY.md](SECURITY.md) rather than opening an issue.

## License

[MIT](LICENSE)
