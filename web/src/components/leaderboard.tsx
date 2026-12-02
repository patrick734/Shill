"use client";

import Link from "next/link";
import type { Address } from "viem";
import { useReadContract } from "wagmi";
import { IS_LIVE, SITE } from "@/config/site";
import { shill, useNames } from "@/lib/coins";
import { amount as fmt, short } from "@/lib/format";

type Stats = { volume: bigint; earned: bigint; swaps: number };

/** A coin's shillers, ranked by the HYPE swapped through their links. */
export function Leaderboard({ coin }: { coin: Address }) {
  const page = useReadContract({ ...shill, functionName: "shillers", args: [coin, 0n, BigInt(SITE.shillersSize)], query: { enabled: IS_LIVE, refetchInterval: 15_000 } }).data as
    | readonly [readonly Address[], readonly Stats[]]
    | undefined;
  const rows = (page?.[0] ?? []).map((a, i) => ({ a, s: page![1][i] })).sort((x, y) => (y.s.volume > x.s.volume ? 1 : -1)).slice(0, 15);
  const name = useNames(rows.map((r) => r.a));
  return (
    <div className="panel p-4 sm:p-5">
      <span className="label">Top shillers of this coin</span>
      {!rows.length ? (
        <p className="mt-2 text-sm text-muted">Nobody has shared this coin yet. Copy your link and be first.</p>
      ) : (
        <ol className="num mt-2 divide-y divide-line border border-line text-[12.5px]">
          {rows.map(({ a, s }, i) => (
            <li key={a} className="grid grid-cols-[28px_1fr_auto_auto] items-center gap-3 px-3 py-2">
              <span className="text-dim">{i + 1}</span>
              <Link href={`/shiller/${a}`} className="truncate text-soft hover:text-gold">
                {name(a) ?? short(a)}
              </Link>
              <span className="text-muted">{fmt(s.volume)} HYPE</span>
              <span className="text-gold">+{fmt(s.earned, 18, 5)}</span>
            </li>
          ))}
        </ol>
      )}
    </div>
  );
}
