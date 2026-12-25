import { AdminShell } from "../../../components/admin-shell";
import { requireAdminUser } from "../../../lib/auth";
import { ImportTools } from "./import-tools";

export default async function ImportPage() {
  const { supabase, user, profile } = await requireAdminUser();
  const { data: categories } = await supabase
    .from("food_categories")
    .select("id,name_en,name_bn")
    .order("name_en");

  return (
    <AdminShell email={user.email ?? "admin"} role={profile.role}>
      <div className="page-header">
        <div>
          <h1 className="page-title">Bulk Import & USDA Adapter</h1>
          <p className="page-subtitle">
            Seed verified food compositions with full source provenance without manual one-by-one entry.
          </p>
        </div>
      </div>

      <ImportTools categories={categories ?? []} />
    </AdminShell>
  );
}
