import Link from "next/link";

import { AdminShell } from "../../components/admin-shell";
import { requireAdminUser } from "../../lib/auth";

export default async function DashboardPage() {
  const { supabase, user, profile } = await requireAdminUser();
  const [total, verified, pending, draft, openFeedback, analysisFeedback] = await Promise.all([
    supabase.from("food_items").select("id", { count: "exact", head: true }),
    supabase.from("food_items").select("id", { count: "exact", head: true }).eq("verification_status", "verified"),
    supabase.from("food_items").select("id", { count: "exact", head: true }).eq("verification_status", "pending_review"),
    supabase.from("food_items").select("id", { count: "exact", head: true }).eq("verification_status", "draft"),
    supabase
      .from("user_feedback")
      .select("id", { count: "exact", head: true })
      .in("status", ["submitted", "under_review", "in_progress"]),
    supabase.from("ai_analysis_feedback").select("outcome").limit(500),
  ]);

  const aiRows = analysisFeedback.data ?? [];
  const accurateCount = aiRows.filter((row) => row.outcome === "accurate").length;
  const aiAccuracy = aiRows.length ? `${Math.round((accurateCount / aiRows.length) * 100)}%` : "n/a";

  return (
    <AdminShell email={user.email ?? "admin"} role={profile.role}>
      <div className="page-header">
        <div>
          <h1 className="page-title">Operations Overview</h1>
          <p className="page-subtitle">
            Monitor verified nutrition coverage, food review queue, and AI scan feedback.
          </p>
        </div>
        <div className="row-actions">
          <Link href="/dashboard/foods" className="btn">
            Manage foods
          </Link>
          <Link href="/dashboard/import" className="btn btn-secondary">
            Import dataset / USDA
          </Link>
        </div>
      </div>

      <section className="grid-stats" aria-label="Operations metrics">
        <div className="card">
          <p className="stat-label">Total Foods</p>
          <p className="stat-value">{total.count ?? 0}</p>
        </div>
        <div className="card">
          <p className="stat-label">Verified Foods</p>
          <p className="stat-value">{verified.count ?? 0}</p>
        </div>
        <div className="card">
          <p className="stat-label">Pending Review</p>
          <p className="stat-value">{pending.count ?? 0}</p>
        </div>
        <div className="card">
          <p className="stat-label">Drafts</p>
          <p className="stat-value">{draft.count ?? 0}</p>
        </div>
        <div className="card">
          <p className="stat-label">Open Feedback</p>
          <p className="stat-value">{openFeedback.count ?? 0}</p>
        </div>
        <div className="card">
          <p className="stat-label">AI Accurate Rate</p>
          <p className="stat-value">{aiAccuracy}</p>
        </div>
      </section>

      <section className="card stack">
        <h2 style={{ margin: 0, fontSize: "1.1rem" }}>Launch Readiness Checklist</h2>
        <ul style={{ margin: 0, paddingLeft: "20px", color: "var(--text-muted)" }}>
          <li>Import Bangladeshi starter food catalog or USDA FoodData Central records via Bulk Import.</li>
          <li>Attach per-100g nutrient values & household serving sizes before marking foods as verified.</li>
          <li>Review user AI analysis corrections regularly to improve recognition accuracy.</li>
        </ul>
      </section>
    </AdminShell>
  );
}
