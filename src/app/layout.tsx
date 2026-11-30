import type { Metadata, Viewport } from "next";
import { Hind_Siliguri } from "next/font/google";
import type { ReactNode } from "react";
import "./globals.css";

const hind = Hind_Siliguri({
  subsets: ["bengali", "latin"],
  weight: ["400", "600", "700"],
  variable: "--font-hind",
  display: "swap",
});

export const metadata: Metadata = {
  title: "আমল প্ল্যানার — অভ্যাস ট্র্যাকার ও ক্যালেন্ডার",
  description: "দৈনিক চেক, মাসিক অভ্যাস ট্র্যাকার ও ক্যালেন্ডার প্ল্যানার",
};

export const viewport: Viewport = {
  width: "device-width",
  initialScale: 1,
  viewportFit: "cover",
};

export default function RootLayout({ children }: { children: ReactNode }) {
  return (
    <html lang="bn" className={hind.variable} suppressHydrationWarning>
      <body>{children}</body>
    </html>
  );
}
