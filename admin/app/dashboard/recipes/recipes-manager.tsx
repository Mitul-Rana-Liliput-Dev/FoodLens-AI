"use client";

import { FormEvent, useState } from "react";

import { adminApiFetch } from "../../../lib/api";

export type RecipeRow = {
  id: string;
  name_en: string;
  name_bn: string;
  cooking_method: string | null;
  yield_weight_g: number | null;
  servings: number | null;
  verification_status: string;
};

export function RecipesManager({ initialRecipes }: { initialRecipes: RecipeRow[] }) {
  const [recipes, setRecipes] = useState<RecipeRow[]>(initialRecipes);
  const [nameEn, setNameEn] = useState("");
  const [nameBn, setNameBn] = useState("");
  const [cookingMethod, setCookingMethod] = useState("");
  const [yieldWeight, setYieldWeight] = useState("");
  const [servings, setServings] = useState("");
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState<{ kind: "success" | "error"; text: string } | null>(null);

  async function createRecipe(event: FormEvent) {
    event.preventDefault();
    setBusy(true);
    setMessage(null);
    try {
      const created = await adminApiFetch<RecipeRow>("/admin/recipes", {
        method: "POST",
        body: JSON.stringify({
          name_en: nameEn.trim(),
          name_bn: nameBn.trim(),
          cooking_method: cookingMethod.trim() || null,
          yield_weight_g: yieldWeight ? Number(yieldWeight) : null,
          servings: servings ? Number(servings) : null,
          verification_status: "pending_review",
        }),
      });
      setRecipes([created, ...recipes]);
      setNameEn("");
      setNameBn("");
      setCookingMethod("");
      setYieldWeight("");
      setServings("");
      setMessage({ kind: "success", text: `Created recipe "${created.name_en}".` });
    } catch (error) {
      setMessage({ kind: "error", text: error instanceof Error ? error.message : "Unable to create recipe." });
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="stack">
      {message && (
        <div className={`alert ${message.kind === "error" ? "alert-error" : "alert-success"}`} role="status">
          {message.text}
        </div>
      )}

      <form onSubmit={createRecipe} className="card stack">
        <h2 style={{ margin: 0, fontSize: "1.05rem" }}>Add Mixed Dish / Recipe</h2>
        <div className="form-grid">
          <label className="field">
            English Name
            <input required value={nameEn} onChange={(e) => setNameEn(e.target.value)} placeholder="Bhuna Khichuri" />
          </label>
          <label className="field">
            Bangla Name
            <input required value={nameBn} onChange={(e) => setNameBn(e.target.value)} placeholder="ভুনা খিচুড়ি" />
          </label>
          <label className="field">
            Cooking Method
            <input value={cookingMethod} onChange={(e) => setCookingMethod(e.target.value)} placeholder="pan_cooked" />
          </label>
          <label className="field">
            Yield Weight (g)
            <input type="number" step="0.1" min="1" value={yieldWeight} onChange={(e) => setYieldWeight(e.target.value)} />
          </label>
          <label className="field">
            Servings
            <input type="number" step="0.5" min="0.5" value={servings} onChange={(e) => setServings(e.target.value)} />
          </label>
        </div>
        <div>
          <button type="submit" disabled={busy}>
            {busy ? "Saving..." : "Save recipe"}
          </button>
        </div>
      </form>

      <div className="card table-wrap">
        <table>
          <thead>
            <tr>
              <th>English</th>
              <th>Bangla</th>
              <th>Method</th>
              <th>Yield / Servings</th>
              <th>Status</th>
            </tr>
          </thead>
          <tbody>
            {recipes.map((r) => (
              <tr key={r.id}>
                <td><strong>{r.name_en}</strong></td>
                <td>{r.name_bn}</td>
                <td>{r.cooking_method ?? "—"}</td>
                <td>{r.yield_weight_g ?? "—"}g / {r.servings ?? "—"}</td>
                <td>
                  <span className={`badge badge-${r.verification_status}`}>{r.verification_status}</span>
                </td>
              </tr>
            ))}
            {recipes.length === 0 && (
              <tr>
                <td colSpan={5} style={{ textAlign: "center", color: "var(--text-muted)" }}>
                  No recipes created yet.
                </td>
              </tr>
            )}
          </tbody>
        </table>
      </div>
    </div>
  );
}
