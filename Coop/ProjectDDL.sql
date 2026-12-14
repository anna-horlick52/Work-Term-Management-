-- Co-op Placement Management Database

DROP DATABASE IF EXISTS coop_management;
CREATE DATABASE coop_management;
USE coop_management;


-- Table for students
CREATE TABLE Students (
    student_id INT PRIMARY KEY,
    full_name VARCHAR(100) NOT NULL,
    program VARCHAR(100) NOT NULL,
    year_of_study TINYINT NOT NULL,
    gpa DECIMAL(3,2),
    email VARCHAR(120) NOT NULL UNIQUE,
    phone VARCHAR(25),
    work_term_status ENUM('Completed','In Progress','Required') NOT NULL DEFAULT 'Required',
    CHECK (year_of_study BETWEEN 1 AND 10),
    CHECK (gpa IS NULL OR (gpa BETWEEN 0.00 AND 4.33))
);

-- Table for Employers
CREATE TABLE Employers (
    employer_id INT PRIMARY KEY,
    organization_name VARCHAR(150) NOT NULL,
    industry_sector VARCHAR(100),
    contact_person VARCHAR(100),
    email VARCHAR(120),
    phone VARCHAR(25),
    employer_status ENUM('Past','Current','Potential') NOT NULL DEFAULT 'Potential'
);

-- Table for co-op coordinators
CREATE TABLE Co_op_Coordinators (
    coordinator_id INT PRIMARY KEY,
    full_name VARCHAR(100) NOT NULL,
    office_location VARCHAR(100),
    email VARCHAR(120) NOT NULL UNIQUE,
    phone VARCHAR(25)
);

-- Table for positions 
CREATE TABLE Positions (
    position_id INT PRIMARY KEY,
    employer_id INT NOT NULL,
    job_title VARCHAR(120) NOT NULL,
    job_type VARCHAR(60) NOT NULL,
    semester_offered VARCHAR(20) NOT NULL,
    academic_year SMALLINT NOT NULL,
    location VARCHAR(120) NOT NULL,
    salary_wage DECIMAL(10,2),
    wage_unit ENUM('Hourly','Weekly','Monthly','Term','Unpaid') DEFAULT 'Hourly',
    number_of_openings INT NOT NULL DEFAULT 1,
    position_status ENUM('Open','Filled','Cancelled') NOT NULL DEFAULT 'Open',
    approval_status ENUM('Pending','Approved','Rejected') NOT NULL DEFAULT 'Pending',
    submitted_date DATE NOT NULL,
    approved_by INT NULL,
    approval_date DATE NULL,
    FOREIGN KEY (employer_id) REFERENCES Employers(employer_id),
    FOREIGN KEY (approved_by) REFERENCES Co_op_Coordinators(coordinator_id),
    CHECK (number_of_openings > 0),
    CHECK (salary_wage IS NULL OR salary_wage >= 0)
);

-- Table for applications 
CREATE TABLE Applications (
    application_id INT PRIMARY KEY,
    student_id INT NOT NULL,
    position_id INT NOT NULL,
    application_date DATE NOT NULL,
    application_status ENUM('Submitted','Under Review','Shortlisted','Rejected','Hired','Withdrawn') NOT NULL DEFAULT 'Submitted',
    interview_status ENUM('Not Scheduled','Scheduled','Completed','Passed','Failed') NOT NULL DEFAULT 'Not Scheduled',
    interview_date DATE NULL,
    employer_notes VARCHAR(500),
    UNIQUE (student_id, position_id),
    FOREIGN KEY (student_id) REFERENCES Students(student_id),
    FOREIGN KEY (position_id) REFERENCES Positions(position_id)
);

-- Table for work terms 
CREATE TABLE Work_Terms (
    work_term_id INT PRIMARY KEY,
    student_id INT NOT NULL,
    position_id INT NOT NULL,
    start_date DATE NOT NULL,
    end_date DATE NOT NULL,
    evaluation_status ENUM('Not Started','In Progress','Submitted','Reviewed') NOT NULL DEFAULT 'Not Started',
    completion_status ENUM('In Progress','Completed','Not Completed') NOT NULL DEFAULT 'In Progress',
    coordinator_id INT NOT NULL,
    FOREIGN KEY (student_id) REFERENCES Students(student_id),
    FOREIGN KEY (position_id) REFERENCES Positions(position_id),
    FOREIGN KEY (coordinator_id) REFERENCES Co_op_Coordinators(coordinator_id),
    CHECK (end_date > start_date),
    UNIQUE (student_id, position_id, start_date)
);

-- Prevent a student from being assigned overlapping work terms.
DELIMITER $$
CREATE TRIGGER trg_work_term_no_overlap_insert
BEFORE INSERT ON Work_Terms
FOR EACH ROW
BEGIN
    IF EXISTS (
        SELECT 1 FROM Work_Terms wt
        WHERE wt.student_id = NEW.student_id
          AND NEW.start_date <= wt.end_date
          AND NEW.end_date >= wt.start_date
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Student already has a work term overlapping these dates';
    END IF;
END$$

CREATE TRIGGER trg_work_term_no_overlap_update
BEFORE UPDATE ON Work_Terms
FOR EACH ROW
BEGIN
    IF EXISTS (
        SELECT 1 FROM Work_Terms wt
        WHERE wt.student_id = NEW.student_id
          AND wt.work_term_id <> OLD.work_term_id
          AND NEW.start_date <= wt.end_date
          AND NEW.end_date >= wt.start_date
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Student already has a work term overlapping these dates';
    END IF;
END$$
DELIMITER ;

-- Sample data: coordinators
INSERT INTO Co_op_Coordinators VALUES
(1, 'Morgan Lee', 'Technology Building 210', 'morgan.lee@college.example', '709-555-0101'),
(2, 'Taylor Singh', 'Technology Building 212', 'taylor.singh@college.example', '709-555-0102');

-- Sample data: students
INSERT INTO Students VALUES
(1001, 'Alex Carter', 'Computing Systems Engineering Technology', 3, 3.40, 'alex.carter@student.example', '709-555-1001', 'Completed'),
(1002, 'Jamie Chen', 'Computing Systems Engineering Technology', 2, 3.70, 'jamie.chen@student.example', '709-555-1002', 'Required'),
(1003, 'Riley Murphy', 'Software Development', 3, 3.20, 'riley.murphy@student.example', '709-555-1003', 'In Progress'),
(1004, 'Sam Patel', 'Civil Engineering Technology', 2, 3.85, 'sam.patel@student.example', '709-555-1004', 'Required'),
(1005, 'Casey Brown', 'Electrical Engineering Technology', 4, 3.10, 'casey.brown@student.example', '709-555-1005', 'Completed');

-- Sample data: employers
INSERT INTO Employers VALUES
(201, 'Northstar Networks', 'Information Technology', 'Dana White', 'careers@northstar.example', '709-555-0201', 'Current'),
(202, 'Harbour Health Systems', 'Healthcare Technology', 'Chris Green', 'jobs@harbourhealth.example', '709-555-0202', 'Current'),
(203, 'Atlantic Data Services', 'Data Services', 'Robin Adams', 'hr@atlanticdata.example', '709-555-0203', 'Potential'),
(204, 'Legacy Office Solutions', 'Business Services', 'Jordan Bell', 'contact@legacyoffice.example', '709-555-0204', 'Past');

-- Sample data: positions. Only Approved positions are visible to students.
INSERT INTO Positions VALUES
(301, 201, 'Junior Network Analyst', 'Networking', 'Fall', 2026, 'St. John''s, NL', 22.50, 'Hourly', 2, 'Open', 'Approved', '2026-08-15', 1, '2026-08-18'),
(302, 202, 'IT Support Assistant', 'Technical Support', 'Fall', 2026, 'Mount Pearl, NL', 20.00, 'Hourly', 1, 'Filled', 'Approved', '2026-08-12', 1, '2026-08-14'),
(303, 203, 'Data Reporting Student', 'Data Analysis', 'Winter', 2027, 'Remote', 900.00, 'Weekly', 2, 'Open', 'Pending', '2026-10-20', NULL, NULL),
(304, 201, 'Cybersecurity Assistant', 'Cybersecurity', 'Winter', 2027, 'St. John''s, NL', 24.00, 'Hourly', 1, 'Open', 'Approved', '2026-10-10', 2, '2026-10-12'),
(305, 204, 'Help Desk Student', 'Technical Support', 'Summer', 2026, 'St. John''s, NL', 19.00, 'Hourly', 1, 'Cancelled', 'Rejected', '2026-03-01', 2, '2026-03-04');

-- Sample data: applications
INSERT INTO Applications VALUES
(401, 1001, 301, '2026-08-20', 'Hired', 'Passed', '2026-08-25', 'Selected for one of two openings'),
(402, 1002, 301, '2026-08-21', 'Shortlisted', 'Scheduled', '2026-08-28', 'Interview to be completed'),
(403, 1003, 302, '2026-08-18', 'Hired', 'Passed', '2026-08-22', 'Successful applicant'),
(404, 1004, 304, '2026-10-15', 'Under Review', 'Not Scheduled', NULL, 'Application under review'),
(405, 1005, 301, '2026-08-19', 'Rejected', 'Failed', '2026-08-24', 'Position requirements not met'),
(406, 1002, 303, '2026-10-25', 'Submitted', 'Not Scheduled', NULL, 'Awaiting posting approval');

-- Sample data: work terms (dates for each student do not overlap)
INSERT INTO Work_Terms VALUES
(501, 1001, 301, '2026-09-01', '2026-12-18', 'Reviewed', 'Completed', 1),
(502, 1003, 302, '2026-09-01', '2026-12-18', 'In Progress', 'In Progress', 1);
