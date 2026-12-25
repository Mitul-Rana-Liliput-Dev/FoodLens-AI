import Link from "next/link";

export default function PrivacyPolicyPage() {
  return (
    <main style={{ maxWidth: "820px", margin: "40px auto", padding: "0 20px" }}>
      <div className="card stack">
        <h1 className="page-title">FoodLens AI — Privacy Policy</h1>
        <p className="page-subtitle">Effective date: December 2026</p>

        <section>
          <h2>1. Information We Collect</h2>
          <p>
            FoodLens AI collects only the information needed to provide meal recognition and nutrition
            tracking: your account email, optional profile measurements (height, weight, date of birth,
            gender, dietary goals, and food allergies with your explicit consent), meal logs, and meal
            photos you choose to scan.
          </p>
        </section>

        <section>
          <h2>2. How Meal Photos & AI Estimates Work</h2>
          <p>
            Meal photos uploaded for analysis are stored in private, user-scoped storage and sent to
            our configured AI vision provider solely to identify visible foods and estimate portions.
            Nutrition estimates and portion sizes are informational estimates only and are not
            laboratory measurements or medical advice.
          </p>
        </section>

        <section>
          <h2>3. Data Security & Access</h2>
          <p>
            Authentication and database records are protected with Row-Level Security (RLS) so only
            you can access your personal scans, meal logs, and profile data. We never sell personal
            health or meal data to third parties.
          </p>
        </section>

        <section>
          <h2>4. Data Retention & Account Deletion</h2>
          <p>
            You can permanently delete your account and all associated meal logs, scans, and profile
            records at any time from inside the app (Profile &rarr; Delete Account). See our{" "}
            <Link href="/account-deletion">Account Deletion guide</Link>.
          </p>
        </section>
      </div>
    </main>
  );
}
