# Shill ($SHILL)

Referral links for any coin launched on Montra, on **Elysium mainnet** (chain 99901). Share a link to a coin; whenever
someone buys or sells through it, you earn half of Shill's fee on that swap and the coin's creator earns a quarter.
Swaps go straight through the coin's Uniswap v4 pool.

| Folder | What's in it |
|---|---|
| `contracts/` | Foundry: `Shill` (referral router), `ShillFeeVault`, tests (incl. a fuzz test that the shares add up, and a fork test on a live Montra pool), deploy and verify scripts |
| `web/` | Next.js site: get your link for any coin, coin pages that credit the link's sharer (wallet or .ely name), per-coin shiller leaderboards, public shiller pages, most shilled, latest swaps, earnings and claim, docs |
| `brand/` | Token image, X profile picture and banner |

## The router

- **Swapping.** `buy(coin, referrer, minOut, deadline)` and `sell(coin, referrer, amountIn, minOut, deadline)` swap
  straight through the coin's Montra pool on the v4 PoolManager. Every swap has a slippage limit and a deadline.
- **The fee.** `feeBps` is 1% at launch, capped at 1.5%, taken in HYPE: from the input on a buy, from the output on a
  sell. `referrerShareBps` (50%, never below 30%) is credited to the referrer and `creatorShareBps` (25%) to the coin's
  `creator()`. The rest goes to the fee vault.
- **No self-rebate.** With no referrer, or when a wallet names itself, the referrer's share goes to the vault, so a link
  can't be used as a discount.
- **Earnings.** Referrers and creators share one `owed` balance per wallet. `claim(wallet)` can be called by anyone and
  always pays that wallet, so a wallet that rejects HYPE never blocks swaps.
- **Leaderboards.** Each referral is recorded per coin and per referrer: `shillers(coin, start, limit)`,
  `shillerOf(coin, referrer)`, `coinsOf(referrer)`, `coins(start, limit)` with total and referred volume.
- **Quotes.** `quoteBuy` / `quoteSell` revert with `QuoteResult(amountOut)`.
- **Owner:** can change the fee and shares within their bounds, nothing else.

## Tests

```bash
cd contracts && npm install && forge test        # 6 tests incl. a fuzz test (shares add up to the fee; the router keeps only what's owed)
ELYSIUM_RPC_URL=https://rpc.elysium.kinetiq.xyz forge test --match-contract ShillFork -vv   # referred round trip on the live $ROOM pool
cd ../web && npm install && npm run typecheck && npm run build
```

On the fork, a referred buy and sell of $ROOM credited the referrer 0.0097 HYPE and the creator 0.0048 (2:1, as set).

The site was also tested end to end on a fork with $ROOM:
- a shiller copied their link, and a buyer opened it and bought 1 HYPE, crediting the shiller 0.005 and the creator
  0.0025;
- the shiller buying through their own link earned nothing;
- the leaderboard, feed, shiller page, claim and "most shilled" all updated;
- a link with an unknown .ely name showed a warning and credited nobody.

## Launch runbook

1. **Deploy** from a fresh wallet: `forge script script/Deploy.s.sol --rpc-url https://rpc.elysium.kinetiq.xyz --broadcast --account <keystore>`.
   Optional env: `OWNER`, `TREASURY`, `FEE_BPS`, `REFERRER_SHARE_BPS`, `CREATOR_SHARE_BPS`.
2. **Verify**: `OWNER=0x… ./script/verify.sh <vault> <shill>`.
3. **Fill in `web/src/config/site.ts`** (`shill`, `feeVault`, `deployBlock`) and put the site on Vercel (root `web`).
4. **Before launching $SHILL**: `python3 tools/launch-check.py bots` from the Flip repo; afterwards its `report` command.
5. **After $SHILL launches**: set `addresses.token`. Its page is then `/coin/<token>`.
