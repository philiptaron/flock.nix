# SpiderMonkey (for gjs, and so gnome-shell) against the ICU everything else here uses, rather
# than the ICU 77 nixpkgs keeps for it alone.
{ icu, prev }:

prev.spidermonkey_140.override { icu77 = icu; }
