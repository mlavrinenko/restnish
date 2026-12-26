package main

import (
	"compress/gzip"
	"crypto/sha256"
	"embed"
	"errors"
	"fmt"
	"io"
	"io/fs"
	"os"
	"path"
	"path/filepath"
	"strings"
	"time"

	"github.com/rest-sh/restish/v2/config"
	"github.com/rest-sh/restish/v2/internal/fileutil"
)

//go:embed settings.json
var settings []byte

//go:embed bundle
var bundle embed.FS

func unpack(file string) ([]byte, error) {
	f, err := bundle.Open(file)
	if err != nil {
		return nil, err
	}
	defer f.Close()
	r, err := gzip.NewReader(f)
	if err != nil {
		return nil, err
	}
	defer r.Close()
	return io.ReadAll(r)
}

func loadConfig() (*config.Config, error) {
	cfg, err := config.ParseConfigBytes("embedded settings", settings)
	if err != nil {
		return nil, err
	}
	cache, err := os.UserCacheDir()
	if err != nil {
		return nil, err
	}
	cache = filepath.Join(cache, "restnish", name)
	if err := isolate(cache); err != nil {
		return nil, err
	}
	// Restish needs a filename. A new spec gets a new path, so concurrent
	// versions never share stale operation metadata.
	specs, _ := fs.Glob(bundle, "bundle/*/*.gz")
	for _, file := range specs {
		api := path.Base(path.Dir(file))
		digest := strings.TrimSuffix(path.Base(file), ".gz")
		local := filepath.Join(cache, "embedded", digest+".yaml")
		if err := restore(file, local, digest); err != nil {
			return nil, err
		}
		cfg.APIs[api].SpecFiles = []string{local}
	}
	return cfg, nil
}

func restore(file, local, digest string) error {
	if f, err := os.Open(local); err == nil {
		hash := sha256.New()
		_, err := io.Copy(hash, f)
		f.Close()
		if err == nil && fmt.Sprintf("%x", hash.Sum(nil)) == digest {
			return nil
		}
	}
	data, err := unpack(file)
	if err != nil {
		return err
	}
	return fileutil.AtomicWriteFile(local, data, fileutil.AtomicWriteOptions{
		Rename: func(tmp, dst string) error {
			// Restish stores fetch times in whole seconds. A subsecond mtime
			// can make a newly published spec look newer than its own cache.
			now := time.Now().Truncate(time.Second)
			if err := os.Chtimes(tmp, now, now); err != nil {
				return err
			}
			return os.Rename(tmp, dst)
		},
	})
}

// An explicit private file disables project discovery and keeps local overrides,
// credentials and plugins separate from the user's stock Restish installation.
func isolate(cache string) error {
	dir, err := os.UserConfigDir()
	if err != nil {
		return err
	}
	path := filepath.Join(dir, "restnish", name, "restish.json")
	if _, err := os.Stat(path); errors.Is(err, os.ErrNotExist) {
		if err := config.Save(path, &config.Config{}); err != nil {
			return err
		}
	}
	return errors.Join(os.Setenv("RSH_CONFIG", path), os.Setenv("RSH_CACHE_DIR", cache))
}
