-- Send only a cache name, once per transaction. Visibility changes and
-- withdrawals must reach other processes even when written by a CLI.
CREATE OR REPLACE FUNCTION broadcast_settings_update() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  PERFORM pg_notify('forum_settings_changed', TG_ARGV[0]);
  RETURN NULL;
END $$;
CREATE OR REPLACE TRIGGER settings_invalidate AFTER INSERT OR UPDATE OR DELETE ON page_config
  FOR EACH STATEMENT EXECUTE FUNCTION broadcast_settings_update('settings');
CREATE OR REPLACE TRIGGER category_invalidate AFTER INSERT OR UPDATE OR DELETE ON category
  FOR EACH STATEMENT EXECUTE FUNCTION broadcast_settings_update('category');
CREATE OR REPLACE TRIGGER topic_invalidate AFTER INSERT OR DELETE OR UPDATE OF
  title,category_id,user_id,status,process_status,topic_type,post_count,reply_count,
  pin_weight,solved,excerpt,last_posted_at,last_post_id,deleted_at,visibility_status,retention_status ON topics
  FOR EACH STATEMENT EXECUTE FUNCTION broadcast_settings_update('topics');
CREATE OR REPLACE TRIGGER wiki_pages_invalidate AFTER INSERT OR UPDATE OR DELETE ON wiki_pages
  FOR EACH STATEMENT EXECUTE FUNCTION broadcast_settings_update('wiki');
CREATE OR REPLACE TRIGGER wiki_namespaces_invalidate AFTER INSERT OR UPDATE OR DELETE ON wiki_namespaces
  FOR EACH STATEMENT EXECUTE FUNCTION broadcast_settings_update('wiki');
