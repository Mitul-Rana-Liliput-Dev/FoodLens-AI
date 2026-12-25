"use client";

import { FormEvent, useState } from "react";

import { adminApiFetch } from "../../../lib/api";

type Category = {
  id: string;
  name_en: string;
  name_bn: string;
};

type ImportPreviewResult = {
  new_records: number;
  invalid_records: number;
  missing_nutrition_records: number;
};

type UsdaResult = {
  fdcId: number;
  description: string;
  dataType?: string;
};

export function ImportTools({ categories }: { categories: Category[] }) {
  const [file, setFile] = useState<File | null>(null);
  const [preview, setPreview] = useState<ImportPreviewResult | null>(null);
  const [commitResult, setCommitResult] = useState<{ imported: number; failed: number } | null>(null);
  const [busy, setBusy] = useState<string | null>(null);
  const [message, setMessage] = useState<{ kind: "success" | "error"; text: string } | null>(null);

  const [usdaQuery, setUsdaQuery] = useState("");
  const [usdaFoods, setUsdaFoods] = useState<UsdaResult[]>([]);
  const [selectedCategory, setSelectedCategory] = useState(categories[0]?.id ?? "");
  const [banglaNames, setBanglaNames] = useState<Record<number, string>>({});

  async function runPreview() {
    if (!file) return;
    setBusy("preview");
    setMessage(null);
    setCommitResult(null);
    try {
      const form = new FormData();
      form.append("file", file);
      const data = await adminApiFetch<ImportPreviewResult>("/admin/foods/import", {
        method: "POST",
        body: form,
      });
      setPreview(data);
    } catch (error) {
      setMessage({ kind: "error", text: error instanceof Error ? error.message : "Preview failed." });
    } finally {
      setBusy(null);
    }
  }

  async function runCommit() {
    if (!file) return;
    setBusy("commit");
    setMessage(null);
    try {
      const form = new FormData();
      form.append("file", file);
      const data = await adminApiFetch<{ imported: number; failed: number }>("/admin/foods/import/commit", {
        method: "POST",
        body: form,
      });
      setCommitResult(data);
      setMessage({ kind: "success", text: `Imported ${data.imported} food record(s) into pending review.` });
    } catch (error) {
      setMessage({ kind: "error", text: error instanceof Error ? error.message : "Import failed." });
    } finally {
      setBusy(null);
    }
  }

  async function searchUsda(event: FormEvent) {
    event.preventDefault();
    if (!usdaQuery.trim()) return;
    setBusy("usda-search");
    setMessage(null);
    try {
      const data = await adminApiFetch<{ foods?: UsdaResult[] }>(
        `/admin/foods/usda/search?q=${encodeURIComponent(usdaQuery.trim())}`,
      );
      setUsdaFoods(data.foods ?? []);
    } catch (error) {
      setMessage({ kind: "error", text: error instanceof Error ? error.message : "USDA search failed." });
    } finally {
      setBusy(null);
    }
  }

  async function importUsda(fdcId: number, fallbackDesc: string) {
    const bn = (banglaNames[fdcId] ?? "").trim();
    if (!bn) {
      setMessage({ kind: "error", text: `Please enter a Bangla name for "${fallbackDesc}" before importing.` });
      return;
    }
    setBusy(`usda-${fdcId}`);
    setMessage(null);
    try {
      await adminApiFetch(
        `/admin/foods/usda/import/${fdcId}?category_id=${encodeURIComponent(selectedCategory)}&name_bn=${encodeURIComponent(bn)}`,
        { method: "POST" },
      );
      setMessage({ kind: "success", text: `Imported USDA #${fdcId} (${bn}) with sourced nutrients.` });
    } catch (error) {
      setMessage({ kind: "error", text: error instanceof Error ? error.message : "USDA import failed." });
    } finally {
      setBusy(null);
    }
  }

  return (
    <div className="stack">
      {message && (
        <div className={`alert ${message.kind === "error" ? "alert-error" : "alert-success"}`} role="status">
          {message.text}
        </div>
      )}

      <section className="card stack">
        <div>
          <h2 style={{ margin: 0, fontSize: "1.1rem" }}>CSV / JSON Bulk Food Import</h2>
          <p className="page-subtitle">
            Upload `backend/data/bangladeshi_foods_starter.json` or a custom JSON/CSV file. Imported items enter `pending_review`.
          </p>
        </div>
        <div className="toolbar" style={{ marginBottom: 0 }}>
          <input
            type="file"
            accept=".json,.csv"
            onChange={(event) => {
              setFile(event.target.files?.[0] ?? null);
              setPreview(null);
              setCommitResult(null);
            }}
          />
          <button type="button" className="btn-secondary" disabled={!file || busy !== null} onClick={() => void runPreview()}>
            {busy === "preview" ? "Validating..." : "Preview file"}
          </button>
          <button type="button" disabled={!file || busy !== null} onClick={() => void runCommit()}>
            {busy === "commit" ? "Importing..." : "Commit import"}
          </button>
        </div>

        {preview && (
          <div className="alert alert-info" style={{ marginBottom: 0 }}>
            Preview: {preview.new_records} valid, {preview.invalid_records} invalid, {preview.missing_nutrition_records} missing nutrient map.
          </div>
        )}
        {commitResult && (
          <div className="alert alert-success" style={{ marginBottom: 0 }}>
            Committed: {commitResult.imported} imported, {commitResult.failed} failed.
          </div>
        )}
      </section>

      <section className="card stack">
        <div>
          <h2 style={{ margin: 0, fontSize: "1.1rem" }}>USDA FoodData Central Importer</h2>
          <p className="page-subtitle">
            Search verified USDA single-ingredient records via backend adapter and assign a Bangla name + category.
          </p>
        </div>

        <form onSubmit={searchUsda} className="toolbar" style={{ marginBottom: 0 }}>
          <input
            value={usdaQuery}
            onChange={(e) => setUsdaQuery(e.target.value)}
            placeholder="Search USDA foods (e.g. rice white cooked, lentil, egg)"
            style={{ flex: 1, minWidth: "240px" }}
          />
          <select value={selectedCategory} onChange={(e) => setSelectedCategory(e.target.value)}>
            {categories.map((cat) => (
              <option key={cat.id} value={cat.id}>
                {cat.name_en}
              </option>
            ))}
          </select>
          <button type="submit" disabled={busy === "usda-search"}>
            {busy === "usda-search" ? "Searching..." : "Search USDA"}
          </button>
        </form>

        {usdaFoods.length > 0 && (
          <div className="table-wrap">
            <table>
              <thead>
                <tr>
                  <th>FDC ID</th>
                  <th>USDA Description</th>
                  <th>Bangla Name</th>
                  <th>Action</th>
                </tr>
              </thead>
              <tbody>
                {usdaFoods.map((item) => (
                  <tr key={item.fdcId}>
                    <td>{item.fdcId}</td>
                    <td>
                      <strong>{item.description}</strong>
                      {item.dataType && <div style={{ fontSize: "0.78rem", color: "var(--text-muted)" }}>{item.dataType}</div>}
                    </td>
                    <td>
                      <input
                        placeholder="বাংলা নাম লিখুন"
                        value={banglaNames[item.fdcId] ?? ""}
                        onChange={(e) => setBanglaNames({ ...banglaNames, [item.fdcId]: e.target.value })}
                      />
                    </td>
                    <td>
                      <button
                        type="button"
                        className="btn-sm"
                        disabled={busy !== null}
                        onClick={() => void importUsda(item.fdcId, item.description)}
                      >
                        {busy === `usda-${item.fdcId}` ? "Importing..." : "Import"}
                      </button>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </section>
    </div>
  );
}
