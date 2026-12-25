import { AdminShell } from "../../../components/admin-shell";
import { requireAdminUser } from "../../../lib/auth";
import { RecipesManager } from "./recipes-manager";

export default async function RecipesPage() {
  const { supabase, user, profile } = await requireAdminUser();
  const { data: recipes, error } = await supabase
    .from("recipes")
    .select("id,name_en,name_bn,cooking_method,yield_weight_g,servings,verification_status")
    .order("updated_at", { ascending: false })
    .limit(100);

  return (
    <AdminShell email={user.email ?? "admin"} role={profile.role}>
      <div className="page-header">
        <div>
          <h1 className="page-title">Recipes & Mixed Dishes</h1>
          <p className="page-subtitle">
            Manage composite Bangladeshi dishes with yield weights and household servings.
          </p>
        </div>
      </div>

      {error && (
        <p className="alert alert-error" role="alert">
          Unable to load recipes.
        </p>
      )}

      <RecipesManager initialRecipes={recipes ?? []} />
    </AdminShell>
  );
}
