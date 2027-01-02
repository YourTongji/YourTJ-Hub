INSERT INTO academy_course(audience,title,credit_x10,discriminator)
SELECT audience,min(title),credit_x10,discriminator FROM academy_input
GROUP BY audience,academy_key(title),credit_x10,discriminator
ORDER BY 1,2,3,4 ON CONFLICT DO NOTHING;

INSERT INTO academy_teacher(issuer,staff_code,display_name)
SELECT 'tongji',r.code,min(r.name) FROM academy_input i,
    LATERAL jsonb_to_recordset(i.roster) AS r(code text,name text)
WHERE r.code<>'' AND r.name<>'' GROUP BY r.code ORDER BY r.code ON CONFLICT DO NOTHING;

INSERT INTO academy_section(audience,calendar_id,external_id)
SELECT audience,calendar_id,external_id FROM academy_input ORDER BY external_id ON CONFLICT DO NOTHING;

INSERT INTO academy_section_version(batch_id,section_id,audience,calendar_id,course_id,teaching_class_id,
    raw_code,new_code,class_code,display_code,title,credit_x10,details)
SELECT b.id,s.id,i.audience,i.calendar_id,c.id,i.teaching_class_id,
    i.raw_code,i.new_code,i.class_code,i.display_code,i.title,i.credit_x10,i.details
FROM academy_input i JOIN academy_section s USING(audience,calendar_id,external_id)
JOIN academy_course c ON c.name_key=academy_key(i.title) AND c.audience=i.audience
 AND c.credit_x10 IS NOT DISTINCT FROM i.credit_x10 AND c.discriminator=i.discriminator
CROSS JOIN academy_pending b;

INSERT INTO academy_section_teacher(batch_id,section_id,teacher_id,source_name)
SELECT b.id,s.id,t.id,min(r.name) FROM academy_input i
JOIN academy_section s USING(audience,calendar_id,external_id)
CROSS JOIN academy_pending b CROSS JOIN LATERAL jsonb_to_recordset(i.roster) AS r(code text,name text)
JOIN academy_teacher t ON t.issuer='tongji' AND t.staff_code=r.code
WHERE r.name<>'' GROUP BY b.id,s.id,t.id;

UPDATE academy_batch SET active=false WHERE active AND id IN (SELECT previous FROM academy_pending);
UPDATE academy_batch SET active=true,sealed_at=clock_timestamp() WHERE id IN (SELECT id FROM academy_pending);
INSERT INTO academy_publication(version,batch_id,previous_id,action)
SELECT academy_refresh('{}'),id,previous,'publish' FROM academy_pending;
DROP TABLE academy_pending;
