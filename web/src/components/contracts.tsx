"use client";

import { SITE } from "@/config/site";
import { explorerAddress } from "@/lib/chain";
import { Section } from "./ui";

/** What the contracts guarantee, and every address worth checking. */
export function Contracts() {
  const a = SITE.addresses;
  const rows: [string, string][] = [
    ["Shill router", a.shill],
    ["Fee vault", a.feeVault],
    ["$" + SITE.brand.ticker + " token", a.token],
  ];
  const rules = [
    "Swaps go straight through each coin's Montra pool on the Uniswap v4 PoolManager, with a slippage limit and a deadline you set. Nothing stays in Shill between swaps except unclaimed earnings.",
    "Shill's fee (1% at launch, never more than 1.5%) is taken in HYPE: from what you pay on a buy, from what you get on a sell. The pool charges its own fee on top.",
    "Half of the fee (never less than 30%) goes to whoever shared the link, a quarter to the coin's creator (read from the coin), the rest to the fee vault.",
    "A link that names the buyer's own wallet earns nothing, so links can't be used as a discount.",
    "Earnings are claimed whenever you like; anyone can press claim for anyone, and it always pays the wallet that earned it.",
    "The team can change the fee within its cap and the shares within their bounds, nothing else.",
  ];
  return (
    <Section id="contracts" index="05" title="Contracts & guarantees">
      <div className="grid gap-5 lg:grid-cols-2">
        <ul className="space-y-2 text-[13.5px] leading-relaxed text-soft">
          {rules.map((r) => (
            <li key={r} className="flex gap-2.5">
              <span className="num text-gold">›</span>
              {r}
            </li>
          ))}
        </ul>
        <div className="divide-y divide-line self-start border border-line">
          {rows.map(([label, addr]) => (
            <div key={label} className="flex flex-wrap items-center justify-between gap-x-4 gap-y-1 px-3.5 py-2.5">
              <span className="text-[13px] text-soft">{label}</span>
              {addr ? (
                <a href={explorerAddress(addr)} target="_blank" rel="noreferrer" className="num break-all text-[11.5px] text-sea hover:underline">
                  {addr} ↗
                </a>
              ) : (
                <span className="num text-[11.5px] text-dim">at launch</span>
              )}
            </div>
          ))}
        </div>
      </div>
    </Section>
  );
}
