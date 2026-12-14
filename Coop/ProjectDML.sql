USE coop_management;


-- STUDENT-FACING QUERIES (1-4)

-- 1. Show all currently available positions that have been approved by a coordinator
SELECT p.position_id, p.job_title, e.organization_name, p.job_type,
       p.semester_offered, p.academic_year, p.location,
       p.salary_wage, p.wage_unit, p.number_of_openings
FROM Positions p
JOIN Employers e ON e.employer_id = p.employer_id
WHERE p.approval_status = 'Approved'
  AND p.position_status = 'Open'
ORDER BY p.academic_year, p.semester_offered, p.job_title;

-- 2. Search/filter approved open positions by employer, location, semester, and job type
-- Change the example filter values to search for different opportunities
SELECT p.position_id, p.job_title, e.organization_name, p.location,
       p.semester_offered, p.academic_year, p.job_type, p.salary_wage, p.wage_unit
FROM Positions p
JOIN Employers e ON e.employer_id = p.employer_id
WHERE p.approval_status = 'Approved'
  AND p.position_status = 'Open'
  AND e.organization_name LIKE '%Northstar%'
  AND p.location LIKE '%St. John%'
  AND p.semester_offered = 'Winter'
  AND p.job_type = 'Cybersecurity';

-- 3. Track a student's applications, including the employer, position, and interview status
SELECT a.application_id, a.application_date, p.job_title,
       e.organization_name, a.application_status, a.interview_status,
       a.interview_date
FROM Applications a
JOIN Positions p ON p.position_id = a.position_id
JOIN Employers e ON e.employer_id = p.employer_id
WHERE a.student_id = 1002
ORDER BY a.application_date DESC;

-- 4. View a student's current and past work-term records and evaluation results
SELECT wt.work_term_id, p.job_title, e.organization_name,
       wt.start_date, wt.end_date, wt.evaluation_status,
       wt.completion_status
FROM Work_Terms wt
JOIN Positions p ON p.position_id = wt.position_id
JOIN Employers e ON e.employer_id = p.employer_id
WHERE wt.student_id = 1001
ORDER BY wt.start_date DESC;


-- EMPLOYER-FACING QUERIES

-- 5. Create a new employer organization
INSERT INTO Employers
    (employer_id, organization_name, industry_sector, contact_person,
     email, phone, employer_status)
VALUES
    (205, 'Coastal Cloud Technologies', 'Cloud Computing', 'Avery Scott',
     'careers@coastalcloud.example', '709-555-0205', 'Potential');

-- 6. Update an employer's organization profile and contact information
UPDATE Employers
SET industry_sector = 'Cloud and Network Services',
    contact_person = 'Avery Scott',
    email = 'recruitment@coastalcloud.example',
    phone = '709-555-0295',
    employer_status = 'Current'
WHERE employer_id = 205;

-- 7. Submit a new position advertisement. It remains Pending until a coordinator approves it
INSERT INTO Positions
    (position_id, employer_id, job_title, job_type, semester_offered,
     academic_year, location, salary_wage, wage_unit, number_of_openings,
     position_status, approval_status, submitted_date)
VALUES
    (306, 205, 'Cloud Operations Student', 'Cloud Computing', 'Summer',
     2027, 'St. John''s, NL', 23.00, 'Hourly', 2,
     'Open', 'Pending', CURRENT_DATE());

-- 8. Review applicants for one of the employer's advertised positions and identify successful hires
-- The Hired status identifies the selected applicants; work-term records are created separately
SELECT a.application_id, s.student_id, s.full_name, s.program, s.email,
       a.application_date, a.application_status, a.interview_status,
       a.interview_date
FROM Applications a
JOIN Students s ON s.student_id = a.student_id
JOIN Positions p ON p.position_id = a.position_id
WHERE p.employer_id = 201
  AND p.position_id = 301
ORDER BY CASE a.application_status
           WHEN 'Hired' THEN 1
           WHEN 'Shortlisted' THEN 2
           WHEN 'Under Review' THEN 3
           ELSE 4
         END,
         a.application_date;



--  COORDINATOR-FACING QUERIES (9-12)

-- 9. Display position advertisements awaiting coordinator approval
SELECT p.position_id, p.job_title, e.organization_name,
       p.semester_offered, p.academic_year, p.submitted_date
FROM Positions p
JOIN Employers e ON e.employer_id = p.employer_id
WHERE p.approval_status = 'Pending'
ORDER BY p.submitted_date;

-- 10. Approve a position posting and record which coordinator approved it
UPDATE Positions
SET approval_status = 'Approved',
    approved_by = 1,
    approval_date = CURRENT_DATE()
WHERE position_id = 303
  AND approval_status = 'Pending';

-- 11. Find students who still require a work term or have one in progress
SELECT s.student_id, s.full_name, s.program, s.year_of_study,
       s.work_term_status,
       COUNT(wt.work_term_id) AS total_work_terms,
       SUM(CASE WHEN wt.completion_status = 'Completed' THEN 1 ELSE 0 END) AS completed_work_terms
FROM Students s
LEFT JOIN Work_Terms wt ON wt.student_id = s.student_id
WHERE s.work_term_status IN ('Required','In Progress')
GROUP BY s.student_id, s.full_name, s.program, s.year_of_study, s.work_term_status
ORDER BY s.program, s.full_name;

-- 12. Review work-term progress and update a student's status when a term is completed
-- First, inspect work terms assigned to the coordinator; then the UPDATE records completion
SELECT wt.work_term_id, s.student_id, s.full_name, p.job_title,
       wt.start_date, wt.end_date, wt.evaluation_status, wt.completion_status
FROM Work_Terms wt
JOIN Students s ON s.student_id = wt.student_id
JOIN Positions p ON p.position_id = wt.position_id
WHERE wt.coordinator_id = 1
ORDER BY wt.end_date;

UPDATE Work_Terms
SET completion_status = 'Completed',
    evaluation_status = 'Reviewed'
WHERE work_term_id = 502
  AND end_date < CURRENT_DATE();

--  REPORT-GENERATION QUERIES (13-16)
--   These four reports collectively cover employer participation,
--   student placement rates, positions posted per semester, filled vs.
--   unfilled positions, and work-term completion rates.

-- 13. Report employer participation: count positions advertised by each employer and show its status
SELECT e.employer_id, e.organization_name, e.employer_status,
       COUNT(p.position_id) AS total_positions_posted,
       COUNT(DISTINCT p.academic_year, p.semester_offered) AS recruitment_cycles
FROM Employers e
LEFT JOIN Positions p ON p.employer_id = e.employer_id
GROUP BY e.employer_id, e.organization_name, e.employer_status
ORDER BY total_positions_posted DESC, e.organization_name;

-- 14. Report student placement rates by semester: applicants who were hired divided by unique applicants
SELECT p.academic_year, p.semester_offered,
       COUNT(DISTINCT a.student_id) AS students_who_applied,
       COUNT(DISTINCT CASE WHEN a.application_status = 'Hired' THEN a.student_id END) AS students_hired,
       ROUND(100.0 * COUNT(DISTINCT CASE WHEN a.application_status = 'Hired' THEN a.student_id END)
             / NULLIF(COUNT(DISTINCT a.student_id), 0), 2) AS placement_rate_percent
FROM Positions p
LEFT JOIN Applications a ON a.position_id = p.position_id
GROUP BY p.academic_year, p.semester_offered
ORDER BY p.academic_year, FIELD(p.semester_offered, 'Winter', 'Summer', 'Fall');

-- 15. Report positions posted per semester and their current filled, open, and cancelled counts
-- A position is classified as filled when its number of hired applicants reaches its openings
SELECT p.academic_year, p.semester_offered,
       COUNT(*) AS total_positions_posted,
       SUM(CASE WHEN COALESCE(h.hired_count, 0) >= p.number_of_openings THEN 1 ELSE 0 END) AS fully_filled_positions,
       SUM(CASE WHEN COALESCE(h.hired_count, 0) < p.number_of_openings
                     AND p.position_status <> 'Cancelled' THEN 1 ELSE 0 END) AS positions_with_remaining_openings,
       SUM(CASE WHEN p.position_status = 'Cancelled' THEN 1 ELSE 0 END) AS cancelled_positions,
       SUM(CASE WHEN COALESCE(h.hired_count, 0) > 0
                     AND COALESCE(h.hired_count, 0) < p.number_of_openings THEN 1 ELSE 0 END) AS partially_filled_positions
FROM Positions p
LEFT JOIN (
    SELECT position_id, COUNT(*) AS hired_count
    FROM Applications
    WHERE application_status = 'Hired'
    GROUP BY position_id
) h ON h.position_id = p.position_id
GROUP BY p.academic_year, p.semester_offered
ORDER BY p.academic_year, FIELD(p.semester_offered, 'Winter', 'Summer', 'Fall');

-- 16. Report work-term completion rates by academic year and semester based on the work-term start date
SELECT YEAR(wt.start_date) AS work_term_year,
       CASE
         WHEN MONTH(wt.start_date) BETWEEN 1 AND 4 THEN 'Winter'
         WHEN MONTH(wt.start_date) BETWEEN 5 AND 8 THEN 'Summer'
         ELSE 'Fall'
       END AS work_term_semester,
       COUNT(*) AS total_work_terms,
       SUM(CASE WHEN wt.completion_status = 'Completed' THEN 1 ELSE 0 END) AS completed_work_terms,
       SUM(CASE WHEN wt.completion_status = 'In Progress' THEN 1 ELSE 0 END) AS in_progress_work_terms,
       SUM(CASE WHEN wt.completion_status = 'Not Completed' THEN 1 ELSE 0 END) AS not_completed_work_terms,
       ROUND(100.0 * SUM(CASE WHEN wt.completion_status = 'Completed' THEN 1 ELSE 0 END)
             / NULLIF(COUNT(*), 0), 2) AS completion_rate_percent
FROM Work_Terms wt
GROUP BY YEAR(wt.start_date), work_term_semester
ORDER BY work_term_year, FIELD(work_term_semester, 'Winter', 'Summer', 'Fall');
