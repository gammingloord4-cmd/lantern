//go:build !windows && !android && !ios && !darwin

package lanterncore

import (
	"context"

	"github.com/getlantern/radiance/ipc"

	"github.com/getlantern/lantern/lantern-core/utils"
)

func ensureWindowsDaemon(_ context.Context, _ *ipc.Client, _ *utils.Opts) {}
