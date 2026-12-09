# Distribution-readiness assessment (external review, 2026-12-08)

| Field | Value |
| --- | --- |
| Received | 2026-12-08 |
| Source | Independent outside review of the public repository at 1.0.0-rc.2 |
| Status | Input artifact. The text below is the reviewer's opinion, kept as received apart from formatting. |
| Response | Maintainer notes at the end record what was checked against the repository on 2026-12-08. |

The review was pasted in from an outside opinion. It is kept because its judgement of what
a stranger would need before trusting the app is useful, even where individual facts have
since moved on. [ROADMAP.md](../ROADMAP.md) remains the authoritative plan.

## Overall

Not ready for broad stable distribution yet. The project is unusually mature for a
release-candidate desktop app, but it should remain pre-release until the external
acceptance gates and public trust requirements are completed.

## Strong foundations

- **Defined release engineering:** pinned Pester 5.7.1 and ps2exe 1.0.17, reproducible
  packaging, checksums, manifests and isolated smoke testing.
- **Meaningful CI:** `windows.yml` runs native Windows tests and builds a packaged candidate.
- **Good test coverage:** `tests/` includes core, providers, models, sessions, workbooks and
  build tooling, with 66 native tests documented in VALIDATION.md.
- **Credential handling:** DPAPI current-user encryption, session-only credentials, key
  redaction and exclusion of credentials from sessions.
- **Spend controls:** pre-dispatch reservations, run/monthly budgets, unknown-price blocking
  and explicit paid-evaluation opt-in.
- **Privacy posture:** no telemetry or automatic uploads, clear local-data handling and no
  deliberate logging of prompts or provider responses.
- **Public support material:** README, security policy, privacy documentation, contribution
  guide, release instructions and roadmap.
- **Recovery behavior:** atomic settings/session writes, backup recovery, restart handling,
  cancellation and retained completed revisions.

## Blocking gates

### GitHub Models live generation is unresolved

Open in ROADMAP.md. GitHub Models is preview-only until actual catalog and generation
behavior is verified for representative account types and appropriate pricing.

### Hosted CI has not been proven

The workflow is implemented, but the repository evidence does not establish that the
pushed workflow has completed successfully on GitHub-hosted Windows runners. Add a visible
passing workflow run and investigate failures per run rather than relying on local
evidence alone.

### No clean-machine acceptance

The README and release process explicitly require testing installation, launch, upgrades
and key setup on an uncontaminated Windows 10/11 machine. This is missing; VM or CI smoke
testing alone is not equivalent to user acceptance.

### No beta-evidence gate is closed

Controlled synthetic comparisons do not establish that real users find the refinements
useful. Recruitment and recording of a small beta cohort is needed, including downstream
task success and failure reports.

### Unsigned installer/package

The portable build is explicitly unsigned. This creates SmartScreen friction and weakens
the trust story for normal distribution. Obtain a trusted code-signing certificate and sign
each release artifact before broad promotion.

## Significant non-blocking risks

- There is no installer or upgrade mechanism. The ZIP is portable, but a stable public
  release should provide a clear upgrade and uninstall story.
- Repository visibility is excellent, but community surfaces are thin: 0 stars, 0 forks and
  no open issues is not a defect, but it means real-world bug evidence is limited.
- The GitHub Pages demo is offline and synthetic. It is clearly labeled, which is good. It
  should not be used as evidence of live desktop functionality.
- Distribution architecture depends on PowerShell/WPF. Microsoft Defender, module
  resolution and execution-policy environments may behave differently outside the
  maintainer's machine.
- Provider compatibility can drift quickly. The dated pricing catalog and discovery design
  are prudent, but catalog maintenance must become a recurring release task.
- Session exports contain sensitive prompts and answers. This is clearly documented, but
  stable distribution may benefit from stronger export warnings and opt-in sharing controls.
- Some Windows and upgrade scenarios remain unverified: non-admin users, OneDrive or
  redirected folders, spaces in paths, display scaling and older Windows builds.
- Release automation does not sign artifacts. It currently publishes unsigned binaries
  intentionally, so a signing stage must be added before production promotion.

## Recommended promotion sequence

1. **Candidate hardening**
   - Run the hosted Windows workflow on pushed commits and make the badge evidence
     authoritative. Publish a successful workflow run for the candidate commit.
   - Run the package on at least two clean Windows 10/11 machines.
   - Test upgrade from rc.1 and rc.2 with preserved settings and sessions.
   - Test non-admin execution, redirected AppData, paths containing spaces and
     125/150/200% scaling.
   - Complete GitHub Models catalog and generation acceptance.
2. **Trust and release readiness**
   - Obtain a trusted signing certificate.
   - Add Authenticode signing to the build and release workflows.
   - Sign every `.exe` and document the certificate thumbprint and timestamp process.
   - Add VirusTotal or independent artifact verification if it fits the project's threat
     model.
   - Verify the documented SHA-256 procedure against the release artifact.
3. **Real-user validation**
   - Run a documented closed beta with representative coding and investigation tasks.
   - Record whether refinements reduce editing or downstream failure.
   - Collect provider/model/account compatibility failures.
   - Fix reproducible issues and publish a dated beta report.
4. **Stable release**
   - Bump from 1.0.0-rc.2 to 1.0.0.
   - Remove pre-release language that no longer applies.
   - Add an upgrade and support policy.
   - Preserve the checksum and verification workflow.
   - Publish stable only after all ROADMAP.md external gates are checked.

## Current recommendation

Keep the repository and existing artifact in pre-release status. A good next release
would be an rc.3 that prioritizes:

- hosted CI evidence;
- clean-machine installation and upgrade acceptance;
- GitHub Models live generation acceptance;
- trusted signing;
- small beta usefulness evidence.

Until those items exist, promoting to stable would overstate the confidence level already
documented by the repository itself.

## Maintainer notes (checked 2026-12-08)

These notes record where the repository differed from the review on the day it was
received. They do not change the review above.

- **Hosted CI is proven.** The Windows product checks workflow has five successful runs on
  GitHub-hosted `windows-latest` runners, the latest on commit `d4a43ae`. The roadmap gate
  for CI closes on that evidence.
- **Signing is half built.** `tools/Build-PortableExe.ps1` already applies an Authenticode
  signature with a timestamp server when given `-CertificateThumbprint`. The missing pieces
  are a trusted certificate and a signing stage in `.github/workflows/release.yml`.
- **Test count.** The suite ran 93 tests at the time of this note; the 66 figure comes from
  the rc.2 validation record.
- **Adopted into the roadmap:** the Windows scenario matrix (non-admin, redirected AppData,
  paths with spaces, 125/150/200% scaling) and the rc.1/rc.2 upgrade test as acceptance
  criteria of the clean-machine gate; the signing gate reworded to certificate plus release
  workflow stage; upgrade, uninstall and support policy text for the stable gate; pricing
  catalog refresh as a step in [RELEASE.md](RELEASE.md).
- **Not adopted:** an installer before 1.0 (the portable ZIP is adequate), export opt-in
  sharing controls (the app has no sharing feature), VirusTotal (adds little over the
  published SHA-256), and the community-surface remarks (observations without an action).
