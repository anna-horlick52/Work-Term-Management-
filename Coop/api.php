<?php
header('Content-Type: application/json');

$pdo = new PDO(
  'mysql:host=localhost;dbname=coop_management;charset=utf8mb4',
  'root', '',
  [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
   PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC]
);

$in = json_decode(file_get_contents('php://input'), true) ?: [];
$action = $_GET['action'] ?? '';

function q($pdo, $sql, $p = []) {
  $s = $pdo->prepare($sql);
  $s->execute($p);
  return $s;
}
function nextId($pdo, $table, $col) {
  return (int) q($pdo, "SELECT COALESCE(MAX($col),0)+1 AS id FROM $table")->fetch()['id'];
}
function val($arr, $key, $default = null) {
  return (isset($arr[$key]) && $arr[$key] !== '') ? $arr[$key] : $default;
}

$reports = [
  'employer-participation' => "
    SELECT e.employer_id, e.organization_name, e.employer_status,
      COUNT(p.position_id) AS total_positions_posted,
      COUNT(DISTINCT p.academic_year, p.semester_offered) AS recruitment_cycles
    FROM Employers e LEFT JOIN Positions p ON p.employer_id = e.employer_id
    GROUP BY e.employer_id, e.organization_name, e.employer_status
    ORDER BY total_positions_posted DESC, e.organization_name",

  'placement-rates' => "
    SELECT p.academic_year, p.semester_offered,
      COUNT(DISTINCT a.student_id) AS students_who_applied,
      COUNT(DISTINCT CASE WHEN a.application_status='Hired' THEN a.student_id END) AS students_hired,
      ROUND(100.0 * COUNT(DISTINCT CASE WHEN a.application_status='Hired' THEN a.student_id END)
        / NULLIF(COUNT(DISTINCT a.student_id),0), 2) AS placement_rate_percent
    FROM Positions p LEFT JOIN Applications a ON a.position_id = p.position_id
    GROUP BY p.academic_year, p.semester_offered
    ORDER BY p.academic_year, FIELD(p.semester_offered,'Winter','Summer','Fall')",

  'positions-per-semester' => "
    SELECT p.academic_year, p.semester_offered, COUNT(*) AS total_positions_posted,
      SUM(CASE WHEN COALESCE(h.hired_count,0) >= p.number_of_openings THEN 1 ELSE 0 END) AS fully_filled,
      SUM(CASE WHEN COALESCE(h.hired_count,0) > 0
               AND COALESCE(h.hired_count,0) < p.number_of_openings THEN 1 ELSE 0 END) AS partially_filled,
      SUM(CASE WHEN COALESCE(h.hired_count,0) < p.number_of_openings
               AND p.position_status <> 'Cancelled' THEN 1 ELSE 0 END) AS with_remaining_openings,
      SUM(CASE WHEN p.position_status='Cancelled' THEN 1 ELSE 0 END) AS cancelled
    FROM Positions p
    LEFT JOIN (SELECT position_id, COUNT(*) AS hired_count FROM Applications
               WHERE application_status='Hired' GROUP BY position_id) h
      ON h.position_id = p.position_id
    GROUP BY p.academic_year, p.semester_offered
    ORDER BY p.academic_year, FIELD(p.semester_offered,'Winter','Summer','Fall')",

  'work-term-completion' => "
    SELECT YEAR(wt.start_date) AS work_term_year,
      CASE WHEN MONTH(wt.start_date) BETWEEN 1 AND 4 THEN 'Winter'
           WHEN MONTH(wt.start_date) BETWEEN 5 AND 8 THEN 'Summer' ELSE 'Fall' END AS work_term_semester,
      COUNT(*) AS total_work_terms,
      SUM(CASE WHEN wt.completion_status='Completed' THEN 1 ELSE 0 END) AS completed,
      SUM(CASE WHEN wt.completion_status='In Progress' THEN 1 ELSE 0 END) AS in_progress,
      SUM(CASE WHEN wt.completion_status='Not Completed' THEN 1 ELSE 0 END) AS not_completed,
      ROUND(100.0 * SUM(CASE WHEN wt.completion_status='Completed' THEN 1 ELSE 0 END)
        / NULLIF(COUNT(*),0), 2) AS completion_rate_percent
    FROM Work_Terms wt
    GROUP BY work_term_year, work_term_semester
    ORDER BY work_term_year, FIELD(work_term_semester,'Winter','Summer','Fall')"
];

try {
  switch ($action) {

    //approved positions, with filters for searching
    case 'positions':
      $sql = "SELECT p.position_id, p.job_title, e.organization_name, p.job_type,
                p.semester_offered, p.academic_year, p.location, p.salary_wage,
                p.wage_unit, p.number_of_openings
              FROM Positions p JOIN Employers e ON e.employer_id = p.employer_id
              WHERE p.approval_status='Approved' AND p.position_status='Open'";
      $p = [];
      if (!empty($_GET['employer'])) { $sql .= " AND e.organization_name LIKE ?"; $p[] = '%'.$_GET['employer'].'%'; }
      if (!empty($_GET['location'])) { $sql .= " AND p.location LIKE ?"; $p[] = '%'.$_GET['location'].'%'; }
      if (!empty($_GET['semester'])) { $sql .= " AND p.semester_offered = ?"; $p[] = $_GET['semester']; }
      if (!empty($_GET['job_type'])) { $sql .= " AND p.job_type LIKE ?"; $p[] = '%'.$_GET['job_type'].'%'; }
      $sql .= " ORDER BY p.academic_year, p.semester_offered, p.job_title";
      echo json_encode(q($pdo, $sql, $p)->fetchAll());
      break;

    //Students submitted applications 
    case 'applications':
      echo json_encode(q($pdo,
        "SELECT a.application_id, a.application_date, p.job_title, e.organization_name,
                a.application_status, a.interview_status, a.interview_date
         FROM Applications a
         JOIN Positions p ON p.position_id = a.position_id
         JOIN Employers e ON e.employer_id = p.employer_id
         WHERE a.student_id = ? ORDER BY a.application_date DESC",
		 
        [$_GET['id'] ?? 0])->fetchAll());
      break;

    // Students current work terms 
    case 'work-terms':
      echo json_encode(q($pdo,
        "SELECT wt.work_term_id, p.job_title, e.organization_name, wt.start_date,
                wt.end_date, wt.evaluation_status, wt.completion_status
         FROM Work_Terms wt
         JOIN Positions p ON p.position_id = wt.position_id
         JOIN Employers e ON e.employer_id = p.employer_id
         WHERE wt.student_id = ? ORDER BY wt.start_date DESC",
        [$_GET['id'] ?? 0])->fetchAll());
      break;
	
	//Students apply for work terms 
    case 'apply':
      $sid = (int) val($in, 'student_id', 0);
      $pid = (int) val($in, 'position_id', 0);

      if (!q($pdo, "SELECT 1 FROM Students WHERE student_id=?", [$sid])->fetch())
        throw new Exception('Student not found');

      if (!q($pdo, "SELECT 1 FROM Positions WHERE position_id=?
                    AND approval_status='Approved' AND position_status='Open'", [$pid])->fetch())
        throw new Exception('Position is not approved and open');

      if (q($pdo, "SELECT 1 FROM Applications WHERE student_id=? AND position_id=?", [$sid, $pid])->fetch())
        throw new Exception('You already applied to this position');

      $id = nextId($pdo, 'Applications', 'application_id');
      q($pdo,
        "INSERT INTO Applications (application_id, student_id, position_id,
           application_date, application_status)
         VALUES (?,?,?, CURRENT_DATE(), 'Under Review')",
        [$id, $sid, $pid]);
      http_response_code(201);
      echo json_encode(['applied' => true, 'application_id' => $id]);
      break;

    // Q5: create employer
    case 'create-employer':
      $id = nextId($pdo, 'Employers', 'employer_id');
      q($pdo,
        "INSERT INTO Employers (employer_id, organization_name, industry_sector,
           contact_person, email, phone, employer_status) VALUES (?,?,?,?,?,?,?)",
        [$id, $in['organization_name'], val($in,'industry_sector'), val($in,'contact_person'),
         val($in,'email'), val($in,'phone'), val($in,'employer_status','Potential')]);
      http_response_code(201);
      echo json_encode(['employer_id' => $id]);
      break;

    // update existing employers
    case 'update-employer':
      $s = q($pdo,
        "UPDATE Employers SET industry_sector=?, contact_person=?, email=?, phone=?,
           employer_status=? WHERE employer_id=?",
        [val($in,'industry_sector'), val($in,'contact_person'), val($in,'email'),
         val($in,'phone'), val($in,'employer_status','Potential'), $in['id']]);
      if (!$s->rowCount()) throw new Exception('Employer not found, or nothing changed');
      echo json_encode(['updated' => true]);
      break;

    //create a new position ('Pending' until approved)
    case 'create-position':
      $id = nextId($pdo, 'Positions', 'position_id');
      q($pdo,
        "INSERT INTO Positions (position_id, employer_id, job_title, job_type,
           semester_offered, academic_year, location, salary_wage, wage_unit,
           number_of_openings, position_status, approval_status, submitted_date)
         VALUES (?,?,?,?,?,?,?,?,?,?, 'Open','Pending', CURRENT_DATE())",
        [$id, $in['employer_id'], $in['job_title'], $in['job_type'], $in['semester_offered'],
         $in['academic_year'], $in['location'], val($in,'salary_wage'),
         val($in,'wage_unit','Hourly'), val($in,'number_of_openings',1)]);
      http_response_code(201);
      echo json_encode(['position_id' => $id, 'approval_status' => 'Pending']);
      break;

    //list of applicants for a given position
    case 'applicants':
      echo json_encode(q($pdo,
        "SELECT a.application_id, s.student_id, s.full_name, s.program, s.email,
                a.application_date, a.application_status, a.interview_status, a.interview_date
         FROM Applications a
         JOIN Students s ON s.student_id = a.student_id
         JOIN Positions p ON p.position_id = a.position_id
         WHERE p.employer_id = ? AND p.position_id = ?
         ORDER BY CASE a.application_status WHEN 'Hired' THEN 1 WHEN 'Shortlisted' THEN 2
                  WHEN 'Under Review' THEN 3 ELSE 4 END, a.application_date",
        [$_GET['eid'] ?? 0, $_GET['pid'] ?? 0])->fetchAll());
      break;

    //list of pending positions 
    case 'pending':
      echo json_encode(q($pdo,
        "SELECT p.position_id, p.job_title, e.organization_name, p.semester_offered,
                p.academic_year, p.submitted_date
         FROM Positions p JOIN Employers e ON e.employer_id = p.employer_id
         WHERE p.approval_status='Pending' ORDER BY p.submitted_date")->fetchAll());
      break;

    //liust of positions waiting for a coordinator to approve 
    case 'approve':
      $s = q($pdo,
        "UPDATE Positions SET approval_status='Approved', approved_by=?,
           approval_date=CURRENT_DATE()
         WHERE position_id=? AND approval_status='Pending'",
        [$in['coordinator_id'], $in['id']]);
      if (!$s->rowCount()) throw new Exception('No pending position with that ID');
      echo json_encode(['approved' => true]);
      break;

    //list of students who need a work term 
    case 'needing':
      echo json_encode(q($pdo,
        "SELECT s.student_id, s.full_name, s.program, s.year_of_study, s.work_term_status,
                COUNT(wt.work_term_id) AS total_work_terms,
                SUM(CASE WHEN wt.completion_status='Completed' THEN 1 ELSE 0 END) AS completed_work_terms
         FROM Students s LEFT JOIN Work_Terms wt ON wt.student_id = s.student_id
         WHERE s.work_term_status IN ('Required','In Progress')
         GROUP BY s.student_id, s.full_name, s.program, s.year_of_study, s.work_term_status
         ORDER BY s.program, s.full_name")->fetchAll());
      break;

    //work terms for a coordinator 
    case 'coordinator-work-terms':
      echo json_encode(q($pdo,
        "SELECT wt.work_term_id, s.student_id, s.full_name, p.job_title, wt.start_date,
                wt.end_date, wt.evaluation_status, wt.completion_status
         FROM Work_Terms wt
         JOIN Students s ON s.student_id = wt.student_id
         JOIN Positions p ON p.position_id = wt.position_id
         WHERE wt.coordinator_id = ? ORDER BY wt.end_date",
        [$_GET['id'] ?? 0])->fetchAll());
      break;

    //marking a work term complted once its end date has passed 
    case 'complete':
      $s = q($pdo,
        "UPDATE Work_Terms SET completion_status='Completed', evaluation_status='Reviewed'
         WHERE work_term_id=? AND end_date < CURRENT_DATE()", [$in['id']]);
      if (!$s->rowCount()) throw new Exception('Work term not found or has not ended yet');
      echo json_encode(['completed' => true]);
      break;

    //reports on activity 
    case 'report':
      $name = $_GET['name'] ?? '';
      if (!isset($reports[$name])) throw new Exception('Unknown report');
      echo json_encode(q($pdo, $reports[$name])->fetchAll());
      break;

    default:
      throw new Exception('Unknown action');
  }
} catch (Exception $e) {
  http_response_code(400);
  echo json_encode(['error' => $e->getMessage()]);
}
