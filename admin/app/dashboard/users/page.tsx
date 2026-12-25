import { AdminShell } from "../../../components/admin-shell";
import { requireAdminUser } from "../../../lib/auth";

export default async function UsersPage() {
  const { supabase, user, profile } = await requireAdminUser();
  const { data: profiles, error } = await supabase
    .from("profiles")
    .select("id, full_name, role, preferred_language, onboarding_completed, created_at")
    .order("created_at", { ascending: false })
    .limit(100);

  const rows = profiles ?? [];

  return (
    <AdminShell email={user.email ?? "admin"} role={profile.role}>
      <div className="page-header">
        <div>
          <h1 className="page-title">Users &amp; Roles</h1>
          <p className="page-subtitle">
            Review registered user profiles, preferred language, onboarding status, and assigned roles.
          </p>
        </div>
      </div>

      {error ? (
        <section className="card">
          <p style={{ margin: 0, color: "#b91c1c" }}>Unable to load users: {error.message}</p>
        </section>
      ) : (
        <section className="card" style={{ overflowX: "auto" }}>
          <table className="table">
            <thead>
              <tr>
                <th>Name</th>
                <th>Role</th>
                <th>Language</th>
                <th>Onboarding</th>
                <th>Joined</th>
                <th>User ID</th>
              </tr>
            </thead>
            <tbody>
              {rows.length === 0 ? (
                <tr>
                  <td colSpan={6} style={{ color: "var(--text-muted)" }}>
                    No user profiles found.
                  </td>
                </tr>
              ) : (
                rows.map((row) => (
                  <tr key={row.id}>
                    <td>{row.full_name || "—"}</td>
                    <td>{row.role || "user"}</td>
                    <td>{row.preferred_language || "en"}</td>
                    <td>{row.onboarding_completed ? "Completed" : "Pending"}</td>
                    <td>{row.created_at ? new Date(row.created_at).toLocaleDateString() : "—"}</td>
                    <td style={{ fontFamily: "monospace", fontSize: "0.8rem" }}>{row.id}</td>
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </section>
      )}
    </AdminShell>
  );
}
