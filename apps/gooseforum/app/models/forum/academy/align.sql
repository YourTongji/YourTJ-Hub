-- One explicit, repeatable migration, separate from every future term sync.
-- Live moderation remains an independent condition of academy_visible_review.
SET LOCAL yourtj.academy_bulk='on';

INSERT INTO academy_course_binding(card_id,course_id)
SELECT c.id,a.id FROM course c JOIN academy_course a ON a.name_key=academy_key(c.name)
 AND a.credit_x10=c.credit_x10 AND a.audience='undergraduate' AND a.discriminator=''
WHERE c.deleted_at IS NULL AND academy_key(c.primary_code)<>'test'
  AND NOT EXISTS (SELECT 1 FROM course_offering o JOIN academy_section_version v
      ON v.teaching_class_id=o.teaching_class_id WHERE o.course_id=c.id AND v.audience<>'undergraduate')
ON CONFLICT DO NOTHING;

-- Multiple snapshots of the same external review cannot multiply its score.
CREATE TEMP TABLE academy_origin ON COMMIT DROP AS
SELECT DISTINCT ON (x.local_id) x.local_id review_id,x.external_id,x.source,
       a.name,a.credit_x10,a.primary_code,j.name teacher,j.teacher_code
FROM course_source_ref x
JOIN course_review r ON r.id=x.local_id
LEFT JOIN course_source_ref e ON e.local_id=r.offering_id AND e.entity_type='offering' AND e.source=x.source AND e.deleted_at IS NULL
LEFT JOIN course_source_ref y ON y.entity_type='course' AND y.external_id=split_part(e.external_id,'-',2)
    AND y.source=x.source AND y.deleted_at IS NULL
LEFT JOIN course a ON a.id=y.local_id LEFT JOIN course_instructor j ON j.id=a.teacher_id
WHERE x.entity_type='review' AND x.source LIKE 'jcourse-%' AND x.deleted_at IS NULL AND r.source='legacy-import'
ORDER BY x.local_id,x.id;
CREATE UNIQUE INDEX ON academy_origin(review_id);

CREATE TEMP TABLE academy_people ON COMMIT DROP AS
SELECT course_id,name_key,array_agg(DISTINCT teacher_id) teachers FROM (
    SELECT course_id,academy_key(source_name) name_key,teacher_id FROM academy_history_teacher
    UNION ALL
    SELECT v.course_id,academy_key(t.source_name),t.teacher_id FROM academy_section_teacher t
    JOIN academy_section_version v USING(batch_id,section_id)
) p GROUP BY course_id,name_key;
CREATE UNIQUE INDEX ON academy_people(course_id,name_key);
ANALYZE academy_people;
ANALYZE academy_origin;

WITH evidence AS (
    SELECT x.review_id,x.external_id,e.external_id IS NOT NULL original,
        coalesce(e.source_hidden,false) source_hidden,
        CASE WHEN e.external_id IS NOT NULL THEN academy_key(e.title) ELSE academy_key(x.name) END name_key,
        CASE WHEN e.external_id IS NOT NULL THEN e.credit_x10 ELSE x.credit_x10 END credit,
        CASE WHEN e.external_id IS NOT NULL THEN e.staff_code ELSE btrim(x.teacher_code) END staff_code,
        academy_key(coalesce(e.teacher_name,x.teacher)) teacher_name,
        (academy_key(coalesce(e.course_code,x.primary_code))='test'
            OR (e.external_id IS NULL AND academy_key(c.primary_code)='test')) test,
        row_number() OVER (PARTITION BY x.external_id ORDER BY x.review_id) duplicate_rank
    FROM academy_origin x
    JOIN course_review r ON r.id=x.review_id
    JOIN course_offering o ON o.id=r.offering_id JOIN course c ON c.id=o.course_id
    LEFT JOIN academy_evidence e ON e.source='jcourse' AND e.external_id=x.external_id
), resolved AS (
    SELECT e.*,a.id course_id, CASE
        WHEN test THEN 'test'
        WHEN source_hidden THEN 'source_hidden'
        WHEN duplicate_rank>1 THEN 'duplicate_source'
        WHEN a.id IS NULL AND EXISTS(SELECT 1 FROM academy_course other WHERE other.audience='undergraduate' AND other.name_key=e.name_key)
            THEN CASE WHEN e.credit=0 THEN 'zero_credit_difference' ELSE 'credit_difference' END
        WHEN a.id IS NULL THEN 'title_missing'
        WHEN p.teachers IS NULL THEN 'name_missing'
        WHEN coalesce(e.staff_code,'')<>'' AND (t.id IS NULL OR NOT t.id=ANY(p.teachers)) THEN 'staff_conflict'
        WHEN t.id IS NOT NULL THEN CASE WHEN original THEN 'source_id' ELSE 'later_import' END
        WHEN NOT original OR cardinality(p.teachers)>1 THEN 'ambiguous'
        ELSE 'unique_name' END reason,
        coalesce(t.id,p.teachers[1]) teacher_id
    FROM evidence e
    LEFT JOIN academy_course a ON a.audience='undergraduate' AND a.name_key=e.name_key
        AND a.credit_x10=e.credit AND a.discriminator=''
    LEFT JOIN academy_people p ON p.course_id=a.id AND p.name_key=e.teacher_name
    LEFT JOIN academy_teacher t ON t.issuer='tongji' AND t.staff_code=e.staff_code
)
INSERT INTO academy_review_target(review_id,course_id,scope,teacher_id,reason,source,external_id)
SELECT review_id,course_id,
    CASE WHEN reason IN ('source_id','unique_name','later_import') THEN 'teacher'
         WHEN course_id IS NULL OR reason IN ('test','source_hidden','duplicate_source') THEN 'unresolved'
         ELSE 'reference' END,
    CASE WHEN reason IN ('source_id','unique_name','later_import') THEN teacher_id END,reason,
    'jcourse',CASE WHEN duplicate_rank=1 THEN external_id END
FROM resolved
ON CONFLICT (review_id) DO UPDATE SET course_id=excluded.course_id,scope=excluded.scope,
 teacher_id=excluded.teacher_id,reason=excluded.reason,source=excluded.source,external_id=excluded.external_id
 WHERE NOT academy_review_target.manual AND academy_review_target.reason IN ('awaiting_evidence','missing_source');

-- Historical native comments have no implicit team intent. Require agreement
-- between the original card and a solo roster. Keep the evidence version.
WITH live AS (
    SELECT v.*,array_agg(t.teacher_id ORDER BY t.teacher_id) FILTER(WHERE t.teacher_id IS NOT NULL) teachers,
        min(t.source_name) teacher FROM academy_section_version v JOIN academy_batch b ON b.id=v.batch_id AND b.active
    LEFT JOIN academy_section_teacher t USING(batch_id,section_id) GROUP BY v.batch_id,v.section_id
), verified AS (
    SELECT r.id,coalesce(cb.course_id,v.course_id) course_id,v.section_id,v.batch_id,v.teachers[1] teacher_id,
        CASE WHEN academy_key(c.primary_code)='test' THEN 'test'
             WHEN v.section_id IS NULL THEN 'no_section'
             WHEN cardinality(v.teachers) IS DISTINCT FROM 1 THEN 'no_solo_evidence'
             WHEN academy_key(v.title)<>academy_key(c.name) OR v.credit_x10 IS DISTINCT FROM c.credit_x10
                  OR academy_key(v.teacher) IS DISTINCT FROM academy_key(i.name)
                  OR t.staff_code IS DISTINCT FROM btrim(i.teacher_code) THEN 'card_conflict'
             ELSE 'native_solo' END reason
    FROM course_review r
    JOIN course_offering o ON o.id=r.offering_id JOIN course c ON c.id=o.course_id
    LEFT JOIN course_instructor i ON i.id=c.teacher_id
    LEFT JOIN academy_course_binding cb ON cb.card_id=c.id
    LEFT JOIN live v ON v.teaching_class_id=o.teaching_class_id
    LEFT JOIN academy_teacher t ON t.id=v.teachers[1]
    WHERE r.source=''
)
INSERT INTO academy_review_target(review_id,course_id,scope,teacher_id,batch_id,section_id,reason)
SELECT id,course_id,CASE WHEN reason='native_solo' THEN 'teacher' WHEN course_id IS NULL OR reason='test'
                        THEN 'unresolved' ELSE 'reference' END,
       CASE WHEN reason='native_solo' THEN teacher_id END,CASE WHEN reason='native_solo' THEN batch_id END,
       CASE WHEN reason='native_solo' THEN section_id END,reason FROM verified
ON CONFLICT DO NOTHING;

INSERT INTO academy_review_target(review_id,scope,reason)
SELECT id,'unresolved','missing_source' FROM course_review ON CONFLICT DO NOTHING;
SET LOCAL yourtj.academy_bulk='off';
SELECT academy_refresh('{}');
