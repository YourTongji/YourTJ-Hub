// Command mall runs a private service with an independent PostgreSQL schema.
package main

import (
	"context"
	"log"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/internal/mall"
	s "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/internal/settlement"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/internal/settlementserver"
	"gorm.io/gorm"
)

func main() {
	if err := settlementserver.Run("mall", "127.0.0.1:7252", mall.Migrate, func(db *gorm.DB) func(context.Context, s.MallRequest) (s.MallResult, error) {
		return mall.New(db).Do
	}); err != nil {
		log.Fatal(err)
	}
}
