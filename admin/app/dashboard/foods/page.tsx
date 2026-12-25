import { AdminShell } from "../../../components/admin-shell";
import { requireAdminUser } from "../../../lib/auth";
import { FoodsManager } from "./foods-manager";

type SearchParams = Promise<{ q?: string; status?: string }>;

export default async function FoodsPage({ searchParams }: { searchParams: SearchParams }) {
  const { supabase, user, profile } = await requireAdminUser();
  const { q, status } = await searchParams;

  let query = supabase
    .from("food_items")
    .select("id,name_en,name_bn,category_id,food_type,food_state,cooking_method,verification_status,updated_at")
    .order("updated_at", { ascending: false });
  if (status) query = query.eq("verification_status", status);
  if (q) query = query.or(`name_en.ilike.%${q}%,name_bn.ilike.%${q}%`);

  const [{ data: foods, error }, { data: categories }, { data: nutrients }] = await Promise.all([
    query.limit(100),
    supabase.from("food_categories").select("id,name_en,name_bn").order("name_en"),
    supabase.from("nutrients").select("id,name_en,nutrient_code,unit").order("name_en"),
  ]);

  return (
    <AdminShell email={user.email ?? "admin"} role={profile.role}>
      <div className="page-header">
        <div>
          <h1 className="page-title">Food Database & Verification</h1>
          <p className="page-subtitle">
            Review food records, attach per-100g nutrition and servings, and verify entries for public search.
          </p>
        </div>
      </div>

      <form className="card toolbar">
        <input name="q" defaultValue={q} placeholder="Search English or Bangla name" style={{ minWidth: "240px", flex: 1 }} />
        <select name="status" defaultValue={status ?? ""}>
          <option value="">All statuses</option>
          <option value="draft">Draft</option>
          <option value="pending_review">Pending review</option>
          <option value="verified">Verified</option>
          <option value="rejected">Rejected</option>
        </select>
        <button type="submit">Filter</button>
      </form>

      {error && (
        <p className="alert alert-error" role="alert">
          Unable to load food records.
        </p>
      )}

      <FoodsManager
        initialFoods={foods ?? []}
        categories={categories ?? []}
        nutrients={nutrients ?? []}
      />
    </AdminShell>
  );
}
