import type { Metadata } from "next";
import { Bullets, DocLayout, type DocSection } from "@/components/doc-layout";
import { ELYSIUM, SITE } from "@/config/site";
import { explorerAddress } from "@/lib/chain";

export const metadata: Metadata = { title: `Docs · ${SITE.brand.name}` };

function A({ address }: { address?: string }) {
  if (!address) return <span className="num text-[12px] text-dim">at launch</span>;
  return (
    <a href={explorerAddress(address)} target="_blank" rel="noreferrer" className="num break-all text-[12px] text-sea hover:underline">
      {address} ↗
    </a>
  );
}

export default function Docs() {
  const t = SITE.brand.ticker;
  const sections: DocSection[] = [
    {
      id: "what",
      title: "What Shill does",
      body: (
        <p>
          Shill gives everyone a referral link for any coin launched on Montra on Elysium (chain {ELYSIUM.id}). Swaps made through your link pay you part of Shill&apos;s fee; the coin&apos;s
          creator gets another part. Swaps go straight through the coin&apos;s Uniswap v4 pool.
        </p>
      ),
    },
    {
      id: "share",
      title: "Sharing a coin",
      body: (
        <Bullets
          items={[
            <>Paste a coin&apos;s address, connect your wallet and copy your link. It uses your .ely name if you have one set as primary.</>,
            <>Anyone who buys or sells on that page through your link credits you with half of Shill&apos;s fee on that swap. Your own swaps through your own link earn nothing.</>,
            <>Each coin has a leaderboard of its shillers, and every shiller has a public page.</>,
          ]}
        />
      ),
    },
    {
      id: "swap",
      title: "Swapping",
      body: (
        <Bullets
          items={[
            <>Choose Buy or Sell and an amount; the page shows a live quote and the least you&apos;ll accept with your slippage setting. Each swap has a 5-minute deadline.</>,
            <>Every swap pays the pool&apos;s own fee plus Shill&apos;s fee. New coins move fast; you can lose what you put in.</>,
          ]}
        />
      ),
    },
    {
      id: "earn",
      title: "Earnings",
      body: (
        <p>
          Referrers and creators share one balance per wallet. Claim it from the home page or your public page whenever you like; anyone can press claim for a wallet, and the HYPE always
          goes to that wallet.
        </p>
      ),
    },
    {
      id: "token",
      title: `Fees and $${t}`,
      body: <p>Shill&apos;s fee is 1% at launch (capped at 1.5%): 50% to the referrer, 25% to the coin&apos;s creator, 25% to the fee vault, which sends it only to the treasury. ${t} is Shill&apos;s token on Montra.</p>,
    },
    {
      id: "contracts",
      title: "Contracts & addresses",
      body: (
        <div className="space-y-2">
          {[
            ["Shill router", SITE.addresses.shill],
            ["Fee vault", SITE.addresses.feeVault],
            [`$${t} token`, SITE.addresses.token],
          ].map(([k, v]) => (
            <div key={k} className="flex flex-wrap items-baseline justify-between gap-x-4 gap-y-1 border-b border-line pb-2">
              <span className="text-text">{k}</span>
              <A address={v || undefined} />
            </div>
          ))}
        </div>
      ),
    },
    {
      id: "devs",
      title: "For developers",
      body: (
        <p>
          Swap with <span className="num">buy(coin, referrer, minOut, deadline)</span> and <span className="num">sell(coin, referrer, amountIn, minOut, deadline)</span>; quote with{" "}
          <span className="num">quoteBuy</span> / <span className="num">quoteSell</span>. Leaderboards: <span className="num">shillers(coin, start, limit)</span>,{" "}
          <span className="num">coinsOf(referrer)</span>, <span className="num">shillerOf(coin, referrer)</span>. Earnings: <span className="num">owed</span>, <span className="num">claim</span>.
          Event: <span className="num">Swapped</span>.
        </p>
      ),
    },
  ];
  return (
    <DocLayout
      label="Docs"
      title={`How ${SITE.brand.name} works`}
      summary={<p>Share a link for any Montra coin; you earn half the fee on every swap made through it, and the coin&apos;s creator a quarter.</p>}
      sections={sections}
    />
  );
}
