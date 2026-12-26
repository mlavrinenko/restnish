// Built inside the pinned Restish module so we can preserve its exit codes.
package main

import (
	"errors"
	"fmt"
	"os"

	"github.com/rest-sh/restish/v2"
	"github.com/rest-sh/restish/v2/internal/cli"
)

var name, promote string

func main() {
	if err := run(); err != nil {
		code := 1
		var exit *cli.ExitCodeError
		if errors.As(err, &exit) {
			code, err = exit.Code, exit.Cause // HTTP errors may already be printed.
		}
		if err != nil {
			fmt.Fprintln(os.Stderr, err)
		}
		os.Exit(code)
	}
}

func run() error {
	if len(os.Args) == 2 && os.Args[1] == "--licenses" {
		data, err := unpack("bundle/licenses.gz")
		if err != nil {
			return err
		}
		_, err = os.Stdout.Write(data)
		return err
	}
	cfg, err := loadConfig()
	if err != nil {
		return err
	}
	app := restish.New()
	app.SetCommandName(name)
	app.SetCommandDescription(name+" API client", name+" API client. Run with --licenses for third-party notices.")
	app.SetDefaultConfig(cfg)
	if promote != "" {
		app.SetCommandSurface(restish.CommandSurface{PromotedAPI: promote, SupportCommandNamespace: "restish"})
	}
	return app.Run(os.Args)
}
