package client_test

import (
	"bytes"
	"fmt"
	"net/http"
	"net/http/httptest"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"sync/atomic"
	"testing"
)

func clients(t *testing.T) func(string, int, ...string) string {
	t.Helper()
	home := t.TempDir()
	t.Chdir(home)
	t.Setenv("HOME", home)
	t.Setenv("XDG_CACHE_HOME", "")
	if err := os.WriteFile(".restish.json", []byte("unrelated config"), 0600); err != nil {
		t.Fatal(err)
	}
	return func(binary string, code int, args ...string) string {
		t.Helper()
		cmd := exec.CommandContext(t.Context(), os.Getenv(binary), args...)
		cmd.Env = []string{
			"HOME=" + home, "PATH=", "GITHUB_AUTHORIZATION=Bearer runtime-only",
			"RSH_CONFIG=.restish.json", "RSH_CACHE_DIR=.restish.json",
		}
		out, err := cmd.CombinedOutput()
		if cmd.ProcessState == nil || cmd.ProcessState.ExitCode() != code {
			t.Fatalf("%s %v: want exit %d, got %v\n%s", binary, args, code, err, out)
		}
		return strings.TrimSpace(string(out))
	}
}

func TestRequests(t *testing.T) {
	run := clients(t)
	var requests atomic.Int32
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		requests.Add(1)
		auth := r.Header.Get("Authorization")
		w.Header().Set("Content-Type", "application/json")
		switch {
		case r.URL.Path == "/repos/rest-sh/restish" && auth == "Bearer runtime-only":
			fmt.Fprint(w, "true")
		case r.URL.Path == "/repos/rest-sh/missing" && auth == "":
			w.WriteHeader(http.StatusNotFound)
		default:
			t.Errorf("unexpected path or credentials for %s", r.URL.Path)
		}
	}))
	defer server.Close()
	// The first command must honor global flags without fetching a spec.
	out := run("CLIENT", 0, "get-repo", "rest-sh", "restish", "-p", "personal", "-s", server.URL, "-o", "json")
	if out != "true" {
		t.Fatalf("unexpected response: %s", out)
	}
	run("CLIENT", 4, "get-repo", "rest-sh", "missing", "-s", server.URL)
	if requests.Load() != 2 {
		t.Fatalf("expected only the two API requests, got %d", requests.Load())
	}

	local := run("CLIENT", 0, "restish", "config", "path")
	info, err := os.Stat(local)
	if err != nil || info.Mode().Perm() != 0600 || filepath.Base(filepath.Dir(local)) != "repo-info" {
		t.Fatalf("unexpected local config %s: %v", local, err)
	}
	if data, err := os.ReadFile(local); err != nil || strings.Contains(string(data), "runtime-only") {
		t.Fatalf("invalid or sensitive config: %v", err)
	}
	if data, err := os.ReadFile(".restish.json"); err != nil || string(data) != "unrelated config" {
		t.Fatal("modified unrelated config")
	}
}

func TestBundle(t *testing.T) {
	run := clients(t)
	licenses := run("CLIENT", 0, "--licenses")
	for _, notice := range []string{"Maxim Lavrinenko", "Daniel G. Taylor", "--- vendor/"} {
		if !strings.Contains(licenses, notice) {
			t.Fatalf("missing license notice: %s", notice)
		}
	}
	run("CLIENT", 2, "get-repo", "--invalid-flag")
}

func TestMultipleAPIs(t *testing.T) {
	run := clients(t)
	for api, op := range map[string]string{"alpha": "get-repo", "beta": "list-projects"} {
		if out := run("MULTI", 0, api, "--help"); !strings.Contains(out, api+" "+op) {
			t.Fatalf("missing command %s %s:\n%s", api, op, out)
		}
		run("MULTI", 0, api, op, "--help")
	}
}

func TestWithoutSpecs(t *testing.T) {
	run := clients(t)
	if out := run("PLAIN", 0, "api", "list"); !strings.Contains(out, "https://example.org") || !strings.Contains(out, "0 operations") {
		t.Fatalf("unexpected API list: %s", out)
	}
}

func TestSpecUpgrade(t *testing.T) {
	run := clients(t)
	run("CLIENT", 0, "get-repo", "--help")
	if out := run("UPGRADED", 0, "--help"); !strings.Contains(out, "list-projects") || strings.Contains(out, "get-repo") {
		t.Fatalf("stale operations after upgrade:\n%s", out)
	}
	run("CLIENT", 0, "get-repo", "--help")
	if specs := cachedSpecs(t, "repo-info"); len(specs) != 2 {
		t.Fatalf("expected both versions in cache, got %v", specs)
	}
}

func TestClientIsolation(t *testing.T) {
	run := clients(t)
	one := run("CLIENT", 0, "restish", "config", "path")
	two := run("MULTI", 0, "config", "path")
	if filepath.Base(filepath.Dir(one)) != "repo-info" || filepath.Base(filepath.Dir(two)) != "multi-test" {
		t.Fatalf("unexpected config paths: %s and %s", one, two)
	}
	if len(cachedSpecs(t, "repo-info")) != 1 || len(cachedSpecs(t, "multi-test")) != 2 {
		t.Fatal("clients did not keep separate spec caches")
	}
}

func cachedSpecs(t *testing.T, name string) []string {
	t.Helper()
	cache, err := os.UserCacheDir()
	if err != nil {
		t.Fatal(err)
	}
	specs, err := filepath.Glob(filepath.Join(cache, "restnish", name, "embedded", "*.yaml"))
	if err != nil {
		t.Fatal(err)
	}
	return specs
}

func TestSpecCache(t *testing.T) {
	run := clients(t)
	if !strings.Contains(run("CLIENT", 0, "--help"), "repo-info get-repo") {
		t.Fatal("missing generated command")
	}
	if out := run("CLIENT", 0, "restish", "doctor", "api", "github"); !strings.Contains(out, "Spec cache: fresh") {
		t.Fatalf("cannot reuse the first invocation's operation cache:\n%s", out)
	}
	specs := cachedSpecs(t, "repo-info")
	if len(specs) != 1 {
		t.Fatalf("expected one cached spec, got %v", specs)
	}
	spec := specs[0]
	original, err := os.ReadFile(spec)
	if err != nil || len(original) == 0 {
		t.Fatalf("empty or missing spec: %v", err)
	}
	before, err := os.Stat(spec)
	if err != nil {
		t.Fatal(err)
	}
	run("CLIENT", 0, "get-repo", "--help")
	if after, err := os.Stat(spec); err != nil || !os.SameFile(before, after) || !before.ModTime().Equal(after.ModTime()) {
		t.Fatal("rewrote a valid spec")
	}
	if err := os.WriteFile(spec, make([]byte, len(original)), 0600); err != nil {
		t.Fatal(err)
	}
	run("CLIENT", 0, "get-repo", "--help")
	if data, err := os.ReadFile(spec); err != nil || !bytes.Equal(data, original) {
		t.Fatal("cache not restored")
	}
}
