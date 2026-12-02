import { Contracts } from "@/components/contracts";
import { Earnings } from "@/components/earnings";
import { Feed } from "@/components/feed";
import { Footer } from "@/components/footer";
import { Header } from "@/components/header";
import { Lookup } from "@/components/lookup";
import { Top } from "@/components/top";

export default function Home() {
  return (
    <div id="top">
      <Header />
      <main className="mx-auto max-w-[1240px] space-y-4 px-4 pb-16 sm:px-6">
        <div className="py-8 sm:py-12">
          <span className="label !text-sea">Referral links on Elysium mainnet</span>
          <h1 className="mt-3 max-w-[900px] text-[32px] font-semibold leading-[1.08] tracking-tight sm:text-[48px]">
            Shill any coin. <span className="text-gold">Get paid for every swap.</span>
          </h1>
          <p className="mt-4 max-w-[700px] text-[15px] leading-relaxed text-soft">
            Get a link for any coin launched on Montra and share it. Whenever someone buys or sells through your link, you earn half of the fee on that swap, and the coin&apos;s creator
            earns a quarter. Swaps go straight through the coin&apos;s Uniswap v4 pool.
          </p>
        </div>
        <Lookup />
        <Top />
        <Feed index="03" />
        <Earnings />
        <Contracts />
      </main>
      <Footer />
    </div>
  );
}
