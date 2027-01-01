-- Stable identities. A number belongs to an offering, not to a course identity.
CREATE OR REPLACE FUNCTION academy_key(value text) RETURNS text
LANGUAGE sql IMMUTABLE PARALLEL SAFE STRICT AS $$
    SELECT lower(regexp_replace(normalize(value,NFKC), '[[:space:]]+', '', 'g'))
$$;

CREATE TABLE IF NOT EXISTS academy_course (
    id bigserial PRIMARY KEY,
    audience text NOT NULL CHECK (audience IN ('undergraduate','graduate')),
    title text NOT NULL CHECK (academy_key(title) <> ''),
    name_key text GENERATED ALWAYS AS (academy_key(title)) STORED,
    credit_x10 integer CHECK (credit_x10 >= 0),
    discriminator text NOT NULL DEFAULT '',
    hidden boolean NOT NULL DEFAULT false,
    CHECK (credit_x10 IS NOT NULL OR discriminator <> ''),
    UNIQUE NULLS NOT DISTINCT (audience,name_key,credit_x10,discriminator)
);
CREATE TABLE IF NOT EXISTS academy_teacher (
    id bigserial PRIMARY KEY,
    issuer text NOT NULL,
    staff_code text,
    display_name text NOT NULL CHECK (academy_key(display_name) <> ''),
    name_key text GENERATED ALWAYS AS (academy_key(display_name)) STORED,
    UNIQUE (issuer,staff_code)
);
CREATE INDEX IF NOT EXISTS academy_teacher_name ON academy_teacher(name_key);
CREATE TABLE IF NOT EXISTS academy_section (
    id bigserial PRIMARY KEY,
    audience text NOT NULL,
    calendar_id bigint NOT NULL,
    external_id bigint NOT NULL,
    hidden boolean NOT NULL DEFAULT false,
    UNIQUE(audience,calendar_id,external_id),
    UNIQUE(id,audience,calendar_id)
);
CREATE TABLE IF NOT EXISTS academy_batch (
    id bigserial PRIMARY KEY,
    audience text NOT NULL,
    calendar_id bigint NOT NULL,
    source text NOT NULL,
    fingerprint text NOT NULL,
    parser_version integer NOT NULL,
    rule_version integer NOT NULL,
    page_count integer NOT NULL CHECK (page_count > 0),
    row_count integer NOT NULL CHECK (row_count > 0),
    captured_at timestamptz NOT NULL DEFAULT now(),
    sealed_at timestamptz,
    active boolean NOT NULL DEFAULT false CHECK (NOT active OR sealed_at IS NOT NULL),
    UNIQUE(id,audience,calendar_id)
);
CREATE UNIQUE INDEX IF NOT EXISTS academy_active_batch ON academy_batch(audience,calendar_id) WHERE active;
CREATE TABLE IF NOT EXISTS academy_section_version (
    batch_id bigint NOT NULL,
    section_id bigint NOT NULL,
    audience text NOT NULL,
    calendar_id bigint NOT NULL,
    course_id bigint NOT NULL REFERENCES academy_course,
    teaching_class_id bigint NOT NULL,
    raw_code text NOT NULL,
    new_code text NOT NULL,
    class_code text NOT NULL,
    display_code text NOT NULL,
    title text NOT NULL,
    credit_x10 integer,
    details jsonb NOT NULL,
    PRIMARY KEY (batch_id,section_id),
    UNIQUE (batch_id,section_id,course_id),
    FOREIGN KEY (batch_id,audience,calendar_id) REFERENCES academy_batch(id,audience,calendar_id),
    FOREIGN KEY (section_id,audience,calendar_id) REFERENCES academy_section(id,audience,calendar_id)
);
CREATE INDEX IF NOT EXISTS academy_by_course ON academy_section_version(course_id,batch_id,section_id);
CREATE INDEX IF NOT EXISTS academy_class_lookup ON academy_section_version(teaching_class_id,batch_id);
CREATE TABLE IF NOT EXISTS academy_section_teacher (
    batch_id bigint NOT NULL,
    section_id bigint NOT NULL,
    teacher_id bigint NOT NULL REFERENCES academy_teacher,
    source_name text NOT NULL,
    PRIMARY KEY (batch_id,section_id,teacher_id),
    FOREIGN KEY (batch_id,section_id) REFERENCES academy_section_version
);
CREATE INDEX IF NOT EXISTS academy_by_teacher ON academy_section_teacher(teacher_id,batch_id,section_id);

-- Historical evidence is never a live offering. Do not carry review text,
-- credentials, author IDs or profile fields into the identity tables.
CREATE TABLE IF NOT EXISTS academy_evidence (
    source text NOT NULL, external_id text NOT NULL,
    title text NOT NULL, credit_x10 integer, course_code text NOT NULL,
    teacher_name text NOT NULL, staff_code text NOT NULL, semester text NOT NULL,
    source_hidden boolean NOT NULL, rating integer, authored_at bigint NOT NULL,
    PRIMARY KEY(source,external_id)
);
CREATE TABLE IF NOT EXISTS academy_history_teacher (
    course_id bigint NOT NULL REFERENCES academy_course,
    teacher_id bigint NOT NULL REFERENCES academy_teacher,
    source_name text NOT NULL, term text NOT NULL,
    PRIMARY KEY(course_id,teacher_id,source_name,term)
);
CREATE TABLE IF NOT EXISTS academy_course_binding (
    card_id bigint PRIMARY KEY,
    course_id bigint NOT NULL REFERENCES academy_course,
    manual boolean NOT NULL DEFAULT false
);
CREATE INDEX IF NOT EXISTS academy_bound_cards ON academy_course_binding(course_id);
CREATE TABLE IF NOT EXISTS academy_review_target (
    review_id bigint PRIMARY KEY REFERENCES course_review(id) ON DELETE CASCADE,
    course_id bigint REFERENCES academy_course,
    scope text NOT NULL CHECK (scope IN ('teacher','team','course','reference','unresolved')),
    teacher_id bigint REFERENCES academy_teacher,
    batch_id bigint,
    section_id bigint,
    team bigint[],
    source text,
    external_id text,
    reason text NOT NULL,
    manual boolean NOT NULL DEFAULT false,
    CONSTRAINT academy_source_once UNIQUE (source,external_id),
    CHECK ((scope='teacher') = (teacher_id IS NOT NULL)),
    CHECK ((scope='team') = (team IS NOT NULL)),
    CHECK (scope <> 'team' OR (cardinality(team)>1 AND section_id IS NOT NULL)),
    CHECK (scope='unresolved' OR course_id IS NOT NULL),
    CHECK ((batch_id IS NULL) = (section_id IS NULL)),
    FOREIGN KEY (batch_id,section_id,course_id) REFERENCES academy_section_version(batch_id,section_id,course_id),
    FOREIGN KEY (batch_id,section_id,teacher_id) REFERENCES academy_section_teacher
);
CREATE INDEX IF NOT EXISTS academy_target_list ON academy_review_target(course_id,scope,teacher_id,review_id);
CREATE INDEX IF NOT EXISTS academy_class_list ON academy_review_target(section_id,review_id);

CREATE TABLE IF NOT EXISTS academy_revision (
    singleton boolean PRIMARY KEY DEFAULT true CHECK(singleton),
    version bigint NOT NULL DEFAULT 0
);
INSERT INTO academy_revision(singleton) VALUES(true) ON CONFLICT DO NOTHING;
CREATE TABLE IF NOT EXISTS academy_change (
    version bigint PRIMARY KEY,
    course_ids bigint[] NOT NULL,
    created_at timestamptz NOT NULL DEFAULT clock_timestamp()
);
CREATE TABLE IF NOT EXISTS academy_stats (
    course_id bigint NOT NULL, scope text NOT NULL, teacher_id bigint NOT NULL,
    team bigint[] NOT NULL,
    reviews bigint NOT NULL, ratings bigint NOT NULL, rating_sum bigint NOT NULL,
    PRIMARY KEY(course_id,scope,teacher_id,team)
);
CREATE TABLE IF NOT EXISTS academy_publication (
    version bigint PRIMARY KEY, batch_id bigint NOT NULL REFERENCES academy_batch,
    previous_id bigint REFERENCES academy_batch,
    action text NOT NULL, published_at timestamptz NOT NULL DEFAULT clock_timestamp()
);
