import type { Metadata } from "next";
import { notFound } from "next/navigation";
import { Footer } from "@/components/footer";
import { Header } from "@/components/header";
import { ShillerView } from "@/components/shiller-view";
import { SITE } from "@/config/site";

export const metadata: Metadata = { title: `Shiller · ${SITE.brand.name}` };

export default async function Page({ params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  if (!/^0x[0-9a-fA-F]{40}$/.test(id)) notFound();
  return (
    <div id="top">
      <Header />
      <main className="mx-auto max-w-[1100px] px-4 py-8 pb-16 sm:px-6">
        <ShillerView account={id as `0x${string}`} />
      </main>
      <Footer />
    </div>
  );
}
