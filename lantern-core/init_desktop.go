//go:build !android && !ios && !darwin

package lanterncore

import (
	"context"

	"github.com/getlantern/radiance/ipc"

	"github.com/getlantern/lantern/lantern-core/utils"
)

func createClient(ctx context.Context, opts *utils.Opts) (*ipc.Client, error) {
	client := ipc.NewClient()
	ensureWindowsDaemon(ctx, client, opts)
	return client, nil
}
