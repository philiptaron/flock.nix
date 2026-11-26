# nixpkgs' `nss` is the ESR release, but Firefox needs at least the NSS it bundles, which is the
# latest, so the system carried both. Here `nss` is the latest, for everything that takes it.
{ nss_latest }:

nss_latest
