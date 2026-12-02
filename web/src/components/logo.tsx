import { SITE } from "@/config/site";

/** The Shill mark: a megaphone (rose) with sound waves (yellow). Drawn on a 64 grid. */
export const HORN = "M10 26h8l22-12v36L18 38h-8a2 2 0 0 1-2-2v-8a2 2 0 0 1 2-2zm8 13 4 13h6l-3-11z";
export const WAVES = "M47 24c3 2 4 5 4 8s-1 6-4 8M53 18c5 4 7 9 7 14s-2 10-7 14";

export function LogoMark({ size = 32, glow = false }: { size?: number; glow?: boolean }) {
  return (
    <svg width={size} height={size} viewBox="0 0 64 64" fill="none" aria-hidden="true" style={glow ? { filter: "drop-shadow(0 0 10px rgba(251,113,133,0.45))" } : undefined}>
      <path d={HORN} fill="#FB7185" />
      <path d={WAVES} stroke="#FACC15" strokeWidth="4" strokeLinecap="round" />
    </svg>
  );
}

/** The brand name as a logo, in rose. */
export function Wordmark({ className = "" }: { className?: string }) {
  return <span className={`font-semibold tracking-tight text-gold ${className}`}>{SITE.brand.name}</span>;
}
