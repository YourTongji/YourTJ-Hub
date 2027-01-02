-- Revisions are committed in row-lock order. A missing log entry requires a
-- consistent snapshot. Notifications carry only the committed version number.
CREATE OR REPLACE VIEW academy_visible_review AS
SELECT t.review_id,t.course_id,t.scope,t.teacher_id,t.team,t.section_id,t.batch_id,
       r.rating,r.created_at,r.offering_id
FROM academy_review_target t
JOIN academy_course a ON a.id=t.course_id AND NOT a.hidden
JOIN course_review r ON r.id=t.review_id AND r.status=0 AND r.deleted_at IS NULL
JOIN course_offering o ON o.id=r.offering_id AND o.status=0 AND o.deleted_at IS NULL
JOIN course c ON c.id=o.course_id AND c.status=0 AND c.deleted_at IS NULL
LEFT JOIN academy_section s ON s.id=t.section_id
WHERE t.scope<>'unresolved' AND NOT coalesce(s.hidden,false);

CREATE OR REPLACE FUNCTION academy_refresh(changed bigint[]) RETURNS bigint LANGUAGE plpgsql AS $$
DECLARE rev bigint;
BEGIN
    UPDATE academy_revision SET version=version+1 WHERE singleton RETURNING version INTO rev;
    DELETE FROM academy_stats WHERE cardinality(changed)=0 OR course_id=ANY(changed);
    INSERT INTO academy_stats(course_id,scope,teacher_id,team,reviews,ratings,rating_sum)
    SELECT course_id,scope,coalesce(teacher_id,0),coalesce(team,'{}'),count(*),
        count(*) FILTER (WHERE rating>0),coalesce(sum(rating) FILTER (WHERE rating>0),0)
    FROM academy_visible_review
    WHERE (cardinality(changed)=0 OR course_id=ANY(changed)) AND scope IN ('teacher','team','course')
    GROUP BY 1,2,3,4;
    INSERT INTO academy_change(version,course_ids) VALUES(rev,changed);
    IF rev%256=0 THEN DELETE FROM academy_change WHERE version<=rev-4096; END IF;
    PERFORM pg_notify('academy_changed',rev::text);
    RETURN rev;
END $$;

CREATE OR REPLACE FUNCTION academy_target_guard() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE roster bigint[];
BEGIN
    IF NEW.scope='team' THEN
        SELECT array_agg(teacher_id ORDER BY teacher_id) INTO roster FROM academy_section_teacher
          WHERE batch_id=NEW.batch_id AND section_id=NEW.section_id;
        IF roster IS DISTINCT FROM NEW.team THEN RAISE EXCEPTION 'team roster changed'; END IF;
    END IF;
    RETURN NEW;
END $$;
CREATE OR REPLACE TRIGGER academy_validate_target BEFORE INSERT OR UPDATE ON academy_review_target
    FOR EACH ROW EXECUTE FUNCTION academy_target_guard();

CREATE OR REPLACE FUNCTION academy_target_change() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE ids bigint[];
BEGIN
    IF current_setting('yourtj.academy_bulk',true)='on' THEN RETURN NULL; END IF;
    ids := array_remove(ARRAY[OLD.course_id,NEW.course_id],NULL);
    IF cardinality(ids)>0 THEN PERFORM academy_refresh(ids); END IF;
    RETURN NULL;
END $$;
CREATE OR REPLACE TRIGGER academy_retarget AFTER INSERT OR UPDATE OR DELETE ON academy_review_target
    FOR EACH ROW EXECUTE FUNCTION academy_target_change();

-- Old clients still write to the original offering. A complete roster gives
-- one default target. Ambiguity is explicitly recorded and never distributed.
CREATE OR REPLACE FUNCTION academy_review_change() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE affected bigint;
    choice jsonb := nullif(current_setting('yourtj.academy_selection',true),'')::jsonb;
BEGIN
    IF TG_OP='INSERT' OR (OLD.status=2 AND NEW.status=0) THEN
        IF choice IS NOT NULL THEN
            PERFORM set_config('yourtj.academy_selection','',true);
        END IF;
        IF coalesce(NEW.source,'')='' THEN
            INSERT INTO academy_review_target(review_id,course_id,scope,teacher_id,batch_id,section_id,team,reason)
            SELECT NEW.id,v.course_id,
                CASE WHEN choice IS NOT NULL THEN choice->>'scope' WHEN cardinality(p.ids)=1 THEN 'teacher' WHEN cardinality(p.ids)>1 THEN 'team' ELSE 'reference' END,
                CASE WHEN choice IS NOT NULL THEN nullif((choice->>'teacher')::bigint,0) WHEN cardinality(p.ids)=1 THEN p.ids[1] END, v.batch_id,v.section_id,
                CASE WHEN choice->>'scope'='team' OR (choice IS NULL AND cardinality(p.ids)>1) THEN p.ids END,
                CASE WHEN choice IS NULL THEN 'offering' ELSE 'author_selection' END
            FROM course_offering o JOIN academy_section_version v ON v.teaching_class_id=o.teaching_class_id
            JOIN academy_batch b ON b.id=v.batch_id AND b.active
            JOIN academy_section s ON s.id=v.section_id AND NOT s.hidden
            CROSS JOIN LATERAL (SELECT array_agg(teacher_id ORDER BY teacher_id) ids
                FROM academy_section_teacher WHERE batch_id=v.batch_id AND section_id=v.section_id) p
            WHERE o.id=NEW.offering_id AND (choice IS NULL OR (o.id=(choice->>'offering')::bigint
                AND v.section_id=(choice->>'section')::bigint AND v.batch_id=(choice->>'batch')::bigint))
            ON CONFLICT(review_id) DO UPDATE SET (course_id,scope,teacher_id,batch_id,section_id,team,reason,manual)=
                (excluded.course_id,excluded.scope,excluded.teacher_id,excluded.batch_id,excluded.section_id,excluded.team,excluded.reason,false);
            IF FOUND THEN RETURN NULL; END IF;
        END IF;
        IF choice IS NOT NULL THEN RAISE EXCEPTION 'invalid review selection'; END IF;
        INSERT INTO academy_review_target(review_id,scope,reason) VALUES(NEW.id,'unresolved','awaiting_evidence')
        ON CONFLICT(review_id) DO UPDATE SET (course_id,scope,teacher_id,batch_id,section_id,team,reason,manual)=
            (NULL,excluded.scope,NULL,NULL,NULL,NULL,excluded.reason,false);
    ELSE
        SELECT course_id INTO affected FROM academy_review_target WHERE review_id=NEW.id;
        IF affected IS NOT NULL THEN PERFORM academy_refresh(ARRAY[affected]); END IF;
    END IF;
    RETURN NULL;
END $$;
CREATE OR REPLACE TRIGGER academy_review_write AFTER INSERT OR UPDATE OF status,deleted_at,rating,content,offering_id
    ON course_review FOR EACH ROW EXECUTE FUNCTION academy_review_change();

CREATE OR REPLACE FUNCTION academy_catalog_change() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF current_setting('yourtj.academy_bulk',true) IS DISTINCT FROM 'on' THEN
        PERFORM academy_refresh('{}');
    END IF;
    RETURN NULL;
END $$;
CREATE OR REPLACE TRIGGER academy_course_visibility AFTER UPDATE OF hidden ON academy_course
    FOR EACH STATEMENT EXECUTE FUNCTION academy_catalog_change();
CREATE OR REPLACE TRIGGER academy_section_visibility AFTER UPDATE OF hidden ON academy_section
    FOR EACH STATEMENT EXECUTE FUNCTION academy_catalog_change();
CREATE OR REPLACE TRIGGER academy_card_visibility AFTER UPDATE OF status,deleted_at ON course
    FOR EACH ROW WHEN (OLD.status IS DISTINCT FROM NEW.status OR OLD.deleted_at IS DISTINCT FROM NEW.deleted_at)
    EXECUTE FUNCTION academy_catalog_change();
CREATE OR REPLACE TRIGGER academy_offering_visibility AFTER UPDATE OF course_id,status,deleted_at ON course_offering
    FOR EACH ROW WHEN (OLD.status IS DISTINCT FROM NEW.status OR OLD.deleted_at IS DISTINCT FROM NEW.deleted_at OR OLD.course_id<>NEW.course_id)
    EXECUTE FUNCTION academy_catalog_change();
CREATE OR REPLACE TRIGGER academy_relations AFTER INSERT OR UPDATE OR DELETE ON course_relations
    FOR EACH STATEMENT EXECUTE FUNCTION academy_catalog_change();

-- Invalidate compatibility search once per transaction. The version is
-- committed with all its changes, even for a multi-row import.
CREATE OR REPLACE FUNCTION academy_card_change() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF current_setting('yourtj.academy_bulk',true) IS DISTINCT FROM 'on'
 AND current_setting('yourtj.academy_cards_changed',true) IS DISTINCT FROM 'on' THEN
    PERFORM set_config('yourtj.academy_cards_changed','on',true);
    PERFORM academy_refresh('{}');
 END IF;
 RETURN NULL;
END $$;
CREATE OR REPLACE TRIGGER academy_card_search AFTER INSERT OR DELETE OR UPDATE OF primary_code,name,teacher_id ON course
 FOR EACH ROW EXECUTE FUNCTION academy_card_change();
CREATE OR REPLACE TRIGGER academy_class_search AFTER INSERT OR DELETE OR UPDATE OF teaching_class_id,campus,term_id ON course_offering
 FOR EACH ROW EXECUTE FUNCTION academy_card_change();
CREATE OR REPLACE TRIGGER academy_alias_search AFTER INSERT OR UPDATE OR DELETE ON course_alias
 FOR EACH ROW EXECUTE FUNCTION academy_card_change();
CREATE OR REPLACE TRIGGER academy_instructor_search AFTER INSERT OR UPDATE OR DELETE ON course_instructor
 FOR EACH ROW EXECUTE FUNCTION academy_card_change();
CREATE OR REPLACE TRIGGER academy_assignment_search AFTER INSERT OR UPDATE OR DELETE ON course_offering_instructor
 FOR EACH ROW EXECUTE FUNCTION academy_card_change();
CREATE OR REPLACE TRIGGER academy_term_search AFTER INSERT OR UPDATE OR DELETE ON course_term
 FOR EACH ROW EXECUTE FUNCTION academy_card_change();
