package cacheconfig

import "sync/atomic"

var sharedState atomic.Bool

// SetSharedState fixes the process cache policy when coordination starts.
func SetSharedState(enabled bool) { sharedState.Store(enabled) }

// SharedState means another process can commit account and permission changes.
func SharedState() bool { return sharedState.Load() }
