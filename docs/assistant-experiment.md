# Altyn Assistant experiment

Desktop admin only. Open «Помощник» in the existing sidebar. Local read-only reports and a what-if calculator on copies of stays. Additional homogeneous new arrivals (1–200) for 15 days after a chosen loaded rotation, or next accounting day without other events. Prior rotation is not reoptimized. Local Russian intent patterns, not unrestricted LLM tools.

Groq is optional. On desktop, creating groq_key.txt explicitly enables sending aggregates using a disposable personal test key. Only fixed intent and numeric metrics are sent. No raw question, detail, names, IDs, PINs, files or rosters. The local plaintext file is gitignored and not an asset. Its key is read into screen memory; never commit, distribute or log the file. The separate cloud commentary is advisory. Production requires an authenticated server-side proxy, secret management, quotas and enterprise approval for aggregate transfer. Existing desktop access policy and AA light theme retained. No new dependencies.

Tests: flutter pub get; flutter test test/assistant; flutter test. No live API key required for tests. Live API and visual checks require manual verification.

Integration: latest upstream ab7922aca0f98e8e777d67a7a8ae6f465d48a7c5 with Decision Center retained. Assistant shares the compact desktop drawer and text scaling behavior; links to Decision Center are read-only navigation. Fixed non-const Semantics compilation failure from first experiment CI.

## Local key (desktop only)

Create `groq_key.txt` next to the application executable, or in the working directory (project root when running `flutter run -d windows`). Put a single `gsk_...` token in it. On opening «Помощник» the app loads it automatically; no dialog. The executable directory has priority. Missing, malformed, oversized, unreadable or symlink files fall back to local mode. Use «Локально · перечитать ключ» after creating or correcting the file. Use the Groq status button to disconnect for the current screen; reopening the screen reads the file again. Clear chat does not remove configuration. Delete the file to disable automatic loading permanently. Web and mobile return local mode. Keep the file private, use synthetic data only and remove it before distributing the application. The key is never embedded in release builds.
