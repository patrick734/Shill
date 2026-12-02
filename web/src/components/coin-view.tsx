"use client";

import type { Address } from "viem";
import { useAccount, useReadContract } from "wagmi";
import { IS_LIVE } from "@/config/site";
import { shill, useCoin, useNames, useWallet } from "@/lib/coins";
import { explorerAddress } from "@/lib/chain";
import { amount as fmt, short } from "@/lib/format";
import { CoinArt } from "./coin-art";
import { Feed } from "./feed";
import { Leaderboard } from "./leaderboard";
import { LinkBox } from "./link-box";
import { SwapBox } from "./swap-box";
import { Stat } from "./ui";

/** A coin's page: buy or sell it through the link you arrived by, get your own link, and see who shills it most. */
export function CoinView({ coin, refParam }: { coin: Address; refParam?: string }) {
  const { address } = useAccount();
  const c = useCoin(coin);
  const ref = useWallet(refParam ?? "");
  const referrer = ref.wallet && ref.wallet.toLowerCase() !== address?.toLowerCase() ? ref.wallet : undefined;
  const refName = useNames(referrer ? [referrer] : [])(referrer ?? "");
  const refLabel = referrer ? (ref.label ?? refName ?? short(referrer)) : undefined;
  const q = { enabled: IS_LIVE, refetchInterval: 12_000 };
  const vol = useReadContract({ ...shill, functionName: "volume", args: [coin], query: q }).data as bigint | undefined;
  const referred = useReadContract({ ...shill, functionName: "referredVolume", args: [coin], query: q }).data as bigint | undefined;
  const count = useReadContract({ ...shill, functionName: "shillerCount", args: [coin], query: q }).data as bigint | undefined;
  return (
    <div className="space-y-4">
      <div className="panel p-4 sm:p-5">
        <div className="flex flex-wrap items-center gap-4">
          <CoinArt src={c.image} symbol={c.symbol} size={72} />
          <div className="min-w-0 flex-1">
            <span className="label">{refLabel ? `Shared with you by ${refLabel}` : "Buy, sell or shill"}</span>
            <h1 className="mt-1 break-words text-[24px] font-semibold tracking-tight sm:text-[32px]">
              {c.name ?? "…"} <span className="text-gold">{c.symbol ? `$${c.symbol}` : ""}</span>
            </h1>
            {c.description && <p className="mt-1 line-clamp-2 text-[13.5px] leading-relaxed text-soft">{c.description}</p>}
          </div>
        </div>
        <div className="mt-4 grid grid-cols-2 gap-2.5 sm:grid-cols-4">
          <Stat label="Swapped here" accent="gold" value={fmt(vol ?? 0n)} sub="HYPE" />
          <Stat label="Through links" value={fmt(referred ?? 0n)} sub="HYPE" />
          <Stat label="Shillers" value={String(count ?? 0n)} />
          <Stat label="Coin" accent="sea" value={short(coin)} sub={<a href={explorerAddress(coin)} target="_blank" rel="noreferrer" className="hover:text-sea">explorer ↗</a>} />
        </div>
        {refParam && ref.error && <p className="num mt-3 text-[12px] text-amber">This link&apos;s sharer ({refParam}) couldn&apos;t be found, so nobody is credited.</p>}
      </div>
      <div className="grid gap-4 lg:grid-cols-[1fr_380px]">
        <div className="space-y-4">
          <Leaderboard coin={coin} />
          <Feed coin={coin} title={`Latest swaps of ${c.symbol ? `$${c.symbol}` : "this coin"}`} />
        </div>
        <div className="space-y-4">
          <div className="panel p-4 sm:p-5">
            {refLabel && <p className="num mb-3 text-[12px] text-sea">Swaps here credit {refLabel}.</p>}
            <SwapBox coin={coin} referrer={referrer} refLabel={refLabel} symbol={c.symbol} decimals={c.decimals ?? 18} />
          </div>
          <div className="panel p-4 sm:p-5">
            <span className="label">Your link for this coin</span>
            <div className="mt-3">
              <LinkBox coin={coin} />
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}
