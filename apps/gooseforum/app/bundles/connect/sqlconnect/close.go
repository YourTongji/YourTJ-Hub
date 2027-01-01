package sqlconnect

import "log/slog"

func (itself *Connect) Close() {
	if itself.release != nil {
		if err := itself.release(); err != nil {
			slog.Error("drop test schema", "err", err)
		}
		return
	}
	dbIns := itself.Connect
	if dbIns == nil {
		return
	}
	db, err := dbIns.DB()
	if err != nil {
		return
	}
	if db == nil {
		return
	}
	if err = db.Close(); err != nil {
		slog.Error("dbClose", "err", err)
	} else {
		slog.Info("dbCloseSuccess")
	}
}
