import { AdminShell } from "../../../components/admin-shell";
import { requireAdminUser } from "../../../lib/auth";
import { FeedbackTable } from "./feedback-table";

export default async function FeedbackPage() {
  const { supabase, user, profile } = await requireAdminUser();
  const [{ data: feedback, error }, { data: aiFeedback }] = await Promise.all([
    supabase
      .from("user_feedback")
      .select("id,category,rating,subject,description,priority,status,admin_response,created_at")
      .order("created_at", { ascending: false })
      .limit(100),
    supabase
      .from("ai_analysis_feedback")
      .select("id,outcome,problem_types,correction,created_at")
      .order("created_at", { ascending: false })
      .limit(50),
  ]);

  const ratings = (feedback ?? []).map((item) => item.rating).filter((rating): rating is number => rating !== null);
  const average = ratings.length ? (ratings.reduce((sum, rating) => sum + rating, 0) / ratings.length).toFixed(2) : "n/a";
  const pending = (feedback ?? []).filter((item) => !["resolved", "declined"].includes(item.status)).length;

  const aiTotal = aiFeedback?.length ?? 0;
  const aiAccurate = (aiFeedback ?? []).filter((item) => item.outcome === "accurate").length;

  return (
    <AdminShell email={user.email ?? "admin"} role={profile.role}>
      <div className="page-header">
        <div>
          <h1 className="page-title">Feedback & AI Quality</h1>
          <p className="page-subtitle">
            Respond to user reports and inspect AI recognition corrections to improve food accuracy.
          </p>
        </div>
      </div>

      {error && (
        <p className="alert alert-error" role="alert">
          Unable to load feedback.
        </p>
      )}

      <section className="grid-stats" aria-label="Feedback statistics">
        <div className="card">
          <p className="stat-label">User Feedback</p>
          <p className="stat-value">{feedback?.length ?? 0}</p>
        </div>
        <div className="card">
          <p className="stat-label">Average Rating</p>
          <p className="stat-value">{average}</p>
        </div>
        <div className="card">
          <p className="stat-label">Pending Queue</p>
          <p className="stat-value">{pending}</p>
        </div>
        <div className="card">
          <p className="stat-label">AI Scan Reviews</p>
          <p className="stat-value">{aiTotal} ({aiTotal ? Math.round((aiAccurate / aiTotal) * 100) : 0}% OK)</p>
        </div>
      </section>

      <div className="stack">
        <h2 style={{ margin: 0, fontSize: "1.15rem" }}>User Feedback Queue</h2>
        <FeedbackTable initialFeedback={feedback ?? []} />

        <h2 style={{ margin: "12px 0 0", fontSize: "1.15rem" }}>Recent AI Analysis Corrections</h2>
        <div className="card table-wrap">
          <table>
            <thead>
              <tr>
                <th>Outcome</th>
                <th>Reported Issues</th>
                <th>User Correction</th>
                <th>Date</th>
              </tr>
            </thead>
            <tbody>
              {(aiFeedback ?? []).map((entry) => (
                <tr key={entry.id}>
                  <td>
                    <span className={`badge badge-${entry.outcome === "accurate" ? "verified" : entry.outcome === "partially_accurate" ? "pending_review" : "rejected"}`}>
                      {entry.outcome}
                    </span>
                  </td>
                  <td>{(entry.problem_types ?? []).join(", ") || "—"}</td>
                  <td>{entry.correction ?? "—"}</td>
                  <td>{new Date(entry.created_at).toLocaleDateString()}</td>
                </tr>
              ))}
              {aiTotal === 0 && (
                <tr>
                  <td colSpan={4} style={{ textAlign: "center", color: "var(--text-muted)" }}>
                    No AI analysis feedback submitted yet.
                  </td>
                </tr>
              )}
            </tbody>
          </table>
        </div>
      </div>
    </AdminShell>
  );
}
