-- ORBYT - Milestone 4 supplementary demo data
-- Run AFTER schema.sql and insert.sql.
-- Why: the last ratings batch in insert.sql is rejected by trigger
-- trg_ratings_require_connection (those pairs have no accepted connection).
-- This file adds the missing accepted connections, then inserts those ratings,
-- plus extra team members so the analytical queries have meaningful data.

-- 1. Accepted connections (insert as pending, then accept: triggers set responded_at and notify)
INSERT INTO connections (sender_id, receiver_id, message, status)
SELECT s, r, 'Let us work together.', 'pending'
FROM (VALUES (2,1),(3,5),(1,4),(2,7),(7,9),(4,6),(8,10),(5,9),(1,8)) AS v(s, r)
WHERE NOT EXISTS (
    SELECT 1 FROM connections c
    WHERE (c.sender_id = v.s AND c.receiver_id = v.r)
       OR (c.sender_id = v.r AND c.receiver_id = v.s)
);

UPDATE connections SET status = 'accepted'
WHERE status = 'pending'
  AND (sender_id, receiver_id) IN ((2,1),(3,5),(1,4),(2,7),(7,9),(4,6),(8,10),(5,9),(1,8));

-- 2. Extra project members
INSERT INTO project_members (project_id, user_id, member_role)
VALUES (4,1,'member'),(4,2,'member'),(4,4,'member'),(5,3,'member'),(5,7,'member'),
       (6,8,'member'),(7,9,'member'),(7,10,'member'),(8,5,'member'),(9,8,'member')
ON CONFLICT DO NOTHING;

-- 3. Ratings that were rejected in insert.sql (now every pair is connected)
INSERT INTO ratings (rater_id, rated_user_id, project_id, overall_stars, communication,
                     punctuality, technical_skill, teamwork, comment)
VALUES
(2, 1, 2, 5, 5, 5, 5, 5, 'Excellent teamwork.'),
(2, 1, 3, 4, 4, 5, 4, 4, 'Good collaboration.'),
(3, 5, 1, 5, 5, 5, 5, 5, 'Very helpful team member.'),
(3, 5, 3, 4, 4, 4, 5, 4, 'Great technical skills.'),
(1, 4, 2, 5, 5, 5, 5, 5, 'Excellent communication.'),
(1, 4, 4, 4, 4, 4, 5, 4, 'Good project contribution.'),
(2, 7, 4, 5, 5, 5, 5, 5, 'Outstanding work.'),
(7, 9, 6, 4, 4, 5, 4, 4, 'Good teamwork.')
ON CONFLICT DO NOTHING;

-- 4. Reviews and user skills for the 4 additional users
INSERT INTO project_reviews (project_id, reviewer_id, stars, comment)
VALUES (1,4,5,'A useful and well-organized project.'),(1,5,4,'Interesting project with good results.'),
       (2,3,5,'The project has great potential.'),(2,4,4,'Good idea and implementation.'),
       (3,1,5,'Excellent robotics project.'),(4,2,4,'A creative and useful project.'),
       (5,6,5,'Impressive project and presentation.'),(6,10,4,'Good work and practical solution.')
ON CONFLICT DO NOTHING;

INSERT INTO user_skills (user_id, skill_id)
SELECT u.user_id, s.skill_id
FROM (VALUES ('nigar@example.com','Python'),('nigar@example.com','Machine Learning'),
             ('amina@example.com','JavaScript'),('amina@example.com','React'),
             ('elvin@example.com','C++'),('elvin@example.com','Robotics'),
             ('tural@example.com','Arduino'),('tural@example.com','Python')) AS v(email, skill)
JOIN users u ON u.email = v.email
JOIN skills s ON s.skill_name = v.skill
ON CONFLICT DO NOTHING;
