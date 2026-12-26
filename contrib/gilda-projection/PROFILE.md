# Gilda audit record → CLC result vocabulary: projection profile (skeleton)

Status: draft skeleton for discussion, 2026-12-26. This is a projection
profile proposal, not a conformance claim and not an adopted specification.

Input checkpoint: `draft-gilda-audit-agent-audit-record-00` §5.3 (Decision,
effect and agreement: `decision.reported`, `effect.observed`, `agreement`)
and §5.4 (Evaluation: `evaluation.status`, `evaluation.unavailableInput`);
the earlier field check was against `draft-gilda-wimse-agent-audit-record-02`
§5.3/§6.5.

## 1. Native artifact and neutral view

- Native artifact: a signed Gilda audit record of an agent decision and its
  effect.
- Neutral view: the CLC result vocabulary — one verdict (`allow`, `deny`,
  `allow_unresolved`, or an error/unknown outcome) plus residual obligations.
- Projection rule: map only values the CLC decision layer can evaluate. Do not
  turn a relation between artifacts into a verdict; the carrier must normalize
  it into a fact or enforce it outside CLC.

## 2. Field mapping

| Gilda field / value | CLC result | Residual / note |
|---|---|---|
| `evaluation.status = evaluated`, `decision.reported = permit` | `allow` | — |
| `evaluated`, `permit-with-conditions` | `allow_unresolved` | conditions stay carrier-owned |
| `evaluated`, `deny` | `deny` | — |
| `not-evaluated`, `decision.reported = permit` or `permit-with-conditions` | `allow_unresolved` | `unavailableInput` entries (and any conditions) travel as residuals; never read as `allow` |
| `not-evaluated`, `decision.reported = deny` | `deny` | fail-closed |
| `agreement` (`agree` / `disagree` / `not-exercised` / `indeterminate`; `one-sided` is reserved/malformed in this revision) | no CLC axis | relation between recorded decision and observed effect; carrier normalizes or enforces outside CLC |
| `effect.observed` (`occurred` / `none` / `unknown`) | no CLC axis | effect-side fact; not a CLC verdict |
| `posture.agreement` | no CLC axis | second derived relation; carrier-owned |

## 3. What stays with the carrier

- Signature validity, issuer/trust-anchor standing, time/freshness and record
  integrity.
- `agreement`: comparison of the recorded decision with the observed effect.
- Discharge of `permit-with-conditions` obligations and any `unavailableInput`
  collection.
- Runtime policy, authorization-chain validation, replay/status checks, and
  audit retention.

## 4. What the view cannot express (and who enforces it)

- Relations between two artifacts (decision vs effect; requirement vs
  evidence) — carrier must normalize to a relation fact (e.g. digest over the
  tuple) or enforce outside CLC.
- Whether a signature was verified or an issuer had standing — carrier.
- Whether an effect occurred — carrier/auditor.
- Multi-step history, delegation chains, trust anchors, revocation — carrier
  and binding profile.

CLC must never treat an unchecked relation or carrier-owned condition as
satisfied. If a carrier wants such a relation inside the decision, it
normalizes it to a fact with its own subject/digest and submits that fact.

## 5. Requested feedback (two lists)

1. Where this profile is ambiguous enough that an implementer must choose
   (quote the sentence and the choice made).
2. Which audit-record semantics have no place in the neutral view, and who
   should enforce them.

Nothing here claims conformance, adoption, or endorsement. The CLC-E claim
stays unclaimed until two independent implementations and the joint review
complete.
