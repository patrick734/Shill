"use client";

import Link from "next/link";
import { useAccount } from "wagmi";
import { IS_LIVE } from "@/config/site";
import { ClaimBox } from "./claim-box";
import { Section } from "./ui";

/** The connected wallet's earnings, as a shiller and (if it launched coins) as a creator. */
export function Earnings() {
  const { address } = useAccount();
  return (
    <Section id="mine" index="04" title="My earnings">
      <div className="grid gap-5 lg:grid-cols-2">
        <p className="text-[14px] leading-relaxed text-soft">
          Open any coin, copy your link and share it. Every buy or sell through it pays you half of Shill&apos;s fee. If you launched a coin on Montra, you also earn a quarter of the fee
          on every swap of it here, whoever shared it. One balance covers both; claim it whenever you like.
          {address && (
            <>
              {" "}
              <Link href={`/shiller/${address}`} className="text-gold hover:underline">
                Your public page →
              </Link>
            </>
          )}
        </p>
        <div className="border border-line bg-panel-2/40 p-3.5">
          {!IS_LIVE ? (
            <p className="text-sm text-muted">Earnings show here once Shill is live.</p>
          ) : !address ? (
            <p className="text-sm text-muted">Connect your wallet to see what you&apos;ve earned.</p>
          ) : (
            <ClaimBox creator={address} mine />
          )}
        </div>
      </div>
    </Section>
  );
}
