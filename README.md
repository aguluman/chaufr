# Chaufr

Peer‑to‑peer chauffeur matching: car owners book vetted drivers to drive their own vehicles for events, airport runs, errands, or nights out—avoiding parking hassle, surge pricing, and full‑service ride costs.

## Core Idea
Turn idle personal vehicles + trusted drivers into a flexible, lower‑cost alternative to traditional ride services.

## MVP Scope
- Request a driver for a time window or trip
- Driver profile & basic vetting status
- Pricing estimate (time + distance model, placeholder)
- Booking confirmation & status updates

## Key Value Props
- Cost efficiency (no fleet overhead)
- Convenience (drop-off + no parking)
- Trust (vetted drivers)
- Flexibility (occasional or event-based use)

## Tech (Current / Planned)
- Backend: OCaml (dune, opam)
- Deployment: Azure Web App (container)
- Docs: odoc via GitHub Pages
- Future: Postgres, auth layer, scheduling, reputation

## Getting Started

To get started with OCaml development:

- Install Opam using this link: [Opam Installation Guide per OS](https://opam.ocaml.org/doc/Install.html)
- Follow the guidelines on this page to setup OCaml: [OCaml By Example](https://o1-labs.github.io/ocamlbyexample/basics-opam.html)

## Quick Start (Dev)
```bash
opam switch create . 5.4.0 --deps-only
opam install . --deps-only
dune build
dune exec chaufr
```

## Documentation
Generated with `dune build @doc` and published via [GitHub Pages](https://aguluman.github.io/chaufr/) workflow.

## Roadmap (Trimmed)
1. Auth + basic user roles
2. Booking lifecycle + availability model
3. Pricing + payment integration
4. Driver onboarding & verification
5. Ratings / trust signals

---
Chaufr — validating a lean, trust-centered chauffeur marketplace.
