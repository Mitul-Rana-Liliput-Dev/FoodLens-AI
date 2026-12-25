"use client";

import Link from "next/link";
import { usePathname, useRouter } from "next/navigation";
import type { ReactNode } from "react";

import { createClient } from "../lib/supabase/browser";

type AdminShellProps = {
  email: string;
  role: string;
  children: ReactNode;
};

const NAV_ITEMS = [
  { href: "/dashboard", label: "Overview" },
  { href: "/dashboard/foods", label: "Foods & Verification" },
  { href: "/dashboard/recipes", label: "Recipes & Dishes" },
  { href: "/dashboard/import", label: "Bulk Import & USDA" },
  { href: "/dashboard/feedback", label: "Feedback & AI Quality" },
  { href: "/dashboard/users", label: "Users & Roles" },
];

export function AdminShell({ email, role, children }: AdminShellProps) {
  const pathname = usePathname();
  const router = useRouter();

  async function signOut() {
    await createClient().auth.signOut();
    router.push("/login");
    router.refresh();
  }

  return (
    <div className="admin-layout">
      <aside className="sidebar">
        <div className="brand">
          <span className="brand-title">FoodLens AI</span>
          <span className="brand-sub">Operations Console</span>
        </div>
        <nav className="nav-list" aria-label="Admin navigation">
          {NAV_ITEMS.map((item) => {
            const active = item.href === "/dashboard" ? pathname === "/dashboard" : pathname.startsWith(item.href);
            return (
              <Link key={item.href} href={item.href} className={`nav-link${active ? " active" : ""}`}>
                {item.label}
              </Link>
            );
          })}
        </nav>
        <div className="sidebar-footer">
          <div>{email}</div>
          <div>Role: {role}</div>
          <button type="button" className="btn-secondary btn-sm" onClick={() => void signOut()}>
            Sign out
          </button>
        </div>
      </aside>
      <main className="main-content">{children}</main>
    </div>
  );
}
