package migration

import (
	"testing"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/filemodel/filedata"
)

func TestFileMetadataSharesPostgresTransaction(t *testing.T) {
	var included bool
	for _, model := range SchemaModels() {
		if _, ok := model.(*filedata.Entity); ok {
			included = true
		}
	}
	if !included {
		t.Fatal("missing file_data in the main database migrations")
	}
	db := dbconnect.Connect()
	if db.Name() != "postgres" {
		t.Fatal("test fixture must use PostgreSQL")
	}
	if err := db.AutoMigrate(&filedata.Entity{}); err != nil {
		t.Fatal(err)
	}
	const key = "same-database-test.png"
	tx := db.Begin()
	if tx.Error != nil {
		t.Fatal(tx.Error)
	}
	defer tx.Rollback()
	if err := tx.Create(&filedata.Entity{Name: key, StorageStatus: filedata.StorageStatusReady}).Error; err != nil {
		t.Fatal(err)
	}
	if err := tx.Commit().Error; err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { db.Where("name=?", key).Delete(&filedata.Entity{}) })
	obj, err := filedata.GetFileMetadataByName(key)
	if err != nil || obj == nil || obj.Name != key {
		t.Fatalf("committed metadata not visible to file reader: %v", err)
	}
}
