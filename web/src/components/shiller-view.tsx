"use client";

import Link from "next/link";
import { getAddress, type Address } from "viem";
import { useAccount, useReadContract, useReadContracts } from "wagmi";
import { IS_LIVE } from "@/config/site";
import { shill, useNames, useTickers } from "@/lib/coins";
import { explorerAddress } from "@/lib/chain";
import { amount as fmt, short } from "@/lib/format";
import { ClaimBox } from "./claim-box";
import { Feed } from "./feed";
import { Stat } from "./ui";

type Stats = readonly [bigint, bigint, number];

/** A shiller's public page: what they've earned, and the coins they've brought swaps to. */
export function ShillerView({ account }: { account: Address }) {
  const a = getAddress(account);
  const { address } = useAccount();
  const name = useNames([a])(a);
  const coins = (useReadContract({ ...shill, functionName: "coinsOf", args: [a], query: { enabled: IS_LIVE, refetchInterval: 15_000 } }).data as Address[] | undefined) ?? [];
  const stats = useReadContracts({
    allowFailure: false,
    contracts: coins.map((c) => ({ ...shill, functionName: "shillerOf" as const, args: [c, a] as const })),
    query: { enabled: coins.length > 0, refetchInterval: 15_000 },
  }).data as Stats[] | undefined;
  const ticker = useTickers(coins);
  const rows = coins.map((c, i) => ({ c, s: stats?.[i] })).sort((x, y) => ((y.s?.[0] ?? 0n) > (x.s?.[0] ?? 0n) ? 1 : -1));
  const vol = rows.reduce((t, r) => t + (r.s?.[0] ?? 0n), 0n);
  const mine = address?.toLowerCase() === a.toLowerCase();
  return (
    <div className="space-y-4">
      <div className="panel p-4 sm:p-5">
        <span className="label">Shiller</span>
        <h1 className="mt-1 break-all text-[22px] font-semibold tracking-tight sm:text-[28px]">{name ?? <span className="num">{a}</span>}</h1>
        <a href={explorerAddress(a)} target="_blank" rel="noreferrer" className="num text-[11.5px] text-muted hover:text-sea">
          {a}
        </a>
        <div className="mt-4 grid grid-cols-2 gap-2.5 sm:grid-cols-3">
          <Stat label="Swaps brought" accent="gold" value={fmt(vol)} sub="HYPE through their links" />
          <Stat label="Coins shilled" value={String(coins.length)} />
          <Stat label="Wallet" accent="sea" value={short(a)} />
        </div>
      </div>
      <div className="grid gap-4 lg:grid-cols-[1fr_340px]">
        <div className="space-y-4">
          <div className="panel p-4 sm:p-5">
            <span className="label">Coins shilled</span>
            {!rows.length ? (
              <p className="mt-2 text-sm text-muted">No swaps through this wallet&apos;s links yet.</p>
            ) : (
              <div className="num mt-2 divide-y divide-line border border-line text-[12.5px]">
                {rows.map(({ c, s }) => (
                  <Link key={c} href={`/coin/${c}?r=${a}`} className="grid grid-cols-[1fr_auto_auto] gap-3 px-3 py-2 hover:bg-panel-2">
                    <span className="text-text">{ticker(c) ?? short(c)}</span>
                    <span className="text-muted">{s ? `${fmt(s[0])} HYPE · ${s[2]} swaps` : "…"}</span>
                    <span className="text-gold">{s ? `+${fmt(s[1], 18, 5)}` : ""}</span>
                  </Link>
                ))}
              </div>
            )}
          </div>
          <Feed referrer={a} title="Latest swaps through their links" />
        </div>
        <div className="panel self-start p-4 sm:p-5">
          <span className="label">{mine ? "Your earnings" : "Their earnings"}</span>
          <div className="mt-3">
            <ClaimBox creator={a} mine={mine} />
          </div>
        </div>
      </div>
    </div>
  );
}
