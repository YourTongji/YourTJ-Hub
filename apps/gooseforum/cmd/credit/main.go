// Command credit runs a private service with an independent PostgreSQL schema.
package main

import (
	"context"
	"log"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/internal/credit"
	s "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/internal/settlement"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/internal/settlementserver"
	"gorm.io/gorm"
)

func main() {
	if err := settlementserver.Run("credit", "127.0.0.1:7251", credit.Migrate, func(db *gorm.DB) func(context.Context, s.CreditRequest) (s.CreditResult, error) {
		return credit.New(db).Do
	}); err != nil {
		log.Fatal(err)
	}
}
