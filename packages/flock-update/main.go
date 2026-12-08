// flock-update updates flake.lock and commits it, says what that changes on each colmena node, and
// switches every node to its new system: those with a targetHost with `colmena apply`, and this
// machine, if it's a node that allows local deployment, with `colmena apply-local --sudo`. When a
// switch over SSH dies because it restarted what carries the session, as with tailscaled, it waits
// for the node and finishes the switch in a unit of its own.
//
// For each node it diffs the system it runs now against the one it gets with nvd, then lists the
// nixpkgs commits between the two systems' revisions whose subjects name a package whose version
// changed, as links to their pull requests. They come from the nixpkgs in the `h` store, fetched
// first. For the other inputs that moved, it prints a link to GitHub's comparison of the two
// revisions.
//
// The commit of flake.lock that `nix flake update --commit-lock-file` makes is then amended with
// what it changes on each node, so the history says what each update brought, and the tree is
// never dirty with the new flake.lock while the systems build. Nothing in the systems depends on
// the flake's own revision, so the amended commit deploys the systems that were diffed. When there's
// nothing new to lock, as when it runs again after commits that fix what an update broke, it amends
// the last lockfile commit instead, if that doesn't say yet what it changes and isn't pushed.
//
// It works in the checkout of philiptaron/flock.nix that `h go` gives, wherever it's run from, so it
// never updates another flake. Nix and h come from the PATH: the machine's own, with its settings,
// and h with its identity's store.
package main

import (
	"bytes"
	"encoding/json"
	"flag"
	"fmt"
	"math"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"slices"
	"sort"
	"strconv"
	"strings"
	"time"
)

const usage = `Usage: flock-update

Update flock.nix's flake.lock and commit it, say what that changes on each
colmena node, and switch every node to its new system.

It works in the checkout of philiptaron/flock.nix that h go gives, from
wherever it's run, and:

  - updates flake.lock with nix flake update --commit-lock-file, and links
    GitHub's comparison for each input that moved
  - builds every node's system, with rom showing the builds
  - diffs each node's running system against its new one with nvd, and lists
    the nixpkgs pull requests for the packages whose versions changed
  - amends the lockfile's commit with that and a table of closure sizes; with
    nothing new to lock, it amends the last lockfile commit instead, if that
    doesn't say yet what it changes and isn't pushed
  - switches the nodes with a targetHost with colmena apply, and this machine,
    if it's a node that allows local deployment, with colmena apply-local --sudo

Options:
  -h, --help   show this help
`

func main() {
	// Asked for, the help goes to stdout; given with a mistake, to stderr.
	var help bool
	flag.BoolVar(&help, "h", false, "")
	flag.BoolVar(&help, "help", false, "")
	flag.Usage = func() { fmt.Fprint(flag.CommandLine.Output(), usage) }
	flag.Parse()
	if help {
		fmt.Print(usage)
		return
	}
	if flag.NArg() > 0 {
		fmt.Fprintf(os.Stderr, "flock-update: takes no arguments, but was given %q\n\n", flag.Args())
		flag.Usage()
		os.Exit(2)
	}
	if err := run(); err != nil {
		fmt.Fprintln(os.Stderr, "flock-update:", err)
		os.Exit(1)
	}
}

// A node's deployment settings, as colmena's options give them.
type node struct {
	TargetHost           *string `json:"targetHost"`
	TargetUser           string  `json:"targetUser"`
	AllowLocalDeployment bool    `json:"allowLocalDeployment"`
}

func run() error {
	// h go clones flock.nix first if there's no checkout of it.
	top, err := output("h", "go", "philiptaron/flock.nix")
	if err != nil {
		return err
	}
	if err := os.Chdir(top); err != nil {
		return err
	}

	oldLock, err := os.ReadFile("flake.lock")
	if err != nil {
		return err
	}
	before, err := output("git", "rev-parse", "HEAD")
	if err != nil {
		return err
	}
	if err := passthrough("nix", "flake", "update", "--commit-lock-file"); err != nil {
		return err
	}
	after, err := output("git", "rev-parse", "HEAD")
	if err != nil {
		return err
	}
	newLock, err := os.ReadFile("flake.lock")
	if err != nil {
		return err
	}
	moved, err := movedInputs(oldLock, newLock)
	if err != nil {
		return err
	}
	fmt.Println("\nInputs that moved:")
	for _, line := range moved {
		fmt.Println("  " + line)
	}

	out, err := output("nix", "eval", "--json", ".#nixosConfigurations", "--apply", `
		builtins.mapAttrs (_: node: {
			inherit (node.config.deployment) targetHost targetUser allowLocalDeployment;
		})`)
	if err != nil {
		return err
	}
	var nodes map[string]node
	if err := json.Unmarshal([]byte(out), &nodes); err != nil {
		return fmt.Errorf("reading the nodes: %w", err)
	}
	names := make([]string, 0, len(nodes))
	for name := range nodes {
		names = append(names, name)
	}
	sort.Strings(names)
	self, err := os.Hostname()
	if err != nil {
		return err
	}

	// Built together, so they build at once; the paths come out in the order of the installables.
	installables := make([]string, len(names))
	for i, name := range names {
		installables[i] = ".#nixosConfigurations." + name + ".config.system.build.toplevel"
	}
	systems, err := build(installables)
	if err != nil {
		return err
	}
	if len(systems) != len(names) {
		return fmt.Errorf("built %d systems for %d nodes", len(systems), len(names))
	}

	if err := passthrough("h", "store", "fetch", "-q", "NixOS/nixpkgs"); err != nil {
		fmt.Fprintln(os.Stderr, "flock-update: couldn't fetch nixpkgs into the h store:", err)
	}
	store, err := output("h", "store", "path")
	if err != nil {
		return err
	}

	var sections []string
	var sizes []closure
	for i, name := range names {
		fmt.Printf("\n=== %s\n", name)
		section, size := describe(name, nodes[name], self, systems[i], store)
		if section != "" {
			sections = append(sections, section)
		}
		if size != nil {
			sizes = append(sizes, *size)
		}
	}
	table := ""
	if len(sizes) > 0 {
		table = sizeTable(sizes) + "\n\n"
		fmt.Print("\n" + table)
	}

	target := after
	if before == after {
		// Nothing new to lock, as when this runs again after fixing what the update broke: say what
		// changes in the lockfile's commit from before, if it doesn't say yet.
		if target, err = lockfileCommit(names); err != nil {
			return err
		}
	}
	if target != "" && len(sections) > 0 {
		if err := amendLockfileCommit(target, after, table+strings.Join(sections, "\n\n")); err != nil {
			return err
		}
		fmt.Println("\nAmended the lockfile's commit with what it changes on each host.")
	}

	fmt.Println()
	var remote []string
	for _, name := range names {
		if nodes[name].TargetHost != nil {
			remote = append(remote, name)
		}
	}
	if len(remote) > 0 {
		if err := passthrough("colmena", "apply", "switch", "--on", strings.Join(remote, ",")); err != nil {
			fmt.Fprintln(os.Stderr, "flock-update:", err)
			for i, name := range names {
				if n := nodes[name]; n.TargetHost != nil {
					if err := finishSwitch(name, n.TargetUser+"@"+*n.TargetHost, systems[i]); err != nil {
						return err
					}
				}
			}
		}
	}
	if n, ok := nodes[self]; ok && n.AllowLocalDeployment {
		if err := passthrough("colmena", "apply-local", "--sudo", "switch"); err != nil {
			return err
		}
	}
	return nil
}

// lockfileCommit gives the newest commit that `nix flake update --commit-lock-file` made, when its
// message doesn't say yet what it changes on the nodes and no remote branch has it, so amending it
// rewrites nothing anyone else has. Otherwise it gives "".
func lockfileCommit(names []string) (string, error) {
	commit, err := output("git", "log", "-1", "--format=%H", "--grep=^Flake lock file updates:$", "--", "flake.lock")
	if err != nil || commit == "" {
		return "", err
	}
	message, err := output("git", "log", "-1", "--format=%B", commit)
	if err != nil {
		return "", err
	}
	if described(message, names) {
		return "", nil
	}
	remotes, err := output("git", "branch", "--remotes", "--contains", commit)
	if err != nil {
		return "", err
	}
	if remotes != "" {
		fmt.Printf("\nThe lockfile's commit %.12s is pushed already, so it stays as it is.\n", commit)
		return "", nil
	}
	return commit, nil
}

// described says whether a lockfile commit's message has a node's section already.
func described(message string, names []string) bool {
	for _, line := range strings.Split(message, "\n") {
		if name, ok := strings.CutSuffix(line, ":"); ok && slices.Contains(names, name) {
			return true
		}
	}
	return false
}

// amendLockfileCommit adds what the update changes on the nodes to the message of the lockfile's
// commit. When later commits have come since, as fixes for what the update broke, an amend! commit
// for it is squashed into it, which leaves every tree as it was. Whitespace cleanup keeps nvd's
// lines as they are.
func amendLockfileCommit(commit, head, description string) error {
	message, err := output("git", "log", "-1", "--format=%B", commit)
	if err != nil {
		return err
	}
	message += "\n\n" + description + "\n"

	// --only, with no paths, leaves out whatever is staged.
	args := []string{"commit", "--quiet", "--only", "--cleanup=whitespace", "--file=-"}
	if commit == head {
		args = append(args, "--amend")
	} else {
		subject, err := output("git", "log", "-1", "--format=%s", commit)
		if err != nil {
			return err
		}
		message = "amend! " + subject + "\n\n" + message
		args = append(args, "--allow-empty")
	}
	cmd := exec.Command("git", args...)
	cmd.Stdin = strings.NewReader(message)
	cmd.Stdout, cmd.Stderr = os.Stdout, os.Stderr
	if err := cmd.Run(); err != nil {
		return fmt.Errorf("amending the lockfile's commit: %w", err)
	}
	if commit == head {
		return nil
	}
	return passthrough("git", "-c", "sequence.editor=true", "rebase", "--quiet", "--interactive",
		"--autosquash", "--autostash", commit+"^")
}

// finishSwitch switches a node to its new system once more, when colmena's switch failed after it
// made the system the node's profile. colmena switches over SSH, and when the switch restarts what
// carries the SSH session, such as tailscaled for Tailscale SSH, the session ends and takes the
// switch with it, partway. This waits for the node to come back and switches it again in a unit of
// its own, which no SSH session's ending can stop; switching to the system it's on already is safe.
// When the profile isn't the new system, colmena failed before the switch, and that's an error.
func finishSwitch(name, target, system string) error {
	var profile string
	var err error
	for attempt := 1; attempt <= 12; attempt++ {
		profile, err = output("ssh", "-o", "ConnectTimeout=10", target,
			"readlink", "-f", "/nix/var/nix/profiles/system")
		if err == nil {
			break
		}
		fmt.Fprintf(os.Stderr, "flock-update: waiting for %s to come back (%d/12)\n", name, attempt)
		time.Sleep(10 * time.Second)
	}
	if err != nil {
		return fmt.Errorf("%s didn't come back after its switch failed: %w", name, err)
	}
	if profile != system {
		return fmt.Errorf("colmena failed to switch %s before it set the profile, which is %s", name, profile)
	}
	fmt.Printf("\n%s's profile is its new system, so switching it again, in a unit of its own.\n", name)
	return passthrough("ssh", target, "systemd-run", "--wait", "--collect", "--pipe", "--quiet",
		"--unit=flock-update-switch", system+"/bin/switch-to-configuration", "switch")
}

// build builds the installables, with rom showing the builds as they go, and gives their out paths.
// Everything that's built is built here: colmena, after, finds the systems already in the store.
func build(installables []string) ([]string, error) {
	nix := exec.Command("nix", append([]string{
		"build", "--no-link", "--print-out-paths", "--log-format", "internal-json", "-v",
	}, installables...)...)
	var stdout bytes.Buffer
	nix.Stdout = &stdout
	// rom reads Nix's log on stderr, @nix lines and all, as nix-output-monitor would.
	r, w, err := os.Pipe()
	if err != nil {
		return nil, err
	}
	nix.Stderr = w
	rom := exec.Command("rom")
	rom.Stdin, rom.Stdout, rom.Stderr = r, os.Stdout, os.Stderr
	if err := rom.Start(); err != nil {
		r.Close()
		w.Close()
		return nil, fmt.Errorf("rom: %w", err)
	}
	r.Close()
	nixErr := nix.Run()
	// rom sees the end of the log once Nix is gone and this, the last writer, is closed.
	w.Close()
	if err := rom.Wait(); err != nil && nixErr == nil {
		fmt.Fprintln(os.Stderr, "flock-update: rom:", err)
	}
	if nixErr != nil {
		return nil, fmt.Errorf("nix build: %w", nixErr)
	}
	return strings.Fields(stdout.String()), nil
}

// describe prints what deploying system to the node changes: nvd's diff, and the nixpkgs commits
// for the packages whose versions changed. What it can't find, it says so and goes on without. It
// gives the same for the lockfile's commit message, or nothing when the diff couldn't be made, and
// the sizes of the two systems' closures, or nil when it couldn't get them.
func describe(name string, n node, self, system, store string) (string, *closure) {
	var old string
	var err error
	switch {
	case n.TargetHost != nil:
		old, err = output("ssh", n.TargetUser+"@"+*n.TargetHost, "readlink", "-f", "/run/current-system")
	case name == self:
		old, err = filepath.EvalSymlinks("/run/current-system")
	default:
		err = fmt.Errorf("it's neither this machine nor has a targetHost")
	}
	if err != nil {
		fmt.Printf("Couldn't find the system %s runs (%v), so there's nothing to diff with.\n", name, err)
		return "", nil
	}
	if exec.Command("nix", "path-info", old).Run() != nil {
		fmt.Printf("%s's running system %s isn't in this store, so there's nothing to diff with.\n", name, old)
		return "", nil
	}

	size, err := closureSizes(name, old, system)
	if err != nil {
		fmt.Println("Couldn't get the closures' sizes:", err)
	}

	diff, err := output("nvd", "--color", "always", "diff", old, system)
	fmt.Println(diff)
	if err != nil {
		fmt.Println("nvd failed:", err)
		return "", size
	}

	var commits []string
	oldRev, err1 := revision(old)
	newRev, err2 := revision(system)
	packages := changedPackages(diff)
	switch {
	case err1 != nil || err2 != nil:
		fmt.Println("Couldn't read the systems' nixpkgs revisions, so there are no pull requests to show.")
	case oldRev == newRev || len(packages) == 0:
	default:
		log, err := output("git", "-C", store, "log", "--format=%s", oldRev+".."+newRev)
		if err != nil {
			fmt.Printf("The h store doesn't have nixpkgs %s..%s, so there are no pull requests to show.\n", oldRev, newRev)
			break
		}
		commits = commitsFor(packages, strings.Split(log, "\n"))
		fmt.Printf("\nnixpkgs %s..%s, for these packages:\n", oldRev, newRev)
		for _, line := range commits {
			fmt.Println("  " + line)
		}
	}
	return section(name, diff, oldRev+".."+newRev, commits), size
}

// section gives what deploying a node changes, for the lockfile's commit message: nvd's diff,
// without its colors, the store paths it starts with, or its closure size, which the table has,
// then the nixpkgs commits, all indented under the node's name.
func section(name, diff, revs string, commits []string) string {
	lines := []string{name + ":"}
	for _, line := range strings.Split(ansi.ReplaceAllString(diff, ""), "\n") {
		if strings.HasPrefix(line, "<<< ") || strings.HasPrefix(line, ">>> ") ||
			strings.HasPrefix(line, "Closure size: ") {
			continue
		}
		lines = append(lines, "  "+line)
	}
	if len(commits) > 0 {
		lines = append(lines, "", "  nixpkgs "+revs+", for these packages:")
		for _, commit := range commits {
			lines = append(lines, "    "+commit)
		}
	}
	return strings.Join(lines, "\n")
}

// A node's closure, in bytes, before and after.
type closure struct {
	host          string
	before, after int64
}

// closureSizes gives the sizes of the closures of a node's old and new systems, as nvd takes them.
func closureSizes(host, old, new string) (*closure, error) {
	out, err := output("nix", "path-info", "--closure-size", old, new)
	if err != nil {
		return nil, err
	}
	size := map[string]int64{}
	for _, line := range strings.Split(out, "\n") {
		fields := strings.Fields(line)
		if len(fields) != 2 {
			continue
		}
		n, err := strconv.ParseInt(fields[1], 10, 64)
		if err != nil {
			return nil, fmt.Errorf("reading nix path-info: %w", err)
		}
		size[fields[0]] = n
	}
	before, ok1 := size[old]
	after, ok2 := size[new]
	if !ok1 || !ok2 {
		return nil, fmt.Errorf("nix path-info didn't give both sizes")
	}
	return &closure{host, before, after}, nil
}

// sizeTable gives the closures' sizes in GiB as a Markdown table whose columns line up, so it reads
// as well in git log as rendered.
func sizeTable(sizes []closure) string {
	gib := func(bytes int64) float64 { return float64(bytes) / (1 << 30) }
	rows := [][]string{{"Host", "Before", "After", "Change"}}
	for _, c := range sizes {
		change := math.Round(gib(c.after-c.before)*100) / 100
		if change == 0 {
			change = 0 // Not -0, which would print as -0.00.
		}
		rows = append(rows, []string{
			c.host,
			fmt.Sprintf("%.2f GiB", gib(c.before)),
			fmt.Sprintf("%.2f GiB", gib(c.after)),
			fmt.Sprintf("%+.2f GiB", change),
		})
	}
	widths := make([]int, len(rows[0]))
	for _, row := range rows {
		for i, cell := range row {
			widths[i] = max(widths[i], len(cell), 3)
		}
	}
	// The host is aligned left, the sizes right.
	line := func(row []string) string {
		cells := make([]string, len(row))
		for i, cell := range row {
			if i == 0 {
				cells[i] = fmt.Sprintf("%-*s", widths[i], cell)
			} else {
				cells[i] = fmt.Sprintf("%*s", widths[i], cell)
			}
		}
		return "| " + strings.Join(cells, " | ") + " |"
	}
	rule := make([]string, len(widths))
	for i, width := range widths {
		if i == 0 {
			rule[i] = ":" + strings.Repeat("-", width-1)
		} else {
			rule[i] = strings.Repeat("-", width-1) + ":"
		}
	}
	lines := []string{line(rows[0]), "| " + strings.Join(rule, " | ") + " |"}
	for _, row := range rows[1:] {
		lines = append(lines, line(row))
	}
	return strings.Join(lines, "\n")
}

// movedInputs gives a link to GitHub's comparison for each GitHub input whose revision changed
// between the two flake.locks.
func movedInputs(oldLock, newLock []byte) ([]string, error) {
	type lock struct {
		Nodes map[string]struct {
			Locked struct {
				Type, Owner, Repo, Rev string
			} `json:"locked"`
		} `json:"nodes"`
	}
	var old, new lock
	if err := json.Unmarshal(oldLock, &old); err != nil {
		return nil, fmt.Errorf("reading the old flake.lock: %w", err)
	}
	if err := json.Unmarshal(newLock, &new); err != nil {
		return nil, fmt.Errorf("reading flake.lock: %w", err)
	}
	var moved []string
	for key, n := range new.Nodes {
		was, ok := old.Nodes[key]
		if !ok || n.Locked.Type != "github" || was.Locked.Rev == "" || was.Locked.Rev == n.Locked.Rev {
			continue
		}
		moved = append(moved, fmt.Sprintf("%s: https://github.com/%s/%s/compare/%s...%s",
			key, n.Locked.Owner, n.Locked.Repo, was.Locked.Rev, n.Locked.Rev))
	}
	sort.Strings(moved)
	return moved, nil
}

// revision gives the short nixpkgs revision a system was built from, which its nixos-version ends
// with, as in 27.05.20261203.9166c1c.
func revision(system string) (string, error) {
	version, err := os.ReadFile(filepath.Join(system, "nixos-version"))
	if err != nil {
		return "", err
	}
	v := strings.TrimSpace(string(version))
	return v[strings.LastIndex(v, ".")+1:], nil
}

var (
	ansi = regexp.MustCompile(`\x1b\[[0-9;]*m`)
	// nvd's line for a package that went up or down a version: `[U.]  #01  firefox  161.0 -> 161.0.1`.
	versionChange = regexp.MustCompile(`^\[[UD].\]\s+#\d+\s+(\S+)`)
	// An interpreter's prefix on a package's name, such as python3.14-.
	interpreter = regexp.MustCompile(`^(python|perl|ruby|lua|php)[0-9.]+-`)
	// A squashed pull request's number, at the end of its commit's subject.
	pullRequest = regexp.MustCompile(` \(#(\d+)\)$`)
)

// changedPackages gives the names of the packages nvd's diff says went up or down a version, as
// nixpkgs' commits would name them: without an interpreter's prefix or an -unwrapped suffix, and
// without the system itself.
func changedPackages(diff string) []string {
	var packages []string
	for _, line := range strings.Split(ansi.ReplaceAllString(diff, ""), "\n") {
		m := versionChange.FindStringSubmatch(line)
		if m == nil || strings.HasPrefix(m[1], "nixos-system-") {
			continue
		}
		name := strings.TrimSuffix(interpreter.ReplaceAllString(m[1], ""), "-unwrapped")
		if !slices.Contains(packages, name) {
			packages = append(packages, name)
		}
	}
	sort.Strings(packages)
	return packages
}

// commitsFor gives the subjects, newest first as git log gives them, of the commits about any of
// the packages. A commit is about a package when the package's name is a whole part of what comes
// before the colon, however it's spelled: "python3Packages.llm:", "kubelogin-oidc:", "Firefox:", or
// "{ungoogled-,}chromium,chromedriver:", but not "terraform-providers.x:" for terraform. A squashed
// pull request's commit comes with the commits it was squashed from, under the same subject, so
// each subject is given once, led by a link to its pull request when it has one.
func commitsFor(packages, subjects []string) []string {
	quoted := make([]string, len(packages))
	for i, p := range packages {
		quoted[i] = regexp.QuoteMeta(p)
	}
	about := regexp.MustCompile(`(?i)^([^ :]*[^[:alnum:] :])?(` + strings.Join(quoted, "|") +
		`)([^[:alnum:] :.][^ :.]*)?: `)

	var order []string
	prs := map[string]string{}
	seen := map[string]bool{}
	for _, subject := range subjects {
		if !about.MatchString(subject) {
			continue
		}
		pr := ""
		if m := pullRequest.FindStringSubmatchIndex(subject); m != nil {
			pr = subject[m[2]:m[3]]
			subject = subject[:m[0]]
		}
		if !seen[subject] {
			seen[subject] = true
			order = append(order, subject)
		}
		if pr != "" {
			prs[subject] = pr
		}
	}
	lines := make([]string, len(order))
	for i, subject := range order {
		if pr, ok := prs[subject]; ok {
			lines[i] = "https://github.com/NixOS/nixpkgs/pull/" + pr + "  " + subject
		} else {
			lines[i] = subject
		}
	}
	return lines
}

// output runs a command and gives what it printed, trimmed, with its errors going to ours.
func output(name string, args ...string) (string, error) {
	cmd := exec.Command(name, args...)
	cmd.Stderr = os.Stderr
	var stdout bytes.Buffer
	cmd.Stdout = &stdout
	err := cmd.Run()
	if err != nil {
		err = fmt.Errorf("%s: %w", name, err)
	}
	return strings.TrimSpace(stdout.String()), err
}

// passthrough runs a command on our terminal.
func passthrough(name string, args ...string) error {
	cmd := exec.Command(name, args...)
	cmd.Stdin, cmd.Stdout, cmd.Stderr = os.Stdin, os.Stdout, os.Stderr
	if err := cmd.Run(); err != nil {
		return fmt.Errorf("%s %s: %w", name, strings.Join(args, " "), err)
	}
	return nil
}
