//go:build windows

package lanterncore

import (
	"context"
	"errors"
	"log/slog"
	"os"
	"os/exec"
	"path/filepath"
	"syscall"
	"time"

	"github.com/getlantern/radiance/ipc"

	"github.com/getlantern/lantern/lantern-core/utils"
)

// ensureWindowsDaemon starts a portable lanternd.exe child process when the
// Windows service (LanternSvc) is not installed or running, so standalone builds
// can still connect over IPC without running the installer first.
func ensureWindowsDaemon(ctx context.Context, client *ipc.Client, opts *utils.Opts) {
	if opts == nil {
		return
	}
	checkCtx, cancel := context.WithTimeout(ctx, 500*time.Millisecond)
	_, err := client.VPNStatus(checkCtx)
	cancel()
	if err == nil || !errors.Is(err, ipc.ErrIPCNotRunning) {
		return
	}

	exePath, err := os.Executable()
	if err != nil {
		slog.Warn("Failed to locate lantern executable for lanternd fallback", "error", err)
		return
	}
	lanterndPath := filepath.Join(filepath.Dir(exePath), "lanternd.exe")
	if _, err := os.Stat(lanterndPath); err != nil {
		slog.Warn("lanternd.exe not found next to executable", "path", lanterndPath, "error", err)
		return
	}

	logLevel := opts.LogLevel
	if logLevel == "" {
		logLevel = "info"
	}
	args := []string{
		"run",
		"--data-path", opts.DataDir,
		"--log-path", opts.LogDir,
		"--log-level", logLevel,
	}
	cmd := exec.Command(lanterndPath, args...)
	cmd.SysProcAttr = &syscall.SysProcAttr{CreationFlags: 0x08000000} // CREATE_NO_WINDOW
	stdin, err := cmd.StdinPipe()
	if err != nil {
		slog.Warn("Failed to attach stdin pipe to lanternd.exe", "error", err)
		return
	}
	if err := cmd.Start(); err != nil {
		_ = stdin.Close()
		slog.Warn("Failed to start portable lanternd.exe", "error", err)
		return
	}
	slog.Info("Started portable lanternd.exe", "pid", cmd.Process.Pid)

	go func() {
		<-ctx.Done()
		_ = stdin.Close()
		_ = cmd.Wait()
	}()

	deadline := time.Now().Add(4 * time.Second)
	for time.Now().Before(deadline) {
		probeCtx, probeCancel := context.WithTimeout(ctx, 300*time.Millisecond)
		_, probeErr := client.VPNStatus(probeCtx)
		probeCancel()
		if probeErr == nil || !errors.Is(probeErr, ipc.ErrIPCNotRunning) {
			return
		}
		select {
		case <-ctx.Done():
			return
		case <-time.After(150 * time.Millisecond):
		}
	}
}
