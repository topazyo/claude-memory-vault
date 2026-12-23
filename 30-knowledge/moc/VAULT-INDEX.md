---
title: Vault Index
tier: long
type: moc
tags: [tier/long, type/moc, dashboard]
status: stable
created: "2026-01-01"
last_reviewed: "2026-01-01"
---

# Vault Index

The conformance and freshness dashboard for this vault. Referenced as `[[VAULT-INDEX]]`.

**Needs no community plugin.** Every table below is a
[Bases](https://obsidian.md/help/bases) block. Bases is a core plugin that this template keeps
switched on, and it became public in Obsidian 1.9.10. In an older app, or with Bases switched off,
each block shows as plain code instead of a table.

> **These tables can be edited.** Typing in a cell changes that note's frontmatter, and clicking a
> column header rewrites the block in this note. `last_verified` is shown through a formula so that
> it cannot be typed over here: a stamp is earned by re-checking the claim
> (`.claude/rules/verification.md`).

All queries exclude `templates/` folders, because a template's placeholder frontmatter is not a
conformance violation.

> A note on reading these tables: an empty table means "nothing matched". In a brand-new vault
> that is true of almost all of them, and it tells you nothing about whether the query works. As
> soon as you have real notes, an unexpectedly empty table is worth a second look — it may mean
> the query's folder no longer exists (see `docs/customizing.md` on renaming tiers).

## Active short-term notes

```base
filters:
  and:
    - file.ext == "md"
    - file.inFolder("10-daily")
    - '!file.inFolder("10-daily/templates")'
    - tier == "short"
    - status == "active"
views:
  - type: table
    name: Table
    order:
      - file.name
      - tier
      - status
      - project
      - created
    sort:
      - property: created
        direction: DESC
```

## Medium-term logs needing review

```base
formulas:
  reviewed: 'if(last_reviewed.isEmpty(), "", last_reviewed)'
properties:
  formula.reviewed:
    displayName: last_reviewed
filters:
  and:
    - file.ext == "md"
    - file.inFolder("20-projects/_logs")
    - '!file.inFolder("20-projects/_logs/templates")'
    - tier == "medium"
    - status == "active"
    - '!file.name.contains("compaction-")'
views:
  - type: table
    name: Table
    order:
      - file.name
      - tier
      - status
      - project
      - formula.reviewed
    sort:
      - property: formula.reviewed
        direction: ASC
```

## Long-term standards due for review

```base
formulas:
  reviewed: 'if(last_reviewed.isEmpty(), "", last_reviewed)'
properties:
  formula.reviewed:
    displayName: last_reviewed
filters:
  and:
    - file.ext == "md"
    - file.inFolder("31-standards")
    - '!file.inFolder("31-standards/templates")'
    - tier == "long"
views:
  - type: table
    name: Table
    order:
      - file.name
      - tier
      - status
      - project
      - formula.reviewed
    sort:
      - property: formula.reviewed
        direction: ASC
```

## Dead-end notes (no outbound links)

<!-- "Dead end" here = pages with no OUTGOING links. For pages nothing links TO
     (no backlinks), swap file.links -> file.backlinks; that variant is the
     "Orphan notes" query further down. -->

```base
filters:
  and:
    - file.ext == "md"
    - or:
        - file.inFolder("30-knowledge")
        - file.inFolder("31-standards")
        - file.inFolder("40-llm-wiki/wiki")
        - file.inFolder("20-projects")
    - tier == "long"
    - file.links.isEmpty()
    - '!file.folder.contains("templates")'
views:
  - type: table
    name: Table
    order:
      - file.name
      - title
```

## Conformance & freshness

The verification hardening layer — see `.claude/rules/verification.md` for the rules these
queries enforce. The optional keys `confidence` and `last_verified` are additive: a table
ignores keys it does not name, so adding them breaks nothing.

### Schema violations (missing tier or type)

<!-- `tier` and `type` are the two mandatory keys. The lint hook warns
     about them at write time; this query catches whatever was written before the
     hook was installed, or by a tool that bypassed it. -->

```base
filters:
  and:
    - file.ext == "md"
    - or:
        - file.inFolder("01-inbox")
        - file.inFolder("10-daily")
        - file.inFolder("20-projects")
        - file.inFolder("30-knowledge")
        - file.inFolder("31-standards")
        - file.inFolder("40-llm-wiki")
    - or:
        - tier.isEmpty()
        - type.isEmpty()
    - '!file.folder.contains("templates")'
views:
  - type: table
    name: Table
    order:
      - file.name
      - tier
      - type
      - file.folder
    sort:
      - property: file.folder
        direction: ASC
```

### Impossible freshness stamps

<!-- A last_verified earlier than created is a defect in the STAMP, not a sign of
     staleness, and it is worth catching regardless of the note's age. -->

```base
formulas:
  verified: 'if(last_verified.isEmpty(), "", last_verified)'
properties:
  formula.verified:
    displayName: last_verified
filters:
  and:
    - file.ext == "md"
    - or:
        - file.inFolder("31-standards")
        - file.inFolder("30-knowledge")
        - file.inFolder("40-llm-wiki/wiki")
    - last_verified
    - created
    - last_verified < created
    - '!file.folder.contains("templates")'
views:
  - type: table
    name: Table
    order:
      - file.name
      - created
      - formula.verified
      - tier
```

### Long-term notes due for re-verification (>90 days or unreviewed)

```base
formulas:
  reviewed: 'if(last_reviewed.isEmpty(), "", last_reviewed)'
  verified: 'if(last_verified.isEmpty(), "", last_verified)'
properties:
  formula.reviewed:
    displayName: last_reviewed
  formula.verified:
    displayName: last_verified
filters:
  and:
    - file.ext == "md"
    - or:
        - file.inFolder("31-standards")
        - file.inFolder("30-knowledge")
        - file.inFolder("40-llm-wiki/wiki")
    - tier == "long"
    - '!file.folder.contains("templates")'
    - status != "superseded"
    - or:
        - last_reviewed.isEmpty()
        - 'last_reviewed < today() - "90d"'
views:
  - type: table
    name: Table
    order:
      - file.name
      - formula.reviewed
      - formula.verified
      - confidence
    sort:
      - property: formula.reviewed
        direction: ASC
```

### Superseded notes

<!-- Knowledge is marked, never deleted. These notes are retired but still
     readable, which is what lets the vault answer "what did we believe before,
     and what changed our minds". -->

```base
filters:
  and:
    - file.ext == "md"
    - or:
        - file.inFolder("20-projects")
        - file.inFolder("30-knowledge")
        - file.inFolder("31-standards")
        - file.inFolder("40-llm-wiki/wiki")
    - status == "superseded"
    - '!file.folder.contains("templates")'
views:
  - type: table
    name: Table
    order:
      - file.name
      - superseded_by
      - last_reviewed
      - tier
```

### Orphan notes (nothing links to them)

<!-- Bases does not refresh backlinks by itself: a note that gains a link stays
     listed until this note is opened again. -->

```base
filters:
  and:
    - file.ext == "md"
    - or:
        - file.inFolder("01-inbox")
        - file.inFolder("10-daily")
        - file.inFolder("20-projects")
        - file.inFolder("30-knowledge")
        - file.inFolder("31-standards")
        - file.inFolder("40-llm-wiki/wiki")
    - file.backlinks.isEmpty()
    - '!file.folder.contains("templates")'
    - '!file.name.contains("compaction-")'
    - '!file.name.contains("dream-")'
views:
  - type: table
    name: Table
    order:
      - file.name
      - file.folder
      - tier
      - type
    sort:
      - property: file.folder
        direction: ASC
```

### Low-confidence / unverified notes

```base
formulas:
  verified: 'if(last_verified.isEmpty(), "", last_verified)'
properties:
  formula.verified:
    displayName: last_verified
filters:
  and:
    - file.ext == "md"
    - or:
        - file.inFolder("20-projects")
        - file.inFolder("30-knowledge")
        - file.inFolder("31-standards")
        - file.inFolder("40-llm-wiki/wiki")
    - confidence == "low"
    - '!file.folder.contains("templates")'
views:
  - type: table
    name: Table
    order:
      - file.name
      - confidence
      - formula.verified
      - tier
    sort:
      - property: formula.verified
        direction: ASC
```

### Promotion-loop freshness

Days since the newest `last_reviewed` in the long tier: warn above 7, escalate above 14.

Both thresholds are an assumption matched to a weekly promotion cadence, not a measured limit —
so treat the number as "which side of the threshold am I on", not as a verified deadline. If you
run the dream-agent, it states the same figure in its journal's "Scan coverage" section, and the
two should agree.

```base
formulas:
  days_since: '(today() - date(last_reviewed)).days'
properties:
  formula.days_since:
    displayName: Days since
filters:
  and:
    - file.ext == "md"
    - or:
        - file.inFolder("31-standards")
        - file.inFolder("40-llm-wiki/wiki")
    - tier == "long"
    - last_reviewed
    - '!file.folder.contains("templates")'
views:
  - type: table
    name: Table
    order:
      - file.name
      - last_reviewed
      - formula.days_since
    sort:
      - property: last_reviewed
        direction: DESC
    limit: 5
```

### Contradictions pending resolution

<!-- `contradicts` marks a live disagreement between two notes that BOTH still
     stand. It is NOT `superseded_by`, which retires a note — see
     .claude/rules/vault-notes.md. Nothing here resolves itself; an entry clears
     only when a human adjudicates it. -->

```base
formulas:
  reviewed: 'if(last_reviewed.isEmpty(), "", last_reviewed)'
properties:
  formula.reviewed:
    displayName: last_reviewed
filters:
  and:
    - file.ext == "md"
    - or:
        - file.inFolder("20-projects")
        - file.inFolder("30-knowledge")
        - file.inFolder("31-standards")
        - file.inFolder("40-llm-wiki/wiki")
    - contradicts
    - '!file.folder.contains("templates")'
views:
  - type: table
    name: Table
    order:
      - file.name
      - contradicts
      - status
      - formula.reviewed
    sort:
      - property: formula.reviewed
        direction: ASC
```

### Declared edges

<!-- These four keys are already typed edges; this block only reads what notes
     declare. Values are inconsistently shaped in practice — YAML lists, quoted
     single strings, and empty [] all occur — so the table renders them as-is
     rather than normalising. Nothing new is stored. -->

```base
filters:
  and:
    - file.ext == "md"
    - or:
        - file.inFolder("20-projects")
        - file.inFolder("30-knowledge")
        - file.inFolder("31-standards")
        - file.inFolder("40-llm-wiki/wiki")
    - or:
        - related_logs
        - source_notes
        - related_notes
        - superseded_by
    - '!file.folder.contains("templates")'
views:
  - type: table
    name: Table
    order:
      - file.name
      - related_logs
      - source_notes
      - related_notes
      - superseded_by
```

## See also

- [[ARCH-INDEX]] — the central map of content
- [[PROJECT-INDEX]] — the register of projects wired to this vault
