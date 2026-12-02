# Path 1 · Build a site

> **This is not a document to read: it is the sequence you execute.**
> It does not explain how to do things — that is what `blueprint/` is for, and it is not
> repeated here. It says **which step comes before which, what closes each one, and what
> broke the last time somebody skipped it.**
>
> **A step is not done until its gate is green.** If a step has no gate, it says so in
> as many words (`NO GATE`) and names the risk. A step with no declared gate reads as
> covered, and that is the failure this whole system exists to kill: the standard existed
> and it was not followed.

**The two entrances, and where they actually differ:**

| | **MIGRATION** (they have a site) | **GREENFIELD** (they do not) |
|---|---|---|
| The real inventory | **their code** | **the spec + the anatomy table** |
| The typical failure | **losing things** (13 images, 9 of 11 events) | **inventing things and not saying so**, shipping with holes |
| Gate at step 10 | `audit-vs-source.sh` **+** `audit-vs-spec.pl --mode migration` | `audit-vs-spec.pl --mode greenfield` |

Only steps **1a/1b** and **10** fork. Everything else is identical.

---

## Step 0 · Shared state

- **WHAT** · Look at what is open or closed for this client before touching anything.
- **HOW** · Your shared task board, filtered to the area that covers web work. Open the
  site repository's own `CLAUDE.md` **if the repo already exists**.
- **NEW BUSINESS: the step is not skipped, the question changes.** There are no tickets
  for a client that does not exist yet, so this stops being "what is open for them" and
  becomes **"what is open about the process"**: read the whole list — it is few rows —
  looking for instrument debt that is about to bite you. Then open a ticket for the new
  business, so the next session knows this exists.
  A step 0 that cannot be executed protects nothing, and that was exactly how it failed:
  it filtered by a category that is empty for a new business, so **it silently skipped
  itself.**
- **GATE** · `NO GATE — risk: reopening something already closed elsewhere, or duplicating
  work in progress.` Work runs across several sessions and none of them sees the others.
- **IF YOU SKIP IT** · It has already happened: the rule was written down and the failure
  happened anyway, because nothing forced anyone to look.

## Step 1 · Intake — blocking in both cases

- **WHAT** · Gather the eight facts without which nothing gets generated, and the real
  destination of the leads.
- **FILE** · `_spec/site.json` (`brand`, `nap`, `form.to`, `approver`).
- **GATE** ·
  ```bash
  perl gates/audit-vs-spec.pl --mode greenfield --repo <site-repo> --only intake
  ```
  Threshold: `INT-01` all eight fields of block A · `INT-02` a real mailbox declared.
  **EXIT 0.**
- **IF YOU SKIP IT** · These projects do not die in the design. They die halfway through
  because nobody knows the opening hours or who approves copy. And one site's contact form
  spent months submitting to a CRM that had been cancelled — **a form that fails by
  returning 200 tells nobody.**
- → `blueprint/00-intake.md` (§A blocking · §C technical · §D if they have no copy)

## Step 1a · MIGRATION — copy their code TODAY

- **WHAT** · Copy their code into `_migrate/origen/` **before** anybody touches DNS — that
  is the folder `audit-vs-source.sh` reads in step 10. And measure their live site while it
  still exists.
- **HOW** ·
  ```bash
  cp -r <their-repo>/. <site-repo>/_migrate/origen/        # their code, today
  bash gates/audit-source.sh https://their-domain.tld      # their LIVE site, measured
  ```
  (`audit-source.sh` measures what the server serves; it copies nothing. Until 2026-09-26
  this step named only that program, so following it literally captured no code at all.)
- **GATE** · `_migrate/origen/` is not empty, and `audit-source.sh` EXIT 0. Threshold: their
  inventory is captured.
- **IF YOU SKIP IT** · The moment DNS moves, **their site stops existing.** Copying their
  code on day one is the only thing that makes an audit possible afterwards, and without
  it step 10 has nothing to compare against, permanently.
- → `blueprint/01-source.md` (**two families**: a JS/TS app and a WordPress site are not
  alike and are not extracted alike)

## Step 1b · GREENFIELD — clone the skeleton

- **WHAT** · Which skeleton you start from **is decided by the table in
  `blueprint/02-design.md §1`, by case.** Open it. Do not copy a row of that table into
  here.
- **A row of that table used to be copied here, and it had drifted.** This step said to
  start from one skeleton and its own arrow pointed at a document that named a different
  one. Somebody following the path and somebody following the document ended up in
  different places **without either of them skipping anything.** A table copied by hand
  does not diverge *if* someone gets careless — it diverges. The table is the source.
- **You clone the GENERATOR and the SPEC, not the STATE.** What each skeleton has solved
  is in that table; what it has **broken** travels in the copy if nobody looks, and that
  is what the gate below is for.
  > A fact this step used to assert became false while nobody was watching: it claimed one
  > skeleton was the only one missing a `404.html`. When it was finally checked, all of
  > them had one. It had been fixed and the path kept the old photograph — which is
  > precisely why a gate is not justified by quoting a measurement, but by being run.
- **GATE** ·
  ```bash
  perl gates/audit-vs-spec.pl --mode greenfield --repo <site-repo> --only skeleton
  ```
  Threshold: `ESQ-01` a `404.html` exists · `ESQ-02` favicon ≤ 50 KB · `ESQ-03` the
  primary colour token is outside the lightness band that fails AA contrast. **EXIT 0.**
- **IF YOU SKIP IT** · You clone the holes. The one that stayed alive and measured: a
  favicon of **320,221 bytes served on 13 pages**, which `ESQ-02` catches.
- → `blueprint/02-design.md §1` · **it is the source, not a supporting note**

## Step 2 · Design and conversion direction — theirs, and built to convert

- **WHAT** · Three decisions, written in the design document **before any pixel**:
  1. **Their personality gives three visual decisions.** From the personality block of the
     intake (`blueprint/00-intake.md`, block A-bis): the palette, the typography and one
     signature shape. Each one is traced to something they talk about, offer or look like, so the
     note says "dark green because the shop front is dark green", not "dark green because it is
     elegant".
  2. **What counts as converting, and where each button leads.** Write one line per call to
     action: its text, its destination, and whether that destination **collects the lead** (a
     form, a phone number, a message app, their booking platform) or only **links** to another
     page. A hero that only links is the defect this step exists to stop. If the booking lives on
     an external platform, follow `blueprint/20-external-booking.md`.
  3. **One grid for mobile and one for desktop, drawn separately.** At 390 the menu fits in one
     row or sits behind a button. The converting action is whole on the first screen at
     360×740, 390×844, 1366×768 and 1440×900.

  Then move the five levers (palette, typography, hero shape, card treatment, section order),
  and **open the component index before writing anything.**
- **HOW** · In this order, and **with full paths**, because a name without a path does not
  get opened:
  ```bash
  cat <your-design-doc>            # what is ugly here, and why
  cat <your-component-index>       # every primitive and mould you already own
  ls  blueprint/moulds/            # the ones shipped with this system
  ls  blueprint/moulds/types/      # one reference sheet per page type -> START HERE
  ```
- **Open `blueprint/moulds/types/<type>.html` for the type you are about to build**, before the
  folder listing above. It is generated from the anatomy and the role vocabulary, so it already
  answers "which blocks does *this* page need, in what order, with which mould, and when is that
  mould the wrong choice". The bare `ls` above answers none of those — it hands you the whole
  drawer and hopes. That is exactly the failure described in the next bullet, and this is the fix for it.
- **The design document goes FIRST, and it is where "what is ugly here" is written.**
  Measured: it appeared twice in the entire system, both times inside another document and
  only to note that its header was out of date. The word for the house's main aesthetic
  prohibition appeared **zero times** across all four paths and every reference, and this
  step — the design step — did not name it. The test site broke **three** of its
  prohibitions at once before anybody opened it.
  > Not all of it transfers to a client. The half that describes *your* palette is not
  > copied; the half that is general craft is. Decide which is which and write the split
  > into the client repository's own notes.
- **The component index, with its path.** This step used to say "the library index"
  without saying where. On a real build somebody opened the moulds folder and **never the
  index**: thirteen components were written by hand with nineteen primitives and twelve
  registered moulds sitting right there. It is literally the failure that index describes
  in its own first line, repeated for the same reason: **nothing forced anyone to look.**
  When it was finally opened — with the site already built — three more primitives were
  adopted and **one was discarded on the strength of its own "when NOT to use this"**
  field. That field paid for itself.
- **GATE** · The browser gates **on the mock-up**, in the same candidate mode the door uses:
  `run-gate.js` serves the folder from disk under the production origin.
  ```bash
  tar -C <mockup-dir> -cf - . | ssh <host> "mkdir -p /tmp/mockup && tar -xf - -C /tmp/mockup"
  ssh <host> "cd ~/webtools && GATE_CANDIDATO=/tmp/mockup GATE_SITIO=https://<domain> \
              node run-gate.js https://<domain>/ 390 844 gates/mobile-gate.js"
  ```
  Threshold: `VEREDICTO: PASA` from `gates/mobile-gate.js` at the four sizes,
  `gates/mobile-menu-gate.js` at 390 and `gates/structure-gate.js` at 1298, with `"candidato"`
  above 0 on the diagnostic line (0 means production was measured, not the mock-up). `ESQ-03`
  still covers the token's contrast. One risk stays declared beside the gate:
  **`NO GATE — risk: two client sites recognisable as siblings.`** Nothing measures whether
  two of your sites look alike — and it has already happened: two client repositories, a
  dental clinic and a home-visit physiotherapist in different countries, declared the
  **same primary colour token, literally.**
- **IF YOU SKIP IT** · **It does not convert.** A barbershop site went up with its booking
  button under the fold at 360, the desktop menu in three rows on a phone, and a hero that
  linked to the price list (`docs/traps.md` §89). Before that, somebody wrote a
  numbered-steps component from scratch with an approved one sitting in the canon, and a hero
  badge ended up on 17 pages because nobody read its "when NOT": it was for the home page only.
- → `blueprint/02-design.md §3` (the five levers) · `blueprint/10-layout-vocabulary.md`

## Step 3 · Architecture and linking — decided BEFORE writing

- **WHAT** · Declare in the spec who is a child of whom: every entity with its
  `category`/`hub`, and no hub with fewer than four children.
- **FILE** · `_spec/site.json` (`categories[]`) and `_spec/*.jsonl` (`category`).
- **GATE** ·
  ```bash
  perl gates/audit-vs-spec.pl --mode <mode> --repo <site-repo> --only linking
  ```
  Threshold: `ENL-01` every child declares its parent · `ENL-02` every hub has ≥ 4
  children. **EXIT 0.**
- **IF YOU SKIP IT** · On one site, five city pages received **zero links from the entire
  site** while sitting in the sitemap and indexable; on another, the zones hub linked to
  none of its five cities. If the parent is not in the spec, no loop emits the link — and
  fixing it afterwards means regenerating the whole site.
- → `blueprint/12-internal-linking.md §4` · `blueprint/09-page-types.md §4.2`

## Step 4 · Anatomy — the generator emits the section role

- **WHAT** · Every `<section>` in the body comes out of the generator carrying its **role**:
  `<section class="section" data-sec="calificacion">` — the Spanish key of `gates/roles.tsv`,
  which is what the gates compare.
- **FILE** · your generator.
- **GATE** ·
  ```bash
  perl gates/audit-vs-spec.pl --mode <mode> --repo <site-repo> --only anatomy
  ```
  Threshold: `ANA-01` every page declares `data-sec` · `ANA-02` **all** the mandatory roles
  for that page type are present, per the anatomy table. **EXIT 0.**
  > In `--mode migration`, `ANA-01` returns **NOT VERIFIED**, not PASS: you inherit the
  > generator and fix it in the next round. It is not a pass and it is written into the
  > receipt as exactly what it is.
- **HOW you get there** · **`blueprint/17-content-to-layout.md`.** This step *requires*
  `data-sec`, and for a long time nothing said **how** you get from inherited content to
  sections with roles. That document is the mechanism: the type declaration that
  **aborts** if it is missing, anchored splitting with total coverage, the primitives, and
  the check that not one word is lost.
- **IF YOU SKIP IT** · The anatomy rule existed for weeks with **0 of 121 pages**
  declaring a role, which meant the rule that depends on it could never fail. The first
  site to close it did 29 of 29 pages and the structural check passed — the first time on
  any site. It costs **one attribute now** and 121 pages later.
- → `blueprint/17-content-to-layout.md` (the mechanism) · `blueprint/09-page-types.md §1`
  (the roles) and **§2** (the anatomies — single source)

## Step 5 · Spec, and generate

- **WHAT** · Fill in the spec and generate **pages + sitemap + robots + `llms.txt` from the
  same loop.**
- **HOW** · your generator, **then** the site auditor:
  ```bash
  <your generator>
  bash gates/audit.sh --root <site-repo>     # without --root it stops: it will not guess the tree
  ```
- **WHICH generator language, with a criterion and not a preference.** The spec auditor
  accepts any of them, so none of them blinds a gate. The rule is one and it is
  measurable: **if the site's language has accented characters, do not use PowerShell.**
  PowerShell 5.1 reads `.ps1` files as ANSI and a generator with accents mojibakes itself —
  in French there is an accent on nearly every line. If you inherit one, either port it or
  put **all** the text through HTML entities; half-way is not an option, because the
  mojibake appears on 42 pages at once.
- **GATE** · `audit.sh` EXIT 0 (`FAIL: 0`). Threshold: `[FAIL]` breaks the build;
  `[skip]` says **why** and does not count as a pass.
  > **When you copy an auditor into a new repo, you copy its defects. Check it after
  > copying.** Measured: three copies of the same auditor existed, two of them byte for
  > byte identical, **none of them in a shared source** and **none of them with a test
  > battery**. One of its checks resolved the whole `href` against the disk, so a
  > stylesheet sealed with a cache-busting query — which another rule *requires* — did not
  > exist as a file: **12 FAILs, all 12 false.** It had to be fixed in three places at once.
  > After copying it, run it and **read the FAILs one by one** before believing any of them.
- **IF YOU SKIP IT** · The four failures that produced this step were **system failures,
  not page failures**: an `llms.txt` publishing 11 URLs that 404, zero `Cache-Control`
  headers, an indexable page with no inbound links and no `noindex`. **No single page was
  wrong.**
- → `blueprint/09-page-types.md §2` decides the spec's fields **before** you write it

## Step 6 · Content and SEO

- **WHAT** · The SEO/GEO/AEO layer per page type: canonical, `og:image` **and
  `og:image:alt`**, honest schema, `llms.txt` free of HTML entities.
- **GATE** ·
  ```bash
  perl gates/audit-vs-spec.pl --mode <mode> --repo <site-repo> --only images,pages
  ```
  Threshold: `IMG-02` every image in the spec has an `imageAlt` · `PAG-03` the sitemap
  lists no URL that does not exist. **EXIT 0.** The rest of the SEO layer is closed by
  `qa-master --only seo` at step 12, against what is published.
- **IF YOU SKIP IT** · `og:image:alt` became mandatory and sat at **0% on four of five
  sites — including the site where the standard lives.** It was fixed on one site and
  **never left it**: if the alt text is not a field in the spec, it gets written by hand
  and forgotten.
- **AND THE FACTS, IN A MIGRATION** · "Copy it as it is" is an instruction about the
  wording, not a waiver on the facts. The frozen source says what was written, not what is
  true today: one store asked for its descriptions "exactly as they are", and two promised
  financing through a payment provider that did not exist on the new platform. And a claim
  without a source gains authority every time it is copied: a homepage said "60 % versus the
  usual 10 %" and "the largest farm in the country"; the 60 % was in the source, the other two
  appeared **0 times** in the whole frozen dump — and the client heard their own site and
  called it a lie.
  `NO GATE — method:` every number, superlative and promise (price, financing, delivery,
  guarantee) that the new site publishes is searched in the frozen source (`grep -c`). **0
  occurrences → the client confirms it, or it does not ship.**
- **AND THE QUESTION BANK, BORN WITH THE SITE** · A site that goes live without one has no
  baseline for the first month it is asked about, and the choosing questions — the ones that
  end in a lead — are exactly the ones nobody writes later. Before publishing, the site repo
  gets its bank: buyer questions tied to the page that should win each one, with **at least
  five from someone already choosing** ("alternatives to X", "best X in <town>", "where to
  buy X", by sector). Its first monthly run is the baseline, and every question where the
  site does not appear closes as a plan row with a date, or "nothing to move" with the reason.
  `NO GATE — method:` the bank file exists in the repo with its choosing cluster before the
  first upload; a comparison page that the plan calls for is built to the fixed shape.
  → `blueprint/03-content-and-seo.md` §8.4
- → `blueprint/03-content-and-seo.md` · `blueprint/18-page-standard.md`

## Step 7 · Measurement

- **WHAT** · Container, Consent Mode v2, banner, events with **their literal names**, and
  the conversion actually firing.
- **GATE** ·
  ```bash
  perl gates/audit-vs-spec.pl --mode <mode> --repo <site-repo> --only measurement
  ```
  Threshold: `MED-01` **every `data-*` the generator writes has a reader in the runtime** ·
  `MED-02` the thank-you page carries `noindex` **and** the conversion marker · `MED-03`
  the container is on every page. **EXIT 0.**
- **AND THE BANNER, AS A VISITOR SEES IT** · On the measuring host, never on Windows:
  `node gates/banner-probe.js <URL> [W H]` (copy it to the host first, as the door does
  with `run-gate.js`). B0–B8: no tracking cookie before deciding, banner on the first
  visit, Accept and Reject both in the first layer with the same weight, not a wall, in
  the page's language, no tracking cookie after Reject, the choice remembered on reload,
  and a control that reopens it. B9 (since 2026-11-15): what reaches **Google** before
  deciding and after Reject, read from the `gcs` and `gcd` of its requests — nothing
  granted, and `ad_user_data` and `ad_personalization` set (Consent Mode v2). Google does
  not publish the `gcd` letters, so the bench calibrates them against Google's own
  `gtag.js` on every run. **It never clicks Accept**: a probe that accepts is a
  visit in the client's analytics. Exit 1 on a FAIL. Bench: `gates/banner-probe-tests/tests.sh`.
  `MED-15` in the master gate checks the other side: no event and no tag sends an email,
  a phone or a name.
- **AND HOW MANY ACCEPT** · Without it nobody knows what share of the visits analytics
  never sees, and a drop in leads cannot be told from a drop in visitors who accept. Copy
  `gates/consent-count.php` to `_deploy/consent-count.php`, list it in `PHP_EN_PRODUCCION`,
  and have the banner send `navigator.sendBeacon('/consent-count.php', new URLSearchParams({ e: 'accept' }))`
  (or `reject`, `partial`) when the visitor chooses. Same origin, no cookie, no IP, no time
  of day and no order: one row per day with three totals («date TAB accept TAB reject TAB
  partial»), outside the docroot. One line per choice is not anonymous: the server's
  access log keeps every POST's IP and time in the same order, so line N is request N
  (until 2026-11-06 the receiver wrote it that way; a copy older than that needs replacing,
  and the new one folds the old file into totals on its first write). Say it in the cookie
  policy. Bench: `gates/consent-count-tests/tests.sh` (on the measuring host, which has PHP).
- **AND THE PROPERTY ITSELF** · The site can emit every event and the analytics property
  still lose it. Before calling measurement done, read the property's settings through the
  Admin API (read-only scope is enough): event data retention at 14 months, not the default
  2 · time zone and currency of the client's market · one key event for the lead, in
  snake_case, never `page_view` · enhanced measurement on, with form interactions and page
  changes · email redaction on · and, by hand, an internal-traffic filter (the API does not
  expose it). **`NO GATE — risk: a property that drops history after 2 months, or sums
  the wrong currency.`** The check needs the client's credentials, so it lives with the
  operator, not in this repo. Measured on one agency's 21 properties: 16 kept 2 months, and a
  European site counted in dollars on Los Angeles time.
- **IF YOU SKIP IT** · This is the most expensive failure in the whole system and it has
  been live: a generator emitted `<body data-thanks="page_view_thanks">` and grepping the
  runtime for `data-thanks` returned **0**. Three conversion tags that nothing fires: zero
  conversions, zero analytics, zero click ids — on a clinic paying for clicks. **Verified
  by opening both files.**
- → `blueprint/04-measurement.md` · `blueprint/09-page-types.md §2.10` (the thank-you page)

## Step 8 · Forms

- **WHAT** · **Count them ALL**, not just the one that hurts. Email **and** a copy on disk.
- **GATE** ·
  ```bash
  perl gates/audit-vs-spec.pl --mode <mode> --repo <site-repo> --only forms
  ```
  Threshold: `FOR-01` no `mailto:` · `FOR-02` the receiver leaves a copy on disk.
  **EXIT 0.** Real submission is tested by hand at step 12 (block B.2).
- **IF YOU SKIP IT** · On one migration **an entire form was lost** — the job-application
  one — and no gate caught it. The client found it by asking. Email is what breaks
  silently; the copy on disk is the only proof the lead ever existed.
- → `blueprint/05-forms.md` · `gates/form-handler.php`

## Step 9 · Legal

- **WHAT** · Legal pages carrying the client's **real, approved** text.
- **GATE** · `--only legal`. Threshold: `LEG-01` no pending-work markers, and a real body.
  **EXIT 0.**
- **IF YOU SKIP IT** · **All three** legal pages on one live site served a literal
  "Pending legal review" heading — underneath a form collecting free text for a dental
  clinic.
- **A distinction that cost a whole round** · **publishing** the text they already had and
  had already approved is not *writing* it. Writing a new one is the client's job.
- → `blueprint/00-intake.md §B`

## Step 10 · INVENTORY AGAINST INVENTORY — the step that forks

- **WHAT** · Answer the question no checklist answers. A checklist says *"is what I expect
  here?"*; this says **"what is missing that I never thought of?"**

**MIGRATION — both, and they do not substitute for each other:**
```bash
AUDIT_ROOT=<site-repo> bash gates/audit-vs-source.sh <site-repo>/_migrate/origen   # against THEIR code
perl gates/audit-vs-spec.pl --mode migration --repo <site-repo>
```
- **GATE** · both EXIT 0. The first enumerates from **their** side (whole categories that
  were on nobody's list); the second checks anatomy, measurement and linking against the
  spec, **which the first does not look at.**
- If the source is **WordPress**, `audit-vs-source.sh` exits on its first line — it assumes
  a JS/TS source tree. Use `audit-vs-source-wordpress.py`.

**GREENFIELD — the tick is no longer impossible:**
```bash
perl gates/audit-vs-spec.pl --mode greenfield --repo <site-repo>
```
- **This closes the hole that made the greenfield flow unexecutable.** The checklist
  demanded a gate that compares against the client's code; a client with no site does not
  have any, so the tick was **impossible to satisfy** and the only options were to lie or
  to skip it silently. The spec auditor asks the same class of question — enumerate from
  outside my own head — using the only source that exists when there is no origin: **the
  spec and the anatomy table**. And it adds the direction the other one does not need:
  **site → spec**, because in greenfield the failure is not losing things, it is
  **inventing** them.
  **In greenfield, write `N/A — greenfield` in the receipt for the source gate, with the
  spec gate named beside it as the substitute.** Do not leave it blank.
- **IF YOU SKIP IT** · On one migration **every gate was green** while these went missing,
  one after another: 13 of 19 images including the logo, all 5 team profiles, `og:image`
  on 18 pages, the entire analytics and ads stack, and 9 of its 11 events.
- → `README.md`, "Why a checklist is not enough"

## Step 11 · Publish

- **WHAT** · **A valid certificate on the destination BEFORE anybody touches DNS.** Verify
  by IP first, and without disabling certificate checks afterwards.
- **GATE** · `NO GATE beforehand — risk: moving DNS to a destination with no certificate
  and leaving the site in browser-red.` Checked by hand on **day one**, not on switch day.
- **IF YOU SKIP IT** · The error window cannot be undone: during propagation the client's
  site is down for everyone who already resolved the new record.
- → `blueprint/06-publishing.md §1`

## Step 11b · MIGRATION — moving a URL, a domain, or retiring the old CMS

Four things that have each taken a live site down, and the way to retire a whole old site.
None of them shows up in a gate that measures the new site, because the damage is on the
old side.

- **WHO ELSE WROTE AT THAT URL** · A CMS URL is its HTML **plus** whatever the CMS attaches
  to it: schema from a plugin, a rewrite rule in `.htaccess`, a per-page script, the endpoint
  a form posts to. When you take the URL, that stays behind without a word. Measured: six
  injected JSON-LD snippets went silent while the panel still showed them "published"; the
  rule that routed the form endpoint lived only in the old `.htaccess`, and **the only form
  was mute for 8 hours.**
  `NO GATE — method:` before migrating a URL, list who wrote at it (plugins, rules, scripts,
  form endpoints, ad destinations); after, check that what it **emitted** is still emitted —
  not that the page returns 200.
- **A 404 RULE IS TESTED WITH THE STALE FILE INSIDE** · If the test tree is built with the
  new exclusion, the file is already gone and the 404 comes from absence, with or without
  the rule. The test tree is what the upload sends **plus** the stale files the server still
  has. Compare the status of EVERY URL with the old and the new rules: only what you meant to
  hide changes, and 0 responses are 500. Before believing "0 differences", look at the
  distribution of codes (an HTTPS redirect can make every URL a 301 on both sides).
- **A DOMAIN WITH HISTORY** · After touching its DNS, four checks, **from outside**:
  1. the DNSSEC chain — a DS record at the registry against an empty DNSKEY at the
     authoritative server is SERVFAIL for every validating resolver ("it is not propagation,
     it is a broken chain");
  2. a certificate for that name on the new destination;
  3. the URL-by-URL map (old path → new path, written down; never everything to the home
     page, which search engines read as a soft 404);
  4. all of it from resolvers other than your own machine, which can answer 200 from its
     DNS cache while the domain is down for everyone else.
  `GATE · ` `dig +dnssec DS <domain>` and `dig DNSKEY <domain> @<authoritative>` agree;
  `curl -I` without `-k` on three paths of the map, through two public resolvers.
- **RETIRING THE OLD CMS** · Emptying the docroot is not retiring a WordPress: the host's
  auto-updater can put a fresh, unconfigured core back in the docroot hours later (measured:
  90 minutes). Verified copy and quarantine **outside** the docroot; the database is not
  touched; a blocking `wp-config.php` **one level above** the docroot; and watch it.
  `GATE · ` `/wp-login.php`, `/wp-admin/install.php` and `/xmlrpc.php` return 404 two hours
  later and again the next day.
- **RETIRING A WHOLE OLD SITE** · Retiring is the owner's call, because it cannot be
  undone; the steps after that are yours. The old site goes through the door like any
  other tree, only the tree redirects:
  1. the inventory is two lists, not one: every URL in the old sitemaps, and every URL
     with impressions in Search Console over the last 90 days (old pages keep impressions
     long after they leave a sitemap);
  2. the map is a file in the repo, one row per path to its equivalent page on the new
     site; the home page is only for what has no equivalent;
  3. the tree is a `robots.txt` and an `.htaccess` (the mapped paths, then one catch-all
     last), declared `ARBOL=redirecciones` in `deploy.conf`;
  4. `redirects-gate.pl --candidate` simulates the rules in order and asks every target
     for its 200, and the door, after the upload, asks the old domain itself.
  When the host takes no files and only offers per-URL redirects in its panel or API, the
  gate cannot see them: create them in batches, list them back (as many listed as rows in
  the map), and measure every row from outside. Those redirects cover only the paths you
  gave them: anything else on the old domain answers whatever the host answers.
  `GATE · ` `redirects-gate.pl --candidate` and the door (step 4-ter, `--served`). With
  per-URL redirects: `NO GATE — method:` `curl -s -o /dev/null -w '%{http_code} %{redirect_url}'`
  (without `-L`) for every row of the map: a 301, to the map's target, and that target 200.
- **IF YOU SKIP IT** · Each of these has already happened, and each looked fine from the new
  site: the leads stopped, or the old domain stopped resolving, or a login screen came back.

## Step 12 · THE MASTER GATE — the single entry point

- **WHAT** · The five lenses over **the tree you are about to upload**: SEO · performance ·
  accessibility · measurement and legal · structure.
- **HOW** ·
  ```bash
  perl gates/qa-master.pl https://your-domain.tld \
       --repo <site-repo> --candidate --max-urls 60 \
       --thanks /thank-you/ --contact /contact/
  ```
  > **`--candidate` is not cosmetic.** This step once said "the five lenses over the
  > published site" and the command had no flag: that measures **production** and seals a
  > receipt for the **repository** — two different artefacts wearing one face. With that,
  > one site returned FAIL for the eleven defects the deploy existed to fix; and in the
  > other direction, a tree with a *new* defect came out green because what was measured
  > was the site already online.
- **GATE** · **EXIT 0 to deploy.** `FAIL` blocks · `WARN` gets looked at ·
  **`NOT VERIFIED` is not a pass** and goes into the receipt as itself.
  **Exit 2 = could not run, which is not the same as PASS.**
- **What the master gate cannot see on its own, and you have to hand back to it:**
  ```bash
  perl gates/qa-master.pl <url> --snippet > qa.js     # prints the probe
  # run it AT 1298 (for 1280) AND AT 390 with the runner, on the measurement host:
  node gates/run-gate.js <url> 1298 900 qa.js | tail -n +2 > dom-1280.json
  perl gates/qa-master.pl <url> --dom dom-1280.json
  ```
  > **The probe records the HTTP status and the title of what it measured**, and the master
  > gate throws the measurement away if they are not the site's. A CDN answered a headless
  > browser with a 403 "Checking your browser" page, and the probe measured that page —
  > 1.0 screens, 0 calls to action, no error. `run-gate.js` sends a normal Chrome user agent;
  > a runner of your own has to as well.
  > **The first thing you read is not the verdict: it is `innerWidth` and `innerHeight`.**
  > If they are not what you asked for, throw the whole measurement away. On Windows,
  > headless Chrome clamps to about 500px — **measure from a Linux host**, and use a probe
  > that returns whether the requested width matched.
- **The three that are still separate, and have to be run alongside:**
  | Gate | Command | Why it is not inside |
  |---|---|---|
  | Link graph | `perl gates/crawl-links.pl <url> /tmp/c /tmp/g.json 400` then `perl gates/linking-gate.pl /tmp/g.json` | The inline check can only say NOT VERIFIED. `R0` **aborts** if the site paints links with JavaScript: a static crawl there **invents** orphans |
  | CPL | the script in `blueprint/11-measurements.md §7`, at both widths | not in the master gate |
  | Layout by type | `structure-gate.js`, at 1440 **and** 390 | returns a verdict **and** whether the page is a prose-page: two different questions |
- **IF YOU SKIP IT** · None of the build gates walks what is published, and that is how
  `og:image`, the entire measurement stack and 9 of 11 events escaped. And the three worst
  defects on one migration were found by **looking**, with every gate green.
- → `checklists/final-qa.md` (the five blocks: A · A-bis · A-ter · **B looked at** ·
  **C the seven questions**)

## Step 13 · Receipt

- **WHAT** · Put in writing what was measured, at what width, and **what was not looked at.**
- **GATE** ·
  ```bash
  perl gates/receipt.pl --verify --repo <site-repo>   # the master gate wrote it: does it still match the tree?
  perl gates/history-gate.pl                   # and the log names the accuser
  ```
  The format is defined by `gates/receipt.pl`, in its own header, and verified by three
  test batteries. How you report it to a human is in `checklists/final-qa.md`.
  > This step used to say its gate was "pending another path" — and that path was never
  > written. **A gate pending elsewhere is a step that never runs and looks like it does**,
  > and this one in particular is the one that records what was *not* measured. That is,
  > the only thing standing between you and a missing line reading as a pass.
- **IF YOU SKIP IT** · **A missing line reads as a PASS.** A report that does not say what
  it left out reads as though it covered everything.

---

## Gate count

| | |
|---|---|
| Entries in this path | **16** (0, 1, 1a, 1b, 2 … 13) |
| **With an executable gate and an expected exit code** | **13** — steps 1, 1a, 1b, 2, 3, 4, 5, 6, 7, 8, 9, 10, 12 (step 12 chains four commands) |
| **`NO GATE`, declared, with its risk** | **2** — step 0 (shared state) · step 11 (SSL before DNS). Step 2 also keeps one declared risk beside its gate: two sites recognisable as siblings |
| **Gate pending elsewhere** | **0** |

**No step closes without a gate or without `NO GATE` written down.** The two without one
are not an oversight: they are named debt, one-off human checks, not automation that was
skipped. Step 2's leftover risk is the only one **nobody knows how to measure today**. Since
1-nov-2026 its conversion half has a gate: the browser gates on the mock-up.

## The three gates that today can only say NOT VERIFIED

They are not covered, which is why they are here rather than inside a green step:

| | What goes unlooked-at |
|---|---|
| `EST-08` | the link **graph** — covered by running the linking gate by hand at step 12 |
| `MED-13` | that a conversion **arrived** at the ads platform. Checked in the account, not on the site |
| `A11Y-13` | a real **keyboard** walkthrough. Needs a person. Its mobile-menu half is measured at the door (`gates/mobile-menu-gate.js`, step 1-quater); the full Tab order, the visible focus and a screen reader are not |

---

## Traps this path must not skip

> Each line is a trap that has already happened on a real site and that no gate can catch on a live page: it is caught
> only by doing the step. The tag in brackets is checked weekly by a program that fails if the line disappears, so
> deleting a line here is deleting a safeguard. Re-read this list before Step 1, Step 6, Step 10 and Step 11b.

**Content (Steps 1a, 5, 6, 10)**
- `[trap:content-A7]` The CMS export does not carry what the THEME adds (the `h1`, the header, the blog index, the share
  image). Check: the metadata gate confirms the resource *resolves*, not that the field exists; an index or listing page
  is generated, not migrated.
- `[trap:content-A9]` A clean-up of "orphan" files sweeps EVERY surface (HTML, CSS, JS, XML, TXT and the spec) before
  deleting. "Nobody serves it" is not "nobody declares it".
- `[trap:content-C6]` What is generated from the source is never edited: every correction goes to `overrides` with its
  `why`, anchored to something stable, asserting how many times it matched.
- `[trap:content-C7]` "Above", "below" and each CTA's destination are checked against the real HTML: a CTA to an anchor is
  rewritten only if the anchor exists in the generated page.
- `[trap:content-C9]` Copy changes in the spec are text substitutions with counts, not rewritten objects; know which fields
  end up inside an HTML attribute. Check: zero double-escaped entities in `content="…"`.
- `[trap:content-C12]` The citation rule of our reports (source and date next to each number) never goes on the site. On
  the page, the proof is the review with first name and month, plus a link to all of them. Check: no «(Platform,
  31-10-2026)» in the generated HTML.
- `[trap:content-D1]` What the client sees on a preview/staging environment is not what the visitor sees: remove the preview
  bar (and count how many you removed) before measuring "something covers the page", and warn the client before they review.

**Design (Steps 2, 4, 5)**
- `[trap:design-A4]` Same specificity: the later rule wins, so media queries go at the END; a shorthand (`padding:`) resets
  the sides you did not name. Measure with `getComputedStyle` and the printed `innerWidth` before calling it a defect.
- `[trap:design-A5]` A component's CSS goes in the stylesheet that the pages USING it load (check their `<link>`s first); if
  it clashes with a broad rule, exclude it in the broad rule instead of raising the component's specificity.
- `[trap:design-A6]` Before choosing a section variant or reusing a class name, read what its CSS already does.
- `[trap:design-D1]` When a section overflows, the problem is usually the CONTENT (six cards with bullets), not the padding:
  fix it in the generator. Two blind CSS tweaks in a row is the signal to stop and re-diagnose.
- `[trap:design-D2]` A page needs at least 4 distinct layout primitives and at most ONE card grid, crossed with its share of prose.
- `[trap:design-D6]` Columns come from the container width (`auto-fit` with a minimum), not a fixed count per breakpoint;
  what must never wrap is made unable to wrap (`nowrap`, `min-width:0`, ellipsis).
- `[trap:design-D12]` On mobile the menu is a button with `aria-expanded` that opens a panel (without JS the list stays
  visible). The header fits ONE row at 360 and 390. Test it with the mouse, with Enter and with Escape.
- `[trap:design-D13]` If the external booking tool cannot be embedded, measure what it DOES offer (direct route,
  per-service link, simple flow, guest booking). Then design so each "Book" arrives with the decision made: price,
  duration and what is included next to it, a sticky bar on mobile, booking in the header. Live slots only with the
  platform's and the client's permission (`blueprint/20-external-booking.md`).
- `[trap:design-E7]` Browser gates run on the CANDIDATE tree served on the measuring host, before the door, at 360×740,
  390×844, 1366×768 and 1440×900. With one red you do not upload, and an `--aun-asi` names each gate and never says the
  opposite of what was measured.
- `[trap:design-F4]` From a component library or a reference you take the composition (what, where, in what order), never
  the markup: rewrite it with native elements, real `alt` and visible focus.
- `[trap:design-F6]` Icons, fonts and photos from third parties travel with their licence and attribution, or not at all.

**SEO and architecture (Steps 3, 5)**
- `[trap:seo-A3]` A partial generation pass (`--only`) never rewrites global derivatives (sitemap, `robots.txt`). Check:
  with `--only`, `git status` stays clean.
- `[trap:seo-E1]` Neither a one-page site nor "built like a blog": every page answers Step 0 of the standard — which
  business lane, which measured term, and who links to it from the body (at least 2; the menu does not count).

**Deploy, domains and rollback (Steps 11, 11b, 13)**
- `[trap:deploy-A2]` Measuring writes the receipt: `qa-master.pl --repo DIR` writes `.qa-recibo` even when you only look.
  To look, `--no-receipt`; a decision artefact is never a side effect of a diagnosis.
- `[trap:deploy-B3]` One branch AND one directory per session (`git worktree` from `origin/main`): two sessions in one
  directory share the working tree whatever branch they are on.
- `[trap:deploy-F2]` Test a 404 rule with the STALE file inside the test tree, comparing every URL's code with the old and
  the new rule set: only what you meant to hide changes, and zero 500s.
- `[trap:deploy-F4]` After touching the DNS of a domain with history, check four things from outside: the DNSSEC chain (DS
  against DNSKEY), the destination's certificate, the URL-to-URL mapping, and all of it from a network that is not yours.
- `[trap:deploy-F5]` Before migrating a URL, list who else wrote into it (a plugin's schema, `.htaccess` rules, per-page
  scripts); afterwards, check that what they emitted is still emitted — not that the page returns 200.
- `[trap:deploy-F6]` Before retiring a subdomain, inventory who links to it (ads, listings, documents); the retired one gets
  a catch-all tested with invented paths.
- `[trap:deploy-F7]` Undoing a NEW file is deleting it: a full rollback restores the backup AND removes what was created.
- `[trap:deploy-G2]` Backup, deploy and rollback come from ONE file list; the rollback is tested cold against a frozen copy.
- `[trap:deploy-G3]` A backup you cannot start from where it is stored is not a rollback: keep the structure, and each backup
  carries its manifest (what was touched, what was new, the exact rollback order).
- `[trap:deploy-D10]` When one domain serves static pages and a live CMS, compare the SCOPE of two gate runs before comparing
  their verdicts, read `DONDE` on every failure, and verify the purchase flow after each step — not a 200.
- `[trap:deploy-D12]` Before writing to a DNS zone, test whether the write replaces the WHOLE zone (it would take MX, SPF and
  DKIM: the email): a harmless TXT on a non-existent subdomain, re-read, delete. Back up the zone first; never "reset DNS"
  on a domain with hosted email.

## THE DOOR — the one step that cannot be skipped

> **This block is identical in all four paths.** If it changes, it changes in one place:
> four versions of the same step is how the duplicated-navigation mess started.
> `doc-gate.pl D5` fails if they diverge, or if a fifth path is born without it.

**Nothing is uploaded by hand. Ever.** Not a stylesheet, not an image, not "one line".

```bash
# 1 · measure THE TREE YOU ARE ABOUT TO UPLOAD, not the site already up there
perl gates/qa-master.pl https://your-domain.tld --repo DIR --candidate --max-urls 60

# 2 · dry run: writes nothing
bash gates/deploy.sh DIR

# 3 · upload, and verify that what is served IS what was measured
bash gates/deploy.sh DIR --upload
```

| | |
|---|---|
| **`--candidate` is not optional** | without it you measure PRODUCTION while the receipt seals the repository tree: two different artefacts wearing one face |
| **The dry run goes before review, not only before upload** | step 2 also measures the candidate in the server's browser (step 1-quater: layout, screens, mobile, menu), which `qa-master --candidate` does not. Run it before you hand the piece to a reviewer or ask for approval, and paste its summary with the request: a piece that passed review without it can still be stopped at the door (1-dec-2026: two reviewers PASS and a PASS receipt, and the door stopped the upload with 17 new FAIL) |
| **The receipt expires in 12 hours** | and is valid only for the exact tree it measured. Touch a file and it is measured again |
| **`NOT VERIFIED` is not a pass** | to ship with holes you sign them: `--anyway "the reason"`, which **gets written** into the history with the exact list of what was not measured |
| **Losing words stops the upload** | step 2-ter compares each page's words with what production serves; if a page loses words the door stops before uploading and names them. To remove text on purpose you say so: `--loses-text "the reason"`, written into the history with the pages and how many words each. A page that loses words and that your change does not touch usually means another session uploaded after your base: fetch, and compare the last served tree in the history with your base's tree hash |
| **There is another gate before uploading** | step 2-bis runs the spec auditor against the tree: is everything the spec says exists actually on disk? **It does not block yet** — it was wired in and produced three false positives the same day, since corrected — but its verdict **is recorded**. The mode is declared by the repo: `SPEC_MODE=migration\|greenfield` in `deploy.conf`, or `none` when the site has no spec on purpose. When the auditor cannot compare (no `_spec/`, for one), the step says NOT MEASURED with the auditor's own reason, never that spec and tree disagree |
| **After uploading, the door continues** | the served-equals-measured check compares md5 file by file, then it crawls the served site and runs the linking gate |

**If any of this fails, the deploy has not finished** — even though the files are already
up there. A red served-equals-measured means production is not serving what was measured,
and that has happened: a contrast fix sat in a repository for hours with every gate green
while production served the old stylesheet.

**Before touching the system itself** (a gate, a program, this documentation):

```bash
bash gates/run-all.sh     # every battery + documentation + coverage
```
