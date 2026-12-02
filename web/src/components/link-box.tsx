"use client";

import { useState } from "react";
import type { Address } from "viem";
import { useAccount } from "wagmi";
import { SITE } from "@/config/site";
import { useNames } from "@/lib/coins";

/** Your referral link for a coin, ready to copy. Uses your .ely name when you have one. */
export function LinkBox({ coin }: { coin: Address }) {
  const { address } = useAccount();
  const name = useNames(address ? [address] : [])(address ?? "");
  const [copied, setCopied] = useState(false);
  if (!address) return <p className="text-[13px] text-muted">Connect your wallet to get your link for this coin.</p>;
  const origin = typeof window !== "undefined" ? window.location.origin : SITE.links.site;
  const url = `${origin}/coin/${coin}?r=${name ?? address}`;
  const copy = async () => {
    try {
      await navigator.clipboard.writeText(url);
      setCopied(true);
      setTimeout(() => setCopied(false), 1800);
    } catch {
      setCopied(false);
    }
  };
  return (
    <div className="space-y-2">
      <div className="num break-all border border-line bg-panel-2 px-3 py-2.5 text-[12px] text-soft">{url}</div>
      <button onClick={() => void copy()} className="btn btn-gold h-10 w-full">
        {copied ? "Copied" : "Copy my link"}
      </button>
      <p className="text-[12px] leading-relaxed text-muted">Anyone who buys or sells through this link pays you half of Shill&apos;s fee on that swap. You claim it here whenever you like.</p>
    </div>
  );
}
