import Link from "next/link";

export default function UnauthorizedPage() {
  return (
    <main className="auth-center">
      <div className="card auth-card stack">
        <h1 className="page-title">Unauthorized</h1>
        <p className="page-subtitle">
          Your account does not have administrator access to the FoodLens AI Operations Console.
        </p>
        <Link href="/login" className="btn btn-secondary">
          Return to login
        </Link>
      </div>
    </main>
  );
}
