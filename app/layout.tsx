import type { Metadata } from "next";
import "./globals.css";

export const metadata: Metadata = { title: "Sway — Microlearning that moves", description: "Create beautiful, mobile-first learning in minutes." };

export default function RootLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return (
    <html lang="en" suppressHydrationWarning>
      <body suppressHydrationWarning>{children}</body>
    </html>
  );
}
