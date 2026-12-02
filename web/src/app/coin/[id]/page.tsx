import type { Metadata } from "next";
import { notFound } from "next/navigation";
import { CoinView } from "@/components/coin-view";
import { Footer } from "@/components/footer";
import { Header } from "@/components/header";
import { SITE } from "@/config/site";

export const metadata: Metadata = { title: `Shill · ${SITE.brand.name}` };

export default async function Page({ params, searchParams }: { params: Promise<{ id: string }>; searchParams: Promise<{ r?: string }> }) {
  const { id } = await params;
  const { r } = await searchParams;
  if (!/^0x[0-9a-fA-F]{40}$/.test(id)) notFound();
  const ref = typeof r === "string" && /^(0x[0-9a-fA-F]{40}|[a-z0-9-]{1,63}\.ely)$/i.test(r) ? r : undefined;
  return (
    <div id="top">
      <Header />
      <main className="mx-auto max-w-[1100px] px-4 py-8 pb-16 sm:px-6">
        <CoinView coin={id as `0x${string}`} refParam={ref} />
      </main>
      <Footer />
    </div>
  );
}
