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

func client(t *testing.T) func(int, ...string) string {
	t.Helper()
	home := t.TempDir()
	t.Chdir(home)
	t.Setenv("HOME", home)
	t.Setenv("XDG_CACHE_HOME", "")
	if err := os.WriteFile(".restish.json", []byte("unrelated config"), 0600); err != nil {
		t.Fatal(err)
	}
	return func(code int, args ...string) string {
		t.Helper()
		cmd := exec.CommandContext(t.Context(), os.Getenv("CLIENT"), args...)
		cmd.Env = []string{
			"HOME=" + home, "PATH=", "GITHUB_AUTHORIZATION=Bearer runtime-only",
			"RSH_CONFIG=.restish.json", "RSH_CACHE_DIR=.restish.json",
		}
		out, err := cmd.CombinedOutput()
		if cmd.ProcessState == nil || cmd.ProcessState.ExitCode() != code {
			t.Fatalf("%v: want exit %d, got %v\n%s", args, code, err, out)
		}
		return strings.TrimSpace(string(out))
	}
}

func TestRequests(t *testing.T) {
	run := client(t)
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
	out := run(0, "get-repo", "rest-sh", "restish", "-p", "personal", "-s", server.URL, "-o", "json")
	if out != "true" {
		t.Fatalf("unexpected response: %s", out)
	}
	run(4, "get-repo", "rest-sh", "missing", "-s", server.URL)
	if requests.Load() != 2 {
		t.Fatalf("expected only the two API requests, got %d", requests.Load())
	}

	local := run(0, "restish", "config", "path")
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
	run := client(t)
	licenses := run(0, "--licenses")
	if !strings.Contains(licenses, "Daniel G. Taylor") || !strings.Contains(licenses, "--- vendor/") {
		t.Fatal("missing third-party notices")
	}
	run(2, "get-repo", "--invalid-flag")
}

func TestSpecCache(t *testing.T) {
	run := client(t)
	if !strings.Contains(run(0, "--help"), "repo-info get-repo") {
		t.Fatal("missing generated command")
	}
	if out := run(0, "restish", "doctor", "api", "github"); !strings.Contains(out, "Spec cache: fresh") {
		t.Fatalf("cannot reuse the first invocation's operation cache:\n%s", out)
	}
	cache, err := os.UserCacheDir()
	if err != nil {
		t.Fatal(err)
	}
	specs, err := filepath.Glob(filepath.Join(cache, "restnish/repo-info/embedded/*.yaml"))
	if err != nil || len(specs) != 1 {
		t.Fatalf("expected one cached spec, got %v: %v", specs, err)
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
	run(0, "get-repo", "--help")
	if after, err := os.Stat(spec); err != nil || !os.SameFile(before, after) || !before.ModTime().Equal(after.ModTime()) {
		t.Fatal("rewrote a valid spec")
	}
	if err := os.WriteFile(spec, make([]byte, len(original)), 0600); err != nil {
		t.Fatal(err)
	}
	run(0, "get-repo", "--help")
	if data, err := os.ReadFile(spec); err != nil || !bytes.Equal(data, original) {
		t.Fatal("cache not restored")
	}
}
