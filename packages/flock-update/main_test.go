package main

import (
	"slices"
	"strings"
	"testing"
)

const diff = "<<< /run/current-system\n" +
	">>> /nix/store/7dzqsxjrrz79b9mgx16xw7bk8df56slx-nixos-system-zebul-27.05.20261203.9166c1c\n" +
	"Version changes:\n" +
	"\x1b[1m[U.]\x1b[0m  #01  chromium            158.0.8127.88 -> 158.0.8127.107\n" +
	"[U.]  #02  chromium-unwrapped  158.0.8127.88 -> 158.0.8127.107\n" +
	"[U*]  #03  firefox             161.0 -> 161.0.1\n" +
	"[U.]  #04  kubelogin           1.36.4 -> 1.36.5\n" +
	"[U.]  #05  nixos-system-zebul  27.05.20261130.80601a3 -> 27.05.20261203.9166c1c\n" +
	"[C*]  #06  python3             3.14.10 -> 3.14.10\n" +
	"[U.]  #07  python3.14-llm      0.37.1 -> 0.38\n" +
	"[D.]  #08  terraform           1.17.3 -> 1.17.2\n" +
	"Added packages:\n" +
	"[A.]  #1  unit-az-keepalive.service       <none>\n" +
	"Closure size: 1590 -> 1590 (58 paths added, 58 paths removed, delta +0, disk usage -37.2MiB).\n"

func TestChangedPackages(t *testing.T) {
	want := []string{"chromium", "firefox", "kubelogin", "llm", "terraform"}
	if got := changedPackages(diff); !slices.Equal(got, want) {
		t.Errorf("changedPackages = %q, want %q", got, want)
	}
}

func TestCommitsFor(t *testing.T) {
	subjects := []string{
		"terraform-providers.hashicorp_vault: 5.13.0 -> 5.14.0 (#597041)",
		"terraform: 1.17.2 -> 1.17.3 (#596625)",
		"{ungoogled-,}chromium,chromedriver: 158.0.8127.88 -> 158.0.8127.107 (#596701)",
		"chromium,chromedriver: 158.0.8127.88 -> 158.0.8127.107",
		"Firefox: 161.0 -> 161.0.1 (#596329)",
		"firefox-unwrapped: 161.0 -> 161.0.1",
		"python3Packages.llm: 0.37.1 -> 0.38 (#595701)",
		"python3Packages.llm: 0.37.1 -> 0.38",
		"kubelogin-oidc: 1.36.4 -> 1.36.5",
		"kubelogin-oidc: 1.36.4 -> 1.36.5 (#594880)",
		"llmster: 1.0 -> 1.1",
		"flatpak: 1.18.4 -> 1.18.6",
		"",
	}
	want := []string{
		"https://github.com/NixOS/nixpkgs/pull/596625  terraform: 1.17.2 -> 1.17.3",
		"https://github.com/NixOS/nixpkgs/pull/596701  {ungoogled-,}chromium,chromedriver: 158.0.8127.88 -> 158.0.8127.107",
		"chromium,chromedriver: 158.0.8127.88 -> 158.0.8127.107",
		"https://github.com/NixOS/nixpkgs/pull/596329  Firefox: 161.0 -> 161.0.1",
		"firefox-unwrapped: 161.0 -> 161.0.1",
		"https://github.com/NixOS/nixpkgs/pull/595701  python3Packages.llm: 0.37.1 -> 0.38",
		"https://github.com/NixOS/nixpkgs/pull/594880  kubelogin-oidc: 1.36.4 -> 1.36.5",
	}
	got := commitsFor([]string{"chromium", "firefox", "kubelogin", "llm", "terraform"}, subjects)
	if !slices.Equal(got, want) {
		t.Errorf("commitsFor =\n%q\nwant\n%q", got, want)
	}
}

func TestMovedInputs(t *testing.T) {
	old := []byte(`{"nodes": {
		"nixpkgs": {"locked": {"type": "github", "owner": "NixOS", "repo": "nixpkgs", "rev": "aaa"}},
		"h": {"locked": {"type": "github", "owner": "philiptaron", "repo": "h", "rev": "bbb"}},
		"root": {"inputs": {"nixpkgs": "nixpkgs"}}}}`)
	new := []byte(`{"nodes": {
		"nixpkgs": {"locked": {"type": "github", "owner": "NixOS", "repo": "nixpkgs", "rev": "ccc"}},
		"h": {"locked": {"type": "github", "owner": "philiptaron", "repo": "h", "rev": "bbb"}},
		"colmena": {"locked": {"type": "github", "owner": "nix-community", "repo": "colmena", "rev": "ddd"}},
		"root": {"inputs": {"nixpkgs": "nixpkgs"}}}}`)
	want := []string{"nixpkgs: https://github.com/NixOS/nixpkgs/compare/aaa...ccc"}
	got, err := movedInputs(old, new)
	if err != nil || !slices.Equal(got, want) {
		t.Errorf("movedInputs = %q, %v, want %q", got, err, want)
	}
}

func TestSection(t *testing.T) {
	want := "zebul:\n" +
		"  Version changes:\n" +
		"  [U.]  #01  chromium            158.0.8127.88 -> 158.0.8127.107\n" +
		"  [U.]  #02  chromium-unwrapped  158.0.8127.88 -> 158.0.8127.107\n" +
		"  [U*]  #03  firefox             161.0 -> 161.0.1\n" +
		"  [U.]  #04  kubelogin           1.36.4 -> 1.36.5\n" +
		"  [U.]  #05  nixos-system-zebul  27.05.20261130.80601a3 -> 27.05.20261203.9166c1c\n" +
		"  [C*]  #06  python3             3.14.10 -> 3.14.10\n" +
		"  [U.]  #07  python3.14-llm      0.37.1 -> 0.38\n" +
		"  [D.]  #08  terraform           1.17.3 -> 1.17.2\n" +
		"  Added packages:\n" +
		"  [A.]  #1  unit-az-keepalive.service       <none>\n" +
		"\n" +
		"  nixpkgs 80601a3..9166c1c, for these packages:\n" +
		"    https://github.com/NixOS/nixpkgs/pull/596329  Firefox: 161.0 -> 161.0.1\n" +
		"    firefox-unwrapped: 161.0 -> 161.0.1"
	commits := []string{
		"https://github.com/NixOS/nixpkgs/pull/596329  Firefox: 161.0 -> 161.0.1",
		"firefox-unwrapped: 161.0 -> 161.0.1",
	}
	if got := section("zebul", strings.TrimSuffix(diff, "\n"), "80601a3..9166c1c", commits); got != want {
		t.Errorf("section =\n%s\nwant\n%s", got, want)
	}
}

func TestSizeTable(t *testing.T) {
	want := "| Host  |    Before |     After |    Change |\n" +
		"| :---- | --------: | --------: | --------: |\n" +
		"| mimas |  2.00 GiB |  2.00 GiB | +0.00 GiB |\n" +
		"| zebul | 12.90 GiB | 12.85 GiB | -0.05 GiB |"
	got := sizeTable([]closure{
		{"mimas", 2 << 30, 2<<30 - 1024},
		{"zebul", 13851104133, 13797418516},
	})
	if got != want {
		t.Errorf("sizeTable =\n%s\nwant\n%s", got, want)
	}
}

func TestDescription(t *testing.T) {
	names := []string{"mimas", "zebul"}
	bare := "flake.nix: update the lockfile\n\nFlake lock file updates:\n\n• Updated input 'nixpkgs':\n"
	for _, c := range []struct {
		message string
		start   int
		built   bool
	}{
		{bare, -1, false},
		{bare + "\nmimas's derivations:\n  Version changes:\n\nzebul's derivations:\n", len(bare) + 1, false},
		{bare + "\n| Host  |\n\nmimas:\n  Version changes:\n\nzebul:\n", len(bare) + 1, true},
		{bare + "\nzebul:\n  Version changes:\n", len(bare) + 1, true},
	} {
		start, built := description(c.message, names)
		if start != c.start || built != c.built {
			t.Errorf("description(%q) = %d, %t, want %d, %t", c.message, start, built, c.start, c.built)
		}
	}
}

func TestRevision(t *testing.T) {
	for _, path := range []string{
		"/nix/store/7dzqsxjrrz79b9mgx16xw7bk8df56slx-nixos-system-zebul-27.05.20261203.9166c1c",
		"/nix/store/vdmlh1nxnlvpl44cnzinlll76m0ql2mk-nixos-system-zebul-27.05.20261203.9166c1c.drv",
	} {
		if got := revision(path); got != "9166c1c" {
			t.Errorf("revision(%q) = %q, want 9166c1c", path, got)
		}
	}
}
