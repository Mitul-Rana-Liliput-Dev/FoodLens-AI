"use client";

import { FormEvent, useState } from "react";

import { adminApiFetch } from "../../../lib/api";

export type CategoryRow = {
  id: string;
  name_en: string;
  name_bn: string;
};

export type NutrientDef = {
  id: string;
  name_en: string;
  nutrient_code: string;
  unit: string;
};

export type FoodRow = {
  id: string;
  name_en: string;
  name_bn: string;
  category_id: string;
  food_type: string;
  food_state: string;
  cooking_method: string | null;
  verification_status: string;
  updated_at: string;
};

type Props = {
  initialFoods: FoodRow[];
  categories: CategoryRow[];
  nutrients: NutrientDef[];
};

export function FoodsManager({ initialFoods, categories, nutrients }: Props) {
  const [foods, setFoods] = useState<FoodRow[]>(initialFoods);
  const [showCreate, setShowCreate] = useState(false);
  const [selectedFood, setSelectedFood] = useState<FoodRow | null>(null);
  const [statusMessage, setStatusMessage] = useState<{ kind: "success" | "error"; text: string } | null>(null);
  const [busyId, setBusyId] = useState<string | null>(null);

  const [nameEn, setNameEn] = useState("");
  const [nameBn, setNameBn] = useState("");
  const [categoryId, setCategoryId] = useState(categories[0]?.id ?? "");
  const [foodType, setFoodType] = useState("prepared_food");
  const [foodState, setFoodState] = useState("cooked");
  const [cookingMethod, setCookingMethod] = useState("");

  const [nutrientId, setNutrientId] = useState(nutrients[0]?.id ?? "");
  const [nutrientValue, setNutrientValue] = useState("");
  const [servingLabelEn, setServingLabelEn] = useState("");
  const [servingLabelBn, setServingLabelBn] = useState("");
  const [servingUnit, setServingUnit] = useState("bowl");
  const [servingGrams, setServingGrams] = useState("");

  const categoryNameById = new Map(categories.map((cat) => [cat.id, `${cat.name_en} (${cat.name_bn})`]));

  async function createFood(event: FormEvent) {
    event.preventDefault();
    setBusyId("create");
    setStatusMessage(null);
    try {
      const created = await adminApiFetch<FoodRow>("/admin/foods", {
        method: "POST",
        body: JSON.stringify({
          category_id: categoryId,
          name_en: nameEn.trim(),
          name_bn: nameBn.trim(),
          food_type: foodType,
          food_state: foodState,
          cooking_method: cookingMethod.trim() || null,
          verification_status: "pending_review",
        }),
      });
      setFoods([created, ...foods]);
      setNameEn("");
      setNameBn("");
      setCookingMethod("");
      setShowCreate(false);
      setStatusMessage({ kind: "success", text: `Created '${created.name_en}' for review.` });
    } catch (error) {
      setStatusMessage({ kind: "error", text: error instanceof Error ? error.message : "Failed to create food." });
    } finally {
      setBusyId(null);
    }
  }

  async function changeVerification(food: FoodRow, action: "verify" | "reject") {
    setBusyId(food.id);
    setStatusMessage(null);
    try {
      const updated = await adminApiFetch<FoodRow>(`/admin/foods/${food.id}/${action}`, {
        method: "POST",
        body: JSON.stringify({ reviewer_notes: action === "verify" ? "Verified via Admin Console" : "Rejected via Admin Console" }),
      });
      setFoods(foods.map((item) => (item.id === food.id ? { ...item, verification_status: updated.verification_status } : item)));
      setStatusMessage({
        kind: "success",
        text: `${food.name_en} marked as ${updated.verification_status}.`,
      });
    } catch (error) {
      setStatusMessage({ kind: "error", text: error instanceof Error ? error.message : "Action failed." });
    } finally {
      setBusyId(null);
    }
  }

  async function addNutrient(event: FormEvent) {
    event.preventDefault();
    if (!selectedFood || !nutrientId || !nutrientValue) return;
    setBusyId("nutrient");
    setStatusMessage(null);
    try {
      await adminApiFetch(`/admin/foods/${selectedFood.id}/nutrients`, {
        method: "POST",
        body: JSON.stringify({
          nutrient_id: nutrientId,
          value_per_100g: Number(nutrientValue),
          data_quality: "complete",
          verification_status: "verified",
        }),
      });
      setNutrientValue("");
      setStatusMessage({ kind: "success", text: `Saved nutrient value for ${selectedFood.name_en}.` });
    } catch (error) {
      setStatusMessage({ kind: "error", text: error instanceof Error ? error.message : "Unable to add nutrient." });
    } finally {
      setBusyId(null);
    }
  }

  async function addServing(event: FormEvent) {
    event.preventDefault();
    if (!selectedFood || !servingLabelEn.trim()) return;
    setBusyId("serving");
    setStatusMessage(null);
    try {
      await adminApiFetch(`/admin/foods/${selectedFood.id}/servings`, {
        method: "POST",
        body: JSON.stringify({
          label_en: servingLabelEn.trim(),
          label_bn: servingLabelBn.trim() || servingLabelEn.trim(),
          unit: servingUnit,
          quantity: 1,
          grams_equivalent: servingGrams ? Number(servingGrams) : null,
          is_verified_weight: Boolean(servingGrams),
        }),
      });
      setServingLabelEn("");
      setServingLabelBn("");
      setServingGrams("");
      setStatusMessage({ kind: "success", text: `Saved serving size for ${selectedFood.name_en}.` });
    } catch (error) {
      setStatusMessage({ kind: "error", text: error instanceof Error ? error.message : "Unable to add serving." });
    } finally {
      setBusyId(null);
    }
  }

  return (
    <div className="stack">
      <div className="toolbar" style={{ justifyContent: "space-between", marginBottom: 0 }}>
        <span style={{ color: "var(--text-muted)", fontSize: "0.9rem" }}>
          Showing {foods.length} record(s)
        </span>
        <button type="button" onClick={() => setShowCreate((prev) => !prev)}>
          {showCreate ? "Close form" : "+ Add food item"}
        </button>
      </div>

      {statusMessage && (
        <div className={`alert ${statusMessage.kind === "error" ? "alert-error" : "alert-success"}`} role="status">
          {statusMessage.text}
        </div>
      )}

      {showCreate && (
        <form onSubmit={createFood} className="card stack">
          <h2 style={{ margin: 0, fontSize: "1.05rem" }}>Create New Food Record</h2>
          <div className="form-grid">
            <label className="field">
              English Name
              <input required value={nameEn} onChange={(e) => setNameEn(e.target.value)} placeholder="e.g. Masoor dal" />
            </label>
            <label className="field">
              Bangla Name
              <input required value={nameBn} onChange={(e) => setNameBn(e.target.value)} placeholder="যেমন: মসুর ডাল" />
            </label>
            <label className="field">
              Category
              <select value={categoryId} onChange={(e) => setCategoryId(e.target.value)}>
                {categories.map((cat) => (
                  <option key={cat.id} value={cat.id}>
                    {cat.name_en} ({cat.name_bn})
                  </option>
                ))}
              </select>
            </label>
            <label className="field">
              Food Type
              <select value={foodType} onChange={(e) => setFoodType(e.target.value)}>
                <option value="single_ingredient">Single ingredient</option>
                <option value="prepared_food">Prepared food</option>
                <option value="mixed_dish">Mixed dish</option>
                <option value="beverage">Beverage</option>
              </select>
            </label>
            <label className="field">
              Food State
              <select value={foodState} onChange={(e) => setFoodState(e.target.value)}>
                <option value="cooked">Cooked</option>
                <option value="raw">Raw</option>
                <option value="fresh">Fresh</option>
                <option value="dried">Dried</option>
                <option value="processed">Processed</option>
                <option value="other">Other</option>
              </select>
            </label>
            <label className="field">
              Cooking Method (optional)
              <input value={cookingMethod} onChange={(e) => setCookingMethod(e.target.value)} placeholder="boiled, curry, bhuna" />
            </label>
          </div>
          <div>
            <button type="submit" disabled={busyId === "create"}>
              {busyId === "create" ? "Saving..." : "Save food"}
            </button>
          </div>
        </form>
      )}

      {selectedFood && (
        <section className="card stack">
          <div className="toolbar" style={{ justifyContent: "space-between", marginBottom: 0 }}>
            <div>
              <h2 style={{ margin: 0, fontSize: "1.05rem" }}>
                Edit Nutrition & Servings: {selectedFood.name_en} ({selectedFood.name_bn})
              </h2>
              <p className="page-subtitle">Values are stored per 100g edible portion.</p>
            </div>
            <button type="button" className="btn-secondary btn-sm" onClick={() => setSelectedFood(null)}>
              Close
            </button>
          </div>

          <div className="form-grid">
            <form onSubmit={addNutrient} className="stack" style={{ padding: "12px", background: "var(--surface-muted)", borderRadius: "8px" }}>
              <strong>Add / Update Nutrient (per 100g)</strong>
              <label className="field">
                Nutrient
                <select value={nutrientId} onChange={(e) => setNutrientId(e.target.value)}>
                  {nutrients.map((n) => (
                    <option key={n.id} value={n.id}>
                      {n.name_en} ({n.unit})
                    </option>
                  ))}
                </select>
              </label>
              <label className="field">
                Value per 100g
                <input
                  type="number"
                  step="0.01"
                  min="0"
                  required
                  value={nutrientValue}
                  onChange={(e) => setNutrientValue(e.target.value)}
                />
              </label>
              <button type="submit" className="btn-sm" disabled={busyId === "nutrient"}>
                {busyId === "nutrient" ? "Saving..." : "Save nutrient"}
              </button>
            </form>

            <form onSubmit={addServing} className="stack" style={{ padding: "12px", background: "var(--surface-muted)", borderRadius: "8px" }}>
              <strong>Add Household Serving Size</strong>
              <label className="field">
                Label (English)
                <input
                  required
                  value={servingLabelEn}
                  onChange={(e) => setServingLabelEn(e.target.value)}
                  placeholder="1 medium bowl"
                />
              </label>
              <label className="field">
                Label (Bangla)
                <input
                  value={servingLabelBn}
                  onChange={(e) => setServingLabelBn(e.target.value)}
                  placeholder="১ মাঝারি বাটি"
                />
              </label>
              <div className="form-grid">
                <label className="field">
                  Unit
                  <select value={servingUnit} onChange={(e) => setServingUnit(e.target.value)}>
                    <option value="bowl">Bowl</option>
                    <option value="cup">Cup</option>
                    <option value="piece">Piece</option>
                    <option value="slice">Slice</option>
                    <option value="spoon">Spoon</option>
                    <option value="tablespoon">Tablespoon</option>
                    <option value="teaspoon">Teaspoon</option>
                    <option value="gram">Gram</option>
                    <option value="milliliter">Milliliter</option>
                  </select>
                </label>
                <label className="field">
                  Grams Equivalent
                  <input
                    type="number"
                    step="0.1"
                    min="0.1"
                    value={servingGrams}
                    onChange={(e) => setServingGrams(e.target.value)}
                    placeholder="180"
                  />
                </label>
              </div>
              <button type="submit" className="btn-sm" disabled={busyId === "serving"}>
                {busyId === "serving" ? "Saving..." : "Save serving"}
              </button>
            </form>
          </div>
        </section>
      )}

      <div className="card table-wrap">
        <table>
          <thead>
            <tr>
              <th>English</th>
              <th>Bangla</th>
              <th>Category</th>
              <th>Type / State</th>
              <th>Status</th>
              <th>Actions</th>
            </tr>
          </thead>
          <tbody>
            {foods.map((food) => (
              <tr key={food.id}>
                <td><strong>{food.name_en}</strong></td>
                <td>{food.name_bn}</td>
                <td>{categoryNameById.get(food.category_id) ?? food.category_id}</td>
                <td>{food.food_type} · {food.food_state}</td>
                <td>
                  <span className={`badge badge-${food.verification_status}`}>
                    {food.verification_status}
                  </span>
                </td>
                <td>
                  <div className="row-actions">
                    <button
                      type="button"
                      className="btn-secondary btn-sm"
                      onClick={() => setSelectedFood(food)}
                    >
                      Nutrients/Servings
                    </button>
                    {food.verification_status !== "verified" && (
                      <button
                        type="button"
                        className="btn-sm"
                        disabled={busyId === food.id}
                        onClick={() => void changeVerification(food, "verify")}
                      >
                        Verify
                      </button>
                    )}
                    {food.verification_status !== "rejected" && (
                      <button
                        type="button"
                        className="btn-danger btn-sm"
                        disabled={busyId === food.id}
                        onClick={() => void changeVerification(food, "reject")}
                      >
                        Reject
                      </button>
                    )}
                  </div>
                </td>
              </tr>
            ))}
            {foods.length === 0 && (
              <tr>
                <td colSpan={6} style={{ textAlign: "center", color: "var(--text-muted)" }}>
                  No food records matched your filter.
                </td>
              </tr>
            )}
          </tbody>
        </table>
      </div>
    </div>
  );
}
