import Link from "next/link";

export default function AccountDeletionPage() {
  return (
    <main style={{ maxWidth: "760px", margin: "40px auto", padding: "0 20px" }}>
      <div className="card stack">
        <h1 className="page-title">FoodLens AI — Account & Data Deletion</h1>
        <p className="page-subtitle">
          How to permanently delete your FoodLens AI account and personal data.
        </p>

        <section>
          <h2>In-App Self-Service Deletion (Immediate)</h2>
          <ol>
            <li>Open the <strong>FoodLens AI</strong> app and sign in.</li>
            <li>Go to the <strong>Profile</strong> tab.</li>
            <li>Tap <strong>Delete Account</strong> and confirm permanent deletion.</li>
          </ol>
          <p>
            Deleting your account immediately removes your authentication record, profile, health
            goals, allergies, meal logs, food scans, and user feedback via cascading database rules.
          </p>
        </section>

        <section>
          <h2>Need Help?</h2>
          <p>
            If you no longer have access to the app, please review our{" "}
            <Link href="/privacy">Privacy Policy</Link> or contact the FoodLens AI support team
            through the published Play Store support email.
          </p>
        </section>
      </div>
    </main>
  );
}
