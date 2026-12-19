package credit

import (
	"fmt"

	"gorm.io/gorm"
)

// Triggers guard raw SQL as well as ORM writes. The runtime role is also
// denied mutation privileges on history in the deployment instructions.
func installGuards(tx *gorm.DB) error {
	if tx.Name() == "postgres" {
		if err := tx.Exec(`CREATE OR REPLACE FUNCTION credit_immutable() RETURNS trigger LANGUAGE plpgsql AS $$
   BEGIN RAISE EXCEPTION 'credit ledger is append only'; END $$`).Error; err != nil {
			return err
		}
		for _, table := range []string{"credit_journals", "credit_postings"} {
			if err := tx.Exec("DROP TRIGGER IF EXISTS protect_ledger ON " + table).Error; err != nil {
				return err
			}
			if err := tx.Exec("CREATE TRIGGER protect_ledger BEFORE UPDATE OR DELETE ON " + table + " FOR EACH ROW EXECUTE FUNCTION credit_immutable()").Error; err != nil {
				return err
			}
		}
		if err := tx.Exec(`CREATE OR REPLACE FUNCTION credit_balanced() RETURNS trigger LANGUAGE plpgsql AS $$
   BEGIN
     IF NOT EXISTS(SELECT 1 FROM credit_journals WHERE id=NEW.journal_id) OR
       (SELECT sum(delta) FROM credit_postings WHERE journal_id=NEW.journal_id) <> 0 THEN
       RAISE EXCEPTION 'unbalanced credit ledger';
     END IF;
     RETURN NEW;
   END $$`).Error; err != nil {
			return err
		}
		if err := tx.Exec("DROP TRIGGER IF EXISTS balanced_posting ON credit_postings").Error; err != nil {
			return err
		}
		return tx.Exec(`CREATE CONSTRAINT TRIGGER balanced_posting AFTER INSERT ON credit_postings
   DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION credit_balanced()`).Error
	}
	if tx.Name() != "sqlite" {
		return fmt.Errorf("unsupported credit store")
	}
	for _, table := range []string{"credit_journals", "credit_postings"} {
		for _, verb := range []string{"UPDATE", "DELETE"} {
			if err := tx.Exec("CREATE TRIGGER IF NOT EXISTS protect_" + table + "_" + verb + " BEFORE " + verb + " ON " + table + " BEGIN SELECT RAISE(ABORT,'immutable'); END").Error; err != nil {
				return err
			}
		}
	}
	return nil
}
