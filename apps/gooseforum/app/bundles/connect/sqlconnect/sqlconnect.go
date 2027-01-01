package sqlconnect

import (
	"database/sql"
	"errors"
	"fmt"
	"log/slog"
	"strings"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/preferences"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/pgtest"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/logging"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/setting"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/stdlib"
	"gorm.io/driver/postgres"
	"gorm.io/gorm"
)

var debug = setting.IsDebug()

type Config struct {
	Connection string
	DbUrl      string

	MaxIdleConnections int
	MaxOpenConnections int
	MaxLifeSeconds     int
}

type Connect struct {
	Config  Config
	Connect *gorm.DB
	Error   error
	Init    bool
	release func() error
}

// ConnectByPrefix fails closed on missing DSNs. Tests use a private schema
// instead of falling back to the developer's configured database.
func ConnectByPrefix(prefix string) Connect {
	var c Connect
	if preferences.IsTestMode() {
		c = newTestConnect()
	} else {
		c = GetConnectByPreferences(preferences.GetExclusivePreferences(prefix))
	}
	if c.Error != nil {
		panic(fmt.Sprintf("dbconnect(%s): %v", prefix, c.Error))
	}
	return c
}

func newTestConnect() Connect {
	pool, release, err := pgtest.Pool()
	if err != nil {
		return Connect{Error: err}
	}
	db, err := openPool(pool)
	if err != nil {
		_ = release()
		return Connect{Error: err}
	}
	return Connect{Config: Config{Connection: "postgres"}, Connect: db, release: release}
}

func GetConnectByPreferences(preferences preferences.ExclusivePreferences) Connect {
	c := Config{
		Connection: preferences.Get(`connection`, `postgres`),
		DbUrl:      preferences.Get(`url`),

		MaxIdleConnections: preferences.GetInt(`maxIdleConnections`, 2),
		MaxOpenConnections: preferences.GetInt(`maxOpenConnections`, 2),
		MaxLifeSeconds:     preferences.GetInt(`maxLifeSeconds`, 60),
	}
	return GetConnect(c)
}

// GetConnect 初始化模型
func GetConnect(config Config) Connect {
	if config.Connection != "postgres" {
		return Connect{Config: config, Error: fmt.Errorf("unsupported database type %q, expected postgres", config.Connection)}
	}
	if strings.TrimSpace(config.DbUrl) == "" {
		return Connect{Config: config, Error: errors.New("PostgreSQL URL is required")}
	}
	dbIns, err := connectPostgresDB(config.DbUrl)
	if err != nil {
		return Connect{Config: config, Error: err}
	}
	if debug {
		slog.Info("开启debug")
		dbIns = dbIns.Debug()
	}

	// 获取底层的 sqlDB
	sqlDB, err := dbIns.DB()
	if err != nil {
		slog.Error(err.Error())
		return Connect{Config: config, Connect: dbIns, Error: err}
	}
	// 设置最大连接数
	sqlDB.SetMaxOpenConns(config.MaxOpenConnections)
	// 设置最大空闲连接数
	sqlDB.SetMaxIdleConns(config.MaxIdleConnections)
	// 设置每个链接的过期时间
	sqlDB.SetConnMaxLifetime(time.Duration(config.MaxLifeSeconds) * time.Second)
	return Connect{Config: config, Connect: dbIns, Error: err}
}

func connectPostgresDB(dbUrl string) (*gorm.DB, error) {
	// 初始化 PostgreSQL 连接信息
	// DSN 推荐 key=value 格式:
	// host=localhost user=yourtj password=yourtj dbname=yourtj port=5432 sslmode=disable
	config, err := pgx.ParseConfig(dbUrl)
	if err != nil {
		return nil, err
	}
	// Interactive forum queries should not spend their latency budget compiling
	// JIT functions. Explicit DSN jit=on remains an opt-in for other workloads.
	if _, explicit := config.RuntimeParams["jit"]; !explicit {
		config.RuntimeParams["jit"] = "off"
	}
	return openPool(stdlib.OpenDB(*config))
}

func openPool(sqlDB *sql.DB) (*gorm.DB, error) {
	gormConfig := postgres.New(postgres.Config{Conn: sqlDB})

	db, err := gorm.Open(gormConfig, &gorm.Config{
		Logger:         logging.NewGormLoggerWithDefault(),
		TranslateError: true,
	})
	if err != nil {
		_ = sqlDB.Close()
	}
	return db, err
}
