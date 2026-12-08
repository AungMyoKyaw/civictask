# Public-Good Access Model, Sustainability & Starter Templates

- **Status:** Policy & Business Model Specification — Documentation Only
- **Date:** 2026-12-08

---

## 1. Core Access Covenant

CivicTask exists to provide **high-craft Apple task management free of charge for personal use and public-good work**.

| User Category | Must-Have (`v1.0`) | Good-to-Have (`v1.1–v1.2`) | Premium (`v2.0+`) | Cost |
| :--- | :--- | :--- | :--- | :--- |
| **Personal Individual Use** | Full access | Full access | Full access (on-device + user iCloud) | **$0** |
| **Public-Good Organizations & Projects** (Non-profits, charities, open-source maintainers, educators, students, civic/mutual-aid groups) | Full access | Full access | Full access (including `CKShare` shared lists & templates) | **$0** |
| **Voluntary Individual Supporters** | Full access | Full access | Full access + optional cosmetic app icons / supporter badge | Optional tip / patronage |
| **Commercial For-Profit Organizations** (Companies using CivicTask for commercial team operations or managed cloud relays) | Full access | Full access | Paid commercial seat / org license & managed cloud relay add-on | Paid (funds public good) |

---

## 2. Public-Good Eligibility & Low-Friction Verification

### 2.1 Eligible Public-Good Uses
- Registered non-profits, charities, NGOs, and community foundations.
- Open-source software, hardware, and open-data maintainers/contributors.
- Public/non-profit schools, universities, educators, and students.
- Civic tech, disaster relief, environmental, public-health, and mutual-aid volunteer groups.

### 2.2 Anti-Friction Onboarding (No Bureaucracy for Individuals)
- **Personal use requires zero verification and zero account signup.** Launching the app immediately unlocks local + iCloud sync across macOS, iOS, and watchOS.
- **Public-Good Workspace Mode:** Enabled via lightweight honor-system attestation inside the app (selecting project type: *Open Source*, *Non-Profit / Charity*, *Education*, *Community / Civic*) with an optional public URL (e.g., GitHub repo, org site, school domain) only if requesting higher-tier hosted relays or commercial-scale shared templates.
- **Anti-Abuse Guardrails:** Because personal and `CKShare` public-good storage runs on users' own iCloud quotas, free usage creates near-zero marginal infrastructure cost. Rate limits and verification apply only to optional developer-hosted infrastructure (e.g., third-party webhook relays or hosted AI/integration bridges).

---

## 3. Unit-Economics Sustainability Strategy

Running a free app indefinitely fails if every free user incurs monthly cloud database bills. CivicTask avoids that trap structurally:

1. **Near-Zero Marginal Cost for Free Users:** Local SQLite persistence + Apple CloudKit private/shared databases shift storage and sync compute onto the Apple ecosystem the user already pays for.
2. **Low Fixed Overhead:** Primary fixed costs are the annual Apple Developer Program fee ($99/yr), domain/docs hosting, and CI minutes (typically within free/low-cost GitHub Actions tiers).
3. **Ethical Revenue Channels (Optional & Non-Coercive):**
   - **Commercial Organization Licenses:** Straightforward annual org licensing for for-profit teams adopting CivicTask professionally.
   - **Voluntary Supporter Patronage:** Non-intrusive tip jar / GitHub Sponsors / optional custom app icons—never nagging modals, dark patterns, or artificially disabled productivity features.

---

## 4. Built-In Public-Good Starter Templates (`v1.1–v1.2`)

Shipped locally inside `Packages/TaskCore/Templates/` as open JSON/Markdown templates that users can instantiate in one click or export/share freely:

1. **Open-Source Release Checklist:** Pre-release changelog audit, security/secret scan, SemVer tag, CI build verification, release notes publication, community announcement.
2. **Community Event & Workshop Runbook:** Venue & accessibility check, speaker/volunteer roster, registration & reminders, day-of run-of-show timeline, post-event feedback & transparency summary.
3. **Volunteer Shift & Mutual-Aid Coordination:** Intake triage, shift assignments, supply checklist, safety/contact escalation steps, handoff log.
4. **Non-Profit Grant Application Tracker:** Eligibility verification, budget & impact narrative milestones, letter-of-support follow-ups, submission deadline (`Urgent Alarm`), post-award reporting recurrence.
5. **Educator / Course Module Planner:** Lecture/lab prep, assignment publishing, grading milestones, office hours, end-of-term retrospective.
6. **Personal Weekly Review (GTD-Lite):** Clear Inbox, review Upcoming 14 days, check stale projects, pick top 3 outcomes for the week.
