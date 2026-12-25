"use client";

import { useState } from "react";

import { createClient } from "../../../lib/supabase/browser";

type Feedback = {
  id: string;
  subject: string;
  category: string;
  description: string;
  rating: number | null;
  priority: string;
  status: string;
  admin_response: string | null;
  created_at: string;
};

export function FeedbackTable({ initialFeedback }: { initialFeedback: Feedback[] }) {
  const [items, setItems] = useState(initialFeedback);
  const [draftResponses, setDraftResponses] = useState<Record<string, string>>(
    Object.fromEntries(initialFeedback.map((item) => [item.id, item.admin_response ?? ""])),
  );
  const [draftStatuses, setDraftStatuses] = useState<Record<string, string>>(
    Object.fromEntries(initialFeedback.map((item) => [item.id, item.status])),
  );
  const [message, setMessage] = useState<{ kind: "success" | "error"; text: string } | null>(null);
  const [savingId, setSavingId] = useState<string | null>(null);

  async function saveFeedback(item: Feedback, nextStatus?: string) {
    const status = nextStatus ?? draftStatuses[item.id] ?? item.status;
    const adminResponse = draftResponses[item.id] ?? "";
    setSavingId(item.id);
    setMessage(null);
    const { error } = await createClient()
      .from("user_feedback")
      .update({
        status,
        admin_response: adminResponse,
        resolved_at: status === "resolved" ? new Date().toISOString() : null,
      })
      .eq("id", item.id);
    setSavingId(null);
    if (error) {
      setMessage({ kind: "error", text: "Unable to update feedback." });
      return;
    }
    setDraftStatuses((prev) => ({ ...prev, [item.id]: status }));
    setItems(items.map((current) => (current.id === item.id ? { ...current, status, admin_response: adminResponse } : current)));
    setMessage({ kind: "success", text: `Updated "${item.subject}".` });
  }

  return (
    <div className="stack">
      {message && (
        <p className={`alert ${message.kind === "error" ? "alert-error" : "alert-success"}`} role="status">
          {message.text}
        </p>
      )}
      {items.length === 0 && (
        <div className="card">
          <p style={{ margin: 0, color: "var(--text-muted)" }}>No user feedback entries yet.</p>
        </div>
      )}
      {items.map((item) => (
        <article key={item.id} className="card stack">
          <div className="toolbar" style={{ justifyContent: "space-between", marginBottom: 0 }}>
            <div>
              <h3 style={{ margin: 0, fontSize: "1.05rem" }}>{item.subject}</h3>
              <p className="page-subtitle">
                {item.category} · Priority: {item.priority} · Rating: {item.rating ?? "—"} ·{" "}
                {new Date(item.created_at).toLocaleDateString()}
              </p>
            </div>
            <span className={`badge badge-${item.status}`}>{item.status}</span>
          </div>
          <p style={{ margin: 0 }}>{item.description}</p>
          <div className="form-grid">
            <label className="field">
              Status
              <select
                value={draftStatuses[item.id] ?? item.status}
                onChange={(event) => setDraftStatuses({ ...draftStatuses, [item.id]: event.target.value })}
              >
                <option value="submitted">Submitted</option>
                <option value="under_review">Under review</option>
                <option value="in_progress">In progress</option>
                <option value="resolved">Resolved</option>
                <option value="declined">Declined</option>
              </select>
            </label>
            <label className="field">
              Admin Response
              <textarea
                rows={2}
                value={draftResponses[item.id] ?? ""}
                aria-label={`Response for ${item.subject}`}
                onChange={(event) => setDraftResponses({ ...draftResponses, [item.id]: event.target.value })}
              />
            </label>
          </div>
          <div className="row-actions">
            <button
              type="button"
              className="btn-secondary btn-sm"
              disabled={savingId === item.id}
              onClick={() => void saveFeedback(item)}
            >
              Save update
            </button>
            <button
              type="button"
              className="btn-sm"
              disabled={savingId === item.id}
              onClick={() => void saveFeedback(item, "resolved")}
            >
              Mark resolved
            </button>
          </div>
        </article>
      ))}
    </div>
  );
}
