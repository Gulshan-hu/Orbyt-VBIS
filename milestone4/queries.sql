-- ============================================================
-- ORBYT - Milestone 4: queries.sql
-- Tasks 1, 2 and 6 (SELECT, JOIN, aggregate, subquery, CTE, EXPLAIN ANALYZE)
-- Database: PostgreSQL, schema from Milestone 3 (schema.sql + insert.sql + m4_demo_data.sql)
-- ============================================================

-- ============================================================
-- TASK 1. JOIN QUERIES
-- ============================================================

-- 1.1 INNER JOIN: every project with its captain and current status.
SELECT p.project_id,
       p.title,
       p.status,
       u.first_name || ' ' || u.last_name AS captain
FROM projects p
INNER JOIN users u ON u.user_id = p.captain_id
ORDER BY p.project_id;

-- 1.2 LEFT JOIN: all users with their skill count; users without skills still appear (count 0).
SELECT u.user_id,
       u.first_name || ' ' || u.last_name AS student,
       COUNT(us.skill_id) AS skill_count
FROM users u
LEFT JOIN user_skills us ON us.user_id = u.user_id
GROUP BY u.user_id, u.first_name, u.last_name
ORDER BY skill_count DESC, student;

-- 1.3 Complex JOIN (5 tables): students who own a skill that a project still needs
--     and who are not yet members of that project (recruitment suggestions).
SELECT p.title                               AS project,
       s.skill_name                          AS needed_skill,
       u.first_name || ' ' || u.last_name    AS suggested_student
FROM projects p
JOIN project_skills ps ON ps.project_id = p.project_id AND ps.skill_type = 'need'
JOIN skills s          ON s.skill_id    = ps.skill_id
JOIN user_skills us    ON us.skill_id   = s.skill_id
JOIN users u           ON u.user_id     = us.user_id
LEFT JOIN project_members pm
       ON pm.project_id = p.project_id AND pm.user_id = u.user_id
WHERE pm.user_id IS NULL
  AND p.status <> 'done'
ORDER BY p.title, s.skill_name, suggested_student;

-- ============================================================
-- TASK 1. AGGREGATE QUERIES (GROUP BY, HAVING)
-- ============================================================

-- 1.4 COUNT + HAVING: universities with at least 2 students and their number of skills.
SELECT u.university,
       COUNT(DISTINCT u.user_id) AS students,
       COUNT(us.skill_id)        AS total_skills
FROM users u
LEFT JOIN user_skills us ON us.user_id = u.user_id
WHERE u.role = 'student'
GROUP BY u.university
HAVING COUNT(DISTINCT u.user_id) >= 2
ORDER BY students DESC;

-- 1.5 AVG, MIN, MAX + HAVING: rating statistics per rated user (users with 2+ ratings).
SELECT u.first_name || ' ' || u.last_name AS student,
       COUNT(r.rating_id)                 AS ratings,
       ROUND(AVG(r.overall_stars), 2)     AS avg_stars,
       MIN(r.overall_stars)               AS min_stars,
       MAX(r.overall_stars)               AS max_stars
FROM ratings r
JOIN users u ON u.user_id = r.rated_user_id
GROUP BY u.user_id, u.first_name, u.last_name
HAVING COUNT(r.rating_id) >= 2
ORDER BY avg_stars DESC, ratings DESC;

-- 1.6 COUNT per group + SUM: projects per status with total team slots (members).
SELECT p.status,
       COUNT(DISTINCT p.project_id) AS projects,
       COUNT(pm.user_id)            AS member_slots,
       SUM(CASE WHEN pm.member_role = 'captain' THEN 1 ELSE 0 END) AS captains
FROM projects p
LEFT JOIN project_members pm ON pm.project_id = p.project_id
GROUP BY p.status
ORDER BY projects DESC;

-- ============================================================
-- TASK 2. SUBQUERIES
-- ============================================================

-- 2.1 Subquery in WHERE (IN + scalar subquery): users rated above the platform average.
SELECT u.user_id, u.first_name, u.last_name
FROM users u
WHERE u.user_id IN (
    SELECT r.rated_user_id
    FROM ratings r
    GROUP BY r.rated_user_id
    HAVING AVG(r.overall_stars) > (SELECT AVG(overall_stars) FROM ratings)
)
ORDER BY u.user_id;

-- 2.2 EXISTS: captains whose project has at least one pending connection request.
SELECT DISTINCT u.first_name || ' ' || u.last_name AS captain
FROM users u
WHERE EXISTS (
    SELECT 1
    FROM projects p
    JOIN connections c ON c.receiver_id = p.captain_id
    WHERE p.captain_id = u.user_id
      AND c.status = 'pending'
);

-- 2.3 Subquery in FROM: projects whose team is larger than the average team size.
SELECT t.title, t.team_size
FROM (
    SELECT p.title, COUNT(pm.user_id) AS team_size
    FROM projects p
    JOIN project_members pm ON pm.project_id = p.project_id
    GROUP BY p.project_id, p.title
) AS t
WHERE t.team_size > (
    SELECT AVG(cnt) FROM (SELECT COUNT(*) AS cnt FROM project_members GROUP BY project_id) x
)
ORDER BY t.team_size DESC, t.title;

-- ============================================================
-- TASK 2. CTE and WINDOW FUNCTIONS
-- ============================================================

-- 2.4 CTE + RANK() + ROW_NUMBER(): rank projects by team size inside each status.
WITH team AS (
    SELECT p.project_id, p.title, p.status, COUNT(pm.user_id) AS team_size
    FROM projects p
    LEFT JOIN project_members pm ON pm.project_id = p.project_id
    GROUP BY p.project_id, p.title, p.status
)
SELECT status,
       title,
       team_size,
       RANK()       OVER (PARTITION BY status ORDER BY team_size DESC) AS rank_in_status,
       ROW_NUMBER() OVER (ORDER BY team_size DESC, title)              AS overall_position
FROM team
ORDER BY status, rank_in_status, title;

-- 2.5 CTE with two steps: top rated student per project (best avg technical skill).
WITH per_project AS (
    SELECT r.project_id, r.rated_user_id,
           ROUND(AVG(r.technical_skill), 2) AS avg_tech
    FROM ratings r
    GROUP BY r.project_id, r.rated_user_id
), ranked AS (
    SELECT pp.*, RANK() OVER (PARTITION BY pp.project_id ORDER BY pp.avg_tech DESC) AS rnk
    FROM per_project pp
)
SELECT p.title, u.first_name || ' ' || u.last_name AS top_student, rk.avg_tech
FROM ranked rk
JOIN projects p ON p.project_id = rk.project_id
JOIN users u    ON u.user_id    = rk.rated_user_id
WHERE rk.rnk = 1
ORDER BY p.title;

-- ============================================================
-- TASK 6. EXPLAIN ANALYZE (before / after an index)
-- Uses a large scratch copy of notifications (300 000 rows) so the planner
-- has a reason to choose an index. RUN ON A SCRATCH DATABASE ONLY.
-- ============================================================

-- 6.0 Generate load (demo rows are marked so they can be removed afterwards).
INSERT INTO notifications (user_id, type, content, is_read, created_at)
SELECT 1 + (g % 10),
       (ARRAY['connection_request','connection_accepted','new_member','status_change','new_rating'])[1 + (g % 5)],
       'perf demo',
       TRUE,
       now() - (g || ' minutes')::interval * 3
FROM generate_series(1, 300000) AS g;
ANALYZE notifications;

-- 6.1 BEFORE: recent notifications of one user (no index on created_at, user filter alone is weak).
EXPLAIN (ANALYZE, BUFFERS)
SELECT notification_id, type, created_at
FROM notifications
WHERE created_at >= now() - interval '2 hours'
ORDER BY created_at DESC;

-- 6.2 Create the index.
CREATE INDEX idx_notifications_created_at ON notifications (created_at DESC);
ANALYZE notifications;

-- 6.3 AFTER: same query.
EXPLAIN (ANALYZE, BUFFERS)
SELECT notification_id, type, created_at
FROM notifications
WHERE created_at >= now() - interval '2 hours'
ORDER BY created_at DESC;

-- 6.4 Clean up the demo rows and the demo index.
DELETE FROM notifications WHERE content = 'perf demo';
DROP INDEX idx_notifications_created_at;
